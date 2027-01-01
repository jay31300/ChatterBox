import CoreGraphics
import Foundation

/// Watches for the dictation keys without ever being able to block typing. Esc is swallowed by a
/// second tap that exists only while `setEscapeCapture(true)` is in force.
public final class KeyListener: Sendable {
    public enum Mode: Sendable {
        case listenOnly
        /// For the permission probe only. Uses a tap that could swallow keys, but never does.
        case activePassThrough
    }

    /// One consumer only. Ends when the listener is released.
    public let events: AsyncStream<MacKeyEvent>

    private let worker: KeyListenerWorker

    public init(keys: Set<DictationKey> = Set(DictationKey.allCases), mode: Mode = .listenOnly) {
        let (stream, continuation) = AsyncStream.makeStream(of: MacKeyEvent.self)
        events = stream
        worker = KeyListenerWorker(keys: keys, mode: mode, output: continuation)
    }

    deinit { worker.shutDown() }

    /// Starts listening, or keeps trying once a second until a permission allows it.
    public func start() { worker.start() }

    /// Removes every tap before returning. Call it before the app quits.
    public func stop() { worker.stop() }

    /// Builds the taps again, for example after the user changed a permission.
    public func restart() { worker.restart() }

    /// Turn on when recording starts and off when it ends. Without full control, Esc is still
    /// reported but also reaches the app in front.
    public func setEscapeCapture(_ on: Bool) { worker.setEscapeCapture(on) }

    /// Whether the key is still down, checked against the hardware where that is known to work.
    public func isHeld(_ key: DictationKey) async -> Bool { await worker.isHeld(key) }
}

final class KeyListenerWorker: @unchecked Sendable {
    /// Longer than any recording. A forgotten Esc tap must not outlive this.
    private static let escapeTapLimit = Duration.seconds(21 * 60)

    private let mode: KeyListener.Mode
    private let output: AsyncStream<MacKeyEvent>.Continuation
    private let thread = RunLoopThread(name: "chatterbox.keys")
    // Permission checks can be slow, so they never run on the key thread.
    private let watchQueue = DispatchQueue(label: "chatterbox.keys.watch", qos: .utility)

    // Only touched on `watchQueue`.
    private var watchTimer: (any DispatchSourceTimer)?
    private var lastAccess: Access?

    // Only touched on `thread`.
    private var tracker: KeyStateTracker
    private var tap: EventTap?
    private var heldTimer: CFRunLoopTimer?
    private var access = Access(canListen: false, control: .none)
    private var isRunning = false
    private var escapeWanted = false
    private var escapeTap: EventTap?
    private var escapeTapSince = ContinuousClock.now
    private var escapeTapFaults = 0
    private var swallowedEscape = false

    private struct Access: Equatable, Sendable {
        var canListen: Bool
        var control: SystemControlState

        static func current() -> Access {
            Access(canListen: Permissions.inputMonitoring() == .granted, control: Permissions.systemControl())
        }
    }

    init(keys: Set<DictationKey>, mode: KeyListener.Mode, output: AsyncStream<MacKeyEvent>.Continuation) {
        self.mode = mode
        self.output = output
        tracker = KeyStateTracker(keys: keys)
    }

    // MARK: Called from anywhere

    func start() {
        thread.perform { self.isRunning = true }
        watchQueue.async { [weak self] in self?.startWatching() }
    }

    func stop() {
        watchQueue.async { [weak self] in
            self?.watchTimer?.cancel()
            self?.watchTimer = nil
            self?.lastAccess = nil
        }
        thread.performAndWait { self.tearDown() }
    }

    func shutDown() {
        stop()
        output.finish()
        thread.finish()
    }

    func restart() {
        watchQueue.async { [weak self] in
            guard let self else { return }
            let access = Access.current()
            lastAccess = access
            thread.perform { self.rebuild(access, force: true) }
        }
    }

    func setEscapeCapture(_ on: Bool) {
        thread.perform {
            self.escapeWanted = on && self.isRunning
            self.tracker.reportsEscape = self.escapeWanted
            if self.escapeWanted { self.installEscapeTap() } else { self.removeEscapeTap() }
        }
    }

    func isHeld(_ key: DictationKey) async -> Bool {
        await withCheckedContinuation { continuation in
            thread.perform {
                continuation.resume(returning: self.tracker.isHeld(key, physicallyDown: Self.isPhysicallyDown))
            }
        }
    }

    // MARK: On the watch queue

    private func startWatching() {
        guard watchTimer == nil else { return }
        let timer = DispatchSource.makeTimerSource(queue: watchQueue)
        timer.schedule(deadline: .now(), repeating: .seconds(1), leeway: .milliseconds(100))
        timer.setEventHandler { [weak self] in self?.checkAccess() }
        watchTimer = timer
        timer.resume()
    }

    private func checkAccess() {
        let now = Access.current()
        let changed = now != lastAccess
        lastAccess = now
        thread.perform {
            guard self.isRunning else { return }
            if changed { self.rebuild(now, force: false) } else { self.checkTaps() }
        }
    }

    // MARK: On the key thread

