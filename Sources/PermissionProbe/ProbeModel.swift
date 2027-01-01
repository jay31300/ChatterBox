import AppKit
import MockingJayMac
import Foundation
import Observation

@MainActor @Observable
final class ProbeModel {
    struct Status: Equatable {
        var microphone = PermissionGrant.notAsked
        var inputMonitoring = PermissionGrant.notAsked
        var coreGraphicsCanListen = false
        var control = SystemControlState.none
        var secureInput = false
        var globe = "Checking"
        var canRestoreGlobe = false
    }

    private(set) var status = Status()
    private(set) var results = ProbeResults.load()
    /// The latest thing seen from each source, for the live panel.
    private(set) var latest: [KeySource: String] = [:]
    private(set) var listenTapRunning = false
    private(set) var activeTapRunning = false
    private(set) var countdown: Int?
    private(set) var isInserting = false
    private(set) var isTestingMicrophone = false
    private(set) var notice: String?
    private(set) var shortcutProblem: String?
    private(set) var chosenMethods = Set(InsertionMethod.allCases)

    @ObservationIgnored private let globe = GlobeKeySetting()
    @ObservationIgnored private let listener = KeyListener(mode: .listenOnly)
    @ObservationIgnored private let activeListener = KeyListener(mode: .activePassThrough)
    @ObservationIgnored private let inserter = PasteInserter(context: AppContext())
    @ObservationIgnored private let microphone = MicrophoneCapture()
    @ObservationIgnored private var hotKeys: HotKeys?
    @ObservationIgnored private var hasStarted = false

    var isBusy: Bool { countdown != nil || isInserting }

    // MARK: Life cycle

    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        inserter.timing.longestWaitForRead = .seconds(3)

        let hotKeys = HotKeys { [weak self] shortcut in
            self?.saw(shortcut == .pasteLastAgain ? .pasteShortcut : .swapShortcut, "received")
        }
        self.hotKeys = hotKeys
        let failed = HotKeys.Shortcut.allCases.filter { !hotKeys.register($0) }
        if !failed.isEmpty { shortcutProblem = "Another app already uses one of the two shortcuts below." }

