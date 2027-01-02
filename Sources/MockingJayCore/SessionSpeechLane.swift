import Synchronization

/// One recogniser's share of a dictation. Audio is buffered while the recogniser starts, so a slow
/// start loses no words.
final class SessionSpeechLane: Sendable {
    struct Report: Sendable {
        enum Progress: Sendable {
            /// The model is loaded and listening.
            case ready
            /// Nil when the recogniser failed.
            case ended(String?)
        }
        let isCloud: Bool
        let providerID: String
        let at: ContinuousClock.Instant
        let progress: Progress
    }

    private struct State {
        var session: (any SpeechSession)?
        var readyAt: ContinuousClock.Instant?
        var releasedAt: ContinuousClock.Instant
        var allowance = Duration.zero
        var cancelled = false
    }

    let isCloud: Bool
    let providerID: String
    private let reports: AsyncStream<Report>.Continuation
    private let runtime: SessionRuntime
    private let audio: AsyncStream<AudioChunk>.Continuation
    private let state: Mutex<State>
    private let task: Mutex<Task<Void, Never>?>

    init(provider: any SpeechProvider, vocabulary: [String], runtime: SessionRuntime,
         reports: AsyncStream<Report>.Continuation) {
        isCloud = provider.location.leavesMac
        providerID = provider.id
        self.reports = reports
        self.runtime = runtime
        let (chunks, continuation) = AsyncStream<AudioChunk>.makeStream()
        audio = continuation
        state = Mutex(State(releasedAt: runtime.now))
        task = Mutex(nil)
        let running = runtime.spawn { [self] in
            report(.ended(await transcribe(chunks, provider: provider, vocabulary: vocabulary)))
        }
        task.withLock { $0 = running }
    }

    func append(_ chunk: AudioChunk) { audio.yield(chunk) }

    /// Nil while the model is still loading.
    var readyAt: ContinuousClock.Instant? { state.withLock { $0.readyAt } }

    /// No more audio. The recogniser may take `allowance` from release, or from when it finished
    /// loading if that is later: the first load after installing can take minutes.
    func finish(releasedAt: ContinuousClock.Instant, allowance: Duration) {
        state.withLock {
            $0.releasedAt = releasedAt
            $0.allowance = allowance
        }
        audio.finish()
    }

    private func report(_ progress: Report.Progress) {
        reports.yield(Report(isCloud: isCloud, providerID: providerID, at: runtime.now, progress: progress))
    }

    func cancel() {
        let session = state.withLock { state in
            state.cancelled = true
            defer { state.session = nil }
            return state.session
        }
        audio.finish()
        task.withLock { $0?.cancel() }
        if let session { runtime.spawn { await session.cancel() } }
    }

    private func transcribe(_ chunks: AsyncStream<AudioChunk>, provider: any SpeechProvider,
                            vocabulary: [String]) async -> String? {
        do {
            if case .unavailable = await provider.health() { return nil }
            try await provider.prepare()
            try Task.checkCancellation()
            let session = try await provider.start(vocabulary: vocabulary)
            guard keep(session) else {
                await session.cancel()
                return nil
            }
            report(.ready)
            for await chunk in chunks { try await session.append(chunk) }
            try Task.checkCancellation()
            let text = try await session.finish(by: state.withLock {
                max($0.releasedAt, $0.readyAt ?? $0.releasedAt) + $0.allowance
            })
            state.withLock { $0.session = nil }
            return text
        } catch {
            cancel()
            return nil
        }
    }

    /// False if the dictation was cancelled while the recogniser was starting.
    private func keep(_ session: any SpeechSession) -> Bool {
        state.withLock { state in
            guard !state.cancelled else { return false }
            state.session = session
            state.readyAt = runtime.now
            return true
        }
    }
}
