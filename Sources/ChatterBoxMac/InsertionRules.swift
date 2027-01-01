import ChatterBoxCore
import Foundation

public enum InsertionMethod: String, Sendable, Codable, CaseIterable {
    /// Clipboard, then Cmd+V. Needs full system control.
    case paste
    /// Key presses that carry the text itself. Needs full system control, leaves the clipboard alone.
    case typedUnicode
    /// Clipboard, then the app's own Edit > Paste. Works when only chosen apps are allowed.
    case pasteMenuItem
    /// Sets the selected text directly. Works in ordinary Mac text fields, not in web pages.
    case accessibility

    var usesClipboard: Bool { self == .paste || self == .pasteMenuItem }
}

/// Apps that need something other than an ordinary paste. The user's choices win.
public struct InsertionOverrides: Sendable, Equatable, Codable {
    /// Empty until the permission probe shows that an app needs an entry. A guess here could
    /// break an app that pastes perfectly well.
    public static let builtIn: [String: InsertionMethod] = [:]

    public var user: [String: InsertionMethod]

    public init(user: [String: InsertionMethod] = [:]) { self.user = user }

    public func method(for bundleID: String, control: SystemControlState) -> InsertionMethod {
        let chosen = user[bundleID] ?? Self.builtIn[bundleID]
        guard control == .chosenAppsOnly else { return chosen ?? .paste }
        // Posted key presses are dropped in this state, so only these two can work.
        return chosen == .pasteMenuItem ? .pasteMenuItem : .accessibility
    }
}

enum InsertionGuard {
    /// Why text must not go in, or nil if it is safe. `current` was read just before inserting.
    static func refusal(expected: InsertionTarget, current: InsertionTarget?) -> InsertionRefusal? {
        guard let current else { return .focusChanged }
        if current.isSecureField { return .secureField }
        if current.processID != expected.processID || current.bundleID != expected.bundleID { return .focusChanged }
        if FieldIdentity.isKnownToDiffer(expected.elementID, current.elementID) { return .focusChanged }
        return current.hasTextField ? nil : .noTextField
    }

    /// The last check before text goes in, when the app in front is already known to be right.
    static func refusal(
        target: InsertionTarget, focus: FocusReading?, secureInputOn: Bool
    ) -> InsertionRefusal? {
        if FieldRules.isSecure(
            subrole: focus?.subrole, fieldWasRead: focus != nil, secureInputOn: secureInputOn,
            category: target.category) { return .secureField }
        return FieldIdentity.isKnownToDiffer(target.elementID, focus?.elementID) ? .focusChanged : nil
    }
}

/// Decides what the focused element is from what Accessibility says about it.
enum FieldRules {
    private static let textRoles: Set<String> = ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"]

    /// Things that hold focus but never accept text. Anything unfamiliar counts as a possible text
    /// field, because web editors report all sorts of roles.
    private static let otherRoles: Set<String> = [
        "AXButton", "AXMenuButton", "AXPopUpButton", "AXRadioButton", "AXCheckBox", "AXSlider", "AXImage",
        "AXOutline", "AXTable", "AXList", "AXBrowser", "AXRow", "AXCell", "AXMenuBar", "AXMenuBarItem", "AXMenu",
        "AXMenuItem", "AXScrollBar", "AXTabGroup", "AXToolbar", "AXWindow", "AXLink",
    ]

    static func acceptsText(role: String?, canSetSelectedText: Bool, bundleID: String) -> Bool {
        if canSetSelectedText { return true }
        // Finder always has something focused, and a paste there would try to paste files.
        if bundleID == "com.apple.finder" { return role.map(textRoles.contains) ?? false }
        guard let role else { return true }
        return !otherRoles.contains(role)
    }

    /// When the field cannot be read, Secure Input is the only hint of a password box. Terminals
    /// often leave Secure Input on, so there it means nothing.
    static func isSecure(subrole: String?, fieldWasRead: Bool, secureInputOn: Bool, category: AppCategory) -> Bool {
        if subrole == "AXSecureTextField" { return true }
        return !fieldWasRead && secureInputOn && category != .terminal
    }
}

enum TypedText {
    /// Some apps cut off anything longer in one key press.
    static let maximumUnits = 20

    /// Line breaks become spaces. Typed, they would run a command in a terminal or send a chat
    /// message before it was finished.
    static func pieces(of text: String) -> [String] {
        let flat = text.split(whereSeparator: \.isNewline).joined(separator: " ")
        var pieces: [String] = []
        var piece = ""
        // By scalar, so that no character outside the basic range is ever cut in half.
        for scalar in flat.unicodeScalars {
            let size = scalar.value > 0xFFFF ? 2 : 1
            if scalar == "\t" {
                if !piece.isEmpty { pieces.append(piece) }
                pieces.append("\t")
                piece = ""
                continue
            }
            if piece.utf16.count + size > maximumUnits {
                pieces.append(piece)
                piece = ""
            }
            piece.unicodeScalars.append(scalar)
        }
        if !piece.isEmpty { pieces.append(piece) }
        return pieces
    }
}
