import AppKit
import Foundation

enum AppFolder {
    static let identifier = Bundle.main.bundleIdentifier ?? "mockingjay.dev"
    static var isDevelopment: Bool { identifier.hasSuffix(".dev") }

    /// Separate for each identity, so development and production never share history or models.
    static func locate() -> URL? {
        let files = FileManager.default
        guard let support = try? files.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true) else { return nil }
        let folder = support.appendingPathComponent(identifier, isDirectory: true)
        do {
            try files.createDirectory(
                at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        } catch { return nil }
        return folder
    }
}

/// Two copies would both hear the key and insert everything twice. A locked file decides which one
/// runs, and macOS lets go of it however the app ends.
@MainActor
final class SingleInstance {
    static let relaunchArgument = "--relaunched"
    private var descriptor: Int32 = -1

    func claim(in folder: URL) -> Bool {
        descriptor = open(folder.appendingPathComponent("running.lock").path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { return false }
        // After a relaunch the old copy needs a moment to finish.
        let patience = CommandLine.arguments.contains(Self.relaunchArgument) ? 100 : 0
        for attempt in 0...patience {
            if flock(descriptor, LOCK_EX | LOCK_NB) == 0 { return true }
            if attempt < patience { usleep(100_000) }
        }
        return false
    }

    func showOther() {
        guard let identifier = Bundle.main.bundleIdentifier else { return }
        let own = ProcessInfo.processInfo.processIdentifier
        NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
            .first { $0.processIdentifier != own }?.activate()
    }

    /// Starts a fresh copy, then quits this one.
    static func relaunch() {
        let bundle = Bundle.main.bundleURL
        guard bundle.pathExtension == "app" else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.arguments = [relaunchArgument]
        NSWorkspace.shared.openApplication(at: bundle, configuration: configuration) { @Sendable _, error in
            let hasStarted = error == nil
            Task { @MainActor in
                guard hasStarted else { return }
                // Quitting waits for other main thread work, which could never run from inside this task.
                RunLoop.main.perform { MainActor.assumeIsolated { NSApp.terminate(nil) } }
            }
        }
    }
}
