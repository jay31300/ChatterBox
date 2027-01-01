import MockingJayCore
import Foundation

/// What we learn about the focused element. Never includes its text.
struct FocusReading: Sendable, Equatable {
    /// See `FieldIdentity`.
    var elementID: String
    var role: String?
    var subrole: String?
    var isWebContent = false
    var canSetSelectedText = false
    var position: TextPosition?
}

/// How much text a field holds and where the caret is. Used to tell whether an insertion landed.
struct TextPosition: Sendable, Equatable {
    var characters: Int?
    var caret: Int?
    var selected: Int?

    /// Either a truly empty field or an editor that says "empty" whatever it holds.
    var isBlank: Bool { (characters ?? 0) == 0 && (caret ?? 0) == 0 && (selected ?? 0) == 0 }
}

/// Recognises a field again. Chromium and Electron rebuild their elements while a page is in use,
/// so a web field also carries a description, which matches when only the element was replaced.
enum FieldIdentity {
    private static let separator: Character = "/"

    /// The description is hashed, so the result says nothing about the page it came from.
    static func make(
        processID: Int32, elementHash: UInt, isWebContent: Bool, role: String?, domIdentifier: String?, frame: CGRect?
    ) -> String {
        let element = "\(processID)-\(elementHash)"
        // Ordinary Mac fields keep their element, so for them a new one really is another field.
        guard isWebContent, let role, let frame else { return element }
        var hasher = Hasher()
        hasher.combine(role)
        hasher.combine(domIdentifier ?? "")
        for side in [frame.minX, frame.minY, frame.width, frame.height] { hasher.combine(side.rounded()) }
        return "\(element)\(separator)\(hasher.finalize())"
    }

    static func isSame(_ first: String?, _ second: String?) -> Bool {
        guard let first, let second else { return first == second }
        let (one, two) = (parts(first), parts(second))
        if one.element == two.element { return true }
        guard let description = one.description else { return false }
        return description == two.description
    }

    /// True only when both are known. Many apps cannot name their fields, which is not a change.
    static func isKnownToDiffer(_ first: String?, _ second: String?) -> Bool {
        first != nil && second != nil && !isSame(first, second)
    }

    /// The part that needs only one question to check.
    static func element(of identity: String) -> String { parts(identity).element }

    private static func parts(_ identity: String) -> (element: String, description: String?) {
        let pieces = identity.split(separator: separator, maxSplits: 1).map(String.init)
        return (pieces.first ?? identity, pieces.count > 1 ? pieces[1] : nil)
    }
}

/// Decides when a paste has landed. A read of the clipboard is not enough by itself, because
/// clipboard managers read it too.
struct PasteWatch: Sendable {
    enum Verdict: Sendable, Equatable {
        case wait
        /// The text was read and the field changed.
        case landed
        /// The text was read, in an app that will not say what its field holds.
        case likely
        /// Not read, or read while a field we can see stayed as it was.
        case unproven
    }

    let before: TextPosition?
    var longestWaitForRead = Duration.seconds(8)
    var longestWaitForChange = Duration.seconds(2)
    /// How long an apparently empty field gets to show the text before we stop believing it.
    var longestWaitForBlankField = Duration.milliseconds(400)

    func judge(current: TextPosition?, sinceSent: Duration, sinceRead: Duration?) -> Verdict {
        guard let sinceRead else { return sinceSent >= longestWaitForRead ? .unproven : .wait }
        guard let before else { return .likely }
        if let current, current != before { return .landed }
        if before.isBlank || current == nil {
            return sinceRead >= longestWaitForBlankField ? .likely : .wait
        }
        return sinceRead >= longestWaitForChange ? .unproven : .wait
    }
}
