import MockingJayCore
import Testing

/// Feeds events at millisecond offsets and delivers scheduled ticks on time, as the app would.
private struct Rig {
    var machine: GestureMachine
    let origin = ContinuousClock.now
    var timer: ContinuousClock.Instant?
    /// Effects other than timer housekeeping.
    var log: [GestureEffect] = []
    /// The physical key, for replies to `checkKeyState`. Nil means nobody replies.
    var physicalKey: Bool?

    init(_ mode: GestureMode = .hold) { machine = GestureMachine(settings: GestureSettings(mode: mode)) }

    func at(_ ms: Int) -> ContinuousClock.Instant { origin + .milliseconds(ms) }

    mutating func send(_ event: GestureEvent, _ ms: Int) {
        advance(to: ms)
        if event == .dictationKeyDown { physicalKey = true }
        if event == .dictationKeyUp { physicalKey = false }
        apply(machine.handle(event, at: at(ms)), at: at(ms))
    }

    mutating func advance(to ms: Int) {
        while let due = timer, due <= at(ms) {
            timer = nil
            apply(machine.handle(.tick, at: due), at: due)
        }
    }

    private mutating func apply(_ effects: [GestureEffect], at now: ContinuousClock.Instant) {
        for effect in effects {
            switch effect {
            case .scheduleTimer(let at): timer = at
            case .cancelTimer: timer = nil
            case .checkKeyState:
                if let physicalKey { apply(machine.handle(.keyStateReconciled(isDown: physicalKey), at: now), at: now) }
            default: log.append(effect)
            }
        }
    }
}

@Suite struct GestureMachineTests {
    @Test func holdSpeakRelease() {
        var rig = Rig()
        rig.send(.dictationKeyDown, 0)
        rig.send(.dictationKeyUp, 2_000)
        #expect(rig.log == [.startRecording(at: rig.at(0)), .stopAndProcess(releasedAt: rig.at(2_000))])
        #expect(!rig.machine.isRecording)
        #expect(rig.timer == nil)
    }

    @Test(arguments: [(499, true), (500, false)])
    func minimumHoldBoundary(release: Int, discarded: Bool) {
        var rig = Rig()
        rig.send(.dictationKeyDown, 0)
        rig.send(.dictationKeyUp, release)
        rig.advance(to: 2_000)
        #expect(rig.log.last == (discarded ? .discard : .stopAndProcess(releasedAt: rig.at(release))))
        #expect(rig.log.count == 2)
    }

    @Test(arguments: [200, 500])
    func doubleTapLocksAndOnePressStops(second: Int) {
        var rig = Rig()
        rig.send(.dictationKeyDown, 0)
        rig.send(.dictationKeyUp, 80)
        // Bypasses `advance`, so the press at exactly 500 ms beats the tick.
        for effect in rig.machine.handle(.dictationKeyDown, at: rig.at(second)) {
            if case .scheduleTimer(let at) = effect { rig.timer = at } else { rig.log.append(effect) }
        }
        rig.send(.dictationKeyUp, second + 80)
        #expect(rig.machine.isHandsFree)
        rig.send(.otherKeyDown(keyCode: 0), 900)
        rig.send(.dictationKeyDown, 9_000)
        rig.send(.dictationKeyUp, 9_100)
        rig.advance(to: 20_000)
        #expect(rig.log == [.startRecording(at: rig.at(0)), .lockHandsFree, .stopAndProcess(releasedAt: rig.at(9_000))])
    }

    @Test func secondTapTooLateStartsAfresh() {
        var rig = Rig()
        rig.send(.dictationKeyDown, 0)
        rig.send(.dictationKeyUp, 100)
        rig.send(.dictationKeyDown, 600)
        #expect(rig.log == [.startRecording(at: rig.at(0)), .discard, .startRecording(at: rig.at(600))])
    }

    @Test func lateTickStillExpiresTheTap() {
        var machine = GestureMachine()
        let start = ContinuousClock.now
        _ = machine.handle(.dictationKeyDown, at: start)
        _ = machine.handle(.dictationKeyUp, at: start + .milliseconds(100))
        let effects = machine.handle(.dictationKeyDown, at: start + .milliseconds(700))
        #expect(effects.prefix(2) == [.discard, .startRecording(at: start + .milliseconds(700))])
    }

    @Test(arguments: [(999, true), (1_000, false)])
    func otherKeyOnlyCancelsInTheFirstSecond(at ms: Int, cancels: Bool) {
        var rig = Rig()
        rig.send(.dictationKeyDown, 0)
        rig.send(.otherKeyDown(keyCode: 8), ms)
        #expect(rig.log.contains(.cancel(offerUndo: false)) == cancels)
        rig.send(.dictationKeyUp, 1_500)
        #expect(rig.log.count == 2)
    }

    @Test(arguments: [179, 72, 73, 74] as [UInt16])
    func hiddenFnCodeAndVolumeKeysDoNotCount(code: UInt16) {
        var rig = Rig()
        rig.send(.dictationKeyDown, 0)
        rig.send(.otherKeyDown(keyCode: code), 50)
        rig.send(.dictationKeyUp, 1_500)
        #expect(rig.log.last == .stopAndProcess(releasedAt: rig.at(1_500)))
    }

