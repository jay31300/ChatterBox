import AppKit
import ApplicationServices
import MockingJayCore
import Foundation
import Testing
@testable import MockingJayMac

extension RealApps {
    /// The whole path in a real app: paste into TextEdit, correct a word there, and see what is suggested.
    /// Needs the Accessibility permission, so it is skipped wherever that has not been given.
    @Suite(.enabled(if: AXIsProcessTrusted()), .serialized) @MainActor struct RealFieldTests {
        @MainActor private final class Desk {
            let app: NSRunningApplication
            let file: URL
            let inserter = PasteInserter(context: AppContext())
            let watcher = CorrectionWatcher()
            var heard: [[LearnedWord]] = []
            private let pump = RunLoopPump()

            init() async throws {
                file = FileManager.default.temporaryDirectory.appending(path: "mockingjay-\(UUID().uuidString).txt")
                try Data().write(to: file)
                let editor = try #require(NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.TextEdit"))
                app = try await NSWorkspace.shared.open(
                    [file], withApplicationAt: editor, configuration: NSWorkspace.OpenConfiguration())
                inserter.onFieldChange = { [watcher] in watcher.fieldWillChange($0) }
                pump.start()
                watcher.onWords = { [weak self] in self?.heard.append($0) }
                for _ in 0..<100 {
                    if let focus = await AXBridge.readFocus(processID: app.processIdentifier), focus.role == "AXTextArea" { break }
                    try await Task.sleep(for: .milliseconds(100))
                }
            }

            func target() async throws -> InsertionTarget {
                let focus = try #require(await AXBridge.readFocus(processID: app.processIdentifier))
                print("CB-FIELD role \(focus.role ?? "none"), front \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none")")
                return InsertionTarget(
                    bundleID: "com.apple.TextEdit", appName: "TextEdit", processID: app.processIdentifier,
                    elementID: focus.elementID, category: .document)
            }

            /// What a person does: select the wrong words and type over them.
            func replace(_ old: String, with new: String) async throws {
                let root = AXUIElementCreateApplication(app.processIdentifier)
                var value: CFTypeRef?
                try #require(AXUIElementCopyAttributeValue(root, kAXFocusedUIElementAttribute as CFString, &value) == .success)
                let field = try #require(value) as! AXUIElement
                try #require(AXUIElementCopyAttributeValue(field, kAXValueAttribute as CFString, &value) == .success)
                let found = (try #require(value as? String) as NSString).range(of: old)
                try #require(found.location != NSNotFound)
                var range = CFRange(location: found.location, length: found.length)
                let selection = try #require(AXValueCreate(.cfRange, &range))
                try #require(AXUIElementSetAttributeValue(
                    field, kAXSelectedTextRangeAttribute as CFString, selection) == .success)
                #expect(await AXBridge.insert(new, processID: app.processIdentifier) == .accepted)
                watcher.noteKeyPress()
            }

            func close() {
                watcher.stop()
                pump.stop()
                app.forceTerminate()
                try? FileManager.default.removeItem(at: file)
            }
        }

        private let word = LearnedWord(term: "MockingJay", heardAs: "monking j")

        @Test func aCorrectionInTextEditIsNoticed() async throws {
            let desk = try await Desk()
            defer { desk.close() }
            let target = try await desk.target()
            #expect(await desk.inserter.insert("I like Monking J a lot.", expecting: target) == .confirmed)
            try await Task.sleep(for: .seconds(1))
            try await desk.replace("Monking J", with: "MockingJay")
            try await Task.sleep(for: .seconds(3))
            #expect(desk.heard == [[word]])

            // Changing it back takes the suggestion away.
            try await desk.replace("MockingJay", with: "Monking J")
            try await Task.sleep(for: .seconds(3))
            #expect(desk.heard == [[word], []])
        }

        @Test func aCorrectionSentStraightAwayIsNoticed() async throws {
            let desk = try await Desk()
            defer { desk.close() }
            let target = try await desk.target()
            #expect(await desk.inserter.insert("I like Monking J a lot.", expecting: target) == .confirmed)
            try await Task.sleep(for: .seconds(1))
            try await desk.replace("Monking J", with: "MockingJay")
            try await Task.sleep(for: .milliseconds(1_200))
            #expect(desk.heard.isEmpty)
            try await desk.replace("I like MockingJay a lot.", with: "")
            try await Task.sleep(for: .seconds(2))
            #expect(desk.heard == [[word]])
        }

        /// Swapping back to the original words is our own change, not a correction.
        @Test func aSwapIsNotACorrection() async throws {
            let desk = try await Desk()
            defer { desk.close() }
            let target = try await desk.target()
            #expect(await desk.inserter.insert("I like MockingJay a lot.", expecting: target) == .confirmed)
            try await Task.sleep(for: .seconds(1))
            #expect(await desk.inserter.replaceLastInsertion(with: "I like Monking J a lot."))
            desk.watcher.noteKeyPress()
            try await Task.sleep(for: .seconds(3))
            #expect(desk.heard.isEmpty)
        }
    }
}

@Suite struct AccessHereTests {
    /// Shows in the log whether the tests above ran or were skipped.
    @Test func saysWhetherRealFieldsWereTested() { print("CB-FIELD accessibility allowed: \(AXIsProcessTrusted())") }
}
