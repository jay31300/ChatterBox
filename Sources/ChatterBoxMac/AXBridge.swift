import ApplicationServices
import Foundation

/// What we learn about the focused element. Never includes its text.
struct FocusReading: Sendable, Equatable {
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
}

/// Accessibility calls wait for the other app to answer, so they all run on this queue with short
/// limits and never on the main thread.
enum AXBridge {
    enum PressResult: Sendable, Equatable {
        case pressed, noSuchItem, failed(Int32)
    }

    enum SetResult: Sendable, Equatable {
        case accepted, notSupported, failed(Int32)
    }

    private static let queue = DispatchQueue(label: "chatterbox.accessibility", qos: .userInteractive)
    private static let readLimit: Float = 0.15

    private static func run<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: work()) }
        }
    }

    // MARK: Reading

    static func readFocus(processID: pid_t) async -> FocusReading? {
        await run {
            guard let element = focusedElement(processID) else { return nil }
            var settable = DarwinBoolean(false)
            let status = AXUIElementIsAttributeSettable(element, kAXSelectedTextAttribute as CFString, &settable)
            return FocusReading(
                // Equal elements have equal hashes, so this identifies the field without naming it.
                elementID: "\(processID)-\(CFHash(element))",
                role: string(element, kAXRoleAttribute),
                subrole: string(element, kAXSubroleAttribute),
                isWebContent: attributeNames(element).contains("AXDOMIdentifier"),
                canSetSelectedText: status == .success && settable.boolValue,
                position: position(element))
        }
    }

    /// Whether the text just before the caret is exactly `text`. Nil when it cannot be read.
    static func textBeforeCaret(processID: pid_t, matches text: String) async -> Bool? {
        await run {
            let length = text.utf16.count
            guard let element = focusedElement(processID), let caret = position(element)?.caret else { return nil }
            guard caret >= length else { return false }
            var range = CFRange(location: caret - length, length: length)
            guard let parameter = AXValueCreate(.cfRange, &range) else { return nil }
            var value: CFTypeRef?
            let status = AXUIElementCopyParameterizedAttributeValue(
                element, kAXStringForRangeParameterizedAttribute as CFString, parameter, &value)
            guard status == .success, let found = value as? String else { return nil }
            return found == text
        }
    }

    // MARK: Acting

    /// Replaces the selection, or inserts at the caret, without the clipboard.
    static func insert(_ text: String, processID: pid_t) async -> SetResult {
        await run {
            guard let element = focusedElement(processID) else { return .notSupported }
            // Web pages often accept this call and then ignore it, so do not trust them with it.
            guard !attributeNames(element).contains("AXDOMIdentifier") else { return .notSupported }
            var settable = DarwinBoolean(false)
            guard AXUIElementIsAttributeSettable(
                element, kAXSelectedTextAttribute as CFString, &settable) == .success, settable.boolValue
            else { return .notSupported }
            AXUIElementSetMessagingTimeout(element, 1)
            let status = AXUIElementSetAttributeValue(element, kAXSelectedTextAttribute as CFString, text as CFString)
            // A timeout may still have worked. Calling it a failure could lead to a second insertion.
            return status == .success || status == .cannotComplete ? .accepted : .failed(status.rawValue)
        }
    }

    /// Presses the menu item whose shortcut is Command plus `character`, whatever its language.
    static func pressMenuItem(command character: String, processID: pid_t) async -> PressResult {
        await run {
            let app = AXUIElementCreateApplication(processID)
            AXUIElementSetMessagingTimeout(app, 0.5)
            guard let bar = element(app, kAXMenuBarAttribute) else { return .noSuchItem }
            for title in children(bar) {
                for menu in children(title) {
                    for item in children(menu) {
                        guard string(item, kAXMenuItemCmdCharAttribute)?.uppercased() == character.uppercased(),
                              // Zero means Command alone.
                              integer(item, kAXMenuItemCmdModifiersAttribute) == 0 else { continue }
                        AXUIElementSetMessagingTimeout(item, 2)
                        let status = AXUIElementPerformAction(item, kAXPressAction as CFString)
                        return status == .success || status == .cannotComplete ? .pressed : .failed(status.rawValue)
                    }
                }
            }
            return .noSuchItem
        }
    }

    /// Electron apps hide their text fields until asked. This is the switch Electron documents.
    static func exposeElectronFields(processID: pid_t, bundleURL: URL) {
        queue.async {
            let framework = bundleURL.appending(path: "Contents/Frameworks/Electron Framework.framework")
            guard FileManager.default.fileExists(atPath: framework.path) else { return }
            let app = AXUIElementCreateApplication(processID)
            AXUIElementSetMessagingTimeout(app, readLimit)
            AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        }
    }

    // MARK: Helpers, all on the queue

    private static func focusedElement(_ processID: pid_t) -> AXUIElement? {
        let app = AXUIElementCreateApplication(processID)
        AXUIElementSetMessagingTimeout(app, readLimit)
        guard let focused = element(app, kAXFocusedUIElementAttribute) else { return nil }
        AXUIElementSetMessagingTimeout(focused, readLimit)
        return focused
    }

    private static func position(_ element: AXUIElement) -> TextPosition? {
        let characters = integer(element, kAXNumberOfCharactersAttribute)
        var range: CFRange?
        if let value = copy(element, kAXSelectedTextRangeAttribute), CFGetTypeID(value) == AXValueGetTypeID() {
            var found = CFRange()
            // Safe: the type was checked on the line above, and Swift cannot test CF types itself.
            if AXValueGetValue(value as! AXValue, .cfRange, &found) { range = found }
        }
        if characters == nil, range == nil { return nil }
        return TextPosition(
            characters: characters, caret: range.map { $0.location + $0.length }, selected: range?.length)
    }

    private static func copy(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value
    }

    private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        copy(element, attribute) as? String
    }

    private static func integer(_ element: AXUIElement, _ attribute: String) -> Int? {
        (copy(element, attribute) as? NSNumber)?.intValue
    }

    private static func element(_ parent: AXUIElement, _ attribute: String) -> AXUIElement? {
        guard let value = copy(parent, attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        // Safe for the same reason as above.
        return (value as! AXUIElement)
    }

    private static func children(_ parent: AXUIElement) -> [AXUIElement] {
        copy(parent, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }

    private static func attributeNames(_ element: AXUIElement) -> [String] {
        var names: CFArray?
        guard AXUIElementCopyAttributeNames(element, &names) == .success else { return [] }
        return names as? [String] ?? []
    }
}
