import Foundation
import ChatterBoxCloud

/// What was installed, so that start-up can check it without hashing gigabytes.
struct Receipt: Codable, Equatable {
    var revision: String
    var files: [ModelCatalogue.File]
}

/// A catalogue entry that has passed every check needed to download it and to use its names as paths.
struct DownloadPlan: Sendable {
    let id: String
    let repository: [String]
    let revision: String
    let files: [ModelCatalogue.File]

    static let receiptName = ".chatterbox-receipt.json"

    var totalSize: Int64 { files.reduce(0) { $0 + $1.size } }

    init(_ entry: ModelCatalogue.Entry) throws {
        guard Self.isSafeName(entry.id) else { throw ModelStoreError.unsafePath(entry.id) }
        guard entry.location == .inApp,
              let revision = entry.revision, revision.count == 40, revision.allSatisfy(\.isHexDigit),
              let files = entry.files, !files.isEmpty,
              // `model` is a file name for some engines; the source page always names the repository.
              let source = URL(string: entry.sourceURL), source.host?.lowercased() == "huggingface.co"
        else { throw ModelStoreError.notDownloadable(entry.id) }
        let repository = source.pathComponents.filter { $0 != "/" }
        guard repository.count == 2, repository.allSatisfy(Self.isSafeName) else {
            throw ModelStoreError.notDownloadable(entry.id)
        }
        for file in files {
            let parts = file.name.split(separator: "/", omittingEmptySubsequences: false)
            guard parts.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." && !$0.contains("\0") }),
                  file.name != Self.receiptName
            else { throw ModelStoreError.unsafePath(file.name) }
            guard file.size > 0 else { throw ModelStoreError.notDownloadable(entry.id) }
        }
        self.id = entry.id
        self.repository = repository
        self.revision = revision
        self.files = files
    }

    private static func isSafeName(_ name: String) -> Bool {
        !name.isEmpty && !name.hasPrefix(".")
            && name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "._-".contains($0)) }
    }

    func url(for file: ModelCatalogue.File) throws -> URL {
        guard var url = URL(string: "https://huggingface.co") else { throw ModelStoreError.blockedAddress }
        for part in repository + ["resolve", revision] + file.name.split(separator: "/").map(String.init) {
            url.appendPathComponent(part, isDirectory: false)
        }
        return url
    }

    /// Receipt and sizes only; `verify` does the full re-hash.
    func isInstalled(in folder: URL) -> Bool {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(Self.receiptName)),
              let receipt = try? JSONDecoder().decode(Receipt.self, from: data),
              receipt == Receipt(revision: revision, files: files) else { return false }
        return files.allSatisfy { Disk.size(of: folder.appendingPathComponent($0.name)) == $0.size }
    }
}

enum Disk {
    static func size(of file: URL) -> Int64? {
        let attributes = try? FileManager.default.attributesOfItem(atPath: file.path)
        guard attributes?[.type] as? FileAttributeType == .typeRegular else { return nil }
        return (attributes?[.size] as? NSNumber)?.int64Value
    }

    static func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    static func freeSpace(at url: URL) -> Int64? {
        #if canImport(Darwin)
        // Counts space that macOS can reclaim, which the plain free figure leaves out.
        let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        if let bytes = values?.volumeAvailableCapacityForImportantUsage, bytes > 0 { return bytes }
        #endif
        let attributes = try? FileManager.default.attributesOfFileSystem(forPath: url.path)
        return (attributes?[.systemFreeSize] as? NSNumber)?.int64Value
    }

    static func excludeFromBackup(_ url: URL) {
        #if canImport(Darwin)
        var target = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? target.setResourceValues(values)
        #endif
    }

    /// Reads in 1 MB pieces so that memory stays flat whatever the file size.
    static func hash(_ file: URL, into hasher: inout FileHasher) throws {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var more = true
        while more {
            try Task.checkCancellation()
            more = try drain {
                guard let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty else { return false }
                hasher.update(chunk)
                return true
            }
        }
    }

    private static func drain(_ body: () throws -> Bool) throws -> Bool {
        #if canImport(Darwin)
        try autoreleasepool(invoking: body)
        #else
        try body()
        #endif
    }
}
