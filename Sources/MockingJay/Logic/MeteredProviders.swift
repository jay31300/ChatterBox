import MockingJayCloud
import MockingJayCore
import Synchronization

/// Estimated prices, for the spending limit. Real bills come from the providers.
enum CloudPrices {
    private static let usdPerAUD = 0.649
    /// The dearer of two published figures, with dictionary terms, so the estimate errs high.
    private static let deepgramUSDPerHour = 0.541

    static func speech(seconds: Double) -> Double { seconds / 3_600 * deepgramUSDPerHour / usdPerAUD }

    static func cleanup(host: CloudCleanupHost, promptCharacters: Int, replyCharacters: Int) -> Double {
        // US dollars per million tokens. English runs at about four characters a token.
        let (input, output) = host == .cerebras ? (0.99, 1.49) : (0.80, 4.00)
        let usd = (Double(promptCharacters) * input + Double(replyCharacters) * output) / 4 / 1_000_000
        return usd / usdPerAUD
    }
}

/// Where cloud providers report what they cost and how they behaved.
struct CloudMeter: Sendable {
    var health: ProviderHealthTracker
    /// Estimated Australian dollars, and the provider's identifier.
    var spent: @Sendable (Double, String) async -> Void
    var permit: CloudPermit
}

/// Adds spending and health records to a cloud recogniser. Its identity and location are unchanged,
/// so the privacy check still sees a cloud provider.
struct MeteredSpeech: SpeechProvider {
    let base: any SpeechProvider
    let meter: CloudMeter

    var id: String { base.id }
    var location: ProviderLocation { base.location }

    func health() async -> ProviderHealth {
        await meter.health.isPaused(id) ? .unavailable(reason: "Paused after repeated failures") : await base.health()
    }
    func prepare() async throws { try await base.prepare() }
    func unload() async { await base.unload() }

    func start(vocabulary: [String]) async throws -> any SpeechSession {
        guard meter.permit.allowsSpeech else { throw CloudPermit.refusal }
        guard await !meter.health.isPaused(id) else { throw ProviderError.notReady("paused after repeated failures") }
        do {
            return Session(base: try await base.start(vocabulary: vocabulary), id: id, meter: meter)
        } catch {
            await meter.health.recordFailure(for: id, error: error as? ProviderError ?? .connectionLost)
            throw error
        }
    }

    private final class Session: SpeechSession {
        private let base: any SpeechSession
        private let id: String
        private let meter: CloudMeter
        private let samples = Mutex(0)

        init(base: any SpeechSession, id: String, meter: CloudMeter) {
            self.base = base
            self.id = id
            self.meter = meter
        }

        func append(_ chunk: AudioChunk) async throws {
            try await checkPermission()
            samples.withLock { $0 += chunk.samples.count }
            try await base.append(chunk)
        }

        func partial() async -> String { await base.partial() }

        func finish(by deadline: ContinuousClock.Instant) async throws -> String {
            try await checkPermission()
            let started = ContinuousClock.now
            do {
                let text = try await base.finish(by: deadline)
                await meter.health.recordSuccess(for: id, latency: .now - started)
                await settle()
                return text
            } catch {
                await meter.health.recordFailure(for: id, error: error as? ProviderError ?? .connectionLost)
                await settle()
                throw error
            }
        }

        func cancel() async {
            await base.cancel()
            await settle()
        }

        private func checkPermission() async throws {
            guard !meter.permit.allowsSpeech else { return }
            await cancel()
            throw CloudPermit.refusal
        }

        /// Sound that was sent is charged for even when its text is not used, but only once.
        private func settle() async {
            let count = samples.withLock { value in
                defer { value = 0 }
                return value
            }
            guard count > 0 else { return }
            await meter.spent(CloudPrices.speech(seconds: Double(count) / Double(AudioChunk.sampleRate)), id)
        }
    }
}

/// The same for a cloud clean-up model.
struct MeteredCleanup: CleanupProvider {
    let base: any CleanupProvider
    let host: CloudCleanupHost
    let meter: CloudMeter

    var id: String { base.id }
    var location: ProviderLocation { base.location }

    func health() async -> ProviderHealth {
        await meter.health.isPaused(id) ? .unavailable(reason: "Paused after repeated failures") : await base.health()
    }
    func prepare() async throws { try await base.prepare() }
    func unload() async { await base.unload() }

    func clean(_ full: CleanupRequest) async throws -> CleanupResult {
        // The dictionary can hold private names, so the cloud is told only of close matches.
        var request = full
        request.vocabulary = PersonalDictionary(full.vocabulary.map { DictionaryEntry(term: $0) })
            .relevantTerms(for: full.transcript, closeness: 0.75)
        let started = ContinuousClock.now
        let prompt = cleanupMessages(for: request).reduce(0) { $0 + $1.content.count }
        guard meter.permit.allowsCleanup else { throw CloudPermit.refusal }
        do {
            let result = try await base.clean(request)
            await meter.health.recordSuccess(for: id, latency: .now - started)
            await charge(prompt, result.text.count)
            return result
        } catch {
            let problem = error as? ProviderError ?? (error is CancellationError ? .cancelled : .connectionLost)
            await meter.health.recordFailure(for: id, error: problem)
            // A request that was given up on has still been read, and probably answered.
            if problem == .timedOut || problem == .cancelled { await charge(prompt, request.transcript.count) }
            throw error
        }
    }

    private func charge(_ prompt: Int, _ reply: Int) async {
        await meter.spent(CloudPrices.cleanup(host: host, promptCharacters: prompt, replyCharacters: reply), id)
    }
}

/// The versioned clean-up instructions, in the shape the chat services expect.
@Sendable func cleanupMessages(for request: CleanupRequest) -> [ChatMessage] {
    guard let prompt = CleanupPrompt.build(
        transcript: request.transcript, vocabulary: request.vocabulary, appCategory: request.appCategory,
        level: request.level) else { return [] }
    return [ChatMessage(role: .system, content: prompt.system)] + prompt.messages.map {
        ChatMessage(role: $0.role == .user ? .user : .assistant, content: $0.content)
    }
}
