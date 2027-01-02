import Foundation
import MockingJayCloud

/// Downloads, checks and removes the models that run inside MockingJay.
public actor ModelStore {
    private struct Job {
        enum Kind { case install, verify }
        let kind: Kind
        let token: UUID
        let task: Task<Void, any Error>
    }

    private let directory: URL
    private let catalogue: ModelCatalogue
    private let downloader: any FileDownloading
    private let allowDownload: @Sendable () async -> Bool
    private let freeSpace: @Sendable (URL) -> Int64?

    private var jobs: [String: Job] = [:]
    /// Only what the disk cannot tell us: work in progress and the last failure.
    private var transient: [String: ModelState] = [:]
    private var listeners: [UUID: AsyncStream<ModelStateChange>.Continuation] = [:]

    public init(directory: URL, catalogue: ModelCatalogue,
                downloader: any FileDownloading = URLSessionDownloader(),
                allowDownload: @escaping @Sendable () async -> Bool) {
        self.init(directory: directory, catalogue: catalogue, downloader: downloader,
                  freeSpace: Disk.freeSpace, allowDownload: allowDownload)
    }

    init(directory: URL, catalogue: ModelCatalogue, downloader: any FileDownloading,
         freeSpace: @escaping @Sendable (URL) -> Int64?,
         allowDownload: @escaping @Sendable () async -> Bool) {
        self.directory = directory
        self.catalogue = catalogue
        self.downloader = downloader
        self.freeSpace = freeSpace
        self.allowDownload = allowDownload
    }

    // MARK: - Reading

    /// The model's folder, only when it is installed and was verified.
    public func folder(for id: String) -> URL? {
        guard jobs[id]?.kind != .install, let plan = try? plan(for: id),
              plan.isInstalled(in: folderURL(id)) else { return nil }
        return folderURL(id)
    }

    /// The model's file, for models made of exactly one.
    public func file(for id: String) -> URL? {
        guard let folder = folder(for: id), let files = catalogue[id]?.files, files.count == 1,
              let only = files.first else { return nil }
        return folder.appendingPathComponent(only.name)
    }

    public func state(of id: String) -> ModelState {
        if jobs[id] != nil, let state = transient[id] { return state }
        if folder(for: id) != nil { return .installed }
        return transient[id] ?? .notInstalled
    }

    /// Every later change of state. Ask for the stream before starting the work you want to watch.
    public func changes() -> AsyncStream<ModelStateChange> {
        let (stream, continuation) = AsyncStream<ModelStateChange>.makeStream()
        let key = UUID()
        listeners[key] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { await self?.stopListening(key) }
        }
        return stream
    }

    // MARK: - Actions

    /// Call only for an explicit user action. Calls made while one is running share its outcome.
    public func install(_ id: String) async throws {
        while let job = jobs[id] {
            if job.kind == .install { return try await job.task.value }
            _ = await job.task.result
        }
        let plan = try plan(for: id)
        if plan.isInstalled(in: folderURL(id)) {
            update(id, nil, announce: .installed)
            return
        }
        let token = UUID()
        let task = Task { try await self.performInstall(plan, token: token) }
        jobs[id] = Job(kind: .install, token: token, task: task)
        try await task.value
    }

    /// Stops a download or check. Whatever was downloaded is kept, so a later install carries on.
    public func cancel(_ id: String) async {
        guard let job = jobs[id] else { return }
        job.task.cancel()
        _ = await job.task.result
    }

    public func remove(_ id: String) async throws {
        // Loops because another install may start while we wait for this one to stop.
        while jobs[id] != nil { await cancel(id) }
        _ = try plan(for: id)
        for url in [folderURL(id), partialURL(id)] where Disk.exists(url) {
            try FileManager.default.removeItem(at: url)
        }
        update(id, nil, announce: .notInstalled)
    }

    /// Re-hashes every installed file. A file that does not match is deleted.
    public func verify(_ id: String) async throws {
        while let job = jobs[id] {
            if job.kind == .verify { return try await job.task.value }
            _ = await job.task.result
        }
        let plan = try plan(for: id)
        guard plan.isInstalled(in: folderURL(id)) else { throw ModelStoreError.notInstalled }
        let token = UUID()
        let folder = folderURL(id)
        let task = Task { try await self.performVerify(plan, folder: folder, token: token) }
        jobs[id] = Job(kind: .verify, token: token, task: task)
        update(id, .verifying)
        try await task.value
    }

    // MARK: - Work

    private func performInstall(_ plan: DownloadPlan, token: UUID) async throws {
        let id = plan.id
        do {
            guard await allowDownload() else { throw ModelStoreError.downloadsNotAllowed }
            try Task.checkCancellation()
            try prepareDirectory()
            update(id, .downloading(0))
            let (events, continuation) = AsyncStream<InstallEvent>.makeStream()
            // One consumer keeps progress in order; it ends before the final state is published.
            let forwarder = Task {
                for await event in events { self.apply(event, to: id, token: token) }
            }
            let installer = Installer(
                plan: plan, destination: folderURL(id), partialRoot: partialURL(id),
                downloader: downloader, freeSpace: freeSpace,
                report: { continuation.yield($0) })
            let result: Result<Void, any Error>
            do {
                try await installer.run()
                result = .success(())
            } catch {
                result = .failure(error)
            }
            continuation.finish()
            await forwarder.value
            try result.get()
            jobs[id] = nil
            update(id, nil, announce: .installed)
        } catch {
            try finish(id, failedWith: error)
        }
    }

    private func performVerify(_ plan: DownloadPlan, folder: URL, token: UUID) async throws {
        do {
            try await Self.rehash(plan, in: folder)
            jobs[plan.id] = nil
            update(plan.id, nil, announce: .installed)
        } catch {
            try finish(plan.id, failedWith: error)
        }
    }

    private nonisolated static func rehash(_ plan: DownloadPlan, in folder: URL) async throws {
        for file in plan.files {
            let url = folder.appendingPathComponent(file.name)
            var hasher = FileHasher()
            try Disk.hash(url, into: &hasher)
            if hasher.hexDigest() != file.sha256 {
                try FileManager.default.removeItem(at: url)
                throw ModelStoreError.mismatch(file: file.name)
            }
        }
    }

    private func finish(_ id: String, failedWith error: any Error) throws -> Never {
        jobs[id] = nil
        if Task.isCancelled || error is CancellationError {
            update(id, nil, announce: folder(for: id) == nil ? .notInstalled : .installed)
            throw CancellationError()
        }
        let reason: ModelStoreError = if let known = error as? ModelStoreError {
            known
        } else if (error as NSError).domain == NSCocoaErrorDomain {
            .diskFailure
        } else {
            .interrupted
        }
        if reason == .downloadsNotAllowed {
            update(id, nil, announce: .notInstalled)
        } else {
            update(id, .failed(reason.errorDescription ?? "The download failed."))
        }
        throw reason
    }

    private func apply(_ event: InstallEvent, to id: String, token: UUID) {
        guard jobs[id]?.token == token else { return }
        switch event {
        case .verifying:
            update(id, .verifying)
        case .progress(let fraction):
            // Half-percent steps, so listeners are not flooded by every network packet.
            guard case .downloading(let last) = transient[id],
                  fraction - last >= 0.005 || (fraction >= 1 && last < 1) else { return }
            update(id, .downloading(min(fraction, 1)))
        }
    }

    private func update(_ id: String, _ state: ModelState?, announce: ModelState? = nil) {
        transient[id] = state
        guard let value = announce ?? state else { return }
        for listener in listeners.values { listener.yield(ModelStateChange(id: id, state: value)) }
    }

    private func stopListening(_ key: UUID) { listeners[key] = nil }

    // MARK: - Paths

    private func plan(for id: String) throws -> DownloadPlan {
        guard let entry = catalogue[id] else { throw ModelStoreError.unknownModel(id) }
        return try DownloadPlan(entry)
    }

    private func folderURL(_ id: String) -> URL { directory.appendingPathComponent(id, isDirectory: true) }

    private func partialURL(_ id: String) -> URL {
        directory.appendingPathComponent(".partial", isDirectory: true).appendingPathComponent(id, isDirectory: true)
    }

    private func prepareDirectory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        Disk.excludeFromBackup(directory)
    }
}
