import MockingJayCore

public actor FakeSpeechProvider: SpeechProvider {
    public enum Reply: Sendable {
        case text(String)
        case failure(ProviderError)
        /// Never answers and ignores cancellation.
        case hang
    }

    public nonisolated let id: String
    public nonisolated let location: ProviderLocation
    private let simulation: Simulation
    private var healthValue: ProviderHealth
    private let startDelay: Int
    private let finishDelay: Int
    private let reply: Reply
    /// The connection drops once this many chunks have been sent.
    private let breaksAfterChunks: Int?
    /// How long the first `prepare` takes. Cold until then, and callers share the one load.
    private let loadDelay: Int
    private var loadedAt: ContinuousClock.Instant?

    public private(set) var prepares = 0
    public private(set) var starts = 0
    public private(set) var cancels = 0
    /// Samples received by each session.
    public private(set) var received: [Int] = []
    public private(set) var vocabularies: [[String]] = []

    public init(_ simulation: Simulation, id: String, location: ProviderLocation = .inApp, reply: Reply,
                startDelay: Int = 10, finishDelay: Int = 50, breaksAfterChunks: Int? = nil, loadDelay: Int = 0,
                health: ProviderHealth = .ready) {
        self.simulation = simulation
        self.id = id
        self.location = location
        self.reply = reply
        self.startDelay = startDelay
        self.finishDelay = finishDelay
        self.breaksAfterChunks = breaksAfterChunks
        self.loadDelay = loadDelay
        healthValue = health
    }

    public func health() async -> ProviderHealth {
        guard healthValue == .ready, loadDelay > 0 else { return healthValue }
        return loadedAt.map { simulation.now >= $0 } == true ? .ready : .cold
    }

    public func prepare() async throws {
        prepares += 1
        guard loadDelay > 0 else { return }
        let ready = loadedAt ?? simulation.now + .milliseconds(loadDelay)
        loadedAt = ready
        if simulation.now < ready { try await simulation.sleep(until: ready) }
    }
    public func unload() async {}

    public func start(vocabulary: [String]) async throws -> any SpeechSession {
        starts += 1
        vocabularies.append(vocabulary)
        let index = received.count
        received.append(0)
        try await simulation.sleep(until: simulation.now + .milliseconds(startDelay))
        return Session(provider: self, index: index)
    }

    fileprivate func append(_ chunk: AudioChunk, to index: Int) throws {
        received[index] += chunk.samples.count
        if let limit = breaksAfterChunks, received[index] > limit * chunk.samples.count {
            throw ProviderError.connectionLost
        }
    }

    fileprivate func finish(by deadline: ContinuousClock.Instant) async throws -> String {
        if case .hang = reply {
            await simulation.hang()
            throw ProviderError.timedOut
        }
        let ready = simulation.now + .milliseconds(finishDelay)
        try await simulation.sleep(until: min(ready, deadline))
        if ready > deadline { throw ProviderError.timedOut }
        switch reply {
        case .text(let text): return text
        case .failure(let error): throw error
        case .hang: throw ProviderError.timedOut
        }
    }

    fileprivate func cancelled() { cancels += 1 }

    private struct Session: SpeechSession {
        let provider: FakeSpeechProvider
        let index: Int
        func append(_ chunk: AudioChunk) async throws { try await provider.append(chunk, to: index) }
        func partial() async -> String { "" }
        func finish(by deadline: ContinuousClock.Instant) async throws -> String {
            try await provider.finish(by: deadline)
        }
        func cancel() async { await provider.cancelled() }
    }
}
