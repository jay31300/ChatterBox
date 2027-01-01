import MockingJayCore
import FluidAudio
import Foundation

/// Parakeet Ultra on the Neural Engine. Audio never leaves the process.
public actor ParakeetSpeech: SpeechProvider {
    public nonisolated let id = "parakeet-ultra"
    public nonisolated let location = ProviderLocation.inApp

    private let directory: URL?
    private let allowDownload: @Sendable () -> Bool
    private var manager: AsrManager?
    private var loading: Task<AsrManager, any Error>?
    /// Raised by `unload`, so a load that was already running is thrown away when it ends.
    private var generation = 0

    /// - Parameters:
    ///   - directory: The exact folder of an installed model, which is never downloaded to. Nil uses FluidAudio's cache.
    ///   - allowDownload: Checked before any network use, so "Nothing leaves this Mac" also covers downloads.
    public init(directory: URL? = nil, allowDownload: @escaping @Sendable () -> Bool) {
        self.directory = directory
        self.allowDownload = allowDownload
    }

    public nonisolated func isInstalled() -> Bool {
        guard let directory else {
            return AsrModels.modelsExist(at: AsrModels.defaultCacheDirectory(for: .ultra), version: .ultra)
        }
        // FluidAudio's own check looks in a folder it names itself, not the one it is given.
        return Self.parts.allSatisfy {
            FileManager.default.fileExists(atPath: directory.appendingPathComponent($0).path)
        }
    }

    private static let parts = [
        "Preprocessor.mlmodelc", "Encoder.mlmodelc", "Decoder.mlmodelc", "JointDecisionv3.mlmodelc",
        "parakeet_vocab.json",
    ]

    private var mayDownload: Bool { directory == nil && allowDownload() }

    public func health() async -> ProviderHealth {
        if manager != nil { return .ready }
        // A failed load stays "cold", so the next dictation tries again.
        return isInstalled() || mayDownload ? .cold : .unavailable(reason: "Speech model not downloaded")
    }

    public func prepare() async throws { _ = try await loadedManager() }

    public func unload() async {
        generation += 1
        loading?.cancel()
        loading = nil
        let old = manager
        manager = nil
        await old?.cleanup()
    }

    public func start(vocabulary: [String]) async throws -> any SpeechSession {
        ParakeetSession(engine: try await loadedManager())
    }

    private func loadedManager() async throws -> AsrManager {
        if let manager { return manager }
        if let loading { return try await loading.value }
        guard isInstalled() || mayDownload else {
            throw ProviderError.notReady("Speech model not downloaded")
        }
        let folder = directory
        let installed = isInstalled()
        // If a load fails, FluidAudio deletes the files and downloads them again by itself. Offline mode
        // is its only switch for that, and it also keeps the files for a proper repair from Settings.
        ModelHub.offlineMode = installed || !mayDownload
        let task = Task { () throws -> AsrManager in
            let cache = AsrModels.defaultCacheDirectory(for: .ultra)
            let models = if let folder {
                try AsrModels.loadLocal(from: folder, version: .ultra)
            } else if installed {
                try await AsrModels.load(from: cache, version: .ultra)
            } else {
                try await AsrModels.downloadAndLoad(to: cache, version: .ultra)
            }
            let manager = AsrManager(config: .default)
            try await manager.loadModels(models)
            // The first prediction compiles for the Neural Engine, so pay for it now.
            var state = TdtDecoderState.make(decoderLayers: models.version.decoderLayers)
            _ = try? await manager.transcribe([Float](repeating: 0, count: 16_000), decoderState: &state)
            return manager
        }
        loading = task
        let current = generation
        do {
            let loaded = try await task.value
            guard current == generation else {
                // Unloaded meanwhile. Whoever asked can still use this copy; it is freed after that.
                return loaded
            }
            manager = loaded
            loading = nil
            return loaded
        } catch {
            if current == generation { loading = nil }
            if error is CancellationError || Task.isCancelled { throw ProviderError.cancelled }
            throw ProviderError.notReady("Speech model could not be loaded")
        }
    }
}

/// Transcribes each finished piece at a pause, so `finish` only has the last piece left to do.
actor ParakeetSession: SpeechSession {
    private let engine: AsrManager
    private var segmenter = PauseSegmenter()
    private var pieces: [Task<String, any Error>] = []
    private var finishedText: [String] = []
    private var cancelled = false

    init(engine: AsrManager) { self.engine = engine }

    func append(_ chunk: AudioChunk) async throws {
        guard !cancelled else { throw ProviderError.cancelled }
        for piece in segmenter.append(chunk.samples) { enqueue(piece) }
    }

    func partial() async -> String { finishedText.joined(separator: " ") }

    func finish(by deadline: ContinuousClock.Instant) async throws -> String {
        guard !cancelled else { throw ProviderError.cancelled }
        enqueue(segmenter.pending)
        let work = pieces
        let all = Task { () throws -> String in
            var texts: [String] = []
            for piece in work { texts.append(try await piece.value) }
            return texts.filter { !$0.isEmpty }.joined(separator: " ")
        }
        return try await all.value(by: deadline)
    }

    func cancel() async {
        cancelled = true
        pieces.forEach { $0.cancel() }
    }

    private func enqueue(_ samples: [Float]) {
        let previous = pieces.last
        let engine = engine
        let task = Task { () throws -> String in
            // Keep order: one piece at a time, oldest first.
            _ = try? await previous?.value
            try Task.checkCancellation()
            return try await Self.transcribe(samples, with: engine)
        }
        pieces.append(task)
        Task { if let text = try? await task.value, !text.isEmpty { finishedText.append(text) } }
    }

    private static func transcribe(_ samples: [Float], with engine: AsrManager) async throws -> String {
        // Silence makes recognisers invent words, so do not ask.
        guard let peak = samples.lazy.map(abs).max(), peak > 0.003 else { return "" }
        // The model rejects very short audio; trailing silence is harmless.
        let padded = samples + [Float](repeating: 0, count: max(0, 16_000 - samples.count))
        var state = TdtDecoderState.make(decoderLayers: await engine.decoderLayerCount)
        return try await engine.transcribe(padded, decoderState: &state).text
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