        listener.start()
        activeListener.start()
        follow(listener, isActive: false)
        follow(activeListener, isActive: true)
        Task {
            while !Task.isCancelled {
                refresh()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    /// An active tap must never outlive the app's permission or the app itself.
    func stop() {
        listener.stop()
        activeListener.stop()
        hotKeys?.unregisterAll()
    }

    func refresh() {
        let globeText = switch globe.read() {
        case .action(.doNothing): "Do Nothing"
        case .action(.changeInputSource): "Change Input Source"
        case .action(.showEmoji): "Show Emoji & Symbols"
        case .action(.startDictation): "Start Dictation"
        case .systemDefault: "Not set, so macOS uses its own default"
        case .unknown(let value): "Unknown value \(value)"
        }
        let now = Status(
            microphone: Permissions.microphone(), inputMonitoring: Permissions.inputMonitoring(),
            coreGraphicsCanListen: Permissions.canListenAccordingToCoreGraphics(),
            control: Permissions.systemControl(), secureInput: SecureInput.isOn,
            globe: globeText, canRestoreGlobe: globe.canRestore)
        if now != status { status = now }
    }

    // MARK: Keys

    private func follow(_ listener: KeyListener, isActive: Bool) {
        Task { [weak self] in
            for await event in listener.events { self?.handle(event, isActive: isActive) }
        }
    }

    private func handle(_ event: MacKeyEvent, isActive: Bool) {
        switch event.kind {
        case .down(let key, let hardwareAgrees):
            saw(source(key, isActive), "pressed", hardwareAgreed: hardwareAgrees)
        case .up(let key, let recovered):
            saw(source(key, isActive), recovered ? "release was missed, then recovered" : "released")
        case .listening(let isRunning):
            if isActive { activeTapRunning = isRunning } else { listenTapRunning = isRunning }
        case .otherKeyDown, .escape:
            break
        }
    }

    private func source(_ key: DictationKey, _ isActive: Bool) -> KeySource {
        switch key {
        case .fn: isActive ? .activeFn : .listenOnlyFn
        case .rightOption: isActive ? .activeOption : .listenOnlyOption
        }
    }

    private func saw(_ source: KeySource, _ what: String, hardwareAgreed: Bool? = nil) {
        let time = Date.now.formatted(date: .omitted, time: .standard)
        latest[source] = "\(what) at \(time)\(NSApp.isActive ? " in this window" : "")"
        results.record(source, setup: .current(), inThisWindow: NSApp.isActive, hardwareAgreed: hardwareAgreed)
        results.save()
    }

    func restartListeners() {
        listener.restart()
        activeListener.restart()
    }

    // MARK: Permissions

    func askForMicrophone() {
        Task {
            if await !Permissions.requestMicrophone() { Permissions.open(.microphone) }
            refresh()
        }
    }

    func askForInputMonitoring() {
        Permissions.requestInputMonitoring()
        Permissions.open(.inputMonitoring)
    }

    func askForControl() {
        Permissions.requestSystemControl()
        Permissions.open(.systemControl)
    }

    func setGlobeToDoNothing() {
        notice = globe.setToDoNothing()
            ? "Globe key set to Do Nothing. You may need to log out and back in before it applies."
            : "The Globe key setting could not be changed. Use the Keyboard button instead."
        refresh()
    }

    func restoreGlobe() {
        notice = globe.restore() ? "Your earlier Globe key setting is back." : "There was nothing to put back."
        refresh()
    }

    // MARK: Insertion

    func choose(_ method: InsertionMethod, _ isOn: Bool) {
        if isOn {
            chosenMethods.insert(method)
        } else {
            chosenMethods.remove(method)
        }
    }

    func runInsertionTests() {
        guard !isBusy, !chosenMethods.isEmpty else { return }
        notice = nil
        let methods = InsertionMethod.allCases.filter(chosenMethods.contains)
        countdown = 5
        Task {
            for second in stride(from: 5, to: 0, by: -1) {
                countdown = second
                try? await Task.sleep(for: .seconds(1))
            }
            countdown = nil
            isInserting = true
            await insert(methods)
            isInserting = false
            NSSound.beep()
        }
    }

    private func insert(_ methods: [InsertionMethod]) async {
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
            notice = "Switch to another app during the countdown, then click in a text box."
            return
        }
        let bundleID = app.bundleIdentifier ?? "unknown"
        for method in methods {
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier else {
                notice = "Stopped because you changed app."
                return
            }
            let report = await inserter.diagnose(method, text: "MockingJay test: \(method.title). ")
            results.insertions.append(InsertionResult(
                setup: .current(), appName: app.localizedName ?? bundleID, bundleID: bundleID,
                mayControlApp: Permissions.canControl(bundleID: bundleID), method: method, outcome: report.summary))
            results.save()
            try? await Task.sleep(for: .milliseconds(700))
        }
        notice = "Finished. Come back here and say which test lines you can see."
    }

    func answer(_ id: UUID, _ seen: InsertionResult.Seen) {
        guard let index = results.insertions.firstIndex(where: { $0.id == id }) else { return }
        results.insertions[index].seen = seen
        results.save()
    }

    // MARK: Microphone

    /// Listens for three seconds and keeps only the loudest level, never the audio.
    func testMicrophone() {
        guard !isTestingMicrophone else { return }
        isTestingMicrophone = true
        Task {
            results.microphone = await measureMicrophone()
            results.save()
            isTestingMicrophone = false
        }
    }

    private func measureMicrophone() async -> MicrophoneResult {
        let pressed = ContinuousClock.now
        do {
            let stream = try await microphone.start()
            let device = await microphone.deviceName()
            let capture = microphone
            let timeout = Task {
                try? await Task.sleep(for: .seconds(3))
                await capture.stop()
            }
            defer { timeout.cancel() }
            var first: Int?
            var loudest: Float = 0
            for try await chunk in stream {
                if first == nil { first = Int((ContinuousClock.now - pressed) / .milliseconds(1)) }
                for sample in chunk.samples { loudest = max(loudest, abs(sample)) }
            }
            return MicrophoneResult(device: device, firstSoundMilliseconds: first, heardSound: loudest > 0.01)
        } catch MicrophoneError.permissionMissing {
            return MicrophoneResult(device: "", heardSound: false, problem: "Allow the microphone first.")
        } catch MicrophoneError.noMicrophone {
            return MicrophoneResult(device: "", heardSound: false, problem: "No microphone was found.")
        } catch {
            return MicrophoneResult(device: "", heardSound: false, problem: "The microphone failed: \(error)")
        }
    }

    // MARK: Report

    func copyReport() {
        refresh()
        // An ordinary copy, so that it can also be pasted on the user's other devices.
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ProbeReport.markdown(results: results, facts: facts), forType: .string)
        notice = "Report copied. Paste it into the chat."
    }

    func clearResults() {
        results = ProbeResults()
        results.save()
        latest = [:]
        notice = "Results cleared."
    }

    var macDescription: String { "macOS \(ProcessInfo.processInfo.operatingSystemVersionString)" }

    private var facts: [(String, String)] {
        [
            ("Mac", macDescription),
            ("Model", Self.hardwareModel()),
            ("Permissions now", PermissionSetup.current().title),
            ("Microphone", status.microphone.title),
            ("Core Graphics says listening is allowed", status.coreGraphicsCanListen ? "Yes" : "No"),
            ("Listen-only tap running", listenTapRunning ? "Yes" : "No"),
            ("Active tap running", activeTapRunning ? "Yes" : "No"),
            ("Secure Input", status.secureInput ? "On" : "Off"),
            ("Globe key", status.globe),
        ]
    }

    private static func hardwareModel() -> String {
        var size = 0
        guard sysctlbyname("hw.model", nil, &size, nil, 0) == 0, size > 0 else { return "Unknown" }
        var bytes = [UInt8](repeating: 0, count: size)
        guard sysctlbyname("hw.model", &bytes, &size, nil, 0) == 0 else { return "Unknown" }
        return String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
    }
}

extension PermissionGrant {
    var title: String {
        switch self {
        case .notAsked: "Not asked yet"
        case .denied: "Off"
        case .granted: "On"
        }
    }
}

extension SystemControlState {
    var title: String {
        switch self {
        case .none: "Off"
        case .chosenAppsOnly: "On for chosen apps only"
        case .full: "On for everything"
        }
    }
}
