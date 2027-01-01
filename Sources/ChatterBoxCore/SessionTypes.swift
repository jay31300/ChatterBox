/// What the pill shows. Published by `DictationController.pillStates()`.
public enum PillState: Sendable, Equatable {
    case resting
    case starting
    /// `level` is 0...1, ready to drive the bars.
    case listening(level: Float)
    /// Also used for toggle mode, which needs the same cancel and stop buttons.
    case handsFree(level: Float, endingSoon: Bool)
    case working
    /// Cancelled, with Undo on offer. Returns to `resting` when the offer ends.
    case cancelled
    case inserted
    /// The text went in, but without clean-up because that failed or ran late.
    case originalUsed
    /// A card that stays until it is dismissed or the next dictation starts.
    case notInserted(text: String)
    case noSound(device: String)
    case error(message: String)
}

/// Things the app needs to know that the pill does not show.
public enum DictationEvent: Sendable, Equatable {
    /// Recording stopped without a command. Pass `GestureEvent.recordingEnded` to the gesture machine.
    case recordingEndedEarly
    /// Register or remove the swap shortcut.
    case swapAvailable(Bool)
    /// History could not be written. The dictation itself carries on.
    case storeFailed
}

public enum DictationCommand: Sendable, Equatable {
    case start(at: ContinuousClock.Instant)
    case lockHandsFree
    case stop(releasedAt: ContinuousClock.Instant)
    case cancel(offerUndo: Bool)
    case discard
    case warnLongSession
    case undoCancel
    /// Swaps the last insertion between the cleaned and the original words.
    case swapOriginal
    case pasteLast
    case dismissCard

    /// Nil for the effects the app handles itself: timers and the key check.
    public init?(_ effect: GestureEffect) {
        switch effect {
        case .startRecording(let at): self = .start(at: at)
        case .lockHandsFree: self = .lockHandsFree
        case .stopAndProcess(let at): self = .stop(releasedAt: at)
        case .cancel(let offerUndo): self = .cancel(offerUndo: offerUndo)
        case .discard: self = .discard
        case .warnLongSession: self = .warnLongSession
        case .checkKeyState, .scheduleTimer, .cancelTimer: return nil
        }
    }
}

public struct DictationSettings: Sendable, Equatable {
    public var nothingLeavesThisMac: Bool
    public var cloudSpeechEnabled: Bool
    public var cloudCleanupEnabled: Bool
    public var cleanupLevel: CleanupLevel
    /// Most relevant first: only the first 100 go to a model.
    public var vocabulary: [String]

    public init(nothingLeavesThisMac: Bool = true, cloudSpeechEnabled: Bool = false,
                cloudCleanupEnabled: Bool = false, cleanupLevel: CleanupLevel = .light,
                vocabulary: [String] = []) {
        self.nothingLeavesThisMac = nothingLeavesThisMac
        self.cloudSpeechEnabled = cloudSpeechEnabled
        self.cloudCleanupEnabled = cloudCleanupEnabled
        self.cleanupLevel = cleanupLevel
        self.vocabulary = vocabulary
    }

    static let modelVocabularyLimit = 100
    var modelVocabulary: [String] { Array(vocabulary.prefix(Self.modelVocabularyLimit)) }
}

/// Every time limit in one place. Limits run from key release unless stated otherwise.
public struct SessionTiming: Sendable, Equatable {
    /// The microphone stays on until this much quiet, which may have begun before release.
    public var tailQuiet: Duration = .milliseconds(150)
    public var tailLimit: Duration = .milliseconds(350)
    /// Extra time for the last captured audio to arrive once the microphone is told to stop.
    public var drainLimit: Duration = .milliseconds(200)
    public var workingDelay: Duration = .milliseconds(250)
    public var cloudSpeechLimit: Duration = .milliseconds(400)
    /// After the first clean-up request, not after release.
    public var alternateDelay: Duration = .milliseconds(450)
    /// Rules-only text is chosen now, leaving 100 ms to insert it by 1.5 s.
    public var cleanupLimit: Duration = .milliseconds(1_400)
    /// Assumed for a clean-up provider with no recent timings.
    public var unknownCleanupTime: Duration = .milliseconds(600)
    /// Longest wait for a history write before carrying on without it.
    public var storeLimit: Duration = .milliseconds(200)
    /// Well past the 8 s after which a tracked paste gives up by itself.
    public var insertionLimit: Duration = .seconds(12)
    public var silenceLimit: Duration = .seconds(6)
    public var undoWindow: Duration = .seconds(3)
    public var swapWindow: Duration = .seconds(30)
    /// How long the inserted and "original" states stay up.
    public var insertedDisplay: Duration = .milliseconds(400)
    public var originalDisplay: Duration = .seconds(2)

    public init() {}

    /// Limits hold as written for up to 60 s of audio, then grow in proportion to its length,
    /// up to six times: `scale = min(6, max(1, seconds / 60))`. So rules-only text is chosen at
    /// 2.8 s for a 2 minute dictation and at 8.4 s for 6 minutes or more.
    public func scale(forAudio length: Duration) -> Double {
        min(6, max(1, length / .seconds(60)))
    }

    /// A transcript is never replaced by anything, so waiting for one is generous:
    /// 10 s plus a tenth of the audio's length.
    public func speechLimit(forAudio length: Duration) -> Duration { .seconds(10) + length / 10 }
}
