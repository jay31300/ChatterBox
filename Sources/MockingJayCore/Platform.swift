import Foundation

// What the session controller needs from the Mac. Implemented for real in MockingJayMac
// and by fakes in MockingJayTestKit.

public protocol AudioCapture: Sendable {
    /// Starts the microphone. The stream's first element is the first real audio.
    func start() async throws -> AsyncThrowingStream<AudioChunk, any Error>
    /// Stops the microphone and finishes the stream after all captured audio is delivered.
    func stop() async
    func deviceName() async -> String
}

/// The place text should go. Captured at key-down and compared before insertion.
public struct InsertionTarget: Sendable, Equatable {
    public var bundleID: String
    public var appName: String
    public var processID: Int32
    /// Opaque fingerprint of the focused element, when Accessibility can provide one.
    public var elementID: String?
    public var isSecureField: Bool
    public var hasTextField: Bool
    public var category: AppCategory

    public init(bundleID: String, appName: String, processID: Int32, elementID: String? = nil,
                isSecureField: Bool = false, hasTextField: Bool = true, category: AppCategory = .other) {
        self.bundleID = bundleID
        self.appName = appName
        self.processID = processID
        self.elementID = elementID
        self.isSecureField = isSecureField
        self.hasTextField = hasTextField
        self.category = category
    }
}

public enum InsertionOutcome: Sendable, Equatable {
    case confirmed
    /// Sent, but the target never proved it read the text. Never retried automatically.
    case unconfirmed
    /// Nothing was sent. The text was left on the clipboard.
    case refused(InsertionRefusal)
}

public enum InsertionRefusal: String, Sendable, Codable {
    case secureField, focusChanged, noTextField, permissionMissing
}

public protocol TextInserter: Sendable {
    func currentTarget() async -> InsertionTarget?
    /// Must re-check focus against `expected` immediately before inserting.
    func insert(_ text: String, expecting expected: InsertionTarget) async -> InsertionOutcome
    /// Undo the last insertion and put `text` there instead. Returns false if it was not safe.
    func replaceLastInsertion(with text: String) async -> Bool
}

/// Durable storage. Every call must be on disk before it returns.
public protocol DictationStore: Sendable {
    func begin(id: UUID, startedAt: Date, target: InsertionTarget?) async throws
    func appendAudio(id: UUID, _ chunk: AudioChunk) async throws
    func saveRaw(id: UUID, text: String, speechProvider: String) async throws
    func saveFinal(id: UUID, text: String, source: FinalTextSource, cleanupProvider: String?) async throws
    func saveOutcome(id: UUID, _ outcome: DictationOutcome) async throws
    func saveTimings(id: UUID, _ timings: DictationTimings) async throws
    /// Removes every trace, audio included. For stray taps and key combinations, which are not dictations.
    func discard(id: UUID) async throws
}

public enum FinalTextSource: String, Sendable, Codable {
    /// Clean-up was not needed or was switched off.
    case rules
    /// The clean-up model's text passed the output check.
    case cleanup
    /// Clean-up failed, was late, or failed its check. Shown with the "original" marker.
    case fallback
}

public enum DictationOutcome: String, Sendable, Codable {
    case inserted, insertedUnconfirmed, notInserted, cancelled, discarded, noSpeech, failed
}

/// Milliseconds after key release, except `firstAudio`, which is after key-down.
public struct DictationTimings: Sendable, Codable, Equatable {
    public var firstAudio: Int?
    public var audioEnd: Int?
    public var transcript: Int?
    public var cleanupStart: Int?
    public var cleanupEnd: Int?
    public var inserted: Int?
    public init() {}
}
