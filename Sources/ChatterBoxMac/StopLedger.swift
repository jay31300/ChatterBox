import Foundation

/// Matches each `stop()` to its `start()`. A start can take seconds with a Bluetooth headset, so the
/// stop meant for an abandoned recording may arrive after the next one has begun, and must not end it.
/// Callers stop each successful start exactly once.
struct StopLedger {
    /// After this a stop is always obeyed: a live microphone is worse than a dictation cut short.
    static let patience = Duration.seconds(3)

    private var owed: [ContinuousClock.Instant] = []
    private var currentNeedsStop = false

    mutating func started(at now: ContinuousClock.Instant) {
        if currentNeedsStop { owed.append(now) }
        currentNeedsStop = true
    }

    /// Returns whether this stop is for the recording now running.
    mutating func stopArrived(at now: ContinuousClock.Instant) -> Bool {
        owed.removeAll { now - $0 > Self.patience }
        if !owed.isEmpty {
            owed.removeFirst()
            return false
        }
        currentNeedsStop = false
        return true
    }
}
