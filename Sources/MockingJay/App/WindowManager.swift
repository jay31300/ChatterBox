import AppKit
import MockingJayMac
import SwiftUI

/// Opens each window once and brings it forward when asked for again.
@MainActor
final class WindowManager: NSObject, NSWindowDelegate {
    private let model: AppModel
    private var windows: [AppWindow: NSWindow] = [:]

    init(model: AppModel) {
        self.model = model
        super.init()
    }

    func show(_ kind: AppWindow) {
        // A Dock icon while a window is open lets people find it again behind System Settings.
        NSApp.setActivationPolicy(.regular)
        let window = windows[kind] ?? make(kind)
        windows[kind] = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func close(_ kind: AppWindow) { windows[kind]?.close() }

    private func make(_ kind: AppWindow) -> NSWindow {
        let window = NSWindow(contentViewController: content(of: kind))
        window.title = kind.title
        window.styleMask = kind.canResize ? [.titled, .closable, .miniaturizable, .resizable] : [.titled, .closable]
        window.setContentSize(kind.size)
        Self.dress(window)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        if kind.canResize { window.setFrameAutosaveName(kind.rawValue) }
        return window
    }

    /// Carries the glow up behind the title.
    static func dress(_ window: NSWindow) {
        window.backgroundColor = Glow.top
        window.titlebarAppearsTransparent = true
    }

    private func content(of kind: AppWindow) -> NSViewController {
        switch kind {
        case .setUp:
            return NSHostingController(rootView: OnboardingView(model: model) { [weak self] in self?.close(.setUp) })
        case .settings:
            return NSHostingController(rootView: SettingsView(model: model))
        case .history:
            return NSHostingController(rootView: HistoryView(model: model))
        case .recovery:
            return NSHostingController(rootView: RecoveryView(model: model) { [weak self] in self?.close(.recovery) })
        }
    }

    func windowWillClose(_ notification: Notification) {
        guard let closing = notification.object as? NSWindow else { return }
        // Views are made again next time, so they never show old history or hold a playing sound.
        windows = windows.filter { $0.value !== closing }
        // AppKit is still using the window at this point.
        Task { withExtendedLifetime(closing) {} }
        if windows.isEmpty { NSApp.setActivationPolicy(.accessory) }
    }
}

private extension AppWindow {
    var title: String {
        switch self {
        case .setUp: "Set Up MockingJay"
        case .settings: "MockingJay Settings"
        case .history: "History"
        case .recovery: "Unfinished Dictation"
        }
    }

    var size: NSSize {
        switch self {
        case .setUp: NSSize(width: 640, height: 560)
        case .settings: NSSize(width: 760, height: 560)
        case .history: NSSize(width: 820, height: 560)
        case .recovery: NSSize(width: 460, height: 260)
        }
    }

    var canResize: Bool { self == .settings || self == .history }
}
