import ApplicationServices
import MockingJayCore
import Foundation
import Synchronization

/// Accessibility calls wait for the other app to answer, so they all run on this queue with short
/// limits and never on the main thread. Our own windows go through `OwnWindow` instead.
enum AXBridge {
    enum PressResult: Sendable, Equatable {
        case pressed, noSuchItem, failed(Int32)
        /// The last check before pressing said no. Nothing was pressed.
        case stoppedByCheck
    }

    enum SetResult: Sendable, Equatable {
        case accepted, notSupported, failed(Int32)
    }

    private static let queue = DispatchQueue(label: "mockingjay.accessibility", qos: .userInteractive)
    private static let readLimit: Float = 0.15

    private static func run<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: work()) }
        }
    }

    /// Gives up after `limit` seconds even when the queue itself is held up by a slow app.
    private static func run<T: Sendable>(
        within limit: Double, _ work: @escaping @Sendable (ContinuousClock.Instant) -> T?
    ) async -> T? {
        let deadline = ContinuousClock.now + .seconds(limit)
        return await withCheckedContinuation { (continuation: CheckedContinuation<T?, Never>) in
            let answer = FirstAnswer(continuation)
            queue.async { answer.give(ContinuousClock.now < deadline ? work(deadline) : nil) }
            DispatchQueue.global(qos: .userInteractive).asyncAfter(deadline: .now() + limit) { answer.give(nil) }
        }
    }

    // MARK: Reading

    static func readFocus(processID: pid_t) async -> FocusReading? {
        if OwnWindow.isOurs(processID) { return await OwnWindow.readFocus() }
        return await run { focus(processID) }
    }

    /// Whether the text just before the caret is exactly `text`. Nil when it cannot be read.
    static func textBeforeCaret(processID: pid_t, matches text: String) async -> Bool? {
        if OwnWindow.isOurs(processID) { return await OwnWindow.textBeforeCaret(matches: text) }
        return await run {
            let length = text.utf16.count
            guard let element = focusedElement(processID), let caret = position(element)?.caret else { return nil }
            guard caret >= length else { return false }
            return string(element, in: caret - length..<caret).map { $0 == text }
        }
    }

    /// The text either side of the selection, or nil if the app has not answered within `limit`
    /// seconds in total. `elementID` guards against the focus moving. The caller must not keep it.
    static func textAroundSelection(
        processID: pid_t, elementID: String?, skipping: Int = 0, limit: Double
    ) async -> CursorText? {
        if OwnWindow.isOurs(processID) { return await OwnWindow.textAroundSelection(skipping: skipping) }
        return await run(within: limit) { deadline in
            // Every question gets only the time that is left.
            func allowed(_ element: AXUIElement) -> Bool {
                let left = (deadline - ContinuousClock.now) / Duration.seconds(1)
                // Zero would mean Apple's default of several seconds.
                guard left > 0.001 else { return false }
                return AXUIElementSetMessagingTimeout(element, Float(left)) == .success
            }
            func text(_ focused: AXUIElement, _ wanted: Range<Int>) -> String? {
                if wanted.isEmpty { return "" }
                guard allowed(focused), let found = string(focused, in: wanted),
                      found.utf16.count == wanted.count else { return nil }
                return found
            }
            let app = AXUIElementCreateApplication(processID)
            guard allowed(app), let focused = element(app, kAXFocusedUIElementAttribute),
                  isElement(elementID, focused, processID),
                  allowed(focused), let selection = selectedRange(focused), allowed(focused),
                  let ranges = CursorFitPlan.ranges(
                    selectionStart: selection.location, selectionLength: selection.length,
                    characters: integer(focused, kAXNumberOfCharactersAttribute), skipping: skipping)
            else { return nil }
            return CursorText(
                before: text(focused, ranges.before), after: ranges.after.flatMap { text(focused, $0) })
        }
    }

    /// What kind of website holds the focused field, or nil if it is not a known one. The address
    /// never leaves this function.
    static func siteCategory(processID: pid_t, limit: Double) async -> AppCategory? {
        guard !OwnWindow.isOurs(processID) else { return nil }
        return await run(within: limit) { deadline in
            func allowed(_ element: AXUIElement) -> Bool {
                let left = (deadline - ContinuousClock.now) / Duration.seconds(1)
                guard left > 0.001 else { return false }
                return AXUIElementSetMessagingTimeout(element, Float(left)) == .success
            }
            let app = AXUIElementCreateApplication(processID)
            guard allowed(app), var current = element(app, kAXFocusedUIElementAttribute),
                  allowed(current), attributeNames(current).contains("AXDOMIdentifier") else { return nil }
            // Pages can hold frames with addresses of their own, so look past any that mean nothing.
            for _ in 0..<100 {
                guard allowed(current) else { return nil }
                if string(current, kAXRoleAttribute) == "AXWebArea",
                   let address = copy(current, kAXURLAttribute) as? URL,
                   let category = AppCategories.category(forSite: address) { return category }
                guard allowed(current), let parent = element(current, kAXParentAttribute) else { return nil }
                current = parent
            }
            return nil
        }
    }

    /// Lets `work` read the focused field, if it is still the one named and is not a password box.
    /// The caller must keep no more of the text than it needs.
    static func readText<T: Sendable>(
        processID: pid_t, elementID: String?,
        _ work: @escaping @Sendable (TextPosition, (Range<Int>) -> String?) -> T?
    ) async -> T? {
        guard !OwnWindow.isOurs(processID), let elementID else { return nil }
        return await run {
            guard let reading = focus(processID), FieldIdentity.isSame(elementID, reading.elementID),
                  reading.subrole != "AXSecureTextField", let position = reading.position,
                  let element = focusedElement(processID) else { return nil }
            return work(position) { $0.isEmpty ? "" : string(element, in: $0) }
        }
    }

    // MARK: Acting

    /// Replaces the selection, or inserts at the caret, without the clipboard.
    static func insert(_ text: String, processID: pid_t) async -> SetResult {
        if OwnWindow.isOurs(processID) { return await OwnWindow.insert(text) ? .accepted : .notSupported }
        return await run {
            guard let element = focusedElement(processID),
                  string(element, kAXSubroleAttribute) != "AXSecureTextField" else { return .notSupported }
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
    /// Finding it can be slow, so `isSafe` is asked about the focused field just before pressing.
    static func pressMenuItem(
        command character: String, processID: pid_t, isSafe: @escaping @Sendable (FocusReading?) -> Bool
    ) async -> PressResult {
        if OwnWindow.isOurs(processID) {
            guard isSafe(await OwnWindow.readFocus()) else { return .stoppedByCheck }
            return await OwnWindow.perform(command: character) ? .pressed : .noSuchItem
        }
        return await run {
            let app = AXUIElementCreateApplication(processID)
            AXUIElementSetMessagingTimeout(app, 0.5)
            guard let bar = element(app, kAXMenuBarAttribute) else { return .noSuchItem }
            for title in children(bar) {
                for menu in children(title) {
                    for item in children(menu) {
                        guard string(item, kAXMenuItemCmdCharAttribute)?.uppercased() == character.uppercased(),
                              // Zero means Command alone.
                              integer(item, kAXMenuItemCmdModifiersAttribute) == 0 else { continue }
                        guard isSafe(focus(processID)) else { return .stoppedByCheck }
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

    private static func focus(_ processID: pid_t) -> FocusReading? {
        guard let element = focusedElement(processID) else { return nil }
        var settable = DarwinBoolean(false)
        let status = AXUIElementIsAttributeSettable(element, kAXSelectedTextAttribute as CFString, &settable)
        let role = string(element, kAXRoleAttribute)
        let isWebContent = attributeNames(element).contains("AXDOMIdentifier")
        return FocusReading(
            elementID: FieldIdentity.make(
                processID: processID, elementHash: UInt(CFHash(element)), isWebContent: isWebContent, role: role,
                domIdentifier: isWebContent ? string(element, "AXDOMIdentifier") : nil,
                frame: isWebContent ? frame(element) : nil),
            role: role,
            subrole: string(element, kAXSubroleAttribute),
            isWebContent: isWebContent,
            canSetSelectedText: status == .success && settable.boolValue,
            position: position(element))
    }

    private static func focusedElement(_ processID: pid_t) -> AXUIElement? {
        let app = AXUIElementCreateApplication(processID)
        AXUIElementSetMessagingTimeout(app, readLimit)
        guard let focused = element(app, kAXFocusedUIElementAttribute) else { return nil }
        AXUIElementSetMessagingTimeout(focused, readLimit)
        return focused
    }

    private static func position(_ element: AXUIElement) -> TextPosition? {
        let characters = integer(element, kAXNumberOfCharactersAttribute)
        let range = selectedRange(element)
        if characters == nil, range == nil { return nil }
        return TextPosition(
            characters: characters, caret: range.map { $0.location + $0.length }, selected: range?.length)
    }

    /// Equal elements have equal hashes, so this identifies the field without naming it.
    private static func elementName(_ element: AXUIElement, _ processID: pid_t) -> String {
        FieldIdentity.make(
            processID: processID, elementHash: UInt(CFHash(element)), isWebContent: false, role: nil,
            domIdentifier: nil, frame: nil)
    }

    private static func isElement(_ wanted: String?, _ element: AXUIElement, _ processID: pid_t) -> Bool {
        guard let wanted else { return true }
        return FieldIdentity.element(of: wanted) == elementName(element, processID)
    }

    private static func frame(_ element: AXUIElement) -> CGRect? {
        guard let place = copy(element, kAXPositionAttribute), CFGetTypeID(place) == AXValueGetTypeID(),
              let extent = copy(element, kAXSizeAttribute), CFGetTypeID(extent) == AXValueGetTypeID() else { return nil }
        var origin = CGPoint.zero
        var size = CGSize.zero
        // Safe: both types were checked on the lines above.
        guard AXValueGetValue(place as! AXValue, .cgPoint, &origin),
              AXValueGetValue(extent as! AXValue, .cgSize, &size) else { return nil }
        return CGRect(origin: origin, size: size)
    }

    private static func selectedRange(_ element: AXUIElement) -> CFRange? {
        guard let value = copy(element, kAXSelectedTextRangeAttribute),
              CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var range = CFRange()
        // Safe: the type was checked on the line above, and Swift cannot test CF types itself.
        return AXValueGetValue(value as! AXValue, .cfRange, &range) ? range : nil
    }

    private static func string(_ element: AXUIElement, in wanted: Range<Int>) -> String? {
        var range = CFRange(location: wanted.lowerBound, length: wanted.count)
        guard let parameter = AXValueCreate(.cfRange, &range) else { return nil }
        var value: CFTypeRef?
        let status = AXUIElementCopyParameterizedAttributeValue(
            element, kAXStringForRangeParameterizedAttribute as CFString, parameter, &value)
        return status == .success ? value as? String : nil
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

/// Passes on whichever answer comes first and ignores the other.
private final class FirstAnswer<T: Sendable>: Sendable {
    private let waiting: Mutex<CheckedContinuation<T?, Never>?>

    init(_ continuation: CheckedContinuation<T?, Never>) { waiting = Mutex(continuation) }

    func give(_ answer: T?) {
        let continuation = waiting.withLock { waiting in
            let taken = waiting
            waiting = nil
            return taken
        }
        continuation?.resume(returning: answer)
    }
}
