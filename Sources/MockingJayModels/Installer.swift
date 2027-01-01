import Foundation
import MockingJayCloud

enum InstallEvent: Sendable {
    case progress(Double)
    case verifying
}

/// Does the slow work away from the store's actor.
struct Installer: Sendable {
    let plan: DownloadPlan
    let destination: URL
    let partialRoot: URL
    let downloader: any FileDownloading
    let freeSpace: @Sendable (URL) -> Int64?
    let report: @Sendable (InstallEvent) -> Void

    /// Spare room left on the disk after the download.
    static let margin: Int64 = 100_000_000

    func run() async throws {
        let files = FileManager.default
        let partial = partialRoot.appendingPathComponent(plan.revision, isDirectory: true)
        // A damaged install is reused as the starting point, so only bad or missing files are fetched again.
        if Disk.exists(destination) {
            if Disk.exists(partial) {
                try files.removeItem(at: destination)
            } else {
                try files.createDirectory(at: partialRoot, withIntermediateDirectories: true)
                try files.moveItem(at: destination, to: partial)
            }
        }
        try files.createDirectory(at: partial, withIntermediateDirectories: true)
        let receipt = partial.appendingPathComponent(DownloadPlan.receiptName)
        if Disk.exists(receipt) { try files.removeItem(at: receipt) }

        try checkSpace(in: partial)

        var done: Int64 = 0
        for file in plan.files {
            try Task.checkCancellation()
            try await fetch(file, into: partial, after: done)
            done += file.size
        }

        report(.verifying)
        try Task.checkCancellation()
        try JSONEncoder().encode(Receipt(revision: plan.revision, files: plan.files))
            .write(to: receipt, options: .atomic)
        // A rename on one volume, so the model folder appears complete or not at all.
        try files.moveItem(at: partial, to: destination)
        Disk.excludeFromBackup(destination)
        try? files.removeItem(at: partialRoot)
    }

    private func checkSpace(in partial: URL) throws {
        let needed = plan.files.reduce(Int64(0)) { total, file in
            let have = Disk.size(of: partial.appendingPathComponent(file.name)) ?? 0
            return total + max(0, file.size - have)
        }
        if needed > 0, let free = freeSpace(partial), free < needed + Self.margin {
            throw ModelStoreError.notEnoughSpace(needed: needed + Self.margin)
        }
    }

    private func fetch(_ file: ModelCatalogue.File, into partial: URL, after done: Int64) async throws {
        let target = partial.appendingPathComponent(file.name)
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        let total = Double(plan.totalSize)
        let report = report
        let writer = try PartWriter(target: target, file: file) { bytes in
            report(.progress(Double(done + bytes) / total))
        }
        defer { writer.close() }

        // The second pass only happens when the server will not continue from where we were.
        for _ in 0..<2 where writer.received < file.size {
            do {
                try await downloader.download(
                    try plan.url(for: file), from: writer.received,
                    onResponse: { try writer.accept($0) },
                    onData: { try writer.write($0) })
                break
            } catch is PartWriter.Restart {
                try writer.reset()
            }
        }
        try Task.checkCancellation()
        // A short file is kept for resuming; only a complete but wrong one is thrown away.
        guard writer.received >= file.size else { throw ModelStoreError.interrupted }
        guard writer.matches else {
            writer.close()
            try? FileManager.default.removeItem(at: target)
            throw ModelStoreError.mismatch(file: file.name)
        }
    }
}

/// Appends one file to disk and hashes it as it arrives.
private final class PartWriter: @unchecked Sendable {
    struct Restart: Error {}

    private let lock = NSLock()
    private let file: ModelCatalogue.File
    private let handle: FileHandle
    private let target: URL
    private let progress: @Sendable (Int64) -> Void
    private var hasher = FileHasher()
    private var count: Int64 = 0

    init(target: URL, file: ModelCatalogue.File, progress: @escaping @Sendable (Int64) -> Void) throws {
        self.file = file
        self.target = target
        self.progress = progress
        if !Disk.exists(target), !FileManager.default.createFile(atPath: target.path, contents: nil) {
            throw ModelStoreError.diskFailure
        }
        handle = try FileHandle(forUpdating: target)
        if let size = Disk.size(of: target), size <= file.size {
            try Disk.hash(target, into: &hasher)
            count = size
            try handle.seek(toOffset: UInt64(size))
            // A full-length file with the wrong contents can never be resumed into a right one.
            if size == file.size, hasher.hexDigest() != file.sha256 { try reset() }
        } else {
            try reset()
        }
    }

    var received: Int64 { lock.withLock { count } }
    var matches: Bool { lock.withLock { count == file.size && hasher.hexDigest() == file.sha256 } }

    func reset() throws {
        try lock.withLock {
            try handle.truncate(atOffset: 0)
            try handle.seek(toOffset: 0)
            hasher = FileHasher()
            count = 0
        }
    }

    func accept(_ response: DownloadResponse) throws {
        let offset = received
        switch response.status {
        case 200:
            // The server ignored the Range, so this reply is the whole file.
            if offset > 0 { try reset() }
        case 206:
            guard offset > 0, response.rangeStart == offset else {
                if offset > 0 { throw Restart() }
                throw ModelStoreError.serverError(206)
            }
        case 416:
            if offset > 0 { throw Restart() }
            throw ModelStoreError.serverError(416)
        default:
            throw ModelStoreError.serverError(response.status)
        }
    }

    func write(_ data: Data) throws {
        let now = try lock.withLock {
            guard count + Int64(data.count) <= file.size else {
                try? FileManager.default.removeItem(at: target)
                throw ModelStoreError.mismatch(file: file.name)
            }
            do { try handle.write(contentsOf: data) } catch { throw ModelStoreError.diskFailure }
            hasher.update(data)
            count += Int64(data.count)
            return count
        }
        progress(now)
    }

    func close() { try? handle.close() }
}
