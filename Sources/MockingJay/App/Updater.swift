import AppKit

/// Runs the update script that is packed inside the app. Dictation carries on while the new version
/// builds. The script then asks this copy to quit, swaps the app and opens the new one.
@MainActor
final class Updater {
    static let updateArgument = "--update"
    static let failedArgument = "--update-failed"

    private enum Phase { case idle, preparing, waiting, installing }

    private let script: URL
    private let log: URL
    private let isBusy: @MainActor () -> Bool
    private var phase = Phase.idle

    init?(isBusy: @escaping @MainActor () -> Bool) {
        guard Bundle.main.bundleURL.pathExtension == "app",
              let script = Bundle.main.url(forResource: "update-mac", withExtension: "sh") else { return nil }
        self.script = script
        self.isBusy = isBusy
        log = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/MockingJay Update.log")
    }

    static var builtAt: String? {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String).flatMap(UpdateLog.date(build:))?
            .formatted(date: .abbreviated, time: .shortened)
    }

    /// One line for the menu while an update is under way.
    var progress: String? {
        switch phase {
        case .idle: nil
        case .preparing: "Updating: \(UpdateLog.step(in: logText) ?? "Starting")"
        case .waiting: "Updating: Waiting for you to finish dictating"
        case .installing: "Updating: Swapping the app"
        }
    }

    func handle(arguments: [String]) {
        if arguments.contains(Self.failedArgument) { report() }
        if arguments.contains(Self.updateArgument) { start() }
    }

    func start() {
        guard phase == .idle else { return }
        phase = .preparing
        run("prepare") { [weak self] status in
            guard let self else { return }
            switch status {
            case 0: Task { await self.install() }
            case 3:
                phase = .idle
                Task { await Alerts.updateEnded("MockingJay is up to date", "You already have the newest version.") }
            case 4: report("An update is already running. Try again in a few minutes.")
            default: report()
            }
        }
    }

    private func install() async {
        phase = .waiting
        while isBusy() { try? await Task.sleep(for: .milliseconds(500)) }
        phase = .installing
        // When this works, the script closes this copy before it ends.
        run("install") { [weak self] status in
            if status == 4 { self?.report("Another update is running. Try again in a few minutes.") }
            else if status != 0 { self?.report() }
        }
    }

    private func report(_ reason: String? = nil) {
        phase = .idle
        let detail = reason ?? UpdateLog.failure(in: logText) ?? "The update stopped before it finished."
        Task { await Alerts.updateEnded("MockingJay was not updated", detail, log: log) }
    }

    private var logText: String {
        (try? Data(contentsOf: log)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }

    private func run(_ part: String, then finish: @escaping @MainActor (Int32) -> Void) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [script.path, part]
        process.environment = ProcessInfo.processInfo.environment
            .merging(["MOCKINGJAY_APP": Bundle.main.bundleURL.path]) { $1 }
        // Nothing may be tied to this app, because the script outlives it.
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { @Sendable ended in
            let status = ended.terminationStatus
            Task { @MainActor in finish(status) }
        }
        do { try process.run() } catch { finish(1) }
    }
}
