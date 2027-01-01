import ChatterBoxCore
import ChatterBoxStore
import Foundation

// The encrypted store: opening it, keeping it tidy, and putting saved sound through again.
extension AppModel {
    func openHistory() async {
        do {
            let store = try await AppServices.openStore(in: services.folder, secrets: services.secrets)
            savedSettings = try await store.settings()
            services.store.replace(with: store)
            storeProblem = nil
            historyFailed = false
            // A failed tidy-up must not stop the app from starting.
            try? await store.purge()
            await seedLastResult(from: store)
            unfinished = (try? await store.unfinished()) ?? []
            spend = try? await store.monthlySpend()
            await services.controller.seedCleanupTimes(Self.cleanupTimes((try? await store.performanceLog(limit: 50)) ?? []))
        } catch {
            storeProblem = Self.problem(error)
        }
        refreshKeys()
        await refreshTerms()
        await refreshHistory()
        replan()
    }

    /// So that Paste Last works before the first dictation after a launch.
    private func seedLastResult(from store: HistoryStore) async {
        guard let text = try? await store.lastResult()?.bestText else { return }
        await services.controller.seedLastResult(text: text)
    }

    static func problem(_ error: any Error) -> StoreProblem {
        switch error as? StoreError {
        case .keyMissing, .wrongKey, .corrupted: .cannotUnlock
        case .newerVersion: .newerVersion
        default: .unavailable
        }
    }

    /// Oldest first, which is the order the session expects.
    static func cleanupTimes(_ log: [PerformanceEntry]) -> [String: [Duration]] {
        var times: [String: [Duration]] = [:]
        for entry in log.reversed() {
            guard let id = entry.cleanupProvider, let start = entry.timings.cleanupStart,
                  let end = entry.timings.cleanupEnd, end > start else { continue }
            times[id, default: []].append(.milliseconds(end - start))
        }
        return times
    }

    func refreshHistory() async {
        if let store = try? services.store.current(), let records = try? await store.recent(limit: 10) {
            recent = records.filter { $0.bestText?.isEmpty == false }
        } else {
            recent = []
        }
        skippedRows = (try? await services.store.current().skippedRowCount) ?? 0
        historyVersion += 1
    }

    /// Removes expired recordings every few hours, and notices when a new month resets the limit.
    func keepTidy() {
        Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(6 * 3_600))
                guard let store = try? services.store.current() else { continue }
                try? await store.purge()
                let old = spend?.level
                spend = try? await store.monthlySpend()
                if spend?.level != old { replan() }
                await refreshHistory()
            }
        }
    }

    // MARK: Dictionary

    func refreshTerms() async {
        terms = (try? await services.store.current().dictionaryTerms()) ?? []
        services.pipeline.update(dictionary: terms.map { DictionaryEntry($0) })
    }

    /// The most recently used words come first, because recognisers are given only the first 100.
    func termsWereUsed(_ used: [String]) async {
        guard let store = try? services.store.current() else { return }
        try? await store.markTermsUsed(used)
        await refreshTerms()
        replan()
    }

    func changeTerms(_ work: @escaping @Sendable (HistoryStore) async throws -> Void) {
        save(work)
        let written = writing
        Task {
            await written?.value
            await refreshTerms()
            replan()
        }
    }

    // MARK: Trying again

    enum RetryProblem: Error { case noSound, noModel, nothingHeard, stopped, failed }

    struct Retry {
        var usesCloudSpeech: Bool
        var work: Task<Void, any Error>
    }

    /// Makes new text from a saved recording. Cloud speech is used only when asked for and allowed.
    func retry(_ record: DictationRecord, inCloud: Bool = false) async throws(RetryProblem) {
        guard retries[record.id] == nil else { throw .failed }
        let choices = registry.choices
        guard let speech = inCloud ? choices.cloudSpeech : choices.localSpeech ?? choices.cloudSpeech else {
            throw .noModel
        }
        let work = Task { try await reprocess(record, speech: speech) }
        retries[record.id] = Retry(usesCloudSpeech: speech.location.leavesMac, work: work)
        defer { retries[record.id] = nil }
        do {
            try await work.value
        } catch {
            if work.isCancelled { throw .stopped }
            if let problem = error as? RetryProblem { throw problem }
            if case Reprocessor.Failure.nothingHeard = error { throw .nothingHeard }
            throw .failed
        }
        unfinished.removeAll { $0.id == record.id }
        await refreshHistory()
    }

    private func reprocess(_ record: DictationRecord, speech: any SpeechProvider) async throws {
        let store = try services.store.current()
        guard let sound = try await store.audio(id: record.id), !sound.samples.isEmpty else { throw RetryProblem.noSound }
        let context = TextContext(
            vocabulary: Array(terms.map(\.term).prefix(PersonalDictionary.modelTermLimit)),
            appCategory: record.target?.category ?? .other, level: settings.cleanupLevel)
        let reprocessor = Reprocessor(
            speech: speech, cleanup: { @MainActor [weak self] in self?.registry.choices.cleanup },
            pipeline: services.pipeline)
        let output = try await reprocessor.run(sound.chunk, context: context)
        try await store.saveRaw(id: record.id, text: output.raw, speechProvider: output.speechProvider)
        try await store.saveFinal(
            id: record.id, text: output.text, source: output.source, cleanupProvider: output.cleanupProvider)
        if record.outcome != .inserted, record.outcome != .insertedUnconfirmed {
            try await store.saveOutcome(id: record.id, .notInserted)
        }
    }

    /// Called the moment the cloud is switched off. Their recordings are untouched.
    func stopCloudRetries(usedCloudCleanup: Bool) {
        for retry in retries.values where retry.usesCloudSpeech || usedCloudCleanup { retry.work.cancel() }
    }

    /// Recovers everything a crash left behind. Returns how many became text.
    func recoverUnfinished() async -> Int {
        var recovered = 0
        for record in unfinished {
            do {
                try await retry(record)
                recovered += 1
            } catch .nothingHeard {
                // Nothing to read, but the sound stays in History until it expires.
                try? await services.store.current().saveOutcome(id: record.id, .noSpeech)
                unfinished.removeAll { $0.id == record.id }
            } catch {
                continue
            }
        }
        await refreshHistory()
        return recovered
    }

    // MARK: Deleting

    func delete(_ ids: [UUID]) async {
        guard let store = try? services.store.current() else { return }
        let last = try? await store.lastResult()?.id
        for id in ids {
            do { try await store.delete(id: id) } catch { notice = "That dictation could not be deleted." }
        }
        unfinished.removeAll { ids.contains($0.id) }
        if let last, ids.contains(last) {
            // Deleted text must not come back through Paste Last.
            await services.controller.forgetLastResult()
            sessionHasResult = false
            await seedLastResult(from: store)
        }
        await refreshHistory()
    }

    /// Everything the user said, taught or chose. Models and cloud keys are kept and can be removed separately.
    func deleteEverything() async {
        await writing?.value
        for retry in retries.values { retry.work.cancel() }
        await services.controller.forgetLastResult()
        do {
            if let store = try? services.store.current() {
                services.store.replace(with: nil)
                try await store.deleteEverything()
            } else {
                try HistoryStore.erase(
                    directory: AppServices.historyFolder(in: services.folder), secrets: services.secrets)
            }
        } catch {
            notice = "Some files could not be deleted. They cannot be read without their key, which is gone."
        }
        savedSettings = AppSettings()
        sessionHasResult = false
        await openHistory()
        await services.driver.update(hotkey: hotkey, settings: GestureSettings(mode: settings.hotkeyMode.gesture))
    }
}
