import AppKit
import ApplicationServices
import AVFoundation
@preconcurrency import Carbon.HIToolbox
import Foundation
import IOKit.hid

public enum PermissionGrant: String, Sendable, Codable {
    case notAsked, denied, granted
}

/// The permission Apple has renamed three times. On macOS 27.3 and later it can be given for
/// chosen apps only, which looks granted to older checks but drops our Cmd+V without an error.
public enum SystemControlState: String, Sendable, Codable, CaseIterable {
    case none, chosenAppsOnly, full
}

public enum SettingsPane: String, Sendable, CaseIterable {
    case microphone, inputMonitoring, systemControl, keyboard

    // Apple does not document these links. The old Accessibility link is reused on 27.3.
    var link: String {
        switch self {
        case .microphone: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
        case .inputMonitoring: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
        case .systemControl: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        case .keyboard: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension"
        }
    }
}

public enum Permissions {
    // MARK: Microphone

    public static func microphone() -> PermissionGrant {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: .granted
        case .notDetermined: .notAsked
        case .denied, .restricted: .denied
        @unknown default: .denied
        }
    }

    public static func requestMicrophone() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .audio)
    }

    // MARK: Input Monitoring

    public static func inputMonitoring() -> PermissionGrant {
        let access = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)
        if access == kIOHIDAccessTypeGranted { return .granted }
        return access == kIOHIDAccessTypeDenied ? .denied : .notAsked
    }

    /// A second opinion from Core Graphics, shown by the probe because the two may disagree.
    public static func canListenAccordingToCoreGraphics() -> Bool {
        CGPreflightListenEventAccess()
    }

    /// Shows Apple's prompt the first time only. Returns whether access exists now.
    @discardableResult
    public static func requestInputMonitoring() -> Bool {
        CGRequestListenEventAccess()
    }

    // MARK: System control

    // Written out because the SDK's own constant is a global variable, which Swift 6 rejects,
    // and because the target-bundle option is missing from older SDKs.
    private static let promptOption = "AXTrustedCheckOptionPrompt"
    private static let targetOption = "AXTrustedCheckOptionTargetBundleIdentifier"

    public static func systemControl() -> SystemControlState {
        guard AXIsProcessTrusted() else { return .none }
        guard #available(macOS 27.3, *) else { return .full }
        return isTrusted(target: "*") ? .full : .chosenAppsOnly
    }

    /// Whether Accessibility calls into one particular app are allowed.
    public static func canControl(bundleID: String) -> Bool {
        guard AXIsProcessTrusted() else { return false }
        guard #available(macOS 27.3, *) else { return true }
        return isTrusted(target: "*") || isTrusted(target: bundleID)
    }

    private static func isTrusted(target: String) -> Bool {
        let options: NSDictionary = [targetOption: target]
        return AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    /// Before 27.3 this shows Apple's prompt. From 27.3 there is no prompt: it only adds the app to
    /// "Recently Requested" in System Settings, so open `.systemControl` afterwards.
    public static func requestSystemControl() {
        if #available(macOS 27.3, *) {
            _ = CGRequestPostEventAccess()
        } else {
            let options: NSDictionary = [promptOption: true]
            _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
        }
    }

    public static func systemControlName(
        for version: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion
    ) -> String {
        if version.majorVersion < 27 { return "Accessibility" }
        if version.majorVersion == 27, version.minorVersion < 3 { return "Device Control and Data Access" }
        return "System & App Protection Override"
    }

    /// Whether this version of macOS lets someone pick "Choose Apps" instead of full control.
    public static func hasChooseApps(
        for version: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion
    ) -> Bool {
        version.majorVersion > 27 || (version.majorVersion == 27 && version.minorVersion >= 3)
    }

    @MainActor @discardableResult
    public static func open(_ pane: SettingsPane) -> Bool {
        guard let url = URL(string: pane.link) else { return false }
        return NSWorkspace.shared.open(url)
    }
}

/// Secure Input hides ordinary key presses from every app. macOS sends no notice, so it is polled.
public enum SecureInput {
    public static var isOn: Bool { IsSecureEventInputEnabled() }

    /// Yields the current value, then every change, until the consumer stops.
    public static func changes(every interval: Duration = .milliseconds(500)) -> AsyncStream<Bool> {
        AsyncStream { continuation in
            let task = Task {
                var last: Bool?
                while !Task.isCancelled {
                    let now = isOn
                    if now != last {
                        last = now
                        continuation.yield(now)
                    }
                    try? await Task.sleep(for: interval)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
