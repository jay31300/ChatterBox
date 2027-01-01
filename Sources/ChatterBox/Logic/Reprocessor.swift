import ChatterBoxCore
import Foundation

/// Turns saved sound into text again, for recovery after a crash and "Try again" in History.
/// Cloud providers check for themselves that they are still allowed, and the tidying model is asked
/// for only when it is needed, because a long recording leaves time for settings to change.
struct Reprocessor: Sendable {
    struct Output: Sendable, Equatable {
        var raw: String
        var text: String
        var source: FinalTextSource
        var speechProvider: String
        var cleanupProvider: String?
    }

    enum Failure: Error, Equatable { case nothingHeard }

    var speech: any SpeechProvider
    var cleanup: @Sendable () async -> (any CleanupProvider)?
    var pipeline: any TextPipeline

    func run(_ audio: AudioChunk, context: TextContext) async throws -> Output {
        let raw = try await transcribe(audio, vocabulary: context.vocabulary)
        guard !raw.isEmpty else { throw Failure.nothingHeard }
        let text = pipeline.applyRules(raw, context: context)
        var output = Output(raw: raw, text: text, source: .rules, speechProvider: speech.id)
        try Task.checkCancellation()
        guard context.level != .none, !text.isEmpty, !pipeline.shouldSkipCleanup(text, context: context),
              let cleanup = await cleanup() else { return output }

        // Nobody is waiting at a cursor, so the model gets far longer than in live use.
        let request = CleanupRequest(
            transcript: text, vocabulary: pipeline.relevantTerms(for: text, context: context), appCategory: context.appCategory, level: context.level,
            maxOutputTokens: max(128, text.utf8.count / 2 + 64), deadline: .now + .seconds(30))
        if let result = try? await cleanup.clean(request), result.finishedNaturally, !result.text.isEmpty,
           pipeline.accept(candidate: result.text, for: text, context: context) == .accepted {
            output.text = pipeline.polish(result.text, from: text, context: context)
            output.source = .cleanup
            output.cleanupProvider = cleanup.id
        } else {
            output.source = .fallback
        }
        try Task.checkCancellation()
        return output
    }

    private func transcribe(_ audio: AudioChunk, vocabulary: [String]) async throws -> String {
        let session = try await speech.start(vocabulary: vocabulary)
        do {
            for start in stride(from: 0, to: audio.samples.count, by: AudioChunk.sampleRate) {
                try Task.checkCancellation()
                let end = min(start + AudioChunk.sampleRate, audio.samples.count)
                try await session.append(AudioChunk(Array(audio.samples[start..<end])))
            }
            return try await session.finish(by: .now + .seconds(60) + audio.duration / 2)
        } catch {
            await session.cancel()
            throw error
        }
    }
}
