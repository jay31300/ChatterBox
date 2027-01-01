import Foundation

// From key release to inserted text.
extension DictationController {
    // MARK: Recognisers

    func openLanes(_ session: SessionState) {
        session.reports = AsyncStream<SessionSpeechLane.Report>.makeStream()
        session.cloudFed = 0
        session.speechAllowance = nil
        session.modelReadyAt = nil
        let permitted = gate.permitted
        let open = { [runtime] (provider: any SpeechProvider) in
            SessionSpeechLane(provider: provider, vocabulary: session.settings.modelVocabulary,
                              runtime: runtime, reports: session.reports.continuation)
        }
        session.localLane = permitted.localSpeech.map(open)
        session.cloudLane = permitted.cloudSpeech.map(open)
    }

    func closeLanes(_ session: SessionState) {
        session.localLane?.cancel()
        session.cloudLane?.cancel()
        session.localLane = nil
        session.cloudLane = nil
    }

    /// Audio is held back from the cloud until the field is known not to be a password box.
    func feedCloud(_ session: SessionState) {
        guard session.targetKnown, session.target?.isSecureField != true, let lane = session.cloudLane else { return }
        while session.cloudFed < session.audio.count {
            lane.append(session.audio[session.cloudFed])
            session.cloudFed += 1
        }
        if let allowance = session.speechAllowance { lane.finish(releasedAt: session.releasedAt, allowance: allowance) }
    }

    /// Loads the local model or opens the connection while the user is still talking.
    func warmCleanup(_ id: UUID) async {
        let permitted = gate.permitted
        for provider in [permitted.cleanup].compactMap({ $0 }) + permitted.cleanupAlternates {
            runtime.spawn {
                // Loading a second model just in case would cost gigabytes, so a local alternate is
                // used only if it is already loaded.
                if provider.id == permitted.cleanup?.id || provider.location.leavesMac {
                    try? await provider.prepare()
                }
                await self.noteHealth(await provider.health(), of: provider.id, for: id)
            }
        }
    }

    private func noteHealth(_ health: ProviderHealth, of provider: String, for id: UUID) {
        sessions[id]?.cleanupHealth[provider] = health
    }

    func noteCleanupTime(_ time: Duration, for provider: String) {
        cleanupTimes[provider] = (cleanupTimes[provider] ?? []).suffix(7) + [time]
    }

    /// The slower end of recent timings, so an alternate is not started on one lucky result.
    private func expectedCleanupTime(_ provider: String) -> Duration {
        let times = (cleanupTimes[provider] ?? []).sorted()
        return times.isEmpty ? timing.unknownCleanupTime : times[times.count * 3 / 4]
    }

    // MARK: Pipeline

    func startWorkingTimer(_ session: SessionState) {
        let id = session.id
        session.timers.append(runtime.spawn(at: session.releasedAt + timing.workingDelay) { await self.showWorking(id) })
    }

    private func showWorking(_ id: UUID) {
        guard let session = sessions[id] else { return }
        switch session.phase {
        case .tail, .processing, .inserting: show(.working, for: session)
        default: break
        }
    }

    func startProcessing(_ session: SessionState) {
        let id = session.id
        let task = runtime.spawn { await self.process(id) }
        session.processTask = task
        lastProcess = task
    }

    private func process(_ id: UUID) async {
        guard let session = sessions[id] else { return }
        if let capture = session.captureTask {
            _ = await runtime.result(by: runtime.now + timing.drainLimit) { await capture.value }
        }
        guard session.phase == .processing else { return }
        guard !session.audio.isEmpty else { return nothingRecorded(session) }

        // Undo after the text was already recognised need not listen to the audio again.
        if session.raw == nil {
            let outcome = await recognise(session)
            guard session.phase == .processing else { return }
            switch outcome {
            case .text(let text, let provider):
                session.raw = text
                session.timings.transcript = session.milliseconds(at: runtime.now)
                await saveRaw(text, provider: provider, for: session)
            case .nothingHeard: return noSpeech(session)
            case .failed: 
                return fail(session, message: session.storeFailed
                    ? "That could not be turned into text, and the recording could not be saved."
                    : "That could not be turned into text. Try again from History.")
            }
        }
        guard session.phase == .processing, let raw = session.raw else { return }
        let choice = await chooseText(raw, for: session)
        guard session.phase == .processing else { return }
        guard !choice.text.isEmpty else { return noSpeech(session) }
        session.writer?.enqueue { [id] in
            try await $0.saveFinal(id: id, text: choice.text, source: choice.source, cleanupProvider: choice.provider)
        }
        await deliver(choice, for: session)
    }

