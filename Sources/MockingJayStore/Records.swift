import MockingJayCore
import Foundation

/// The parts of an `InsertionTarget` worth keeping.
public struct StoredTarget: Sendable, Codable, Equatable {
    public var bundleID: String
    public var appName: String
    public var category: AppCategory

    public init(bundleID: String, appName: String, category: AppCategory) {
        self.bundleID = bundleID
        self.appName = appName
        self.category = category
    }
}

public struct DictationRecord: Sendable, Equatable, Identifiable {
    public var id: UUID
    public var startedAt: Date
    public var target: StoredTarget?
    public var rawText: String?
    public var finalText: String?
    public var finalSource: FinalTextSource?
    public var speechProvider: String?
    public var cleanupProvider: String?
    /// Nil while recording, or after a crash.
    public var outcome: DictationOutcome?
    public var hasAudio: Bool

    public var bestText: String? { finalText ?? rawText }
}

public struct DictionaryTerm: Sendable, Equatable, Identifiable {
    public var id: UUID
    /// How the word should be written.
    public var term: String
    /// What the recogniser tends to hear instead, if anything.
    public var soundsLike: String?
    public var lastUsedAt: Date?
}

public struct Snippet: Sendable, Equatable, Identifiable {
    public var id: UUID
    public var phrase: String
    public var expansion: String
    public var lastUsedAt: Date?
}

public struct PerformanceEntry: Sendable, Equatable {
    public var dictationID: UUID
    public var recordedAt: Date
    public var speechProvider: String?
    public var cleanupProvider: String?
    public var timings: DictationTimings
}

public struct SpendStatus: Sendable, Equatable {
    public enum Level: String, Sendable { case ok, warn, stop }
    public static let warnAtAUD = 10.0
    public static let stopAtAUD = 23.0

    public var totalAUD: Double
    public var level: Level {
        totalAUD >= Self.stopAtAUD ? .stop : totalAUD >= Self.warnAtAUD ? .warn : .ok
    }
}
