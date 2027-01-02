import MockingJayCore
import MockingJayMac

/// Feeds key presses to the gesture machine and carries out what it asks for. Kept off the main
/// thread so that a busy window can never delay the microphone.
actor GestureDriver {
    typealias Instant = ContinuousClock.Instant

    enum Gate: Sendable, Equatable {
        case open
        case paused
        /// There is no speech model, so a recording could not be turned into text.
        case needsSpeechModel
    }

    struct Outputs: Sendable {
        var send: @Sendable (DictationCommand) -> Void
        var captureEscape: @Sendable (Bool) -> Void
        var keyIsDown: @Sendable (DictationKey) async -> Bool
        /// The key was pressed but the gate is shut for a reason the user needs to hear.
        var refused: @Sendable (Gate) -> Void
    }

    private var machine: GestureMachine
    private var wanted: GestureSettings
    private var hotkey: DictationKey
    private var gate = Gate.open
    private var timer: Task<Void, Never>?
    private let clock: any SessionClock
    private let executor: (any TaskExecutor)?
    private let outputs: Outputs

    /// `executor` is for tests. The app leaves it out.
    init(hotkey: DictationKey, settings: GestureSettings = GestureSettings(),
         clock: any SessionClock = SystemSessionClock(), executor: (any TaskExecutor)? = nil, outputs: Outputs) {
        self.hotkey = hotkey
        machine = GestureMachine(settings: settings)
        wanted = settings
        self.clock = clock
        self.executor = executor
        self.outputs = outputs
    }

    var isRecording: Bool { machine.isRecording }

    func update(hotkey: DictationKey, settings: GestureSettings) {
        self.hotkey = hotkey
        wanted = settings
    }

    /// Shutting the gate finishes a running dictation rather than losing it.
    func setGate(_ gate: Gate) {
        self.gate = gate
        if gate == .paused, machine.isRecording { handle(.stopPressed) }
    }

    func handle(_ event: MacKeyEvent) {
        guard let gesture = Self.gesture(for: event.kind, hotkey: hotkey) else { return }
        handle(gesture, at: event.time)
    }

    func handle(_ event: GestureEvent, at time: Instant? = nil) {
        // The machine ignores new settings while recording, so they are offered again before each press.
        machine.update(settings: wanted)
        if event == .dictationKeyDown, !machine.isRecording, gate != .open {
            if gate != .paused { outputs.refused(gate) }
            return
        }
        let wasRecording = machine.isRecording
        let effects = machine.handle(event, at: time ?? clock.now)
        for effect in effects { carryOut(effect) }
        if machine.isRecording != wasRecording { outputs.captureEscape(machine.isRecording) }
    }

    private func carryOut(_ effect: GestureEffect) {
        if let command = DictationCommand(effect) { return outputs.send(command) }
        switch effect {
        case .scheduleTimer(let time):
            timer?.cancel()
            timer = Task(executorPreference: executor) { [clock, weak self] in
                do { try await clock.sleep(until: time) } catch { return }
                await self?.handle(.tick)
            }
        case .cancelTimer:
            timer?.cancel()
            timer = nil
        case .checkKeyState:
            let key = hotkey
            Task(executorPreference: executor) { [outputs, weak self] in
                let isDown = await outputs.keyIsDown(key)
                await self?.handle(.keyStateReconciled(isDown: isDown))
            }
        default:
            break
        }
    }

    /// Nil when the event means nothing to a dictation.
    static func gesture(for kind: MacKeyEvent.Kind, hotkey: DictationKey) -> GestureEvent? {
        switch kind {
        case .down(let key, _):
            // The dictation key that is not in use is an ordinary key.
            key == hotkey ? .dictationKeyDown : .otherKeyDown(keyCode: unreportedKey)
        case .up(let key, _): key == hotkey ? .dictationKeyUp : nil
        case .otherKeyDown: .otherKeyDown(keyCode: unreportedKey)
        case .escape: .escape
        case .listening(let isListening): isListening ? nil : .inputLost
        }
    }

    /// The listener deliberately does not say which key it was, and has already dropped the ones
    /// that do not count.
    private static let unreportedKey: UInt16 = .max
}
