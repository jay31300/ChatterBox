import Foundation

/// Everything about one dictation. Only ever touched by `DictationController`.
final class SessionState {
    enum Phase {
        case recording
        /// Key released, microphone still catching the last word.
        case tail
        case processing
        /// Text is being inserted, so it is too late to cancel.
        case inserting
        case cancelled
        case done
    }

    let id = UUID()
    let startedAt: ContinuousClock.Instant
    let settings: DictationSettings
    var phase = Phase.recording

    // Display
    var handsFree = false
    var endingSoon = false
    var noSoundShown = false
    /// The user closed the card, so it stays closed until something is heard.
    var noSoundDismissed = false
    var lastSoundAt: ContinuousClock.Instant

    // Target
    var target: InsertionTarget?
    var targetKnown = false
    var targetTask: Task<Void, Never>?

    // Audio. Kept in memory until the dictation ends, so Undo works even if the disk failed.
    var audio: [AudioChunk] = []
    var meter = SessionAudioMeter()
    var micRunning = false
    var micShouldStop = false
    var micFailed = false
    var captureTask: Task<Void, Never>?
    var micStopTask: Task<Void, Never>?

    // Speech
    var localLane: SessionSpeechLane?
    var cloudLane: SessionSpeechLane?
    /// How much of `audio` the cloud recogniser has been given.
    var cloudFed = 0
    /// Set once the recognisers have been told that no more audio will come.
    var speechAllowance: Duration?
    /// When the local model finished loading, if its text was used.
    var modelReadyAt: ContinuousClock.Instant?
    var reports = AsyncStream<SessionSpeechLane.Report>.makeStream()
    var raw: String?

    // Clean-up health, read while recording because it is never checked after release.
    var cleanupHealth: [String: ProviderHealth] = [:]

    // Finishing
    var releasedAt: ContinuousClock.Instant
    /// The dictation before this one, which must be inserted first.
    var predecessor: Task<Void, Never>?
    var processTask: Task<Void, Never>?
    var timers: [Task<Void, Never>] = []
    var timings = DictationTimings()
    var writer: SessionStoreWriter?
    var storeFailed = false

    init(startedAt: ContinuousClock.Instant, settings: DictationSettings) {
        self.startedAt = startedAt
        self.settings = settings
        lastSoundAt = startedAt
        releasedAt = startedAt
    }

    /// Time limits run from release, or from when the speech model finished loading if later.
    var limitsStart: ContinuousClock.Instant { max(releasedAt, modelReadyAt ?? releasedAt) }

    var isCapturing: Bool { phase == .recording || phase == .tail }

    func milliseconds(at now: ContinuousClock.Instant) -> Int {
        Int(releasedAt.duration(to: now) / .milliseconds(1))
    }

    func textContext() -> TextContext {
        TextContext(vocabulary: settings.vocabulary, appCategory: target?.category ?? .other,
                    level: settings.cleanupLevel)
    }
}