    @Test func otherKeyBetweenTapsCancels() {
        var rig = Rig()
        rig.send(.dictationKeyDown, 0)
        rig.send(.dictationKeyUp, 80)
        rig.send(.otherKeyDown(keyCode: 8), 200)
        rig.advance(to: 1_000)
        #expect(rig.log == [.startRecording(at: rig.at(0)), .cancel(offerUndo: false)])
    }

    @Test func escapeCancelsWithUndoOnlyWhileRecording() {
        var rig = Rig()
        rig.send(.escape, 0)
        #expect(rig.log.isEmpty)
        rig.send(.dictationKeyDown, 100)
        rig.send(.escape, 3_000)
        rig.send(.dictationKeyUp, 3_100)
        #expect(rig.log == [.startRecording(at: rig.at(100)), .cancel(offerUndo: true)])
    }

    @Test func lostKeyUpStopsWithinOneSecond() {
        for lostAt in stride(from: 600, through: 5_000, by: 130) {
            var rig = Rig()
            rig.send(.dictationKeyDown, 0)
            rig.advance(to: lostAt)
            rig.physicalKey = false
            rig.advance(to: lostAt + 1_000)
            #expect(!rig.machine.isRecording, "lost at \(lostAt)")
            guard case .stopAndProcess = rig.log.last else { Issue.record("not processed"); return }
        }
    }

    @Test func lostInputWithNoAnswerStopsWithinOneSecond() {
        var rig = Rig()
        rig.send(.dictationKeyDown, 0)
        rig.advance(to: 2_000)
        rig.physicalKey = nil
        rig.send(.inputLost, 2_100)
        rig.send(.inputLost, 2_600)
        rig.advance(to: 3_100)
        #expect(rig.log.last == .stopAndProcess(releasedAt: rig.at(3_000)))
    }

    @Test func lostInputWithKeyStillDownCarriesOn() {
        var rig = Rig()
        rig.send(.dictationKeyDown, 0)
        rig.send(.inputLost, 2_000)
        rig.send(.dictationKeyUp, 6_000)
        #expect(rig.log.last == .stopAndProcess(releasedAt: rig.at(6_000)))
    }

    @Test func handsFreeSurvivesALostKeyUpOfTheSecondTap() {
        var rig = Rig()
        rig.send(.dictationKeyDown, 0)
        rig.send(.dictationKeyUp, 80)
        rig.send(.dictationKeyDown, 200)
        rig.physicalKey = false
        rig.send(.dictationKeyDown, 4_000)
        #expect(rig.log.last == .stopAndProcess(releasedAt: rig.at(4_000)))
    }

    @Test func aKeyFoundDownWhileIdleStartsNothing() {
        var rig = Rig()
        rig.send(.keyStateReconciled(isDown: true), 0)
        rig.send(.inputLost, 10)
        rig.send(.dictationKeyUp, 20)
        rig.send(.tick, 30)
        #expect(rig.log.isEmpty)
    }

    @Test(arguments: [GestureMode.hold, .toggle])
    func longSessionWarnsThenStops(mode: GestureMode) {
        var rig = Rig(mode)
        rig.send(.dictationKeyDown, 0)
        rig.advance(to: 19 * 60_000 - 1)
        #expect(!rig.log.contains(.warnLongSession))
        rig.advance(to: 19 * 60_000)
        #expect(rig.log.last == .warnLongSession)
        rig.advance(to: 20 * 60_000)
        #expect(rig.log.last == .stopAndProcess(releasedAt: rig.at(20 * 60_000)))
        #expect(rig.log.filter { $0 == .warnLongSession }.count == 1)
    }

    @Test func toggleModeStartsAndStopsWithPresses() {
        var rig = Rig(.toggle)
        rig.send(.dictationKeyDown, 0)
        rig.send(.dictationKeyUp, 80)
        rig.send(.otherKeyDown(keyCode: 3), 500)
        rig.send(.dictationKeyDown, 5_000)
        rig.send(.dictationKeyUp, 5_080)
        #expect(rig.log == [.startRecording(at: rig.at(0)), .lockHandsFree, .stopAndProcess(releasedAt: rig.at(5_000))])
    }

    @Test func toggleModeTreatsAChordAsAShortcutAndAQuickSecondPressAsAMistake() {
        var chord = Rig(.toggle)
        chord.send(.dictationKeyDown, 0)
        chord.send(.otherKeyDown(keyCode: 3), 200)
        #expect(chord.log.last == .cancel(offerUndo: false))

        var mistake = Rig(.toggle)
        mistake.send(.dictationKeyDown, 0)
        mistake.send(.dictationKeyUp, 80)
        mistake.send(.dictationKeyDown, 300)
        #expect(mistake.log.last == .discard)
    }

    @Test func pillButtonsAndEarlyEnding() {
        var rig = Rig(.toggle)
        rig.send(.dictationKeyDown, 0)
        rig.send(.dictationKeyUp, 80)
        rig.send(.stopPressed, 3_000)
        #expect(rig.log.last == .stopAndProcess(releasedAt: rig.at(3_000)))

        rig.send(.dictationKeyDown, 4_000)
        rig.send(.recordingEnded, 4_500)
        #expect(!rig.machine.isRecording)
        #expect(rig.timer == nil)
        // The next press starts again instead of stopping something that has already ended.
        rig.send(.dictationKeyUp, 4_600)
        rig.send(.dictationKeyDown, 6_000)
        #expect(rig.log.last == .lockHandsFree)
    }
}
