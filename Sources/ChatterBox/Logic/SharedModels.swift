import ChatterBoxCore
import Synchronization

/// Counts who is using a local model, so that it is never unloaded under a dictation or a retry.
/// An unload asked for meanwhile happens as soon as the last of them has finished.
actor ModelUse {
    private let base: any ModelProvider
    private var users = 0
    private var unloadIsDue = false
    private var unloading: Task<Void, Never>?

    init(_ base: any ModelProvider) { self.base = base }

    func begin() async {
        users += 1
        // Starting halfway through an unload would hand out a model that is being taken apart.
        await unloading?.value
    }

    func end() {
        users -= 1
        if users == 0, unloadIsDue { startUnloading() }
    }

    func unload() async {
        guard users == 0 else { return unloadIsDue = true }
        startUnloading()
        await unloading?.value
    }

    private func startUnloading() {
        unloadIsDue = false
        let previous = unloading, base = base
        unloading = Task {
            await previous?.value
            await base.unload()
        }
    }
}

/// A model that lives in the app's own memory and can be told to unload.
protocol SharedModel: ModelProvider {
    /// For quitting only: does not wait for anyone.
    func unloadNow() async
}

struct SharedSpeech: SpeechProvider, SharedModel {
    private let base: any SpeechProvider
    private let use: ModelUse

    init(_ base: any SpeechProvider) {
        self.base = base
        use = ModelUse(base)
    }

    var id: String { base.id }
    var location: ProviderLocation { base.location }
    func health() async -> ProviderHealth { await base.health() }
    func unload() async { await use.unload() }
    func unloadNow() async { await base.unload() }

    func prepare() async throws {
        await use.begin()
        do { try await base.prepare() } catch {
            await use.end()
            throw error
        }
        await use.end()
    }

    func start(vocabulary: [String]) async throws -> any SpeechSession {
        await use.begin()
        do {
            return Session(base: try await base.start(vocabulary: vocabulary), use: use)
        } catch {
            await use.end()
            throw error
        }
    }

    private final class Session: SpeechSession {
        private let base: any SpeechSession
        private let use: ModelUse
        private let isOver = Mutex(false)

        init(base: any SpeechSession, use: ModelUse) {
            self.base = base
            self.use = use
        }

        // A session dropped without being finished must not keep its model in memory for ever.
        deinit {
            guard !isOver.withLock({ $0 }) else { return }
            Task { [use] in await use.end() }
        }

        func append(_ chunk: AudioChunk) async throws { try await base.append(chunk) }
        func partial() async -> String { await base.partial() }

        func finish(by deadline: ContinuousClock.Instant) async throws -> String {
            do {
                let text = try await base.finish(by: deadline)
                await end()
                return text
            } catch {
                await end()
                throw error
            }
        }

        func cancel() async {
            await base.cancel()
            await end()
        }

        private func end() async {
            let isFirst = isOver.withLock { over in
                defer { over = true }
                return !over
            }
            if isFirst { await use.end() }
        }
    }
}

struct SharedCleanup: CleanupProvider, SharedModel {
    private let base: any CleanupProvider
    private let use: ModelUse

    init(_ base: any CleanupProvider) {
        self.base = base
        use = ModelUse(base)
    }

    var id: String { base.id }
    var location: ProviderLocation { base.location }
    func health() async -> ProviderHealth { await base.health() }
    func unload() async { await use.unload() }
    func unloadNow() async { await base.unload() }

    func prepare() async throws { try await using { try await base.prepare() } }

    func clean(_ request: CleanupRequest) async throws -> CleanupResult {
        try await using { try await base.clean(request) }
    }

    private func using<T: Sendable>(_ work: @Sendable () async throws -> T) async throws -> T {
        await use.begin()
        do {
            let result = try await work()
            await use.end()
            return result
        } catch {
            await use.end()
            throw error
        }
    }
}
