import Foundation
import Testing
@testable import ChatterBoxCore

private func tone(_ seconds: Double, level: Float = 0.2) -> [Float] {
    (0..<Int(seconds * 16_000)).map { level * sin(Float($0) * 0.1) }
}
private func quiet(_ seconds: Double) -> [Float] { [Float](repeating: 0, count: Int(seconds * 16_000)) }

@Suite struct PauseSegmenterTests {
    @Test func shortSpeechIsLeftWhole() {
        var segmenter = PauseSegmenter()
        #expect(segmenter.append(tone(3) + quiet(1) + tone(3)).isEmpty)
        #expect(segmenter.pending.count == 7 * 16_000)
    }

    @Test func cutsInsideAPauseAfterTheMinimum() throws {
        var segmenter = PauseSegmenter()
        let pieces = segmenter.append(tone(9) + quiet(1) + tone(2))
        let piece = try #require(pieces.first)
        #expect(pieces.count == 1)
        #expect(piece.count > 9 * 16_000 && piece.count < 10 * 16_000)
    }

    @Test func unbrokenSpeechIsCutBeforeTheModelLimit() {
        var segmenter = PauseSegmenter()
        let pieces = segmenter.append(tone(40))
        #expect(pieces.count >= 2)
        #expect(pieces.allSatisfy { $0.count <= 14 * 16_000 && $0.count >= 8 * 16_000 })
        #expect(segmenter.pending.count < 14 * 16_000)
    }

    @Test func noAudioIsLostOrReordered() {
        let source = (0..<20).flatMap { _ in tone(2.3) + quiet(0.6) }
        for size in [160, 1_000, 4_096, source.count] {
            var segmenter = PauseSegmenter()
            var output: [Float] = []
            for start in stride(from: 0, to: source.count, by: size) {
                output += segmenter.append(Array(source[start..<min(start + size, source.count)])).flatMap { $0 }
            }
            #expect(output + segmenter.pending == source)
        }
    }

    @Test func silenceAloneStillAdvances() {
        var segmenter = PauseSegmenter()
        _ = segmenter.append(quiet(60))
        #expect(segmenter.pending.count < 14 * 16_000)
    }
}
