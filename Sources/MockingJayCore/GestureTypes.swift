/// How the dictation key is used. Both are equal options, for people who cannot hold a key.
public enum GestureMode: String, Sendable, Codable, CaseIterable {
    case hold, toggle
}

public struct GestureSettings: Sendable, Equatable {
    public var mode: GestureMode
    /// Two presses this close together, measured from key-down to key-down, lock hands-free.
    public var doubleTapWindow: Duration = .milliseconds(500)
    /// Anything shorter is a tap, not a dictation.
    public var minimumHold: Duration = .milliseconds(500)
    /// Another key this soon after key-down means the user wanted a shortcut.
    public var shortcutWindow: Duration = .seconds(1)
    /// How often the physical key is checked while it is believed to be down.
    public var keyCheckInterval: Duration = .milliseconds(400)
    /// How long to wait for that check after input was lost before assuming the key is up.
    public var lostInputLimit: Duration = .milliseconds(900)
    public var longSessionWarning: Duration = .seconds(19 * 60)
    public var longSessionLimit: Duration = .seconds(20 * 60)

    public init(mode: GestureMode = .hold) { self.mode = mode }
}

public enum GestureEvent: Sendable, Equatable {
    /// Callers must drop auto-repeats.
    case dictationKeyDown
    case dictationKeyUp
    /// Any other key. Key codes are only compared here, never kept.
    case otherKeyDown(keyCode: UInt16)
    case escape
    /// The pill's or menu's stop and cancel buttons.
    case stopPressed
    case cancelPressed
    /// The wake-up asked for by `GestureEffect.scheduleTimer`. Late or repeated ticks are harmless.
    case tick
    /// The event tap was disabled, so events may have been missed.
    case inputLost
    /// The physical state of the dictation key, in reply to `GestureEffect.checkKeyState`.
    case keyStateReconciled(isDown: Bool)
    /// The controller stopped by itself, for example because the microphone failed.
    case recordingEnded
}

public enum GestureEffect: Sendable, Equatable {
    case startRecording(at: ContinuousClock.Instant)
    case lockHandsFree
    case stopAndProcess(releasedAt: ContinuousClock.Instant)
    /// Undo is offered after Esc, but not when the press turned out to be a keyboard shortcut.
    case cancel(offerUndo: Bool)
    /// A short press with no second tap. Nothing should be shown.
    case discard
    case warnLongSession
    /// Read the physical key and reply with `GestureEvent.keyStateReconciled`.
    case checkKeyState
    /// Send `GestureEvent.tick` at this time. Replaces any earlier timer.
    case scheduleTimer(at: ContinuousClock.Instant)
    case cancelTimer
}
