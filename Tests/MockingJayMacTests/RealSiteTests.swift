import AppKit
import ApplicationServices
import MockingJayCore
import Foundation
import Testing
@testable import MockingJayMac

extension RealApps {
/// App styles in a real browser. Chrome is told that the site's name means a page served by this Mac,
/// so the address is the real one but nothing contacts the site.
@Suite(.enabled(if: AXIsProcessTrusted()), .serialized, .timeLimit(.minutes(2))) @MainActor struct RealSiteTests {
    private static let server = """
    import http.server, ssl, sys
    page = b"<!doctype html><meta charset=utf-8><title>Field</title><textarea id=f autofocus rows=8 cols=60></textarea>"
    class Page(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            self.send_response(200); self.send_header("Content-Type", "text/html"); self.end_headers()
            self.wfile.write(page)
        def log_message(self, *words): pass
    server = http.server.ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), Page)
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); context.load_cert_chain("cert.pem", "key.pem")
    server.socket = context.wrap_socket(server.socket, server_side=True)
    server.serve_forever()
    """

    private static func start(_ tool: String, _ arguments: [String], in folder: URL) throws -> Process {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/env")
        process.arguments = [tool] + arguments
        process.currentDirectoryURL = folder
        process.standardError = FileHandle.nullDevice
        try process.run()
        return process
    }

    /// Opens `address` in its own Chrome, with its text box focused, and passes on Chrome's process.
    private func withSite(_ address: String, _ work: (pid_t) async throws -> Void) async throws {
        guard let chrome = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.google.Chrome") else {
            Evidence.note("Chrome is not installed")
            return
        }
        let host = try #require(URL(string: address)?.host())
        let folder = FileManager.default.temporaryDirectory.appending(path: "mockingjay-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let port = Int.random(in: 20_000..<60_000)
        let certificate = try Self.start("openssl", ["req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", "key.pem", "-out", "cert.pem",
                                   "-days", "2", "-subj", "/CN=\(host)"], in: folder)
        for _ in 0..<100 where certificate.isRunning { try await Task.sleep(for: .milliseconds(100)) }
        try #require(!certificate.isRunning && certificate.terminationStatus == 0)
        let server = try Self.start("python3", ["-c", Self.server, "\(port)"], in: folder)
        defer { server.terminate() }
        try await Task.sleep(for: .seconds(1))

        // Started directly, because asking macOS to open Chrome never returns on GitHub's Macs.
        let browser = Process()
        browser.executableURL = chrome.appending(path: "Contents/MacOS/Google Chrome")
        browser.arguments = [
            "--no-first-run", "--no-default-browser-check", "--use-mock-keychain", "--ignore-certificate-errors",
            "--host-resolver-rules=MAP * 127.0.0.1:\(port)", "--user-data-dir=\(folder.path)/profile", address,
        ]
        browser.standardError = FileHandle.nullDevice
        try browser.run()
        defer { browser.terminate() }
        try await Task.sleep(for: .seconds(3))
        NSRunningApplication(processIdentifier: browser.processIdentifier)?.activate()
        var focus: FocusReading?
        for _ in 0..<150 {
            focus = await AXBridge.readFocus(processID: browser.processIdentifier)
            if focus?.isWebContent == true, focus?.role == "AXTextArea" { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        Evidence.note("\(host): role \(focus?.role ?? "none"), web \(focus?.isWebContent ?? false)")
        try #require(focus?.isWebContent == true)
        try await work(browser.processIdentifier)
    }

    private func text(_ processID: pid_t) async -> String? {
        await AXBridge.textAroundSelection(processID: processID, elementID: nil, limit: 1)?.before
    }

    @Test func gmailIsWrittenAsEmail() async throws {
        try await withSite("https://mail.google.com/mail/u/0/#inbox") { processID in
            let started = ContinuousClock.now
            let category = await AXBridge.siteCategory(processID: processID, limit: 2)
            Evidence.note("site \(category?.rawValue ?? "none") after \(ContinuousClock.now - started)")
            #expect(category == .email)

            let inserter = PasteInserter(context: AppContext())
            let target = try #require(await inserter.currentTarget())
            #expect(target.category == .other)
            #expect(await inserter.insert("Hi Sam, it is done. Thanks, Jay.", expecting: target) == .confirmed)
            #expect(await text(processID) == "Hi Sam,\n\nIt is done.\n\nThanks,\nJay")
        }
    }

    @Test func whatsAppIsWrittenAsAChat() async throws {
        try await withSite("https://web.whatsapp.com/") { processID in
            let inserter = PasteInserter(context: AppContext())
            let target = try #require(await inserter.currentTarget())
            #expect(await inserter.insert("Running late.", expecting: target) == .confirmed)
            await inserter.finish()
            #expect(await text(processID) == "Running late")
            #expect(await inserter.insert("The bus broke down.", expecting: target) == .confirmed)
            await inserter.finish()
            #expect(await text(processID) == "Running late. The bus broke down")
        }
    }
}
}
