import MockingJayCore
import Foundation
import Synchronization

/// A GGUF clean-up model running inside the app.
public actor LlamaCleanup: CleanupProvider {
    public nonisolated let id: String
    public nonisolated let location = ProviderLocation.inApp

    private let file: URL
    private let format: PromptFormat
    private let version: String
    private let useGPU: Bool
    private var engine: LlamaEngine?
    private var loading: Task<LlamaEngine, any Error>?
    /// Raised by `unload`, so a load that was already running does not stay in memory afterwards.
    private var generation = 0

    public init(id: String, file: URL, version: String, format: PromptFormat, useGPU: Bool = true) {
        self.id = id
        self.file = file
        self.version = version
        self.format = format
        self.useGPU = useGPU
    }

    public func health() async -> ProviderHealth {
        if engine != nil { return .ready }
        return FileManager.default.fileExists(atPath: file.path)
            ? .cold : .unavailable(reason: "Clean-up model not downloaded")
    }

    /// Loads the model and reads the fixed part of the prompt, so a real request starts quickly.
    public func prepare() async throws {
        guard engine == nil else { return }
        let loaded = try await loadedEngine()
        let warmUp = CleanupRequest(transcript: "okay", maxOutputTokens: 1, deadline: .now + .seconds(30))
        _ = try? await loaded.generate(format.render(warmUp), stops: [], maxTokens: 1,
                                       deadline: warmUp.deadline) { false }
    }

    public func unload() async {
        generation += 1
        loading?.cancel()
        loading = nil
        engine = nil
    }

    public func clean(_ request: CleanupRequest) async throws -> CleanupResult {
        let engine = try await loadedEngine()
        let flag = CancelFlag()
        let prompt = format.render(request)
        let stops = format.stops
        let output = try await withTaskCancellationHandler {
            try await engine.generate(prompt, stops: stops, maxTokens: request.maxOutputTokens,
                                      deadline: request.deadline) { flag.isSet }
        } onCancel: {
            flag.set()
        }
        return CleanupResult(text: output.text.trimmingCharacters(in: .whitespacesAndNewlines),
                             finishedNaturally: output.finishedNaturally, modelVersion: version)
    }

    private func loadedEngine() async throws -> LlamaEngine {
        if let engine { return engine }
        if let loading { return try await loading.value }
        guard FileManager.default.fileExists(atPath: file.path) else {
            throw ProviderError.notReady("Clean-up model not downloaded")
        }
        let path = file.path, useGPU = useGPU
        let task = Task.detached(priority: .userInitiated) { try LlamaEngine(path: path, useGPU: useGPU) }
        loading = task
        let current = generation
        defer { if current == generation { loading = nil } }
        let loaded = try await task.value
        // If unloaded meanwhile, the caller may finish with this copy and it is then freed.
        if current == generation { engine = loaded }
        return loaded
    }
}

private final class CancelFlag: Sendable {
    private let value = Mutex(false)
    var isSet: Bool { value.withLock { $0 } }
    func set() { value.withLock { $0 = true } }
}
