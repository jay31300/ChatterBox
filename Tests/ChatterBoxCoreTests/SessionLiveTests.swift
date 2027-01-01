import ChatterBoxCore
import ChatterBoxTestKit
import Foundation
import Synchronization
import Testing

/// Real clock and real threads, to catch what the simulation cannot: data races and ordering that
/// only works on one queue. It checks results, never timings, so a busy machine cannot break it.
@Suite(.timeLimit(.minutes(1))) struct SessionLiveTests {
    private final class Microphone: AudioCapture {
        let stream = Mutex<AsyncThrowingStream<AudioChunk, any Error>.Continuation?>(nil)
        let takes = Mutex(0)
        func start() async throws -> AsyncThrowingStream<AudioChunk, any Error> {
            let (stream, continuation) = AsyncThrowingStream<AudioChunk, any Error>.makeStream()
            // The loudness carries the take's number, so mixed-up audio or text would show.
            let take = takes.withLock { $0 += 1; return $0 }
            let loud = Float(take) / 100 + 0.1
            for level in [loud, loud, 0] {
                continuation.yield(AudioChunk(Array(repeating: level, count: 3_200)))
            }
            self.stream.withLock { $0 = continuation }
            return stream
        }
        func stop() async { stream.withLock { $0 }?.finish() }
        func deviceName() async -> String { "Live" }
    }

    private struct Recogniser: SpeechProvider {
        let id = "live"
        let location = ProviderLocation.inApp
        func health() async -> ProviderHealth { .ready }
        func prepare() async throws {}
        func unload() async {}
        func start(vocabulary: [String]) async throws -> any SpeechSession { Words() }
    }

    private actor Words: SpeechSession {
        var loudest: Float = 0
        func append(_ chunk: AudioChunk) async throws { loudest = max(loudest, chunk.samples.max() ?? 0) }
        func partial() async -> String { "" }
        func finish(by deadline: ContinuousClock.Instant) async throws -> String {
            "dictation \(Int(((loudest - 0.1) * 100).rounded()))"
        }
        func cancel() async {}
    }

    private actor Field: TextInserter {
        var texts: [String] = []
        func currentTarget() async -> InsertionTarget? { FakeTextInserter.mail }
        func insert(_ text: String, expecting expected: InsertionTarget) async -> InsertionOutcome {
            texts.append(text)
            return .confirmed
        }
        func replaceLastInsertion(with text: String) async -> Bool { true }
    }

    private struct NoStore: DictationStore {
        func begin(id: UUID, startedAt: Date, target: InsertionTarget?) async throws {}
        func appendAudio(id: UUID, _ chunk: AudioChunk) async throws {}
        func saveRaw(id: UUID, text: String, speechProvider: String) async throws {}
        func saveFinal(id: UUID, text: String, source: FinalTextSource, cleanupProvider: String?) async throws {}
        func saveOutcome(id: UUID, _ outcome: DictationOutcome) async throws {}
        func saveTimings(id: UUID, _ timings: DictationTimings) async throws {}
        func discard(id: UUID) async throws {}
    }

    @Test func rapidDictationsOnRealThreads() async throws {
        let field = Field()
        let controller = DictationController(
            dependencies: .init(audio: Microphone(), inserter: field, store: NoStore(), pipeline: FakeTextPipeline()),
            providers: ProviderChoices(localSpeech: Recogniser()), settings: DictationSettings())
        for _ in 0..<15 {
            // Waits for real audio, as a release before the microphone starts rightly inserts nothing.
            let pills = await controller.pillStates()
            controller.send(.start(at: .now))
            var starting = false
            for await state in pills {
                if state == .starting { starting = true }
                if starting, case .listening = state { break }
            }
            controller.send(.stop(releasedAt: .now))
        }
        while await field.texts.count < 15 { try await Task.sleep(for: .milliseconds(5)) }
        #expect(await field.texts == (1...15).map { "dictation \($0)" })
    }
}
