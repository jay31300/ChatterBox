import ChatterBoxCore
import ChatterBoxMac

/// What one of the pill's buttons should do.
enum PillIntent: Sendable, Equatable {
    case stop, cancel, undo, dismiss
    case copy(String)
    case openMicrophoneSettings, openHistory, openSetUp
}

/// Turns the session's state into what the pill shows, and its buttons back into actions.
enum PillMapping {
    struct Context: Sendable, Equatable {
        var showsRestingPill = true
        /// Esc cannot be seen while another app holds Secure Input, so Cancel has to be on screen.
        var secureInputIsOn = false
    }

    static let setUpNeeded = PillDisplay.message(
        "ChatterBox needs its speech model before it can listen.", action: "Set up")

    /// What to show at once when a card is closed. Nil while recording, because then the session puts
    /// the recording back on screen, and the microphone must never be on out of sight.
    static func afterClosing(_ state: PillState, context: Context) -> PillDisplay? {
        state.isRecording ? nil : display(for: .resting, context: context)
    }

    static func display(for state: PillState, context: Context) -> PillDisplay {
        switch state {
        case .resting, .inserted: context.showsRestingPill ? .resting : .hidden
        case .starting: .starting
        case .listening: context.secureInputIsOn ? .listeningWithCancel : .listening
        case .handsFree(_, let endingSoon): .handsFree(nearlyOutOfTime: endingSoon)
        case .working: .working
        case .cancelled: .message("Cancelled.", action: "Undo")
        case .originalUsed: .originalUsed
        case .notInserted(let text): .notInserted(text: text)
        case .noSound(let device): .noSound(microphone: device)
        case .error(let message): .message(message, action: remedy(for: message)?.title)
        }
    }

    static func intent(for action: PillAction, in state: PillState) -> PillIntent? {
        switch (action, state) {
        case (.stop, _): .stop
        case (.cancel, _): .cancel
        case (.dismiss, _): .dismiss
        case (.copy, .notInserted(let text)): .copy(text)
        case (.copy, _): nil
        case (.messageAction, .cancelled): .undo
        case (.messageAction, .error(let message)): remedy(for: message)?.intent
        // The only message that does not come from a session is `setUpNeeded`.
        case (.messageAction, _): .openSetUp
        }
    }

    /// The session reports errors as sentences, so the place each one names decides its button.
    private static func remedy(for message: String) -> (title: String, intent: PillIntent)? {
        if message.contains("System Settings") { return ("Open Settings", .openMicrophoneSettings) }
        if message.contains("History") { return ("Open History", .openHistory) }
        return nil
    }
}

extension PillState {
    var isRecording: Bool {
        switch self {
        case .starting, .listening, .handsFree, .noSound: true
        default: false
        }
    }

    /// The same state with its level removed, so that windows are not redrawn for every sound.
    var steady: PillState {
        switch self {
        case .listening: .listening(level: 0)
        case .handsFree(_, let endingSoon): .handsFree(level: 0, endingSoon: endingSoon)
        default: self
        }
    }

    /// Nothing is being recorded, recognised or inserted, so models may be unloaded.
    var isIdle: Bool { !isRecording && self != .working }
}
