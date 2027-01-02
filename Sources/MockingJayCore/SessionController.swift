import Foundation

/// Runs dictations from key-down to insertion. One records at a time; the previous one may still be
/// finishing, and text always goes in in the order it was spoken.
///
/// Recording is in this file. What happens after release is in `SessionController+Processing`, and
/// Undo, swap and paste again are in `SessionController+Actions`.
public actor DictationController {
    public struct Dependencies: Sendable {
        public var audio: any AudioCapture
        public var inserter: any TextInserter
        public var store: any DictationStore
        public var pipeline: any TextPipeline

        public init(audio: any AudioCapture, inserter: any TextInserter,
                    store: any DictationStore, pipeline: any TextPipeline) {
            self.audio = audio
            self.inserter = inserter
            self.store = store
            self.pipeline = pipeline
        }
    }

    struct UndoOffer {
        let session: SessionState
        let expires: ContinuousClock.Instant
    }

    struct LastResult {
        var text: String
        /// The other version and when the swap ends. Nil unless the insertion was confirmed.
        var swap: (other: String, expires: ContinuousClock.Instant)?
    }

    let dependencies: Dependencies
    let timing: SessionTiming
    let runtime: SessionRuntime
    var gate: ProviderGate

    var sessions: [UUID: SessionState] = [:]
    /// The dictation the microphone belongs to.
    var recording: SessionState?
    /// The newest dictation, which owns the pill.
    var foreground: SessionState?
    /// Whose start was sent to the microphone last. Nobody else may stop it.
    var microphoneOwner: UUID?
    var lastCapture: Task<Void, Never>?
    var lastProcess: Task<Void, Never>?
    var insertionQueue: Task<Void, Never>?
    var undo: UndoOffer?
    var lastResult: LastResult?
    var cleanupTimes: [String: [Duration]] = [:]

    private(set) var pill = PillState.resting
    private var pillVersion = 0
    /// A card from an older dictation, waiting for the newer one to leave the pill.
    private var waitingCard: PillState?
    private var pillObservers: [UUID: AsyncStream<PillState>.Continuation] = [:]
    private var eventObservers: [UUID: AsyncStream<DictationEvent>.Continuation] = [:]
    private nonisolated let commands: AsyncStream<DictationCommand>.Continuation

    /// `executor` is for tests. The app leaves it out.
    public init(dependencies: Dependencies, providers: ProviderChoices, settings: DictationSettings,
                timing: SessionTiming = SessionTiming(), clock: any SessionClock = SystemSessionClock(),
                executor: (any TaskExecutor)? = nil) {
        self.dependencies = dependencies
        self.timing = timing
        runtime = SessionRuntime(clock: clock, executor: executor)
        gate = ProviderGate(choices: providers, settings: settings)
        let (stream, continuation) = AsyncStream<DictationCommand>.makeStream()
        commands = continuation
        runtime.spawn { [weak self] in
            for await command in stream { await self?.perform(command) }
        }
    }

    deinit {
        commands.finish()
        pillObservers.values.forEach { $0.finish() }
        eventObservers.values.forEach { $0.finish() }
    }

    // MARK: Interface

    /// Safe to call from any thread, including the key listener's. Commands run in the order sent.
    public nonisolated func send(_ command: DictationCommand) { commands.yield(command) }

    /// Starts with the current state. Slow readers miss old levels, never the latest state.
    public func pillStates() -> AsyncStream<PillState> {
        let (stream, continuation) = AsyncStream<PillState>.makeStream(bufferingPolicy: .bufferingNewest(64))
        let id = UUID()
        pillObservers[id] = continuation
        continuation.onTermination = { [weak self, runtime] _ in
            runtime.spawn { [weak self] in await self?.removeObserver(id) }
        }
        continuation.yield(pill)
        return stream
    }

    public func events() -> AsyncStream<DictationEvent> {
        let (stream, continuation) = AsyncStream<DictationEvent>.makeStream()
        let id = UUID()
        eventObservers[id] = continuation
        continuation.onTermination = { [weak self, runtime] _ in
            runtime.spawn { [weak self] in await self?.removeObserver(id) }
        }
        return stream
    }

    /// Takes effect at once for privacy, and from the next dictation for everything else.
    public func update(settings: DictationSettings) {
        gate.settings = settings
        guard gate.permitted.cloudSpeech == nil else { return }
        for session in sessions.values { session.cloudLane?.cancel() }
    }

    /// The newest text from history after a relaunch, so `pasteLast` works before the first dictation.
    public func seedLastResult(text: String) {
        if lastResult == nil, !text.isEmpty { lastResult = LastResult(text: text) }
    }

    /// For "Delete everything". Also drops text held for a card or an Undo.
    public func forgetLastResult() {
        if lastResult?.swap != nil { emit(.swapAvailable(false)) }
        lastResult = nil
        waitingCard = nil
        let hadUndo = undo != nil
        expireUndo()
        if case .notInserted = pill { settle() } else if hadUndo { settle() }
    }

    public func update(providers: ProviderChoices) { gate.replace(providers) }

    /// Recent clean-up times from the performance log, oldest first, so the first dictation after
    /// launch already knows whether an alternate would be quick enough.
    public func seedCleanupTimes(_ times: [String: [Duration]]) {
        for (id, values) in times { values.forEach { noteCleanupTime($0, for: id) } }
    }

    // MARK: Commands

    private func perform(_ command: DictationCommand) {
        switch command {
        case .start(let at): start(at: at)
        case .lockHandsFree:
            guard let session = recording else { return }
            session.handsFree = true
            showLevel(session)
        case .stop(let releasedAt):
            if let session = recording { release(session, at: releasedAt) }
        case .cancel(offerUndo: true): cancel()
        case .cancel(offerUndo: false), .discard: discardRecording()
        case .warnLongSession:
            guard let session = recording else { return }
            session.endingSoon = true
            showLevel(session)
        case .undoCancel: undoCancel()
        case .swapOriginal: queueInsertion { await $0.swapOriginal() }
        case .pasteLast: queueInsertion { await $0.pasteLast() }
        case .dismissCard: dismissCard()
        }
    }

    private func start(at time: ContinuousClock.Instant) {
        guard recording == nil else { return }
        // Two dictations cannot share the microphone, so the last one gives up the rest of its tail.
        for session in sessions.values where session.phase == .tail { endTail(session) }
        expireUndo()
        waitingCard = nil

        let session = SessionState(startedAt: time, settings: gate.settings)
        sessions[session.id] = session
        recording = session
        foreground = session
        session.predecessor = lastProcess
        let id = session.id
        session.writer = makeWriter(for: id, startedAt: Date())
        show(.starting, for: session)

        session.targetTask = runtime.spawn { await self.findTarget(id) }
        // Creates the record now, so a crash before the first audio still leaves a trace.
        session.writer?.enqueue { _ in }
        openLanes(session)
        let previousCapture = lastCapture
        let capture = runtime.spawn { await self.capture(id, after: previousCapture) }
        session.captureTask = capture
        lastCapture = capture
        session.timers.append(runtime.spawn { await self.watchForSilence(id) })
        runtime.spawn { await self.warmCleanup(id) }
    }

    private func makeWriter(for id: UUID, startedAt: Date) -> SessionStoreWriter {
        SessionStoreWriter(store: dependencies.store, runtime: runtime) { store in
            let target = try await self.targetForStore(id)
            try await store.begin(id: id, startedAt: startedAt, target: target)
        } onFailure: {
            await self.storeFailed(id)
        }
    }

    private func storeFailed(_ id: UUID) {
        sessions[id]?.storeFailed = true
        emit(.storeFailed)
    }

    // MARK: Target

    private func findTarget(_ id: UUID) async {
        let target = await dependencies.inserter.currentTarget()
        guard let session = sessions[id] else { return }
        session.target = target
        session.targetKnown = true
        if target?.isSecureField == true {
            refuseSecureField(session)
        } else {
            feedCloud(session)
        }
    }

    /// Waits briefly, because a hung app can be slow to answer and audio must reach the disk.
    private func targetForStore(_ id: UUID) async throws -> InsertionTarget? {
        // Gone only if an earlier attempt failed and the dictation has since ended.
        guard let session = sessions[id] else { return nil }
        if !session.targetKnown, let task = session.targetTask {
            _ = await runtime.result(by: runtime.now + .milliseconds(500)) { await task.value }
        }
        if session.target?.isSecureField == true { throw CancellationError() }
        return session.target
    }

    func refuseSecureField(_ session: SessionState) {
        guard session.phase != .cancelled, session.phase != .inserting, session.phase != .done else { return }
        let wasRecording = recording === session
        tearDown(session)
        // A slow app may have answered after some audio was already written.
        session.writer?.enqueue { [id = session.id] in try await $0.discard(id: id) }
        show(.error(message: "MockingJay does not type into password fields."), for: session)
        if wasRecording { emit(.recordingEndedEarly) }
        finish(session)
    }

    // MARK: Microphone

    private func capture(_ id: UUID, after previous: Task<Void, Never>?) async {
        // A Bluetooth microphone can take seconds to start, and the previous dictation's stop can only
        // follow its start. Starting before then would let that stop end this recording.
        if let previous {
            _ = await runtime.result(by: runtime.now + timing.microphoneHandover) { await previous.value }
        }
        guard let session = sessions[id], !session.micShouldStop else { return }
        var failed = false
        microphoneOwner = id
        do {
            let stream = try await dependencies.audio.start()
            // Waited too long, and a newer dictation has the microphone now. Each start still owes one
            // stop, or the microphone would take the newer dictation's stop for this one and stay on.
            guard microphoneOwner == id else {
                await dependencies.audio.stop()
                return
            }
            session.micRunning = true
            if session.micShouldStop { stopMicrophone(session) }
            for try await chunk in stream { take(chunk, for: session) }
        } catch {
            failed = true
        }
        let endedByItself = !session.micShouldStop
        if session.micRunning { stopMicrophone(session) }
        session.micRunning = false
        await session.micStopTask?.value
        if endedByItself, session.isCapturing { microphoneLost(session, failed: failed) }
    }

    private func stopMicrophone(_ session: SessionState) {
        session.micShouldStop = true
        guard session.micRunning, session.micStopTask == nil, microphoneOwner == session.id else { return }
        let audio = dependencies.audio
        session.micStopTask = runtime.spawn { await audio.stop() }
    }

    /// Unplugged, taken by another app, or never started. Whatever was heard is still used.
    private func microphoneLost(_ session: SessionState, failed: Bool) {
        let wasRecording = session.phase == .recording
        session.micFailed = failed || session.audio.isEmpty
        if wasRecording {
            release(session, at: runtime.now)
            emit(.recordingEndedEarly)
        }
        endTail(session)
    }

    private func take(_ chunk: AudioChunk, for session: SessionState) {
        // Audio still arriving while the microphone drains belongs to the dictation too.
        guard session.isCapturing || (session.phase == .processing && session.speechAllowance == nil) else { return }
        if session.audio.isEmpty {
            session.timings.firstAudio = Int(session.startedAt.duration(to: runtime.now) / .milliseconds(1))
        }
        session.audio.append(chunk)
        session.localLane?.append(chunk)
        feedCloud(session)
        session.writer?.enqueue { [id = session.id] in try await $0.appendAudio(id: id, chunk) }

        if session.meter.add(chunk) {
            session.lastSoundAt = runtime.now
            session.noSoundShown = false
            session.noSoundDismissed = false
        }
        switch session.phase {
        case .recording: showLevel(session)
        case .tail: if session.meter.trailingQuiet >= timing.tailQuiet { endTail(session) }
        default: break
        }
    }

    private func showLevel(_ session: SessionState) {
        // The start sound and moving bars promise that the microphone is live, so wait for real audio.
        guard session.phase == .recording, !session.audio.isEmpty, !session.noSoundShown else { return }
        let level = session.meter.level
        show(session.handsFree ? .handsFree(level: level, endingSoon: session.endingSoon) : .listening(level: level),
             for: session)
    }

    private func watchForSilence(_ id: UUID) async {
        while let session = sessions[id], session.phase == .recording, !Task.isCancelled {
            let due = session.lastSoundAt + timing.silenceLimit
            if runtime.now >= due, !session.noSoundShown, !session.noSoundDismissed {
                let device = await dependencies.audio.deviceName()
                guard session.phase == .recording else { return }
                if runtime.now >= session.lastSoundAt + timing.silenceLimit {
                    session.noSoundShown = true
                    show(.noSound(device: device), for: session)
                }
            }
            do {
                try await runtime.clock.sleep(until: max(due, runtime.now + .milliseconds(250)))
            } catch { return }
        }
    }

    // MARK: Release

    private func release(_ session: SessionState, at time: ContinuousClock.Instant) {
        guard session.phase == .recording else { return }
        session.phase = .tail
        session.releasedAt = time
        recording = nil
        let id = session.id
        session.timers.append(runtime.spawn(at: time + timing.tailLimit) { await self.tailTimedOut(id) })
        startWorkingTimer(session)
        // That state promises a live microphone, which is no longer true.
        if session.noSoundShown { show(.working, for: session) }
        if !session.audio.isEmpty, session.meter.trailingQuiet >= timing.tailQuiet { endTail(session) }
    }

    private func tailTimedOut(_ id: UUID) {
        if let session = sessions[id] { endTail(session) }
    }

    func endTail(_ session: SessionState) {
        guard session.phase == .tail else { return }
        session.phase = .processing
        session.timings.audioEnd = session.milliseconds(at: runtime.now)
        stopMicrophone(session)
        startProcessing(session)
    }

    // MARK: Cancel

    /// A stray tap or a key combination. Never touches a dictation that is already being processed.
    private func discardRecording() {
        guard let session = recording else { return }
        tearDown(session)
        session.writer?.enqueue { [id = session.id] in try await $0.discard(id: id) }
        finish(session)
        rest(session)
    }

    private func cancel() {
        // Esc means the newest dictation that can still be stopped.
        guard let session = recording ?? foreground, session.isCapturing || session.phase == .processing else { return }
        tearDown(session)
        session.writer?.enqueue { [id = session.id] in try await $0.saveOutcome(id: id, .cancelled) }
        guard !session.audio.isEmpty else {
            finish(session)
            return rest(session)
        }
        undo = UndoOffer(session: session, expires: runtime.now + timing.undoWindow)
        show(.cancelled, for: session)
        let id = session.id
        session.timers.append(runtime.spawn(at: runtime.now + timing.undoWindow) { await self.undoTimedOut(id) })
    }

    /// Stops all work on a dictation and keeps its audio.
    private func tearDown(_ session: SessionState) {
        session.phase = .cancelled
        if recording === session { recording = nil }
        stopMicrophone(session)
        session.processTask?.cancel()
        session.timers.forEach { $0.cancel() }
        session.timers = []
        closeLanes(session)
    }

    /// Forgets a dictation. Queued history writes still complete.
    func finish(_ session: SessionState) {
        if session.phase != .cancelled { session.phase = .done }
        session.timers.forEach { $0.cancel() }
        closeLanes(session)
        session.writer?.close()
        sessions[session.id] = nil
        if foreground === session { foreground = nil }
    }

    // MARK: Pill

    func show(_ state: PillState, for session: SessionState) {
        guard foreground == nil || foreground === session else {
            // An older dictation must not disturb a newer one, but its card must not be lost.
            if state.isCard { waitingCard = state }
            return
        }
        // A success must not wipe out an Undo offer or a card the user may still need.
        if foreground == nil, !state.isCard, pill.isCard || undo != nil { return }
        setPill(state)
    }

    func setPill(_ state: PillState) {
        guard state != pill else { return }
        pill = state
        pillVersion += 1
        for observer in pillObservers.values { observer.yield(state) }
    }

    /// Returns to resting after a short display, unless something newer is showing by then.
    func rest(after delay: Duration) {
        let version = pillVersion
        runtime.spawn(at: runtime.now + delay) { await self.rest(ifStill: version) }
    }

    func rest(_ session: SessionState) {
        guard foreground == nil || foreground === session else { return }
        settle()
    }

    func settle() {
        if let card = waitingCard {
            waitingCard = nil
            return setPill(card)
        }
        // An older dictation may still be at work, for example while its model loads. It takes the
        // pill back, which also lets Esc reach it.
        if foreground == nil {
            foreground = sessions.values.filter { $0.phase == .processing || $0.phase == .inserting }
                .max { $0.startedAt < $1.startedAt }
        }
        setPill(foreground == nil ? .resting : .working)
    }

    private func rest(ifStill version: Int) {
        if pillVersion == version { settle() }
    }

    private func dismissCard() {
        guard let session = recording else {
            if pill.isCard { settle() }
            return
        }
        guard session.noSoundShown else { return }
        session.noSoundShown = false
        session.noSoundDismissed = true
        if !session.audio.isEmpty {
            showLevel(session)
        } else {
            // No level to show yet, but the microphone is on and that must stay visible.
            show(session.handsFree ? .handsFree(level: 0, endingSoon: session.endingSoon) : .starting, for: session)
        }
    }

    func emit(_ event: DictationEvent) {
        for observer in eventObservers.values { observer.yield(event) }
    }

    private func removeObserver(_ id: UUID) {
        pillObservers[id] = nil
        eventObservers[id] = nil
    }
}

extension PillState {
    /// Cards stay until they are dismissed.
    var isCard: Bool {
        switch self {
        case .notInserted, .error: true
        default: false
        }
    }
}
