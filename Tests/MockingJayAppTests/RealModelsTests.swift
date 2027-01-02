import AVFoundation
import MockingJayCloud
import MockingJayCore
import MockingJayLocal
import MockingJayModels
import MockingJaySpeech
import MockingJayStore
import Foundation
import Synchronization
import Testing
@testable import MockingJay

private let wavPath = ProcessInfo.processInfo.environment["CB_SPEECH_WAV"]
private let modelFolder = ProcessInfo.processInfo.environment["CB_MODEL_FOLDER"]
private let useGPU = ProcessInfo.processInfo.environment["CB_CPU_ONLY"] == nil

/// The whole path on a real Mac: our own downloader, real speech, real clean-up, real encrypted history.
/// Only the microphone and the paste are stand-ins. Downloads over 1 GB, so it runs in its own job.
@Suite(.enabled(if: wavPath != nil && modelFolder != nil), .serialized) struct RealModelsTests {
    private struct WAVMicrophone: AudioCapture {
        let samples: [Float]
        func start() async throws -> AsyncThrowingStream<AudioChunk, any Error> {
            AsyncThrowingStream { continuation in
                let task = Task {
                    // Real time, as from a microphone, then silence until stopped.
                    var position = 0
                    while !Task.isCancelled {
                        if position >= samples.count { played.withLock { $0 = true } }
                        let end = min(position + 1_600, samples.count)
                        let part = position < end ? Array(samples[position..<end]) : []
                        continuation.yield(AudioChunk(part + Array(repeating: 0, count: 1_600 - part.count)))
                        position += 1_600
                        try? await Task.sleep(for: .milliseconds(100))
                    }
                }
                continuation.onTermination = { _ in task.cancel() }
                running.withLock { $0 = (task, continuation) }
            }
        }
        func stop() async { running.withLock { $0?.0.cancel(); $0?.1.finish(); $0 = nil } }
        func deviceName() async -> String { "Recording" }
        private final class Running: Sendable {
            let state = Mutex<(Task<Void, Never>, AsyncThrowingStream<AudioChunk, any Error>.Continuation)?>(nil)
            func withLock(_ body: @Sendable (inout (Task<Void, Never>, AsyncThrowingStream<AudioChunk, any Error>.Continuation)?) -> Void) {
                state.withLock { body(&$0) }
            }
        }
        private let running = Running()
        private final class Flag: Sendable {
            let state = Mutex(false)
            func withLock(_ body: @Sendable (inout Bool) -> Void) { state.withLock { body(&$0) } }
        }
        private let played = Flag()
        /// A busy machine plays slower than real time, so a fixed wait would cut the recording short.
        func hasPlayedEverything() -> Bool { played.state.withLock { $0 } }
        init(samples: [Float]) { self.samples = samples }
    }

    private actor Field: TextInserter {
        var texts: [String] = []
        private let target = InsertionTarget(bundleID: "test.field", appName: "Test", processID: 1, category: .document)
        func currentTarget() async -> InsertionTarget? { target }
        func insert(_ text: String, expecting expected: InsertionTarget) async -> InsertionOutcome {
            texts.append(text)
            return .confirmed
        }
        func replaceLastInsertion(with text: String) async -> Bool { false }
    }

    private final class MemorySecrets: SecretStore {
        private let values = Mutex<[SecretName: Data]>([:])
        func read(_ name: SecretName) throws -> Data? { values.withLock { $0[name] } }
        func write(_ secret: Data, for name: SecretName) throws { values.withLock { $0[name] = secret } }
        func delete(_ name: SecretName) throws { values.withLock { $0[name] = nil } }
    }

    @Test func downloadsThenDictatesEndToEnd() async throws {
        let folder = URL(filePath: try #require(modelFolder))
        let catalogue = try ModelCatalogue.load(from: try #require(CatalogueFile.locate()))
        let store = ModelStore(directory: folder, catalogue: catalogue, allowDownload: { true })
        for id in ["parakeet-ultra", "spokenly-cleanup-1-q8_0"] {
            let begin = ContinuousClock.now
            try await store.install(id)
            print("CB-E2E installed \(id) in \(begin.duration(to: .now))")
        }

        let speechFolder = try #require(await store.folder(for: "parakeet-ultra"))
        let scratch = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let speech = ParakeetSpeech(directory: speechFolder) { false }
        let cleaner = LlamaCleanup(id: "cleanup", file: try #require(await store.file(for: "spokenly-cleanup-1-q8_0")),
                                   version: "q8_0", format: .cleanup1, useGPU: useGPU)
        try await speech.prepare()
        try await cleaner.prepare()

        let file = try AVAudioFile(forReading: URL(filePath: try #require(wavPath)),
                                   commonFormat: .pcmFormatFloat32, interleaved: false)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                                   frameCapacity: AVAudioFrameCount(file.length)))
        try file.read(into: buffer)
        let samples = Array(UnsafeBufferPointer(start: try #require(buffer.floatChannelData)[0],
                                                count: Int(buffer.frameLength)))

        let field = Field()
        let history = try HistoryStore(directory: scratch.appending(path: "History"), secrets: MemorySecrets())
        let microphone = WAVMicrophone(samples: samples)
        let controller = DictationController(
            dependencies: .init(audio: microphone, inserter: field, store: history,
                                pipeline: StandardTextPipeline()),
            providers: ProviderChoices(localSpeech: speech, cleanup: cleaner), settings: DictationSettings())
        controller.send(.start(at: .now))
        let began = ContinuousClock.now
        while !microphone.hasPlayedEverything(), began.duration(to: .now) < .seconds(120) {
            try await Task.sleep(for: .milliseconds(50))
        }
        print("CB-E2E \(samples.count / 16_000) s recording played in \(began.duration(to: .now))")
        controller.send(.stop(releasedAt: .now))
        for _ in 0..<600 where await field.texts.isEmpty { try await Task.sleep(for: .milliseconds(100)) }
        try await Task.sleep(for: .seconds(1))

        let text = try #require(await field.texts.first)
        let record = try #require(try await history.recent().first)
        let timings = try await history.performanceLog().first?.timings
        print("CB-E2E inserted (\(record.finalSource.map { "\($0)" } ?? "?")): \(text)")
        print("CB-E2E timings \(String(describing: timings))")
        #expect(text.contains("14"))
        #expect(text.contains("Parramatta"))
        // The last words matter most: a recording must never lose its end.
        #expect(text.lowercased().contains("cabinets"))
        #expect(record.finalText == text)
        #expect(record.hasAudio)
        #expect(await field.texts.count == 1)
    }
}
