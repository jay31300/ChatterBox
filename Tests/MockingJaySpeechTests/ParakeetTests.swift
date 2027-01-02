import AVFoundation
import MockingJayCore
import Foundation
import Testing
@testable import MockingJaySpeech

@Test func refusesToDownloadWithoutPermission() async {
    let empty = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let speech = ParakeetSpeech(directory: empty) { false }
    await #expect(throws: ProviderError.self) { try await speech.prepare() }
}

/// Real recognition of a spoken WAV. Needs the model, so it runs only in the nightly Mac job.
private let wavPath = ProcessInfo.processInfo.environment["CB_SPEECH_WAV"]
private let expected = ProcessInfo.processInfo.environment["CB_SPEECH_TEXT"] ?? ""

@Suite(.enabled(if: wavPath != nil), .serialized) struct ParakeetModelTests {
    @Test func transcribesAnAustralianVoiceInPieces() async throws {
        let file = try AVAudioFile(forReading: URL(filePath: try #require(wavPath)),
                                   commonFormat: .pcmFormatFloat32, interleaved: false)
        #expect(file.processingFormat.sampleRate == 16_000)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                                   frameCapacity: AVAudioFrameCount(file.length)))
        try file.read(into: buffer)
        let samples = Array(UnsafeBufferPointer(start: try #require(buffer.floatChannelData)[0],
                                                count: Int(buffer.frameLength)))
        let speech = ParakeetSpeech { true }
        try await speech.prepare()
        let session = try await speech.start(vocabulary: [])
        for start in stride(from: 0, to: samples.count, by: 1_600) {
            try await session.append(AudioChunk(Array(samples[start..<min(start + 1_600, samples.count)])))
        }
        let begin = ContinuousClock.now
        let text = try await session.finish(by: .now + .seconds(120))
        print("CB-SPEECH \(samples.count / 16_000) s of audio, finish took \(begin.duration(to: .now)): \(text)")
        let heard = Set(words(text)), wanted = words(expected)
        let found = wanted.filter(heard.contains).count
        #expect(Double(found) >= 0.85 * Double(wanted.count))
    }

    private func words(_ text: String) -> [String] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber && $0 != "'" }.map(String.init)
    }
}
