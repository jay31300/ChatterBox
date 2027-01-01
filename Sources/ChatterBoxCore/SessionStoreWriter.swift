import Foundation

/// Writes one dictation to the store in order, without making the microphone or the paste wait for
/// the disk. A failed write is reported once and never stops the dictation. If `begin` throws
/// `CancellationError`, nothing at all is written.
struct SessionStoreWriter: Sendable {
    typealias Write = @Sendable (any DictationStore) async throws -> Void
    private struct Job: Sendable {
        let write: Write
        let done: (@Sendable (Bool) -> Void)?
    }

    private let runtime: SessionRuntime
    private let jobs: AsyncStream<Job>.Continuation

    init(store: any DictationStore, runtime: SessionRuntime, begin: @escaping Write,
         onFailure: @escaping @Sendable () async -> Void) {
        self.runtime = runtime
        let (stream, continuation) = AsyncStream<Job>.makeStream()
        jobs = continuation
        runtime.spawn {
            var begun = false
            var reported = false
            var abandoned = false
            for await job in stream {
                if abandoned {
                    job.done?(false)
                    continue
                }
                var succeeded = true
                do {
                    // Tried again before each write, so a brief fault does not cost the whole record.
                    if !begun {
                        try await begin(store)
                        begun = true
                    }
                    try await job.write(store)
                } catch {
                    succeeded = false
                    abandoned = !begun && error is CancellationError
                }
                job.done?(succeeded)
                if !succeeded, !reported, !abandoned {
                    reported = true
                    await onFailure()
                }
            }
        }
    }

    func enqueue(_ write: @escaping Write) {
        jobs.yield(Job(write: write, done: nil))
    }

    /// Waits until the write is on disk, has failed, or `deadline` passes. It stays queued either way.
    @discardableResult
    func write(by deadline: ContinuousClock.Instant, _ write: @escaping Write) async -> Bool {
        let (stream, continuation) = AsyncStream<Bool>.makeStream()
        jobs.yield(Job(write: write) { continuation.yield($0) })
        return await runtime.result(by: deadline) {
            for await succeeded in stream { return succeeded }
            return false
        } ?? false
    }

    /// Queued writes still finish.
    func close() { jobs.finish() }
}
