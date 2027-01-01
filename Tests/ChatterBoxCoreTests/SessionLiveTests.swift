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
        func start() async throws -> AsyncThrowingStream<AudioChunk, any Error> {
            let (stream, continuation) = AsyncThrowingStream<AudioChunk, any Error>.makeStream()
            for level: Float in [0.2, 0.2, 0] {
                continuation.yield(AudioChunk(Array(repeating: level, count: 3_200)))
            }
            self.stream.withLock { $0 = continuation }
            return stream
        }
        func stop() async { stream.withLock { $0 }?.finish() }
        func deviceName() async -> String { "Live" }
    }

    private actor Counter: SpeechProvider {
        nonisolated let id = "live"
        nonisolated let location = ProviderLocation.inApp
        var count = 0
        func health() async -> ProviderHealth { .ready }
        func prepare() async throws {}
        func unload() async {}
        func start(vocabulary: [String]) async throws -> any SpeechSession {
            count += 1
            return Words(text: "dictation \(count)")
        }
    }

    private struct Words: SpeechSession {
        let text: String
        func append(_ chunk: AudioChunk) async throws {}
        func partial() async -> String { "" }
        func finish(by deadline: ContinuousClock.Instant) async throws -> String { text }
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
    }

    @Test func rapidDictationsOnRealThreads() async throws {
        let field = Field()
        let controller = DictationController(
            dependencies: .init(audio: Microphone(), inserter: field, store: NoStore(), pipeline: FakeTextPipeline()),
            providers: ProviderChoices(localSpeech: Counter()), settings: DictationSettings())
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
