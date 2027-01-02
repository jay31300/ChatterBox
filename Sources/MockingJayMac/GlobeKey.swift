import Foundation

public enum GlobeKeyAction: Int, Sendable, Codable {
    case doNothing = 0, changeInputSource = 1, showEmoji = 2, startDictation = 3
}

/// The "Press Globe key to" setting. Left alone, macOS runs its own action when Fn is tapped.
/// Apple does not document the key, and a change may only apply after logging out and in.
public struct GlobeKeySetting: Sendable {
    public enum Reading: Sendable, Equatable {
        case action(GlobeKeyAction)
        /// Never changed by the user, so macOS uses its own default.
        case systemDefault
        case unknown(Int)
    }

    private static let key = "AppleFnUsageType"
    private static let backupKey = "GlobeKeyOriginalValue"
    private static let wasUnset = -1

    private let domain: String
    private let backupDomain: String

    public init() {
        self.init(domain: "com.apple.HIToolbox",
                  backupDomain: Bundle.main.bundleIdentifier ?? "mockingjay.dev")
    }

    init(domain: String, backupDomain: String) {
        self.domain = domain
        self.backupDomain = backupDomain
    }

    public func read() -> Reading {
        guard let raw = integer(Self.key, in: domain) else { return .systemDefault }
        return GlobeKeyAction(rawValue: raw).map(Reading.action) ?? .unknown(raw)
    }

    public var canRestore: Bool { integer(Self.backupKey, in: backupDomain) != nil }

    /// Saves the user's choice first, so it can be put back even after a crash.
    @discardableResult
    public func setToDoNothing() -> Bool {
        let current = integer(Self.key, in: domain)
        if current == GlobeKeyAction.doNothing.rawValue { return true }
        guard store(current ?? Self.wasUnset, Self.backupKey, in: backupDomain) else { return false }
        return store(GlobeKeyAction.doNothing.rawValue, Self.key, in: domain)
    }

    /// Puts the original back, unless the user has since chosen something else.
    @discardableResult
    public func restore() -> Bool {
        guard let original = integer(Self.backupKey, in: backupDomain) else { return false }
        if integer(Self.key, in: domain) == GlobeKeyAction.doNothing.rawValue {
            guard store(original == Self.wasUnset ? nil : original, Self.key, in: domain) else { return false }
        }
        return store(nil, Self.backupKey, in: backupDomain)
    }

    private func integer(_ key: String, in domain: String) -> Int? {
        CFPreferencesAppSynchronize(domain as CFString)
        let value = CFPreferencesCopyAppValue(key as CFString, domain as CFString)
        return (value as? NSNumber)?.intValue
    }

    private func store(_ value: Int?, _ key: String, in domain: String) -> Bool {
        CFPreferencesSetAppValue(key as CFString, value.map { NSNumber(value: $0) }, domain as CFString)
        return CFPreferencesAppSynchronize(domain as CFString)
    }
}
