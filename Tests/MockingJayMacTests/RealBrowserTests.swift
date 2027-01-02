import AppKit
import ApplicationServices
import MockingJayCore
import Foundation
import Testing
@testable import MockingJayMac

extension RealApps {
    /// The same path in web pages, where most chat and email is written. The page corrects itself a moment
    /// after the paste, as a person would, because text there cannot be changed from outside.
    @Suite(.enabled(if: AXIsProcessTrusted()), .serialized, .timeLimit(.minutes(2))) @MainActor struct RealBrowserTests {
        private static let fields = [
            "textarea": "<textarea id=f autofocus rows=8 cols=60></textarea>",
            "editor": "<div id=f contenteditable style='min-height:200px;border:1px solid'></div>",
        ]

        private static func page(_ field: String) -> String {
            """
            <!doctype html><meta charset=utf-8><title>Field</title>\(fields[field] ?? "")
            <script>
            const f = document.getElementById('f'); f.focus(); let done = false;
            addEventListener('focus', () => f.focus());
            f.addEventListener('input', () => { if (done) return; done = true; setTimeout(() => {
              if (f.value !== undefined) {
                const at = f.value.indexOf('Monking J'); f.setSelectionRange(at, at + 9);
              } else {
                const walk = document.createTreeWalker(f, NodeFilter.SHOW_TEXT); let n;
                while (n = walk.nextNode()) { const at = n.data.indexOf('Monking J'); if (at < 0) continue;
                  getSelection().setBaseAndExtent(n, at, n, at + 9); break; }
              }
              document.execCommand('insertText', false, 'MockingJay');
            }, 2500); });
            </script>
            """
        }

        @Test(arguments: ["com.apple.Safari", "com.google.Chrome"], ["textarea", "editor"])
        func aCorrectionOnAWebPageIsNoticed(browser: String, field: String) async throws {
            guard let place = NSWorkspace.shared.urlForApplication(withBundleIdentifier: browser) else {
                Evidence.note("\(browser) is not installed")
                return
            }
            let folder = FileManager.default.temporaryDirectory.appending(path: "mockingjay-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: folder) }
            let file = folder.appending(path: "page.html")
            try Data(Self.page(field).utf8).write(to: file)
            // Started directly, because asking macOS to open Chrome never returns on GitHub's Macs.
            let chrome = Process()
            var safari: NSRunningApplication?
            if browser == "com.google.Chrome" {
                chrome.executableURL = place.appending(path: "Contents/MacOS/Google Chrome")
                chrome.arguments = [
                    "--no-first-run", "--no-default-browser-check", "--user-data-dir=\(folder.path)/profile",
                    "--use-mock-keychain", file.absoluteString,
                ]
                chrome.standardError = FileHandle.nullDevice
                try chrome.run()
            } else {
                safari = try await NSWorkspace.shared.open(
                    [file], withApplicationAt: place, configuration: NSWorkspace.OpenConfiguration())
            }
            defer {
                safari?.forceTerminate()
                if chrome.isRunning { chrome.terminate() }
            }
            let pid = safari?.processIdentifier ?? chrome.processIdentifier
            if safari == nil {
                try await Task.sleep(for: .seconds(3))
                NSRunningApplication(processIdentifier: pid)?.activate()
            }

            var focus: FocusReading?
            for _ in 0..<150 {
                focus = await AXBridge.readFocus(processID: pid)
                if focus?.isWebContent == true, focus?.role == "AXTextArea" { break }
                try await Task.sleep(for: .milliseconds(100))
            }
            Evidence.note("\(browser) \(field): \(focus?.role ?? "none"), web \(focus?.isWebContent ?? false), "
                + "front \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none"), "
                + "position \(String(describing: focus?.position))")
            // Which switch, if any, makes this browser show its fields?
            for switchName in ["AXManualAccessibility", "AXEnhancedUserInterface"] where focus?.isWebContent != true {
                await Evidence.show(pid)
                let status = AXUIElementSetAttributeValue(
                    AXUIElementCreateApplication(pid), switchName as CFString, kCFBooleanTrue)
                for _ in 0..<50 where focus?.isWebContent != true {
                    try await Task.sleep(for: .milliseconds(100))
                    focus = await AXBridge.readFocus(processID: pid)
                }
                Evidence.note("\(browser) after \(switchName) (\(status.rawValue)): \(focus?.role ?? "none"), "
                    + "web \(focus?.isWebContent ?? false)")
            }
            try #require(focus?.isWebContent == true)

            let inserter = PasteInserter(context: AppContext())
            let watcher = CorrectionWatcher()
            defer { watcher.stop() }
            var heard: [[LearnedWord]] = []
            inserter.onFieldChange = { watcher.fieldWillChange($0) }
            watcher.onWords = { heard.append($0) }
            let target = InsertionTarget(
                bundleID: browser, appName: "Browser", processID: pid, elementID: focus?.elementID, category: .other)
            let outcome = await inserter.insert("I like Monking J a lot.", expecting: target)
            try await Task.sleep(for: .seconds(1))
            let after = await AXBridge.readFocus(processID: pid)
            Evidence.note("\(browser) \(field): \(outcome), same field "
                + "\(FieldIdentity.isSame(focus?.elementID, after?.elementID)), position \(String(describing: after?.position))")
            if outcome != .confirmed { await Evidence.show(pid) }
            #expect(outcome == .confirmed)
            try await Task.sleep(for: .seconds(3))
            watcher.noteKeyPress()
            try await Task.sleep(for: .seconds(3))
            Evidence.note("\(browser) \(field): heard \(heard.flatMap { $0 }.map(\.term))")
            #expect(heard == [[LearnedWord(term: "MockingJay", heardAs: "monking j")]])
        }
    }
}
