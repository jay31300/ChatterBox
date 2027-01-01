import Synchronization

extension Task where Failure == any Error {
    /// Waits for this task until `deadline`, then throws `ProviderError.timedOut` at once.
    ///
    /// A task group cannot do this: it waits for every child, so work that ignores cancellation
    /// (a Core ML prediction, for example) would hold up the whole dictation.
    public func value(by deadline: ContinuousClock.Instant) async throws -> Success {
        let box = Gate<Success>()
        return try await withCheckedThrowingContinuation { continuation in
            box.store(continuation)
            let timer = Task<Void, Never> {
                do { try await ContinuousClock().sleep(until: deadline) } catch { return }
                box.resume(with: .failure(ProviderError.timedOut))
            }
            Task<Void, Never> {
                let result = await self.result
                timer.cancel()
                box.resume(with: result)
            }
        }
    }
}

/// Resumes a continuation exactly once, whoever gets there first.
private final class Gate<Success: Sendable>: Sendable {
    private let continuation = Mutex<CheckedContinuation<Success, any Error>?>(nil)
    func store(_ value: CheckedContinuation<Success, any Error>) { continuation.withLock { $0 = value } }
    func resume(with result: Result<Success, any Error>) {
        let waiting = continuation.withLock { slot in
            defer { slot = nil }
            return slot
        }
        waiting?.resume(with: result)
    }
}
