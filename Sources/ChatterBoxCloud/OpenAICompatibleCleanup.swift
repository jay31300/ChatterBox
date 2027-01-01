import ChatterBoxCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct ChatMessage: Sendable, Equatable, Codable {
    public enum Role: String, Sendable, Codable { case system, user, assistant }
    public var role: Role
    public var content: String
    public init(role: Role, content: String) {
        self.role = role
        self.content = content
    }
}

public typealias CleanupMessageBuilder = @Sendable (CleanupRequest) -> [ChatMessage]

/// Clean-up over the OpenAI-style chat completions API, as served by Cerebras and Groq.
public actor OpenAICompatibleCleanup: CleanupProvider {
    public struct Host: Sendable, Equatable {
        public var id: String
        public var service: KeyService
        public var baseURL: URL
        public var model: String

        public static let cerebras = Host(id: "cerebras-qwen-3.8-27b", service: .cerebras,
                                          baseURL: constantURL("https://api.cerebras.ai/v1"), model: "qwen-3.8-27b")
        public static let groq = Host(id: "groq-qwen-3.8-27b", service: .groq,
                                      baseURL: constantURL("https://api.groq.com/openai/v1"), model: "qwen/qwen3.8-27b")
    }

    public nonisolated let id: String
    public nonisolated let location = ProviderLocation.cloud
    private let host: Host
    private let keys: any KeyProvider
    private let transport: any HTTPTransport
    private let statusLimit: Duration
    private let prompt: CleanupMessageBuilder
    private var cachedHealth = ProviderHealth.cold

    public init(host: Host, keys: any KeyProvider, transport: any HTTPTransport = URLSessionHTTPTransport(),
                statusLimit: Duration = .seconds(3),
                prompt: @escaping CleanupMessageBuilder) {
        self.id = host.id
        self.host = host
        self.keys = keys
        self.transport = transport
        self.statusLimit = statusLimit
        self.prompt = prompt
    }

    public func health() -> ProviderHealth { cachedHealth }

    /// Lists models, which carries no dictation, to open the connection early and check the key.
    public func prepare() async throws {
        do {
            let response = try await send(path: "models", body: nil, deadline: .now + statusLimit)
            if let error = providerError(forStatus: response.status) { throw error }
            cachedHealth = .ready
        } catch {
            let mapped = providerError(from: error)
            note(mapped)
            throw mapped
        }
    }

    public func unload() { cachedHealth = .cold }

    public func clean(_ request: CleanupRequest) async throws -> CleanupResult {
        do {
            let body = try JSONEncoder().encode(Body(
                model: host.model, messages: prompt(request),
                maxCompletionTokens: request.maxOutputTokens))
            let response = try await send(path: "chat/completions", body: body, deadline: request.deadline)
            if let error = providerError(forStatus: response.status) { throw error }
            let result = try Self.parse(response.body, fallbackModel: host.model)
            cachedHealth = .ready
            return result
        } catch {
            let mapped = providerError(from: error)
            note(mapped)
            throw mapped
        }
    }

    private func send(path: String, body: Data?, deadline: ContinuousClock.Instant) async throws -> HTTPResponse {
        let keys = keys, transport = transport, service = host.service
        let url = host.baseURL.appendingPathComponent(path)
        return try await withDeadline(deadline) {
            var request = URLRequest(url: url)
            request.setValue("Bearer \(try await keys.requiredKey(for: service))", forHTTPHeaderField: "Authorization")
            if let body {
                request.httpMethod = "POST"
                request.httpBody = body
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
            return try await transport.send(request)
        }
    }

    private func note(_ error: ProviderError) {
        switch error {
        case .unauthorised: cachedHealth = .unavailable(reason: "API key rejected")
        case .notReady(let reason): cachedHealth = .unavailable(reason: reason)
        default: break  // Transient faults are the health tracker's business.
        }
    }

    static func parse(_ data: Data, fallbackModel: String) throws -> CleanupResult {
        guard let reply = try? JSONDecoder().decode(Reply.self, from: data),
              let choice = reply.choices.first, let reason = choice.finishReason else {
            throw ProviderError.badResponse("malformed body")
        }
        let natural = reason == "stop"
        let text = choice.message.content ?? ""
        if natural && text.isEmpty { throw ProviderError.badResponse("empty reply") }
        return CleanupResult(text: text, finishedNaturally: natural, modelVersion: reply.model ?? fallbackModel)
    }

    private struct Body: Encodable {
        let model: String
        let messages: [ChatMessage]
        let maxCompletionTokens: Int
        let temperature = 0
        /// Both hosts document "none" as switching Qwen's reasoning off.
        let reasoningEffort = "none"
        let stream = false

        enum CodingKeys: String, CodingKey {
            case model, messages, temperature, stream
            case maxCompletionTokens = "max_completion_tokens"
            case reasoningEffort = "reasoning_effort"
        }
    }

    private struct Reply: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable { let content: String? }
            let message: Message
            let finishReason: String?
            enum CodingKeys: String, CodingKey {
                case message
                case finishReason = "finish_reason"
            }
        }
        let model: String?
        let choices: [Choice]
    }
}

/// For URLs written in this source; a typo fails the first test that touches it.
private func constantURL(_ string: String) -> URL {
    guard let url = URL(string: string) else { preconditionFailure("bad constant URL") }
    return url
}
