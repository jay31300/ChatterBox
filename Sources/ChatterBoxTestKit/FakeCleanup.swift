import ChatterBoxCore

public actor FakeCleanupProvider: CleanupProvider {
    public enum Reply: Sendable {
        case text(String)
        /// The model ran out of tokens part way.
        case cutOff(String)
        case failure(ProviderError)
        /// Never answers and ignores cancellation.
        case hang
    }

    public nonisolated let id: String
    public nonisolated let location: ProviderLocation
    private let simulation: Simulation
    private let healthValue: ProviderHealth
    private var replies: [Reply]
    private let delay: Int

    public private(set) var prepares = 0
    public private(set) var requests: [CleanupRequest] = []
    /// Milliseconds since the simulation began.
    public private(set) var requestedAt: [Int] = []
    public private(set) var cancels = 0

    /// Each request uses the next reply. The last one repeats.
    public init(_ simulation: Simulation, id: String, location: ProviderLocation = .inApp,
                replies: [Reply], delay: Int = 200, health: ProviderHealth = .ready) {
        self.simulation = simulation
        self.id = id
        self.location = location
        self.replies = replies
        self.delay = delay
        healthValue = health
    }

    public func health() async -> ProviderHealth { healthValue }
    public func prepare() async throws { prepares += 1 }
    public func unload() async {}

    public func clean(_ request: CleanupRequest) async throws -> CleanupResult {
        requests.append(request)
        requestedAt.append(simulation.elapsed)
        let reply = replies.count > 1 ? replies.removeFirst() : replies[0]
        if case .hang = reply {
            await simulation.hang()
            throw ProviderError.timedOut
        }
        do {
            try await simulation.sleep(until: simulation.now + .milliseconds(delay))
        } catch {
            cancels += 1
            throw error
        }
        switch reply {
        case .text(let text): return CleanupResult(text: text, finishedNaturally: true, modelVersion: "fake")
        case .cutOff(let text): return CleanupResult(text: text, finishedNaturally: false, modelVersion: "fake")
        case .failure(let error): throw error
        case .hang: throw ProviderError.timedOut
        }
    }
}
