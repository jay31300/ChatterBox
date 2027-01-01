import AppKit

/// Two short, soft cues made here from plain tones.
@MainActor
final class Sounds {
    private let started = Sounds.make([(523, 0.05), (784, 0.07)])
    private let finished = Sounds.make([(659, 0.07)])

    func start() { play(started) }
    func finish() { play(finished) }

    private func play(_ sound: NSSound?) {
        sound?.stop()
        sound?.play()
    }

    private static func make(_ notes: [(frequency: Double, seconds: Double)]) -> NSSound? {
        let sound = NSSound(data: Tone.wav(notes))
        // Quiet enough that the microphone hardly hears it.
        sound?.volume = 0.25
        return sound
    }
}
