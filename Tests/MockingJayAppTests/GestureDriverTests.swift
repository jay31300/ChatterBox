@testable import MockingJay
import MockingJayCore
import MockingJayMac
import MockingJayTestKit
import Synchronization
import Testing

private final class Log: Sendable {
    private let state = Mutex((commands: [DictationCommand](), escape: [Bool](), refused: [GestureDriver.Gate](),
                               isDown: true))
    var commands: [DictationCommand] { state.withLock { $0.commands } }
    var escape: [Bool] { state.withLock { $0.escape } }
    var refused: [GestureDriver.Gate] { state.withLock { $0.refused } }
    func releaseKey() { state.withLock { $0.isDown = false } }

    var outputs: GestureDriver.Outputs {
        GestureDriver.Outputs(
            send: { command in self.state.withLock { $0.commands.append(command) } },
            captureEscape: { on in self.state.withLock { $0.escape.append(on) } },
            keyIsDown: { _ in self.state.withLock { $0.isDown } },
            refused: { gate in self.state.withLock { $0.refused.append(gate) } })
    }
}

private func makeDriver(_ simulation: Simulation, _ log: Log, mode: GestureMode = .hold) -> GestureDriver {
    GestureDriver(hotkey: .fn, settings: GestureSettings(mode: mode), clock: simulation, executor: simulation,
                  outputs: log.outputs)
}

private func event(_ kind: MacKeyEvent.Kind, _ simulation: Simulation) -> MacKeyEvent {
    MacKeyEvent(kind: kind, time: simulation.now)
}

@Suite struct GestureDriverTests {
    @Test func holdAndReleaseRecordsOnce() async throws {
        try await Simulation.run { simulation in
            let log = Log()
            let driver = makeDriver(simulation, log)
            await driver.handle(event(.down(.fn, hardwareAgrees: true), simulation))
            await simulation.wait(1_200)
            await driver.handle(event(.up(.fn, recovered: false), simulation))
            #expect(log.commands == [.start(at: simulation.time(0)), .stop(releasedAt: simulation.time(1_200))])
            // Esc is only watched while recording.
            #expect(log.escape == [true, false])
        }
    }

    @Test func theTimerEndsALoneTap() async throws {
        try await Simulation.run { simulation in
            let log = Log()
            let driver = makeDriver(simulation, log)
            await driver.handle(event(.down(.fn, hardwareAgrees: true), simulation))
            await simulation.wait(100)
            await driver.handle(event(.up(.fn, recovered: false), simulation))
            await simulation.wait(600)
            #expect(log.commands.last == .discard)
            #expect(log.escape == [true, false])
        }
    }

    @Test func aLostReleaseIsNoticedByAskingTheKey() async throws {
        try await Simulation.run { simulation in
            let log = Log()
            let driver = makeDriver(simulation, log)
            await driver.handle(event(.down(.fn, hardwareAgrees: true), simulation))
            await simulation.wait(2_000)
            log.releaseKey()
            await simulation.wait(1_000)
            #expect(log.commands.count == 2)
            #expect(await !driver.isRecording)
        }
    }

    @Test func theOtherDictationKeyIsAnOrdinaryKey() async throws {
        try await Simulation.run { simulation in
            let log = Log()
            let driver = makeDriver(simulation, log)
            await driver.handle(event(.down(.rightOption, hardwareAgrees: true), simulation))
            #expect(log.commands.isEmpty)
            await driver.handle(event(.down(.fn, hardwareAgrees: true), simulation))
            await simulation.wait(300)
            await driver.handle(event(.down(.rightOption, hardwareAgrees: true), simulation))
            #expect(log.commands.last == .cancel(offerUndo: false))
        }
    }

    @Test func pausingFinishesTheDictationAndIgnoresTheKey() async throws {
        try await Simulation.run { simulation in
            let log = Log()
            let driver = makeDriver(simulation, log)
            await driver.handle(event(.down(.fn, hardwareAgrees: true), simulation))
            await simulation.wait(1_000)
            await driver.setGate(.paused)
            #expect(log.commands.last == .stop(releasedAt: simulation.time(1_000)))
            await driver.handle(event(.down(.fn, hardwareAgrees: true), simulation))
            #expect(log.commands.count == 2)
            #expect(log.refused.isEmpty)
        }
    }

    @Test func aMissingSpeechModelIsExplained() async throws {
        try await Simulation.run { simulation in
            let log = Log()
            let driver = makeDriver(simulation, log)
            await driver.setGate(.needsSpeechModel)
            await driver.handle(event(.down(.fn, hardwareAgrees: true), simulation))
            #expect(log.commands.isEmpty)
            #expect(log.refused == [.needsSpeechModel])
        }
    }

    @Test func aModeChangedWhileRecordingAppliesToTheNextPress() async throws {
        try await Simulation.run { simulation in
            let log = Log()
            let driver = makeDriver(simulation, log)
            await driver.handle(event(.down(.fn, hardwareAgrees: true), simulation))
            await driver.update(hotkey: .fn, settings: GestureSettings(mode: .toggle))
            await simulation.wait(1_000)
            await driver.handle(event(.up(.fn, recovered: false), simulation))
            #expect(log.commands.last == .stop(releasedAt: simulation.time(1_000)))
            await driver.handle(event(.down(.fn, hardwareAgrees: true), simulation))
            #expect(log.commands.last == .lockHandsFree)
        }
    }

    @Test func everyKindOfKeyEventIsMapped() {
        func map(_ kind: MacKeyEvent.Kind) -> GestureEvent? { GestureDriver.gesture(for: kind, hotkey: .rightOption) }
        #expect(map(.down(.rightOption, hardwareAgrees: false)) == .dictationKeyDown)
        #expect(map(.up(.rightOption, recovered: true)) == .dictationKeyUp)
        #expect(map(.up(.fn, recovered: false)) == nil)
        #expect(map(.escape(swallowed: true)) == .escape)
        #expect(map(.listening(false)) == .inputLost)
        #expect(map(.listening(true)) == nil)
        if case .otherKeyDown = map(.otherKeyDown) {} else { Issue.record("An ordinary key must be reported") }
    }
}

@Suite struct SwapTrackerTests {
    @Test func theShortcutItselfDoesNotEndTheOffer() {
        var tracker = SwapTracker()
        tracker.offer()
        let pressedOption = tracker.keyPressed(), pressedZ = tracker.keyPressed()
        #expect(!pressedOption && !pressedZ)
        #expect(tracker.isOffered)
        tracker.swapped()
        let again = tracker.keyPressed()
        #expect(!again)
        #expect(tracker.isOffered)
    }

    @Test func typingOrMovingEndsItOnce() {
        var tracker = SwapTracker()
        tracker.offer()
        let results = (0..<4).map { _ in tracker.keyPressed() }
        #expect(results == [false, false, true, false])
        tracker.offer()
        let first = tracker.movedAway(), second = tracker.movedAway()
        #expect(first && !second)
    }
}
