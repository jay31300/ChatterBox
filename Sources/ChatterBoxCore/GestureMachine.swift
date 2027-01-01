/// Turns key events into recording commands. Pure: it reads no clock and starts no timers.
///
/// The microphone starts on key-down and the gesture is classified afterwards, so the first
/// words are never clipped.
public struct GestureMachine: Sendable {
    public typealias Instant = ContinuousClock.Instant

    private enum Phase: Equatable {
        case idle
        /// Hold mode, key down.
        case held
        /// Hold mode, released early. A second press would lock hands-free.
        case tapped
        /// Runs without the key: hands-free, or toggle mode.
        case locked
    }

    public private(set) var settings: GestureSettings
    private var phase = Phase.idle
    private var keyIsDown = false
    private var startedAt: Instant?
    private var warned = false
    private var nextKeyCheck: Instant?
    private var lostInputDeadline: Instant?
    private var scheduled: Instant?

    public init(settings: GestureSettings = GestureSettings()) { self.settings = settings }

    public var isRecording: Bool { phase != .idle }
    public var isHandsFree: Bool { phase == .locked }

    /// Applies to the next press if a recording is running.
    public mutating func update(settings: GestureSettings) {
        guard !isRecording else { return }
        self.settings = settings
    }

    public mutating func handle(_ event: GestureEvent, at now: Instant) -> [GestureEffect] {
        var effects: [GestureEffect] = []
        // Deadlines that passed before this event happened come first, in case the tick is late.
        expireDeadlines(at: now, inclusive: event == .tick, into: &effects)

        switch event {
        case .dictationKeyDown: keyDown(at: now, into: &effects)
        case .dictationKeyUp: keyUp(at: now, into: &effects)
        case .otherKeyDown(let keyCode): otherKey(keyCode, at: now, into: &effects)
        case .escape, .cancelPressed: if isRecording { end(.cancel(offerUndo: true), into: &effects) }
        case .stopPressed: if isRecording { end(.stopAndProcess(releasedAt: now), into: &effects) }
        case .tick: break
        case .inputLost: inputLost(at: now, into: &effects)
        case .keyStateReconciled(let isDown): reconciled(isDown: isDown, at: now, into: &effects)
        case .recordingEnded: reset()
        }

        updateTimer(into: &effects)
        return effects
    }

    // MARK: Events

    private mutating func keyDown(at now: Instant, into effects: inout [GestureEffect]) {
        // A repeat while the key is believed down proves nothing new. The key check sorts it out.
        guard !(isRecording && keyIsDown) else { return }
        switch phase {
        case .idle:
            phase = settings.mode == .toggle ? .locked : .held
            startedAt = now
            effects.append(.startRecording(at: now))
            if phase == .locked { effects.append(.lockHandsFree) }
            markKeyDown(at: now)
        case .tapped:
            phase = .locked
            effects.append(.lockHandsFree)
            markKeyDown(at: now)
        case .locked:
            let tooShort = elapsed(at: now) < settings.minimumHold
            end(tooShort ? .discard : .stopAndProcess(releasedAt: now), into: &effects)
        case .held:
            break
        }
    }

    private mutating func keyUp(at now: Instant, into effects: inout [GestureEffect]) {
        markKeyUp()
        guard phase == .held else { return }
        if elapsed(at: now) < settings.minimumHold {
            phase = .tapped
        } else {
            end(.stopAndProcess(releasedAt: now), into: &effects)
        }
    }

    private mutating func otherKey(_ keyCode: UInt16, at now: Instant, into effects: inout [GestureEffect]) {
        guard !Self.ignoredKeyCodes.contains(keyCode), elapsed(at: now) < settings.shortcutWindow else { return }
        switch phase {
        case .held, .tapped:
            end(.cancel(offerUndo: false), into: &effects)
        case .locked where settings.mode == .toggle && keyIsDown:
            end(.cancel(offerUndo: false), into: &effects)
        case .locked, .idle:
            // Hands-free was asked for on purpose, so typing alongside it is allowed.
            break
        }
    }

    private mutating func inputLost(at now: Instant, into effects: inout [GestureEffect]) {
        guard isRecording, keyIsDown else { return }
        effects.append(.checkKeyState)
        nextKeyCheck = now + settings.keyCheckInterval
        if lostInputDeadline == nil { lostInputDeadline = now + settings.lostInputLimit }
    }

    private mutating func reconciled(isDown: Bool, at now: Instant, into effects: inout [GestureEffect]) {
        lostInputDeadline = nil
        // A key found down while idle is not a press: recording must only start from a real one.
        if !isDown, keyIsDown { keyUp(at: now, into: &effects) }
    }

    // MARK: Deadlines

    private mutating func expireDeadlines(at now: Instant, inclusive: Bool, into effects: inout [GestureEffect]) {
        func passed(_ deadline: Instant?) -> Bool {
            guard let deadline else { return false }
            return inclusive ? now >= deadline : now > deadline
        }
        guard let startedAt else { return }
        if phase == .tapped, passed(startedAt + settings.doubleTapWindow) {
            return end(.discard, into: &effects)
        }
        if passed(startedAt + settings.longSessionLimit) {
            return end(.stopAndProcess(releasedAt: now), into: &effects)
        }
        if !warned, passed(startedAt + settings.longSessionWarning) {
            warned = true
            effects.append(.warnLongSession)
        }
        if passed(lostInputDeadline) {
            keyUp(at: now, into: &effects)
        } else if passed(nextKeyCheck) {
            effects.append(.checkKeyState)
            nextKeyCheck = now + settings.keyCheckInterval
        }
    }

    private mutating func updateTimer(into effects: inout [GestureEffect]) {
        var deadlines = [nextKeyCheck, lostInputDeadline].compactMap { $0 }
        if let startedAt {
            if phase == .tapped { deadlines.append(startedAt + settings.doubleTapWindow) }
            deadlines.append(startedAt + (warned ? settings.longSessionLimit : settings.longSessionWarning))
        }
        let next = deadlines.min()
        guard next != scheduled else { return }
        scheduled = next
        effects.append(next.map { .scheduleTimer(at: $0) } ?? .cancelTimer)
    }

    // MARK: State

    private func elapsed(at now: Instant) -> Duration {
        startedAt.map { $0.duration(to: now) } ?? .zero
    }

    private mutating func markKeyDown(at now: Instant) {
        keyIsDown = true
        nextKeyCheck = now + settings.keyCheckInterval
        lostInputDeadline = nil
    }

    private mutating func markKeyUp() {
        keyIsDown = false
        nextKeyCheck = nil
        lostInputDeadline = nil
    }

    private mutating func end(_ effect: GestureEffect, into effects: inout [GestureEffect]) {
        effects.append(effect)
        reset()
    }

    private mutating func reset() {
        phase = .idle
        startedAt = nil
        warned = false
        markKeyUp()
    }

    /// 179 is the hidden second code a quick Fn tap sends. The rest are volume up, volume down and mute.
    static let ignoredKeyCodes: Set<UInt16> = [179, 72, 73, 74]
}
