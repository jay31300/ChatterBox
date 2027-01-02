import Foundation
import Testing
@testable import MockingJayMac

@Suite struct KeyStateTests {
    private typealias Raw = KeyStateTracker.Raw
    private let fnDown = KeyStateTracker.Raw(kind: .flagsChanged, keyCode: 63, flags: ModifierBits.fn)
    private let fnUp = KeyStateTracker.Raw(kind: .flagsChanged, keyCode: 63)

    private func makeTracker() -> KeyStateTracker { KeyStateTracker(keys: Set(DictationKey.allCases)) }

    @Test func reportsPressAndRelease() {
        var tracker = makeTracker()
        #expect(tracker.handle(fnDown) { _ in true } == [.down(.fn, hardwareAgrees: true)])
        #expect(tracker.handle(fnUp) { _ in false } == [.up(.fn, recovered: false)])
        #expect(tracker.handle(fnUp) { _ in false }.isEmpty)
    }

    @Test func tellsTheOptionKeysApart() {
        var tracker = makeTracker()
        let left = Raw(kind: .flagsChanged, keyCode: 58, flags: ModifierBits.anyOption | ModifierBits.leftOption)
        #expect(tracker.handle(left) { _ in false } == [.otherKeyDown])
        let both = ModifierBits.anyOption | ModifierBits.leftOption | ModifierBits.rightOption
        #expect(tracker.handle(Raw(kind: .flagsChanged, keyCode: 61, flags: both)) { _ in true }
            == [.down(.rightOption, hardwareAgrees: true)])
        // The left key is still held, so the general Option bit stays on.
        #expect(tracker.handle(Raw(kind: .flagsChanged, keyCode: 61, flags: left.flags)) { _ in false }
            == [.up(.rightOption, recovered: false)])
    }

    @Test func ignoresTheGlobeKeysHiddenCodeVolumeAndRepeats() {
        var tracker = makeTracker()
        for code: Int64 in [179, 72, 73, 74] {
            #expect(tracker.handle(Raw(kind: .keyDown, keyCode: code)) { _ in false }.isEmpty)
        }
        #expect(tracker.handle(Raw(kind: .keyDown, keyCode: 0, isRepeat: true)) { _ in false }.isEmpty)
        #expect(tracker.handle(Raw(kind: .keyDown, keyCode: 0)) { _ in false } == [.otherKeyDown])
    }

    @Test func escapeIsSpecialOnlyWhileAskedFor() {
        var tracker = makeTracker()
        let escape = Raw(kind: .keyDown, keyCode: 53)
        #expect(tracker.handle(escape) { _ in false } == [.otherKeyDown])
        tracker.reportsEscape = true
        #expect(tracker.handle(escape) { _ in false } == [.escape(swallowed: false)])
    }

    @Test func recoversALostRelease() {
        var tracker = makeTracker()
        _ = tracker.handle(fnDown) { _ in true }
        #expect(tracker.reconcile { _ in true }.isEmpty)
        #expect(tracker.reconcile { _ in false }.isEmpty)
        #expect(tracker.reconcile { _ in false } == [.up(.fn, recovered: true)])
        #expect(tracker.held.isEmpty)
    }

    @Test func neverCutsShortWhenTheHardwareCheckDoesNotWork() {
        var tracker = makeTracker()
        #expect(tracker.handle(fnDown) { _ in false } == [.down(.fn, hardwareAgrees: false)])
        for _ in 0..<10 { #expect(tracker.reconcile { _ in false }.isEmpty) }
        #expect(tracker.isHeld(.fn) { _ in false })
    }

    @Test func aSecondPressProvesTheFirstReleaseWasLost() {
        var tracker = makeTracker()
        _ = tracker.handle(fnDown) { _ in true }
        #expect(tracker.handle(fnDown) { _ in true } == [.up(.fn, recovered: true), .down(.fn, hardwareAgrees: true)])
    }

    @Test func losingTheTapReleasesEverything() {
        var tracker = makeTracker()
        _ = tracker.handle(fnDown) { _ in true }
        #expect(tracker.releaseAll() == [.up(.fn, recovered: true)])
        #expect(tracker.releaseAll().isEmpty)
    }
}

@Suite struct PermissionNameTests {
    private func version(_ major: Int, _ minor: Int) -> OperatingSystemVersion {
        OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0)
    }

    @Test func followsApplesRenames() {
        #expect(Permissions.systemControlName(for: version(15, 6)) == "Accessibility")
        #expect(Permissions.systemControlName(for: version(26, 4)) == "Accessibility")
        #expect(Permissions.systemControlName(for: version(27, 2)) == "Device Control and Data Access")
        #expect(Permissions.systemControlName(for: version(27, 3)) == "System & App Protection Override")
        #expect(Permissions.systemControlName(for: version(28, 0)) == "System & App Protection Override")
        #expect(!Permissions.hasChooseApps(for: version(27, 2)))
        #expect(Permissions.hasChooseApps(for: version(28, 0)))
    }

    @Test func settingsLinksAreValid() {
        for pane in SettingsPane.allCases { #expect(URL(string: pane.link) != nil) }
    }
}

@Suite struct GlobeKeyTests {
    /// A made-up preferences file, so the real setting is never touched.
    private func withSetting(_ body: (GlobeKeySetting, String) -> Void) {
        let domain = "mockingjay.tests.\(UUID().uuidString)"
        body(GlobeKeySetting(domain: domain, backupDomain: domain), domain)
        UserDefaults.standard.removePersistentDomain(forName: domain)
    }