    private func emit(_ kinds: [MacKeyEvent.Kind]) {
        guard !kinds.isEmpty else { return }
        let time = ContinuousClock.now
        for kind in kinds { output.yield(MacKeyEvent(kind: kind, time: time)) }
        updateHeldTimer()
    }

    private func tearDown() {
        isRunning = false
        escapeWanted = false
        tracker.reportsEscape = false
        removeEscapeTap()
        removeMainTap()
    }

    /// Removes taps first: one left active after its permission goes can freeze all typing.
    private func rebuild(_ access: Access, force: Bool) {
        guard isRunning else { return }
        self.access = access
        removeEscapeTap()
        removeMainTap()
        createMainTap(force: force)
        if escapeWanted { installEscapeTap() }
    }

    private func createMainTap(force: Bool) {
        let allowed = switch mode {
        case .listenOnly: access.canListen || access.control != .none
        case .activePassThrough: access.control != .none
        }
        // Trying without permission can make macOS show its own prompt at a confusing moment.
        guard allowed || force else { return }
        tap = EventTap(
            options: mode == .listenOnly ? .listenOnly : .defaultTap,
            types: [.keyDown, .flagsChanged]
        ) { [weak self] type, event in
            self?.receive(type, event)
            return false
        }
        if tap != nil { emit([.listening(true)]) }
    }

    private func removeMainTap() {
        guard let tap else { return }
        tap.remove()
        self.tap = nil
        emit(tracker.releaseAll() + [.listening(false)])
    }

    private func checkTaps() {
        if let tap {
            if !tap.isEnabled {
                // Seen after sleep: the tap stops without telling us.
                tap.enable()
                if !tap.isEnabled {
                    removeMainTap()
                    createMainTap(force: false)
                }
                reconcile()
            }
        } else {
            createMainTap(force: false)
        }
        if escapeTap != nil, ContinuousClock.now - escapeTapSince > Self.escapeTapLimit {
            escapeWanted = false
            tracker.reportsEscape = false
            removeEscapeTap()
        }
    }

    private func receive(_ type: CGEventType, _ event: CGEvent) {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            tap?.enable()
            reconcile()
        case .keyDown, .flagsChanged:
            // Our own Cmd+V must not look like the user pressing a key.
            guard event.getIntegerValueField(.eventSourceUserData) != SyntheticKeys.tag else { return }
            let raw = KeyStateTracker.Raw(
                kind: type == .keyDown ? .keyDown : .flagsChanged,
                keyCode: event.getIntegerValueField(.keyboardEventKeycode),
                flags: event.flags.rawValue,
                isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0)
            emit(tracker.handle(raw, physicallyDown: Self.isPhysicallyDown))
        default:
            break
        }
    }

    private func reconcile() {
        emit(tracker.reconcile(physicallyDown: Self.isPhysicallyDown))
    }

    /// While a dictation key is held, check it four times a second. Otherwise cost nothing.
    private func updateHeldTimer() {
        if tracker.held.isEmpty {
            if let heldTimer { CFRunLoopTimerInvalidate(heldTimer) }
            heldTimer = nil
        } else if heldTimer == nil {
            let interval = 0.25
            let timer = CFRunLoopTimerCreateWithHandler(
                kCFAllocatorDefault, CFAbsoluteTimeGetCurrent() + interval, interval, 0, 0
            ) { [weak self] _ in self?.reconcile() }
            CFRunLoopAddTimer(CFRunLoopGetCurrent(), timer, .commonModes)
            heldTimer = timer
        }
    }

    private static func isPhysicallyDown(_ key: DictationKey) -> Bool {
        if CGEventSource.keyState(.hidSystemState, key: CGKeyCode(key.keyCode)) { return true }
        return key.isDown(flags: CGEventSource.flagsState(.hidSystemState).rawValue)
    }

    // MARK: Esc

    private func installEscapeTap() {
        guard escapeTap == nil, access.control == .full else { return }
        escapeTapFaults = 0
        swallowedEscape = false
        escapeTapSince = .now
        escapeTap = EventTap(options: .defaultTap, types: [.keyDown, .keyUp]) { [weak self] type, event in
            self?.filterEscape(type, event) ?? false
        }
    }

    private func removeEscapeTap() {
        escapeTap?.remove()
        escapeTap = nil
    }

    /// Returns true only for Esc on its own. Every other key passes straight through.
    private func filterEscape(_ type: CGEventType, _ event: CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            escapeTapFaults += 1
            if escapeTapFaults <= 2 {
                escapeTap?.enable()
            } else {
                // Typing matters more than Esc. Give up, and let the listener report Esc instead.
                // Queued, because a tap must not be destroyed inside its own callback.
                thread.perform { self.removeEscapeTap() }
            }
            return false
        case .keyDown:
            guard event.getIntegerValueField(.keyboardEventKeycode) == KeyStateTracker.escapeCode,
                  event.flags.rawValue & ModifierBits.chord == 0 else { return false }
            if !swallowedEscape { emit([.escape(swallowed: true)]) }
            swallowedEscape = true
            return true
        case .keyUp:
            guard swallowedEscape,
                  event.getIntegerValueField(.keyboardEventKeycode) == KeyStateTracker.escapeCode
            else { return false }
            swallowedEscape = false
            return true
        default:
            return false
        }
    }
}
