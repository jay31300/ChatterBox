import AppKit
import SwiftUI

@main
struct ProbeApp: App {
    @NSApplicationDelegateAdaptor(ProbeDelegate.self) private var delegate

    var body: some Scene {
        Window("ChatterBox permission probe", id: "probe") {
            ProbeView(model: delegate.model)
        }
        .defaultSize(width: 820, height: 860)
    }
}

@MainActor
final class ProbeDelegate: NSObject, NSApplicationDelegate {
    let model = ProbeModel()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Needed when run straight from `swift run`, where there is no app bundle.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        model.start()
    }

    func applicationWillTerminate(_ notification: Notification) { model.stop() }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
