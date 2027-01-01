import ChatterBoxCore
import ChatterBoxStore
import Foundation
import Synchronization

/// The open history, behind a fixed front. The session keeps one store for its whole life, but
/// "Delete everything" ends a store and a new one has to take its place.
final class LiveStore: DictationStore {
    struct Saved: Sendable, Equatable {
        /// The app the dictation was for, when it was known.
        var bundleID: String?
        var outcome: DictationOutcome
        var wasWritten: Bool
    }

    /// One consumer only. Yields each finished dictation, after it is on disk.
    let saved: AsyncStream<Saved>

    private struct State {
        var store: HistoryStore?
        var targets: [UUID: String] = [:]
    }

    private let state = Mutex(State())
    private let output: AsyncStream<Saved>.Continuation

    init() { (saved, output) = AsyncStream.makeStream() }

    /// The store, or an error that tells the session to carry on without history.
    func current() throws -> HistoryStore {
        guard let store = state.withLock({ $0.store }) else { throw StoreError.erased }
        return store
    }

    func replace(with store: HistoryStore?) {
        state.withLock {
            $0.store = store
            $0.targets = [:]
        }
    }

    // MARK: DictationStore

    func begin(id: UUID, startedAt: Date, target: InsertionTarget?) async throws {
        state.withLock { $0.targets[id] = target?.bundleID }
        try await current().begin(id: id, startedAt: startedAt, target: target)
    }

    func appendAudio(id: UUID, _ chunk: AudioChunk) async throws { try await current().appendAudio(id: id, chunk) }

    func saveRaw(id: UUID, text: String, speechProvider: String) async throws {
        try await current().saveRaw(id: id, text: text, speechProvider: speechProvider)
    }

    func saveFinal(id: UUID, text: String, source: FinalTextSource, cleanupProvider: String?) async throws {
        try await current().saveFinal(id: id, text: text, source: source, cleanupProvider: cleanupProvider)
    }

    func saveOutcome(id: UUID, _ outcome: DictationOutcome) async throws {
        let bundleID = state.withLock { state in
            // An undone cancellation saves a second outcome, so the target is kept until it is final.
            outcome == .cancelled ? state.targets[id] : state.targets.removeValue(forKey: id)
        }
        // Told even if the write fails, because set-up only needs to know that text was inserted.
        var wasWritten = false
        defer { output.yield(Saved(bundleID: bundleID, outcome: outcome, wasWritten: wasWritten)) }
        try await current().saveOutcome(id: id, outcome)
        wasWritten = true
    }

    func discard(id: UUID) async throws {
        _ = state.withLock { $0.targets.removeValue(forKey: id) }
        try await current().discard(id: id)
    }

    func saveTimings(id: UUID, _ timings: DictationTimings) async throws {
        try await current().saveTimings(id: id, timings)
    }
}

/// Lets dictionary changes reach the next dictation. The session keeps one pipeline for its whole life.
final class LivePipeline: TextPipeline {
    private let pipeline = Mutex(StandardTextPipeline())

    private var current: StandardTextPipeline { pipeline.withLock { $0 } }

    func update(dictionary: [DictionaryEntry]) {
        let new = StandardTextPipeline(dictionary: dictionary)
        pipeline.withLock { $0 = new }
    }

    func applyRules(_ raw: String, context: TextContext) -> String { current.applyRules(raw, context: context) }
    func shouldSkipCleanup(_ text: String, context: TextContext) -> Bool {
        current.shouldSkipCleanup(text, context: context)
    }
    func accept(candidate: String, for source: String, context: TextContext) -> GuardVerdict {
        current.accept(candidate: candidate, for: source, context: context)
    }
    func relevantTerms(for transcript: String, context: TextContext) -> [String] {
        current.relevantTerms(for: transcript, context: context)
    }
    func polish(_ accepted: String, from source: String, context: TextContext) -> String {
        current.polish(accepted, from: source, context: context)
    }
}

extension DictionaryEntry {
    /// The settings window takes several "sounds like" phrases separated by commas.
    init(_ term: DictionaryTerm) {
        let phrases = (term.soundsLike ?? "").split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        self.init(term: term.term, soundsLike: phrases, lastUsed: term.lastUsedAt)
    }
}
