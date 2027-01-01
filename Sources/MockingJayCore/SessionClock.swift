/// The controller's only source of time. Instants are `ContinuousClock`'s so provider deadlines
/// need no conversion, while tests can still move time by hand.
public protocol SessionClock: Sendable {
    var now: ContinuousClock.Instant { get }
    func sleep(until deadline: ContinuousClock.Instant) async throws
}

public struct SystemSessionClock: SessionClock {
    public init() {}
    public var now: ContinuousClock.Instant { .now }
    public func sleep(until deadline: ContinuousClock.Instant) async throws {
        // macOS may otherwise delay a timer to save power, which these limits cannot afford.
        try await ContinuousClock().sleep(until: deadline, tolerance: .milliseconds(2))
    }
}

/// Where a session's tasks run. Tests inject a serial executor to make every run identical.
struct SessionRuntime: Sendable {
    let clock: any SessionClock
    let executor: (any TaskExecutor)?

    var now: ContinuousClock.Instant { clock.now }

    @discardableResult
    func spawn(_ work: @escaping @Sendable () async -> Void) -> Task<Void, Never> {
        Task(executorPreference: executor) { await work() }
    }

    @discardableResult
    func spawn(at time: ContinuousClock.Instant, _ work: @escaping @Sendable () async -> Void) -> Task<Void, Never> {
        spawn {
            do { try await clock.sleep(until: time) } catch { return }
            await work()
        }
    }

    /// Returns nil at `deadline` or when the caller is cancelled, even if `work` ignores cancellation.
    /// A task group would wait for the work to end, which could hold up a whole dictation.
    func result<Value: Sendable>(
        by deadline: ContinuousClock.Instant, of work: @escaping @Sendable () async -> Value
    ) async -> Value? {
        let (stream, continuation) = AsyncStream<Value?>.makeStream()
        let worker = spawn { continuation.yield(await work()) }
        let timer = spawn(at: deadline) { continuation.yield(nil) }
        defer {
            worker.cancel()
            timer.cancel()
        }
        for await value in stream { return value }
        return nil
    }
}
