import MockingJayCore
import Dispatch
import Synchronization

/// Virtual time plus the serial executor it depends on, so a test runs instantly and identically
/// every time.
///
/// Every job runs on one queue. When no job is left, nothing can happen until a timer fires, so time
/// jumps to the earliest one. Tests are therefore written as plain scripts: sleep, act, sleep, check.
/// This only holds if everything under test uses this clock and starts its tasks on this executor.
public final class Simulation: TaskExecutor, SessionClock, @unchecked Sendable {
    public struct Stalled: Error, CustomStringConvertible {
        public let description = "The test is waiting for something that can never happen"
    }

    private struct Sleeper {
        let id: Int
        let deadline: ContinuousClock.Instant
        let continuation: CheckedContinuation<Void, any Error>
    }

    private struct State {
        var now: ContinuousClock.Instant
        var pendingJobs = 0
        var nextID = 0
        var sleepers: [Sleeper] = []
        var cancelled: Set<Int> = []
        var stop: (@Sendable () -> Void)?
        var running = true
    }

    public let start: ContinuousClock.Instant
    private let queue = DispatchQueue(label: "mockingjay.simulation")
    private let state: Mutex<State>

    public init() {
        start = .now
        state = Mutex(State(now: start))
    }

    // MARK: Running

    /// Runs `body` in virtual time. Throws `Stalled` instead of hanging if it can never finish.
    public static func run<Value: Sendable>(
        _ body: @escaping @Sendable (Simulation) async throws -> Value
    ) async throws -> Value {
        let simulation = Simulation()
        return try await withCheckedThrowingContinuation { continuation in
            simulation.state.withLock { $0.stop = { continuation.resume(throwing: Stalled()) } }
            Task(executorPreference: simulation) {
                let result: Result<Value, any Error>
                do { result = .success(try await body(simulation)) } catch { result = .failure(error) }
                if simulation.end() != nil { continuation.resume(with: result) }
            }
        }
    }

    /// Wakes whatever is still sleeping so its tasks can unwind. Returns nil if already ended.
    private func end() -> (@Sendable () -> Void)? {
        let (stop, sleepers) = state.withLock { state in
            defer {
                state.running = false
                state.sleepers = []
                state.stop = nil
            }
            return (state.stop, state.sleepers)
        }
        sleepers.forEach { $0.continuation.resume(throwing: CancellationError()) }
        return stop
    }

    // MARK: TaskExecutor

    public func enqueue(_ job: consuming ExecutorJob) {
        let job = UnownedJob(job)
        state.withLock { $0.pendingJobs += 1 }
        queue.async {
            job.runSynchronously(on: self.asUnownedTaskExecutor())
            self.jobFinished()
        }
    }

    private func jobFinished() {
        enum Next { case nothing, wake(Sleeper), stalled }
        let next: Next = state.withLock { state in
            state.pendingJobs -= 1
            guard state.pendingJobs == 0, state.running else { return .nothing }
            let earliest = state.sleepers.indices.min {
                let (a, b) = (state.sleepers[$0], state.sleepers[$1])
                return (a.deadline, a.id) < (b.deadline, b.id)
            }
            guard let earliest else { return .stalled }
            let sleeper = state.sleepers.remove(at: earliest)
            state.now = max(state.now, sleeper.deadline)
            return .wake(sleeper)
        }
        switch next {
        case .nothing: break
        case .wake(let sleeper): sleeper.continuation.resume()
        case .stalled: end()?()
        }
    }

    // MARK: SessionClock

    public var now: ContinuousClock.Instant { state.withLock { $0.now } }

    /// Even a deadline in the past waits until everything else has settled.
    public func sleep(until deadline: ContinuousClock.Instant) async throws {
        let id = state.withLock { state in
            state.nextID += 1
            return state.nextID
        }
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let refused = state.withLock { state in
                    if !state.running || state.cancelled.remove(id) != nil { return true }
                    state.sleepers.append(Sleeper(id: id, deadline: deadline, continuation: continuation))
                    return false
                }
                if refused { continuation.resume(throwing: CancellationError()) }
            }
        } onCancel: {
            let sleeper = state.withLock { state -> Sleeper? in
                guard let index = state.sleepers.firstIndex(where: { $0.id == id }) else {
                    state.cancelled.insert(id)
                    return nil
                }
                return state.sleepers.remove(at: index)
            }
            sleeper?.continuation.resume(throwing: CancellationError())
        }
    }

    // MARK: Script helpers

    /// Milliseconds since the simulation began.
    public var elapsed: Int { Int(start.duration(to: now) / .milliseconds(1)) }

    public func time(_ milliseconds: Int) -> ContinuousClock.Instant { start + .milliseconds(milliseconds) }

    /// Sleeps until `milliseconds` after the start.
    public func until(_ milliseconds: Int) async { try? await sleep(until: time(milliseconds)) }

    public func wait(_ milliseconds: Int) async { try? await sleep(until: now + .milliseconds(milliseconds)) }

    /// Never returns until the simulation ends, and ignores cancellation. Models a hung dependency.
    public func hang() async {
        let task = Task(executorPreference: self) { await self.wait(1_000_000_000) }
        await task.value
    }

    @discardableResult
    public func spawn(_ work: @escaping @Sendable () async -> Void) -> Task<Void, Never> {
        Task(executorPreference: self) { await work() }
    }
}
