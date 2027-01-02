import Foundation
import ServiceManagement

enum LaunchAtLogin {
    static var isOn: Bool { SMAppService.mainApp.status == .enabled }

    /// Returns false when macOS refused, for example because the app was moved.
    static func set(_ on: Bool) -> Bool {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            return true
        } catch { return false }
    }
}

enum FileVault {
    /// Nil when macOS would not say.
    static func isOn() async -> Bool? {
        await Task.detached { () -> Bool? in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/fdesetup")
            process.arguments = ["isactive"]
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            do { try process.run() } catch { return nil }
            process.waitUntilExit()
            switch process.terminationStatus {
            case 0: return true
            case 1: return false
            default: return nil
            }
        }.value
    }
}
