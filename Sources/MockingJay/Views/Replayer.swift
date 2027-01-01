import AVFoundation
import Observation

/// Plays one saved recording at a time, from memory, so no plain sound file is ever written.
@MainActor @Observable
final class Replayer {
    private(set) var playing: UUID?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var watch: Task<Void, Never>?

    func play(_ wav: Data, id: UUID) -> Bool {
        stop()
        guard let player = try? AVAudioPlayer(data: wav), player.play() else { return false }
        self.player = player
        playing = id
        let length = player.duration
        watch = Task { [weak self] in
            try? await Task.sleep(for: .seconds(length + 0.2))
            if !Task.isCancelled { self?.stop() }
        }
        return true
    }

    func stop() {
        watch?.cancel()
        watch = nil
        player?.stop()
        player = nil
        playing = nil
    }
}
