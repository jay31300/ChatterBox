import Foundation
import Testing

/// Tests that open other apps go inside this suite. They share the front window and the clipboard, so
/// they must run one after another, and `.serialized` reaches only suites that are nested in it.
@Suite(.serialized) enum RealApps {}

/// What goes in the log when a real app does not behave, because nobody can see GitHub's screen.
enum Evidence {
    /// Printed at once. Otherwise a test that hangs takes its last words with it.
    static func note(_ words: String) {
        let line = "CB-FIELD \(words)\n"
        // The test runner holds back what is printed until the end, so GitHub follows a file instead.
        guard let path = ProcessInfo.processInfo.environment["CB_NOTES"],
              let file = FileHandle(forWritingAtPath: path) else { return print(line, terminator: "") }
        file.seekToEndOfFile()
        file.write(Data(line.utf8))
        try? file.close()
    }

    /// What the app's main thread is waiting for, and a small picture of the screen as base64.
    static func show(_ processID: pid_t) async {
        let folder = FileManager.default.temporaryDirectory.path
        await run("/bin/sh", ["-c", """
            [ -n "$CB_NOTES" ] && exec >> "$CB_NOTES"
            sample \(processID) 1 -file \(folder)/app.txt > /dev/null 2>&1
            sed -n '/Call graph/,/Thread_/p' \(folder)/app.txt | head -5
            grep -m 60 -A 60 'com.apple.main-thread' \(folder)/app.txt | cut -c1-180 | head -60 | sed 's/^/CB-SAMPLE /'
            screencapture -x \(folder)/screen.png
            sips -Z 1000 -s format jpeg -s formatOptions 40 \(folder)/screen.png --out \(folder)/screen.jpg > /dev/null
            base64 -i \(folder)/screen.jpg | fold -w 2000 | sed 's/^/CB-PICTURE /'
            echo CB-PICTURE-END
            """])
    }

    private static func run(_ path: String, _ arguments: [String]) async {
        let process = Process()
        process.executableURL = URL(filePath: path)
        process.arguments = arguments
        await withCheckedContinuation { continuation in
            process.terminationHandler = { _ in continuation.resume() }
            do { try process.run() } catch {
                process.terminationHandler = nil
                continuation.resume()
            }
        }
    }
}
