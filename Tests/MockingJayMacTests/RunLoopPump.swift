import CoreFoundation
import Foundation

/// Keeps the main run loop turning, as it always does in the app. We hand text to the clipboard only when
/// another app asks for it, and that question arrives through the run loop. Without one, as in the test
/// runner on macOS 26, the other app waits for an answer that never comes.
@MainActor
final class RunLoopPump {
    private var task: Task<Void, Never>?

    func start() {
        task = Task {
            while !Task.isCancelled {
                CFRunLoopRunInMode(.defaultMode, 0.005, true)
                try? await Task.sleep(for: .milliseconds(5))
            }
        }
    }

    func stop() { task?.cancel() }
}
