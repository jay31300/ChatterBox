@preconcurrency import Carbon.HIToolbox
import Foundation

/// Shortcuts that need no permission and keep working under "Choose Apps" and Secure Input.
@MainActor
public final class HotKeys {
    public enum Shortcut: UInt32, Sendable, CaseIterable {
        /// Cmd+Ctrl+V.
        case pasteLastAgain = 1
        /// Option+Z. Register it only while a swap is possible, because other apps use it.
        case swapOriginal = 2

        fileprivate var character: Character { self == .pasteLastAgain ? "v" : "z" }
        fileprivate var modifiers: UInt32 {
            self == .pasteLastAgain ? UInt32(cmdKey | controlKey) : UInt32(optionKey)
        }
    }

    fileprivate nonisolated static let signature: OSType = 0x4342_484B

    /// Passed to Carbon in place of `self`. Never freed, so a late event cannot reach freed memory.
    @MainActor fileprivate final class Box {
        weak var owner: HotKeys?
    }

    private let onPress: @MainActor (Shortcut) -> Void
    private let box = Box()
    private var handler: EventHandlerRef?
    private var registered: [Shortcut: EventHotKeyRef] = [:]

    public init(onPress: @escaping @MainActor (Shortcut) -> Void) {
        self.onPress = onPress
        box.owner = self
    }

    /// Returns false if another app already holds the shortcut.
    @discardableResult
    public func register(_ shortcut: Shortcut) -> Bool {
        if registered[shortcut] != nil { return true }
        guard installHandler(), let code = KeyboardLayout.keyCode(for: shortcut.character) else { return false }
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(code), shortcut.modifiers,
            EventHotKeyID(signature: Self.signature, id: shortcut.rawValue),
            GetApplicationEventTarget(), 0, &reference)
        guard status == noErr, let reference else { return false }
        registered[shortcut] = reference
        return true
    }

    public func unregister(_ shortcut: Shortcut) {
        guard let reference = registered.removeValue(forKey: shortcut) else { return }
        UnregisterEventHotKey(reference)
    }

    /// Call before letting go of this object. Carbon keeps shortcuts registered otherwise.
    public func unregisterAll() {
        for shortcut in Shortcut.allCases { unregister(shortcut) }
        if let handler { RemoveEventHandler(handler) }
        handler = nil
    }

    fileprivate func fire(_ id: UInt32) -> Bool {
        guard let shortcut = Shortcut(rawValue: id), registered[shortcut] != nil else { return false }
        onPress(shortcut)
        return true
    }

    private func installHandler() -> Bool {
        if handler != nil { return true }
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let info = Unmanaged.passRetained(box).toOpaque()
        return InstallEventHandler(GetApplicationEventTarget(), hotKeyCallback, 1, &type, info, &handler) == noErr
    }
}

private func hotKeyCallback(
    _ call: EventHandlerCallRef?, _ event: EventRef?, _ info: UnsafeMutableRawPointer?
) -> OSStatus {
    let notHandled = OSStatus(eventNotHandledErr)
    guard let event, let info else { return notHandled }
    var hotKey = EventHotKeyID()
    let status = GetEventParameter(
        event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
        MemoryLayout<EventHotKeyID>.size, nil, &hotKey)
    guard status == noErr, hotKey.signature == HotKeys.signature else { return notHandled }
    let box = Unmanaged<HotKeys.Box>.fromOpaque(info).takeUnretainedValue()
    let id = hotKey.id
    // Carbon delivers application events on the main thread.
    return MainActor.assumeIsolated { box.owner?.fire(id) == true ? noErr : notHandled }
}