    private func set(_ value: Int, in domain: String) {
        CFPreferencesSetAppValue("AppleFnUsageType" as CFString, NSNumber(value: value), domain as CFString)
        CFPreferencesAppSynchronize(domain as CFString)
    }

    @Test func putsTheOldValueBack() {
        withSetting { setting, domain in
            set(2, in: domain)
            #expect(setting.setToDoNothing())
            #expect(setting.read() == .action(.doNothing))
            #expect(setting.canRestore)
            #expect(setting.restore())
            #expect(setting.read() == .action(.showEmoji))
            #expect(!setting.canRestore)
        }
    }

    @Test func putsAnUnsetValueBack() {
        withSetting { setting, _ in
            #expect(setting.read() == .systemDefault)
            #expect(setting.setToDoNothing())
            #expect(setting.restore())
            #expect(setting.read() == .systemDefault)
        }
    }

    @Test func respectsALaterChoice() {
        withSetting { setting, domain in
            set(2, in: domain)
            #expect(setting.setToDoNothing())
            set(3, in: domain)
            #expect(setting.restore())
            #expect(setting.read() == .action(.startDictation))
        }
    }
}

@Suite struct PillLayoutTests {
    private let visible = CGRect(x: 100, y: 50, width: 1000, height: 700)
    private let everyDisplay: [PillDisplay] = [
        .hidden, .resting, .starting, .listening, .handsFree(nearlyOutOfTime: false), .working, .originalUsed,
        .listeningWithCancel, .passwordField, .notInserted(text: "text"), .noSound(microphone: "Microphone"),
        .message("Sentence", action: "Undo"),
    ]

    @Test func staysOnScreenForEveryStateAndDock() {
        for display in everyDisplay {
            for dock in PillDock.allCases {
                let frame = PillLayout.frame(size: PillLayout.size(for: display), dock: dock, visible: visible)
                #expect(visible.contains(frame))
                let handle = PillLayout.restingFrame(in: frame.size, dock: dock)
                #expect(CGRect(origin: .zero, size: frame.size).contains(handle))
            }
        }
    }

    @Test func docksWhereAsked() {
        let size = CGSize(width: 100, height: 40)
        #expect(PillLayout.frame(size: size, dock: .bottom, visible: visible) == CGRect(x: 550, y: 62, width: 100, height: 40))
        #expect(PillLayout.frame(size: size, dock: .left, visible: visible) == CGRect(x: 112, y: 380, width: 100, height: 40))
        #expect(PillLayout.frame(size: size, dock: .right, visible: visible) == CGRect(x: 988, y: 380, width: 100, height: 40))
    }

    @Test func doesNotMoveWhileDictating() {
        let sizes = [PillDisplay.resting, .starting, .listening, .working].map(PillLayout.size)
        #expect(Set(sizes.map(\.width)).count == 1)
        #expect(Set(sizes.map(\.height)).count == 1)
    }

    @Test func barsAreFlatInSilenceAndStayInBounds() {
        #expect(PillLayout.barHeights(level: 0, time: 3, maximum: 20).allSatisfy { $0 == PillLayout.barWidth })
        for time in stride(from: 0.0, to: 5, by: 0.1) {
            for heights in [PillLayout.barHeights(level: 2, time: time, maximum: 20),
                            PillLayout.workingHeights(time: time, maximum: 20)] {
                #expect(heights.count == PillLayout.barCount)
                #expect(heights.allSatisfy { $0 >= PillLayout.barWidth && $0 <= 20 })
            }
        }
    }

    @Test func theLightFollowsTheVoiceAndNeverGoesOutWhileListening() {
        #expect(PillLayout.brightness(level: 0) > 0.3)
        #expect(PillLayout.brightness(level: 0.8) > PillLayout.brightness(level: 0.2))
        #expect(PillLayout.brightness(level: 9) <= 1)
        #expect(everyDisplay.allSatisfy { (0...1).contains(PillLayout.brightness(for: $0)) })
        #expect(PillLayout.brightness(for: .hidden) == 0)
    }

    @Test func theBirdFillsItsSquare() {
        let bounds = BirdMark.path(in: CGRect(x: 10, y: 10, width: 200, height: 200)).boundingBoxOfPath
        #expect(CGRect(x: 10, y: 10, width: 200, height: 200).contains(bounds))
        #expect(max(bounds.width, bounds.height) > 180)
    }

    @Test func onlyTakesClicksWhenThereIsSomethingToClick() {
        #expect(!PillLayout.takesClicks(.listening))
        #expect(PillLayout.takesClicks(.handsFree(nearlyOutOfTime: true)))
        #expect(PillLayout.takesClicks(.notInserted(text: "text")))
    }

    @Test func onlyHandsFreeIsCalledHandsFree() {
        for display in [PillDisplay.listening, .listeningWithCancel, .passwordField, .noSound(microphone: "Desk")] {
            #expect(PillLayout.announcement(for: display)?.contains("Hands-free") == false)
        }
    }

    @Test func neverReadsDictatedTextAloud() {
        #expect(PillLayout.announcement(for: .notInserted(text: "secret"))?.contains("secret") == false)
    }
}
