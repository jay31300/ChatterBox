import AppKit
import MockingJayCore
import MockingJayMac

// Sleep, locking, switching apps and memory.
extension AppModel {
    func watchMac() {
        let workspace = NSWorkspace.shared.notificationCenter
        notices.on(NSWorkspace.willSleepNotification, in: workspace) { [weak self] in self?.finishRecording() }
        notices.on(NSWorkspace.sessionDidResignActiveNotification, in: workspace) { [weak self] in self?.finishRecording() }
        notices.on(Notification.Name("com.apple.screenIsLocked"), in: DistributedNotificationCenter.default()) {
            [weak self] in self?.finishRecording()
        }
        notices.on(NSWorkspace.didWakeNotification, in: workspace) { [weak self] in self?.wokeUp() }
        notices.on(NSWorkspace.didActivateApplicationNotification, in: workspace) { [weak self] in
            self?.movedAway()
            self?.services.corrections.noteEditEnded()
        }
        clickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.movedAway()
                self?.services.corrections.noteClick()
            }
        }
        watchMemory()
    }

    /// Ends a recording as if the key had been released, so what was said is kept.
    private func finishRecording() {
        guard pill.isRecording else { return }
        perform(.stop)
    }

    private func wokeUp() {
        // Key listeners can go quiet after sleep without any sign of it.
        services.listener.restart()
        refreshFacts()
        loadLocalModels()
        guard Permissions.microphone() == .granted else { return }
        Task { await services.microphone.prepare() }
    }
}

/// Keeps notification handlers for as long as the app runs.
@MainActor
final class NoticeCentre {
    private var tokens: [any NSObjectProtocol] = []

    func on(_ name: Notification.Name, in centre: NotificationCenter, _ action: @escaping @MainActor () -> Void) {
        tokens.append(centre.addObserver(forName: name, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { action() }
        })
    }
}
