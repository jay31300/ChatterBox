import AppKit

/// Questions that must be answered before the app can carry on.
@MainActor
enum Alerts {
    static func damaged() {
        let alert = NSAlert()
        alert.messageText = "MockingJay is missing one of its files"
        alert.informativeText = "Its list of models could not be read. Build or install MockingJay again."
        NSApp.activate()
        alert.runModal()
    }

    /// Nothing has been changed when this appears. Only the user may decide to start afresh.
    static func offerStoreRepair(_ model: AppModel) async {
        while let problem = model.storeProblem {
            let alert = NSAlert()
            alert.messageText = "Your history cannot be opened"
            alert.addButton(withTitle: "Carry On Without History")
            switch problem {
            case .cannotUnlock:
                alert.informativeText = """
                It is still on this Mac, but the key that unlocks it is missing from your Keychain or does not match. \
                You can carry on without saving, or delete it and start again.
                """
                alert.addButton(withTitle: "Delete and Start Again…").hasDestructiveAction = true
            case .newerVersion:
                alert.informativeText = "It was saved by a newer version of MockingJay. Install that version to use it."
            case .unavailable:
                alert.informativeText = "Your Keychain or disk did not allow it. This sometimes passes."
                alert.addButton(withTitle: "Try Again")
            }
            guard await ask(alert) == .alertSecondButtonReturn else { return }
            if problem == .unavailable {
                await model.openHistory()
            } else if await confirmErase() {
                await model.deleteEverything()
            }
        }
    }

    static func updateEnded(_ title: String, _ detail: String, log: URL? = nil) async {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        alert.addButton(withTitle: "OK")
        if log != nil { alert.addButton(withTitle: "Show Details") }
        if await ask(alert) == .alertSecondButtonReturn, let log { NSWorkspace.shared.open(log) }
    }

    private static func confirmErase() async -> Bool {
        let alert = NSAlert()
        alert.messageText = "Delete all dictations, recordings, dictionary terms and settings?"
        alert.informativeText = "This cannot be undone."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Delete").hasDestructiveAction = true
        return await ask(alert) == .alertSecondButtonReturn
    }

    /// An alert opened from inside a task would freeze dictation until it was answered, so it is
    /// opened from the run loop instead.
    private static func ask(_ alert: NSAlert) async -> NSApplication.ModalResponse {
        await withCheckedContinuation { continuation in
            RunLoop.main.perform {
                MainActor.assumeIsolated {
                    NSApp.activate()
                    continuation.resume(returning: alert.runModal())
                }
            }
        }
    }
}
