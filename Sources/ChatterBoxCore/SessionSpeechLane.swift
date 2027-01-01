import Synchronization

/// One recogniser's share of a dictation. Audio is buffered while the recogniser starts, so a slow
/// start loses no words.
final class SessionSpeechLane: Sendable {
    struct Report: Sendable {
        let isCloud: Bool
        let providerID: String
        /// Nil when the recogniser failed.
        let text: String?
    }

    private struct State {
        var session: (any SpeechSession)?
        var deadline: ContinuousClock.Instant
        var cancelled = false
    }

    let isCloud: Bool
    private let runtime: SessionRuntime
    private let audio: AsyncStream<AudioChunk>.Continuation
    private let state: Mutex<State>
    private let task: Mutex<Task<Void, Never>?>

    init(provider: any SpeechProvider, vocabulary: [String], runtime: SessionRuntime,
         reports: AsyncStream<Report>.Continuation) {
        isCloud = provider.location.leavesMac
        self.runtime = runtime
        let (chunks, continuation) = AsyncStream<AudioChunk>.makeStream()
        audio = continuation
        state = Mutex(State(deadline: runtime.now))
        task = Mutex(nil)
        let running = runtime.spawn { [weak self] in
            let text = await self?.transcribe(chunks, provider: provider, vocabulary: vocabulary)
            reports.yield(Report(isCloud: provider.location.leavesMac, providerID: provider.id, text: text ?? nil))
        }
        task.withLock { $0 = running }
    }

    func append(_ chunk: AudioChunk) { audio.yield(chunk) }

    /// No more audio. The recogniser may take until `deadline`.
    func finish(by deadline: ContinuousClock.Instant) {
        state.withLock { $0.deadline = deadline }
        audio.finish()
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
            for await chunk in chunks { try await session.append(chunk) }
            try Task.checkCancellation()
            let text = try await session.finish(by: state.withLock { $0.deadline })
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
            return true
        }
    }
}