    private func recognise(_ session: SessionState) async -> SessionSpeechRace.Outcome {
        let allowance = timing.speechLimit(forAudio: session.meter.length)
        session.speechAllowance = allowance
        session.localLane?.finish(releasedAt: session.releasedAt, allowance: allowance)
        feedCloud(session)
        let race = SessionSpeechRace(
            runtime: runtime, hasLocal: session.localLane != nil, hasCloud: session.cloudLane != nil,
            releasedAt: session.releasedAt, cloudDeadline: session.releasedAt + timing.cloudSpeechLimit * scale(session),
            allowance: allowance, loadLimit: timing.modelLoadLimit)
        let outcome = await race.run(session.reports.stream)
        if case .text(_, let provider) = outcome, let lane = session.localLane, lane.providerID == provider {
            session.modelReadyAt = lane.readyAt
        }
        closeLanes(session)
        return outcome
    }

    private func saveRaw(_ text: String, provider: String, for session: SessionState) async {
        let now = runtime.now
        // A slow disk may use the time left before the rules-only limit, but never push past it.
        let cleanupLimit = session.limitsStart + timing.cleanupLimit * scale(session)
        let deadline = max(now + .milliseconds(50), min(now + timing.storeLimit, cleanupLimit))
        let id = session.id
        await session.writer?.write(by: deadline) { try await $0.saveRaw(id: id, text: text, speechProvider: provider) }
    }

    private func scale(_ session: SessionState) -> Double { timing.scale(forAudio: session.meter.length) }

    // MARK: Clean-up

    struct TextChoice: Sendable {
        var text: String
        var source: FinalTextSource
        var provider: String?
    }

    private func chooseText(_ raw: String, for session: SessionState) async -> TextChoice {
        let context = session.textContext()
        let pipeline = dependencies.pipeline
        let text = pipeline.applyRules(raw, context: context)
        let plain = TextChoice(text: text, source: .rules)
        guard !text.isEmpty, context.level != .none, !pipeline.shouldSkipCleanup(text, context: context) else { return plain }

        // Asked for again here, so a privacy change made while speaking is respected.
        let permitted = gate.permitted
        guard let chosen = permitted.cleanup else { return plain }
        let fallback = TextChoice(text: text, source: .fallback)
        let limit = session.limitsStart + timing.cleanupLimit * scale(session)
        guard runtime.now < limit else { return fallback }

        var alternates = permitted.cleanupAlternates.filter { session.cleanupHealth[$0.id] == .ready }
        var primary = chosen
        if case .unavailable = session.cleanupHealth[chosen.id] {
            guard !alternates.isEmpty else { return fallback }
            primary = alternates.removeFirst()
        }
        let terms = await relevantTerms(for: text, context: context, by: limit)
        guard session.phase == .processing, runtime.now < limit else { return fallback }
        session.timings.cleanupStart = session.milliseconds(at: runtime.now)
        let result = await SessionCleanupRace(
            runtime: runtime, primary: primary,
            alternate: alternates.first.map { .init(provider: $0, expectedTime: expectedCleanupTime($0.id)) },
            alternateDelay: timing.alternateDelay * scale(session),
            request: CleanupRequest(
                transcript: text, vocabulary: terms ?? session.settings.modelVocabulary, appCategory: context.appCategory,
                level: context.level, maxOutputTokens: max(128, text.utf8.count / 2 + 64), deadline: limit),
            mayUseAlternate: { [weak self, id = alternates.first?.id] in
                await self?.gate.permitted.cleanupAlternates.contains { $0.id == id } ?? false
            },
            check: { pipeline.accept(candidate: $0, for: text, context: context) }
        ).run()
        session.timings.cleanupEnd = session.milliseconds(at: runtime.now)
        result.times.forEach { noteCleanupTime($0.time, for: $0.providerID) }
        guard case .accepted(let cleaned, let provider) = result.outcome, !cleaned.isEmpty else { return fallback }
        return TextChoice(text: pipeline.polish(cleaned, from: text, context: context), source: .cleanup, provider: provider)
    }

