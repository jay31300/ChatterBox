import AppKit
import MockingJayCore
@testable import MockingJayMac
import MockingJayStore
import Foundation
import SwiftUI
import Testing
@testable import MockingJay

private let folder = ProcessInfo.processInfo.environment["CB_SCREENSHOTS"]

/// Photographs the real windows, in both appearances, with made-up words. Only runs when asked, because
/// it needs a screen.
@Suite(.enabled(if: folder != nil), .serialized) @MainActor struct ScreenshotTests {
    private final class Secrets: SecretStore, @unchecked Sendable {
        private let lock = NSLock()
        private var values: [SecretName: Data] = [:]
        func read(_ name: SecretName) throws -> Data? { lock.withLock { values[name] } }
        func write(_ secret: Data, for name: SecretName) throws { lock.withLock { values[name] = secret } }
        func delete(_ name: SecretName) throws { lock.withLock { values[name] = nil } }
    }

    @Test func photographEverything() async throws {
        let output = URL(fileURLWithPath: try #require(folder), isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }

        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        app.applicationIconImage = NSImage(contentsOfFile: "design/AppIcon.icns")
        let model = AppModel(services: try AppServices(folder: home))
        let store = try HistoryStore(directory: home.appendingPathComponent("History"), secrets: Secrets())
        for (index, words) in ["Could we move lunch to Thursday? I will book the usual table.",
                               "The plants on the balcony need water before the weekend."].enumerated() {
            let id = UUID()
            let target = InsertionTarget?.none
            try await store.begin(id: id, startedAt: Date(timeIntervalSinceNow: Double(index) * -3_600), target: target)
            try await store.saveRaw(id: id, text: "um " + words.lowercased(), speechProvider: "parakeet")
            try await store.saveFinal(id: id, text: words, source: .rules, cleanupProvider: nil)
            try await store.saveOutcome(id: id, .inserted)
        }

        for look in [NSAppearance.Name.aqua, .darkAqua] {
            app.appearance = NSAppearance(named: look)
            let suffix = look == .aqua ? "light" : "dark"
            model.services.store.replace(with: nil)
            try await photograph(OnboardingView(model: model) {}, size: NSSize(width: 640, height: 560), "set-up-\(suffix)", output)
            try await photograph(SettingsView(model: model), size: NSSize(width: 760, height: 560), "settings-\(suffix)", output)
            try await photograph(TidyingSettings(model: model).glowWindow(), size: NSSize(width: 560, height: 760), "tidying-\(suffix)", output)
            try await photograph(DictionarySettings(model: model).glowWindow(), size: NSSize(width: 560, height: 560), "dictionary-\(suffix)", output)
            model.services.store.replace(with: store)
            try await photograph(HistoryView(model: model), size: NSSize(width: 820, height: 520), "history-\(suffix)", output)
            try await photograph(RecoveryView(model: model) {}, size: NSSize(width: 460, height: 260), "recovery-\(suffix)", output)
        }
        app.appearance = NSAppearance(named: .aqua)

        let meter = LevelMeter()
        let pill = PillPanel(meter: meter)
        let backdrop = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 260), styleMask: [.borderless],
                                backing: .buffered, defer: false)
        backdrop.isReleasedWhenClosed = false
        for (colour, shade) in [(NSColor.white, "white"), (NSColor(white: 0.12, alpha: 1), "black")] {
            backdrop.backgroundColor = colour
            let area = try #require(NSScreen.main).visibleFrame
            backdrop.setFrameOrigin(NSPoint(x: area.midX - 280, y: area.minY))
            backdrop.orderFrontRegardless()
            let displays: [(PillDisplay, String)] = [
                (.resting, "resting"), (.listening, "listening"), (.handsFree(nearlyOutOfTime: false), "hands-free"),
                (.notInserted(text: "The plants on the balcony need water before the weekend."), "not-inserted"),
                (.message("Add “Siobhan O’Shaughnessy” to your dictionary?", action: "Add"), "question"),
                (.passwordField, "password"),
            ]
            for (display, name) in displays {
                pill.show(display)
                try await Task.sleep(for: .milliseconds(500))
                try capture(around: backdrop, output.appendingPathComponent("pill-\(name)-\(shade).png"))
            }
        }
        // The bars, and the light at three loudnesses, as they are without Reduce Motion.
        pill.overrideReduceMotion(false)
        backdrop.backgroundColor = .white
        for (name, loudness) in [("quiet", Float(0)), ("talking", 0.5), ("loud", 1)] {
            meter.set(loudness)
            pill.show(.handsFree(nearlyOutOfTime: false))
            try await Task.sleep(for: .milliseconds(700))
            try capture(around: backdrop, output.appendingPathComponent("pill-bars-\(name).png"))
        }
        pill.close()
        backdrop.close()
    }

    private func photograph(_ view: some View, size: NSSize, _ name: String, _ output: URL) async throws {
        let window = NSWindow(contentViewController: NSHostingController(rootView: view.environment(\.controlActiveState, .key)))
        window.styleMask = [.titled, .closable]
        window.title = "MockingJay"
        WindowManager.dress(window)
        window.setContentSize(size)
        window.isReleasedWhenClosed = false
        window.center()
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        try await Task.sleep(for: .seconds(2))
        try capture(["-o", "-l\(window.windowNumber)"], output.appendingPathComponent(name + ".png"))
        window.close()
    }

    private func capture(around backdrop: NSWindow, _ file: URL) throws {
        let top = try #require(NSScreen.screens.first).frame.maxY
        let frame = backdrop.frame
        try capture(["-R\(Int(frame.minX)),\(Int(top - frame.maxY)),\(Int(frame.width)),\(Int(frame.height))"], file)
    }

    private func capture(_ arguments: [String], _ file: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-x"] + arguments + [file.path]
        try process.run()
        process.waitUntilExit()
        #expect(FileManager.default.fileExists(atPath: file.path))
    }
}
