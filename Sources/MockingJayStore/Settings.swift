import MockingJayCore
import Foundation

public enum DictationHotkey: String, Sendable, Codable, CaseIterable {
    case fn, rightOption
}

public enum HotkeyMode: String, Sendable, Codable, CaseIterable {
    case hold, toggle
}

public enum AudioRetention: Sendable, Codable, Equatable {
    case days(Int)
    /// Audio is removed as soon as a dictation ends.
    case never
}

public struct AppSettings: Sendable, Codable, Equatable {
    public static let currentVersion = 1

    public var cloudSpeechEnabled = false
    public var cloudCleanupEnabled = false
    public var nothingLeavesThisMac = true
    public var cleanupLevel = CleanupLevel.light
    public var hotkey = DictationHotkey.fn
    public var hotkeyMode = HotkeyMode.hold
    public var audioRetention = AudioRetention.days(14)
    /// Nil keeps text until it is deleted.
    public var textRetentionDays: Int?
    /// Suggested words the user said no to, in lower case. Kept here because this file is encrypted.
    public var declinedWords: [String] = []

    public var allowsCloudSpeech: Bool { cloudSpeechEnabled && !nothingLeavesThisMac }
    public var allowsCloudCleanup: Bool { cloudCleanupEnabled && !nothingLeavesThisMac }

    public init() {}

    /// Missing fields take their defaults, so adding a setting does not lose the others.
    public init(from decoder: any Decoder) throws {
        self.init()
        let values = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, into field: inout T) throws {
            if let value = try values.decodeIfPresent(T.self, forKey: key) { field = value }
        }
        try read(.cloudSpeechEnabled, into: &cloudSpeechEnabled)
        try read(.cloudCleanupEnabled, into: &cloudCleanupEnabled)
        try read(.nothingLeavesThisMac, into: &nothingLeavesThisMac)
        try read(.cleanupLevel, into: &cleanupLevel)
        try read(.hotkey, into: &hotkey)
        try read(.hotkeyMode, into: &hotkeyMode)
        try read(.audioRetention, into: &audioRetention)
        try read(.declinedWords, into: &declinedWords)
        textRetentionDays = try values.decodeIfPresent(Int.self, forKey: .textRetentionDays)
    }
}
