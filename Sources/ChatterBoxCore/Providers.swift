import Foundation

/// Where a provider does its work. This is what enforces "Nothing leaves this Mac".
public enum ProviderLocation: String, Sendable, Codable, CaseIterable {
    case inApp, thisMac, cloud
    public var leavesMac: Bool { self == .cloud }
}

public enum ProviderHealth: Sendable, Equatable {
    case ready
    case cold
    case unavailable(reason: String)
}

public enum ProviderError: Error, Sendable, Equatable {
    case notReady(String)
    case unauthorised
    case rateLimited
    case timedOut
    case badResponse(String)
    case connectionLost
    case cancelled
}

public protocol ModelProvider: Sendable {
    /// Stable identifier, also used in the catalogue, settings and performance log.
    var id: String { get }
    var location: ProviderLocation { get }
    /// Returns a cached answer. Never call the network from here.
    func health() async -> ProviderHealth
    /// Load or warm up. Called at key-down and when idle.
    func prepare() async throws
    func unload() async
}

// MARK: Speech

/// Mono 16 kHz Float32 samples in -1...1. Every recogniser takes this format.
public struct AudioChunk: Sendable, Equatable {
    public static let sampleRate = 16_000
    public let samples: [Float]
    public init(_ samples: [Float]) { self.samples = samples }
    public var duration: Duration { .milliseconds(samples.count * 1000 / Self.sampleRate) }
}

public protocol SpeechProvider: ModelProvider {
    func start(vocabulary: [String]) async throws -> any SpeechSession
}

public protocol SpeechSession: Sendable {
    func append(_ chunk: AudioChunk) async throws
    /// Best text so far. May be empty for recognisers that only work at the end.
    func partial() async -> String
    /// No more audio will come. Returns the full transcript, or throws `ProviderError.timedOut`.
    func finish(by deadline: ContinuousClock.Instant) async throws -> String
    func cancel() async
}

// MARK: Clean-up

public enum CleanupLevel: String, Sendable, Codable, CaseIterable {
    case none, light, medium
}

public enum AppCategory: String, Sendable, Codable, CaseIterable {
    case email, workChat, personalChat, aiChat, code, terminal, document, other
}

public struct CleanupRequest: Sendable, Equatable {
    public var transcript: String
    public var vocabulary: [String]
    public var appCategory: AppCategory
    public var level: CleanupLevel
    public var maxOutputTokens: Int
    public var deadline: ContinuousClock.Instant

    public init(transcript: String, vocabulary: [String] = [], appCategory: AppCategory = .other,
                level: CleanupLevel = .light, maxOutputTokens: Int = 512,
                deadline: ContinuousClock.Instant) {
        self.transcript = transcript
        self.vocabulary = vocabulary
        self.appCategory = appCategory
        self.level = level
        self.maxOutputTokens = maxOutputTokens
        self.deadline = deadline
    }
}

public struct CleanupResult: Sendable, Equatable {
    public var text: String
    /// False means the model was cut off. Callers must reject the text.
    public var finishedNaturally: Bool
    public var modelVersion: String

    public init(text: String, finishedNaturally: Bool, modelVersion: String) {
        self.text = text
        self.finishedNaturally = finishedNaturally
        self.modelVersion = modelVersion
    }
}

public protocol CleanupProvider: ModelProvider {
    func clean(_ request: CleanupRequest) async throws -> CleanupResult
}
