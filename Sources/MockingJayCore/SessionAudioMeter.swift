import Foundation

/// Tracks loudness in 10 ms frames: the level for the bars, whether anything was heard, and how
/// long the audio has been quiet.
///
/// The thresholds are estimates until they are checked against real microphones.
struct SessionAudioMeter {
    private static let frame = AudioChunk.sampleRate / 100
    /// About -50 dBFS. Below this counts as silence for "I can't hear you".
    private static let soundFloor: Float = 0.003
    /// Quiet means 20 dB below the loudest frame so far, so soft speakers keep their last word.
    private static let quietRatio: Float = 0.1
    private static let quietFloor: Float = 0.002

    private var loudest: Float = 0
    private var partialFrame: [Float] = []
    private var quietFrames = 0

    private(set) var level: Float = 0
    private(set) var length: Duration = .zero
    private(set) var heardSound = false

    var trailingQuiet: Duration { .milliseconds(quietFrames * 10) }

    /// Returns true when this chunk contained sound.
    mutating func add(_ chunk: AudioChunk) -> Bool {
        length += chunk.duration
        var peak: Float = 0
        partialFrame += chunk.samples
        var start = 0
        while partialFrame.count - start >= Self.frame {
            let loudness = Self.rms(partialFrame[start..<start + Self.frame])
            start += Self.frame
            peak = max(peak, loudness)
            loudest = max(loudest, loudness)
            quietFrames = loudness < max(Self.quietFloor, loudest * Self.quietRatio) ? quietFrames + 1 : 0
        }
        partialFrame.removeFirst(start)
        // -50 dBFS is an empty bar and -10 dBFS a full one.
        level = peak > 0 ? min(1, max(0, (20 * log10(peak) + 50) / 40)) : 0
        let sound = peak >= Self.soundFloor
        heardSound = heardSound || sound
        return sound
    }

    private static func rms(_ samples: ArraySlice<Float>) -> Float {
        (samples.reduce(0) { $0 + $1 * $1 } / Float(samples.count)).squareRoot()
    }
}