    /// Runs off the actor with a limit, as a big dictionary and a long dictation take real work.
    private func relevantTerms(for text: String, context: TextContext,
                               by limit: ContinuousClock.Instant) async -> [String]? {
        let pipeline = dependencies.pipeline
        return await runtime.result(by: min(limit, runtime.now + timing.termLimit)) {
            Array(pipeline.relevantTerms(for: text, context: context).prefix(DictationSettings.modelVocabularyLimit))
        }
    }

    // MARK: Insertion

    private func deliver(_ choice: TextChoice, for session: SessionState) async {
        await session.predecessor?.value
        // If the target is still unknown the app in front is hung, and pasting would be a guess.
        if !session.targetKnown, let task = session.targetTask {
            _ = await runtime.result(by: runtime.now + .milliseconds(100)) { await task.value }
        }
        guard session.phase == .processing else { return }
        let id = session.id
        await queueInsertion { await $0.insert(choice, for: id) }.value
    }

    /// Everything that touches the target app goes through here, one at a time.
    @discardableResult
    func queueInsertion(_ work: @escaping @Sendable (DictationController) async -> Void) -> Task<Void, Never> {
        let previous = insertionQueue
        let task = runtime.spawn {
            await previous?.value
            await work(self)
        }
        insertionQueue = task
        return task
    }

    private func insert(_ choice: TextChoice, for id: UUID) async {
        guard let session = sessions[id], session.phase == .processing else { return }
        session.phase = .inserting
        // With no known target the inserter must refuse, which also leaves the text on the clipboard.
        let outcome = await insertOnce(choice.text, expecting: session.target ?? .unknown)
        let now = runtime.now
        session.timings.inserted = session.milliseconds(at: now)
        remember(choice.text, original: session.raw, outcome: outcome)

        let saved: DictationOutcome
        switch outcome {
        case .confirmed:
            saved = .inserted
            showInserted(choice.source == .fallback ? .originalUsed : .inserted, for: session)
        case .unconfirmed:
            saved = .insertedUnconfirmed
            show(.notInserted(text: choice.text), for: session)
        case .refused:
            saved = .notInserted
            show(.notInserted(text: choice.text), for: session)
        }
        session.writer?.enqueue { [timings = session.timings] in
            try await $0.saveOutcome(id: id, saved)
            try await $0.saveTimings(id: id, timings)
        }
        finish(session)
        let used = DictionaryUse.terms(session.settings.vocabulary, in: choice.text)
        if !used.isEmpty { emit(.termsUsed(used)) }
    }

    /// The only call that inserts text. A paste with no answer counts as unconfirmed and is never
    /// sent again, because it may have arrived.
    func insertOnce(_ text: String, expecting target: InsertionTarget) async -> InsertionOutcome {
        let inserter = dependencies.inserter
        return await runtime.result(by: runtime.now + timing.insertionLimit) {
            await inserter.insert(text, expecting: target)
        } ?? .unconfirmed
    }

    func showInserted(_ state: PillState, for session: SessionState) {
        show(state, for: session)
        if pill == state { rest(after: state == .originalUsed ? timing.originalDisplay : timing.insertedDisplay) }
    }

    // MARK: Endings without text

    private func nothingRecorded(_ session: SessionState) {
        // A press too short for the microphone to answer is the microphone's doing, not the speaker's.
        let wasBrief = session.startedAt.duration(to: session.releasedAt) < timing.silenceLimit
        if !session.micFailed, wasBrief {
            // By the time a newer dictation ends, this advice would only confuse.
            if let foreground, foreground !== session {
                session.writer?.enqueue { [id = session.id] in try await $0.saveOutcome(id: id, .failed) }
                return finish(session)
            }
            return fail(session, message: "The microphone was still starting. Wait for the bars to move, then speak.")
        }
        fail(session, message: "The microphone did not start. Check it in System Settings, then try again.")
    }

    private func noSpeech(_ session: SessionState) {
        session.writer?.enqueue { [id = session.id] in try await $0.saveOutcome(id: id, .noSpeech) }
        finish(session)
        rest(session)
    }

    private func fail(_ session: SessionState, message: String) {
        session.writer?.enqueue { [id = session.id] in try await $0.saveOutcome(id: id, .failed) }
        show(.error(message: message), for: session)
        finish(session)
    }
}

extension InsertionTarget {
    /// Matches no real app, so an inserter that checks focus always refuses it.
    static let unknown = InsertionTarget(bundleID: "", appName: "", processID: -1, hasTextField: false)
}
