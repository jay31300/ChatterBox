import AppKit
import Foundation

/// Reads and fills text fields in our own windows, such as the practice box. Accessibility calls to
/// our own process could run interface code on the wrong thread, so these go straight to AppKit.
@MainActor
enum OwnWindow {
    nonisolated static func isOurs(_ processID: pid_t) -> Bool { processID == getpid() }

    static func readFocus() -> FocusReading? {
        guard let window = NSApplication.shared.keyWindow else { return nil }
        guard let view = textView else {
            // Something other than text has the focus.
            return FocusReading(elementID: identity(window), role: "AXWindow")
        }
        let selection = view.selectedRange()
        // One text view is shared by every simple field in a window, so name the field it serves.
        var field: AnyObject = view
        if view.isFieldEditor, let owner = view.delegate { field = owner }
        return FocusReading(
            elementID: identity(field),
            role: view.isFieldEditor ? "AXTextField" : "AXTextArea",
            subrole: view.delegate is NSSecureTextField ? "AXSecureTextField" : nil,
            canSetSelectedText: view.isEditable,
            position: TextPosition(
                characters: (view.string as NSString).length, caret: selection.location + selection.length,
                selected: selection.length))
    }

    static func textBeforeCaret(matches text: String) -> Bool? {
        guard let view = textView else { return nil }
        let selection = view.selectedRange()
        let caret = selection.location + selection.length
        let length = (text as NSString).length
        guard caret >= length else { return false }
        return (view.string as NSString).substring(with: NSRange(location: caret - length, length: length)) == text
    }

    static func textAroundSelection(skipping: Int) -> CursorText? {
        guard let view = textView else { return nil }
        let text = view.string as NSString
        let selection = view.selectedRange()
        guard let ranges = CursorFitPlan.ranges(
            selectionStart: selection.location, selectionLength: selection.length,
            characters: text.length, skipping: skipping) else { return nil }
        return CursorText(
            before: text.substring(with: NSRange(ranges.before)),
            after: ranges.after.map { text.substring(with: NSRange($0)) })
    }

    static func insert(_ text: String) -> Bool {
        guard let view = textView, view.isEditable, !(view.delegate is NSSecureTextField) else { return false }
        view.insertText(text, replacementRange: view.selectedRange())
        return true
    }

    /// Does what the Edit menu would, which a menu bar app may not have.
    static func perform(command character: String) -> Bool {
        let action = character.uppercased() == "Z" ? Selector(("undo:")) : #selector(NSText.paste(_:))
        return NSApplication.shared.sendAction(action, to: nil, from: nil)
    }

    private static var textView: NSTextView? { NSApplication.shared.keyWindow?.firstResponder as? NSTextView }

    private static func identity(_ object: AnyObject) -> String {
        "\(getpid())-\(UInt(bitPattern: ObjectIdentifier(object)))"
    }
}
