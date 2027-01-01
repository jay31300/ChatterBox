import ChatterBoxCore

/// Returns at the deadline even if `operation` ignores cancellation, which a task group would not.
func withDeadline<T: Sendable>(
    _ deadline: ContinuousClock.Instant,
    _ operation: @escaping @Sendable () async throws -> T
) async throws -> T {
    guard deadline > .now else { throw ProviderError.timedOut }
    let (stream, continuation) = AsyncStream.makeStream(of: Result<T, any Error>.self)
    let work = Task {
        do {
            continuation.yield(.success(try await operation()))
        } catch {
            continuation.yield(.failure(error))
        }
    }
    let timer = Task {
        do {
            try await Task.sleep(until: deadline, clock: .continuous)
            continuation.yield(.failure(ProviderError.timedOut))
        } catch {}
    }
    defer {
        work.cancel()
        timer.cancel()
    }
    var results = stream.makeAsyncIterator()
    // The iterator only ends without a value when the calling task is cancelled.
    guard let first = await results.next() else { throw ProviderError.cancelled }
    return try first.get()
}
