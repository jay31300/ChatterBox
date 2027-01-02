import AppKit
import ApplicationServices
import MockingJayCore
import Foundation
import Testing
@testable import MockingJayMac

extension RealApps {
/// The same in a real field, where GitHub's Mac allows it.
@Suite(.enabled(if: AXIsProcessTrusted()), .serialized) @MainActor struct CombinedFieldTests {
    @MainActor private final class Notes { var heard: [[LearnedWord]] = [] }

    @Test func styledTextLandsAndIsLearntFrom() async throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "combined-\(UUID().uuidString).txt")
        try Data().write(to: file)
        let editor = try #require(NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.TextEdit"))
        let app = try await NSWorkspace.shared.open([file], withApplicationAt: editor, configuration: .init())
        defer { app.forceTerminate(); try? FileManager.default.removeItem(at: file) }
        let pid = app.processIdentifier
        for _ in 0..<100 {
            if await AXBridge.readFocus(processID: pid)?.role == "AXTextArea" { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        let inserter = PasteInserter(context: AppContext()), watcher = CorrectionWatcher()
        let notes = Notes()
        inserter.onFieldChange = { watcher.fieldWillChange($0) }
        watcher.onWords = { notes.heard.append($0) }
        // TextEdit counts as a document, so that kind is given each style in turn.
        func insert(_ text: String, _ style: WritingStyle) async throws {
            inserter.styles[.document] = style
            let focus = try #require(await AXBridge.readFocus(processID: pid))
            let target = InsertionTarget(bundleID: "com.apple.TextEdit", appName: "TextEdit", processID: pid,
                                         elementID: focus.elementID, category: .document)
            #expect(await inserter.insert(text, expecting: target) == .confirmed)
            try await Task.sleep(for: .seconds(1))
        }
        func value() throws -> String {
            var found: CFTypeRef?
            _ = AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXFocusedUIElementAttribute as CFString, &found)
            let field = try #require(found) as! AXUIElement
            _ = AXUIElementCopyAttributeValue(field, kAXValueAttribute as CFString, &found)
            return try #require(found as? String)
        }
        try await insert("Running late for Shivon.", .casual)
        #expect(try value() == "Running late for Shivon")
        try await insert("The bus broke down.", .casual)
        #expect(try value() == "Running late for Shivon. The bus broke down")
        try await insert("Next one.\n\nA new paragraph.", .standard)
        Evidence.note("combined: \(try value().debugDescription)")

        var found: CFTypeRef?
        _ = AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXFocusedUIElementAttribute as CFString, &found)
        let field = try #require(found) as! AXUIElement
        var range = CFRange(location: 17, length: 6)
        _ = AXUIElementSetAttributeValue(field, kAXSelectedTextRangeAttribute as CFString, AXValueCreate(.cfRange, &range)!)
        #expect(await AXBridge.insert("Siobhan", processID: pid) == .accepted)
        watcher.noteKeyPress()
        try await Task.sleep(for: .seconds(3))
        #expect(notes.heard == [[LearnedWord(term: "Siobhan", heardAs: "shivon")]])
        watcher.stop()
    }
}
}
