import MockingJayMac
import Foundation

/// The permissions in force when something was tried. Results are only comparable within one of these.
struct PermissionSetup: Codable, Hashable {
    var control: SystemControlState
    var inputMonitoring: PermissionGrant

    @MainActor
    static func current() -> PermissionSetup {
        PermissionSetup(control: Permissions.systemControl(), inputMonitoring: Permissions.inputMonitoring())
    }

    var title: String {
        let given = switch control {
        case .none: "no system control"
        case .chosenAppsOnly: "chosen apps only"
        case .full: "full system control"
        }
        return "\(given), Input Monitoring \(inputMonitoring == .granted ? "on" : "off")"
    }
}

enum KeySource: String, Codable, CaseIterable {
    case listenOnlyFn, listenOnlyOption, activeFn, activeOption, pasteShortcut, swapShortcut

    var title: String {
        switch self {
        case .listenOnlyFn: "Fn, listening only"
        case .listenOnlyOption: "Right Option, listening only"
        case .activeFn: "Fn, active tap"
        case .activeOption: "Right Option, active tap"
        case .pasteShortcut: "Cmd+Ctrl+V shortcut"
        case .swapShortcut: "Option+Z shortcut"
        }
    }
}

struct KeyResult: Codable {
    var setup: PermissionSetup
    /// The result that matters. Keys pressed in this window can work without any permission.
    var seenInOtherApps: Set<KeySource> = []
    var seenInThisWindow: Set<KeySource> = []
    /// Whether macOS agreed that the key was physically down, which is how lost releases are caught.
    var hardwareAgreed: Bool?

    func describe(_ source: KeySource) -> String {
        if seenInOtherApps.contains(source) { return "Yes" }
        return seenInThisWindow.contains(source) ? "Only in the probe window" : "Not seen"
    }
}

struct InsertionResult: Codable, Identifiable {
    enum Seen: String, Codable, CaseIterable {
        case notAnswered = "Not answered", yes = "Yes", no = "No"
    }

    var id = UUID()
    var setup: PermissionSetup
    var appName: String
    var bundleID: String
    /// Whether macOS says this particular app may be controlled.
    var mayControlApp: Bool
    var method: InsertionMethod
    var outcome: String
    var seen = Seen.notAnswered
}

struct MicrophoneResult: Codable {
    var device: String
    var firstSoundMilliseconds: Int?
    var heardSound: Bool
    var problem: String?

    var summary: String {
        if let problem { return problem }
        guard let firstSoundMilliseconds else { return "\(device): no audio arrived." }
        let heard = heardSound ? "It heard sound." : "It heard only silence."
        return "\(device): first audio after \(firstSoundMilliseconds) ms. \(heard)"
    }
}

struct ProbeResults: Codable {
    var keys: [KeyResult] = []
    var insertions: [InsertionResult] = []
    var microphone: MicrophoneResult?

    private static let storageKey = "probeResults"

    // Kept between launches, because changing some permissions makes macOS restart the app.
    static func load() -> ProbeResults {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode(ProbeResults.self, from: data) else { return ProbeResults() }
        return saved
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.storageKey)
    }

    mutating func record(
        _ source: KeySource, setup: PermissionSetup, inThisWindow: Bool, hardwareAgreed: Bool? = nil
    ) {
        let index: Int
        if let found = keys.firstIndex(where: { $0.setup == setup }) {
            index = found
        } else {
            keys.append(KeyResult(setup: setup))
            index = keys.count - 1
        }
        if inThisWindow {
            keys[index].seenInThisWindow.insert(source)
        } else {
            keys[index].seenInOtherApps.insert(source)
        }
        if let hardwareAgreed { keys[index].hardwareAgreed = hardwareAgreed }
    }
}

/// Builds the text behind "Copy report". Holds app names and results only: no typed text, no
/// clipboard contents, no user name and no window titles.
enum ProbeReport {
    static func markdown(results: ProbeResults, facts: [(String, String)]) -> String {
        var lines = ["# MockingJay permission probe", ""]
        lines += table(["Fact", "Value"], facts.map { [$0.0, $0.1] })

        lines += ["", "## Keys", "", "“Yes” means the key was seen while another app was in front.", ""]
        if results.keys.isEmpty {
            lines.append("No keys recorded.")
        } else {
            lines += table(
                ["Permissions"] + KeySource.allCases.map(\.title) + ["Physical key check"],
                results.keys.map { key in
                    [key.setup.title] + KeySource.allCases.map(key.describe)
                        + [key.hardwareAgreed.map { $0 ? "Works" : "Does not work" } ?? "Not tested"]
                })
        }

        lines += ["", "## Insertion", ""]
        if results.insertions.isEmpty {
            lines.append("No insertion tests recorded.")
        } else {
            lines += table(
                ["App", "Bundle ID", "Permissions", "App may be controlled", "Method", "Result", "Text appeared"],
                results.insertions.map {
                    [$0.appName, $0.bundleID, $0.setup.title, $0.mayControlApp ? "Yes" : "No",
                     $0.method.title, $0.outcome, $0.seen.rawValue]
                })
        }

        lines += ["", "## Microphone", "", results.microphone?.summary ?? "Not tested.", ""]
        return lines.joined(separator: "\n")
    }

    private static func table(_ headings: [String], _ rows: [[String]]) -> [String] {
        func line(_ cells: [String]) -> String {
            "| " + cells.map { $0.replacingOccurrences(of: "|", with: "/") }.joined(separator: " | ") + " |"
        }
        return [line(headings), line(headings.map { _ in "---" })] + rows.map(line)
    }
}

extension InsertionMethod {
    var title: String {
        switch self {
        case .paste: "Paste with Cmd+V"
        case .accessibility: "Direct insertion"
        case .pasteMenuItem: "Edit > Paste menu"
        case .typedUnicode: "Typed characters"
        }
    }

    var explanation: String {
        switch self {
        case .paste: "Puts a test line on the clipboard and presses Cmd+V for you, then puts your clipboard back."
        case .accessibility: "Asks the app to put the test line at the cursor, without using the clipboard."
        case .pasteMenuItem: "Puts a test line on the clipboard and chooses Paste from the app’s own Edit menu."
        case .typedUnicode: "Types the test line as if it came from a keyboard."
        }
    }
}

extension InsertionReport {
    /// One plain phrase for the results table.
    var summary: String {
        guard wasSent else {
            return switch problem {
            case .noAppInFront: "Not sent: no app was in front"
            case .secureField: "Not sent: this is a password box"
            case .focusChanged: "Not sent: you changed app"
            case .noMenuItem: "Not sent: no Paste menu item was found"
            case .notSupportedHere: "Not sent: this field does not accept it"
            case .clipboardBusy: "Not sent: the clipboard could not be used"
            case .cannotPost: "Not sent: the key press could not be made"
            case .accessibilityError: "Not sent: macOS refused access to the app"
            case nil: "Not sent"
            }
        }
        var parts: [String] = []
        if method == .paste || method == .pasteMenuItem {
            parts.append(readAfterMilliseconds.map { "read by an app after \($0) ms" } ?? "never read")
            if readAfterMilliseconds != nil {
                parts.append(clipboardRestored == true ? "clipboard restored" : "clipboard not restored")
            }
        }
        switch fieldChanged {
        case true?: parts.append("the field changed")
        case false?: parts.append("the field did not change")
        case nil: parts.append("the field could not be checked")
        }
        if problem == .focusChanged { parts.append("stopped because you changed app") }
        return "Sent: " + parts.joined(separator: ", ")
    }
}
