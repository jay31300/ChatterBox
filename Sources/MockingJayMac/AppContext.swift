import AppKit
import MockingJayCore
import Foundation

/// Works out where text would go right now.
@MainActor
public final class AppContext {
    private var activationObserver: (any NSObjectProtocol)?

    public init() {}

    /// Lets us see text fields in Electron apps such as Slack and VS Code, and in Chrome, from the moment each
    /// comes to the front. Done early because the first reading after the switch can be empty.
    public func startPreparingApps() {
        guard activationObserver == nil else { return }
        let key = NSWorkspace.applicationUserInfoKey
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { note in
            let app = note.userInfo?[key] as? NSRunningApplication
            guard let app, let bundleID = app.bundleIdentifier, let url = app.bundleURL,
                  Permissions.canControl(bundleID: bundleID) else { return }
            AXBridge.exposeElectronFields(processID: app.processIdentifier, bundleURL: url)
            AXBridge.wake(processID: app.processIdentifier)
        }
    }

    public func stopPreparingApps() {
        if let activationObserver { NSWorkspace.shared.notificationCenter.removeObserver(activationObserver) }
        activationObserver = nil
    }

    /// Nil only when no app is in front.
    public func currentTarget() async -> InsertionTarget? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let bundleID = app.bundleIdentifier ?? "unknown"
        let name = app.localizedName ?? bundleID
        let processID = app.processIdentifier
        let category = AppCategories.category(for: bundleID)
        let mayRead = Permissions.canControl(bundleID: bundleID)
        let focus = mayRead ? await AXBridge.readFocus(processID: processID) : nil
        return InsertionTarget(
            bundleID: bundleID, appName: name, processID: processID, elementID: focus?.elementID,
            isSecureField: FieldRules.isSecure(
                subrole: focus?.subrole, fieldWasRead: focus != nil, secureInputOn: SecureInput.isOn,
                category: category),
            // Without permission to look, assume there is a field. Finder is the exception.
            hasTextField: focus == nil && !mayRead ? true : FieldRules.acceptsText(
                role: focus?.role, canSetSelectedText: focus?.canSetSelectedText ?? false, bundleID: bundleID),
            category: category)
    }

    /// The screen showing the front app's top window, where the pill belongs.
    public func activeScreen() -> NSScreen? {
        let mouse = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }
        let fallback = mouse ?? NSScreen.main ?? NSScreen.screens.first
        guard let processID = NSWorkspace.shared.frontmostApplication?.processIdentifier,
              let primary = NSScreen.screens.first,
              let windows = CGWindowListCopyWindowInfo(
                [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return fallback }
        let window = windows.first {
            ($0[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == processID
                && ($0[kCGWindowLayer as String] as? NSNumber)?.intValue == 0
        }
        guard let bounds = window?[kCGWindowBounds as String] as? NSDictionary,
              let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary) else { return fallback }
        // Window lists measure down from the top of the first screen. AppKit measures up.
        let centre = CGPoint(x: frame.midX, y: primary.frame.maxY - frame.midY)
        return NSScreen.screens.first { NSMouseInRect(centre, $0.frame, false) } ?? fallback
    }
}
