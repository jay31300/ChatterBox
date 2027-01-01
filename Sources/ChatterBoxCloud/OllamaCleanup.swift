import ChatterBoxCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Clean-up through an Ollama server on this Mac, using its native API.
public actor OllamaCleanup: CleanupProvider {
    public nonisolated let id: String
    public nonisolated let location = ProviderLocation.thisMac
    private let model: String
    private let address: LoopbackAddress
    private let keepAlive: String
    private let statusLimit: Duration
    private let transport: any HTTPTransport
    private let prompt: CleanupMessageBuilder
    private var cachedHealth = ProviderHealth.cold
    /// True once `/api/tags` has shown the model to be installed and local.
    private var verified = false

    /// Throws `LoopbackError.notLoopback` for any other address.
    public init(id: String = "ollama-gemma4-e2b", model: String = "gemma4:e2b-it-qat",
                baseURL: String = "http://127.0.0.1:11434", keepAlive: String = "10m", statusLimit: Duration = .seconds(2),
                transport: any HTTPTransport = URLSessionHTTPTransport(bypassProxies: true),
                prompt: @escaping CleanupMessageBuilder) throws {
        self.id = id
        self.model = model
        self.address = try LoopbackAddress(baseURL)
        self.keepAlive = keepAlive
        self.statusLimit = statusLimit
        self.transport = transport
        self.prompt = prompt
    }

    public func health() -> ProviderHealth { cachedHealth }

    /// Reads `/api/tags` and `/api/ps` without loading anything.
    @discardableResult
    public func refreshHealth() async -> ProviderHealth {
        do {
            let deadline = ContinuousClock.Instant.now + statusLimit
            try await verifyLocal(deadline: deadline)
            let loaded: ModelList = try await get("api/ps", deadline: deadline)
            cachedHealth = loaded.models.contains(where: matches) ? .ready : .cold
        } catch {
            note(providerError(from: error))
        }
        return cachedHealth
    }

    public func prepare() async throws {
        await refreshHealth()
        switch cachedHealth {
        case .ready: return
        case .unavailable(let reason): throw ProviderError.notReady(reason)
        case .cold: break
        }
        do {
            // An empty message list asks Ollama to load the model and nothing else.
            _ = try await chat([], options: nil, deadline: .now + .seconds(60))
            cachedHealth = .ready
        } catch {
            let mapped = providerError(from: error)
            note(mapped)
            throw mapped
        }
    }

    public func unload() async {
        guard !Self.looksCloud(model) else { return }
        _ = try? await chat([], options: nil, keepAliveOverride: 0, deadline: .now + .seconds(5))
        if case .ready = cachedHealth { cachedHealth = .cold }
    }

    public func clean(_ request: CleanupRequest) async throws -> CleanupResult {
        do {
            // Checked before any text is sent: a local alias can stand for a cloud model.
            if !verified { try await verifyLocal(deadline: request.deadline) }
            let reply = try await chat(
                prompt(request), options: Options(numPredict: request.maxOutputTokens), deadline: request.deadline)
            guard let message = reply.message, reply.done == true else {
                throw ProviderError.badResponse("malformed body")
            }
            // Older servers omit done_reason; without proof of a natural stop the text is rejected.
            let natural = reply.doneReason == "stop"
            if natural && message.content.isEmpty { throw ProviderError.badResponse("empty reply") }
            cachedHealth = .ready
            return CleanupResult(text: message.content, finishedNaturally: natural,
                                 modelVersion: reply.model ?? model)
        } catch {
            let mapped = providerError(from: error)
            note(mapped)
            throw mapped
        }
    }

    // MARK: Requests

    private func verifyLocal(deadline: ContinuousClock.Instant) async throws {
        verified = false
        guard !Self.looksCloud(model) else { throw ProviderError.notReady("cloud models are refused") }
        let installed: ModelList = try await get("api/tags", deadline: deadline)
        guard let entry = installed.models.first(where: matches) else {
            throw ProviderError.notReady("model is not installed in Ollama")
        }
        guard entry.isLocal else { throw ProviderError.notReady("cloud models are refused") }
        verified = true
    }

    static func looksCloud(_ name: String) -> Bool { name.lowercased().contains("cloud") }

    private func matches(_ entry: ModelList.Entry) -> Bool {
        func full(_ name: String) -> String {
            let last = name.split(separator: "/").last ?? ""
            return last.contains(":") ? name : name + ":latest"
        }
        return [entry.name, entry.model].compactMap { $0 }.contains { full($0) == full(model) }
    }

    private func get<T: Decodable & Sendable>(_ path: String, deadline: ContinuousClock.Instant) async throws -> T {
        try await perform(URLRequest(url: address.url.appendingPathComponent(path)), deadline: deadline)
    }

    private func chat(_ messages: [ChatMessage], options: Options?, keepAliveOverride: Int? = nil,
                      deadline: ContinuousClock.Instant) async throws -> ChatReply {
        var request = URLRequest(url: address.url.appendingPathComponent("api/chat"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(Body(
            model: model, messages: messages, keepAlive: keepAlive,
            keepAliveOverride: keepAliveOverride, options: options))
        let reply: ChatReply = try await perform(request, deadline: deadline)
        if !(reply.remoteHost ?? "").isEmpty || !(reply.remoteModel ?? "").isEmpty {
            verified = false
            throw ProviderError.notReady("cloud models are refused")
        }
        return reply
    }

    private func perform<T: Decodable & Sendable>(_ request: URLRequest,
                                                  deadline: ContinuousClock.Instant) async throws -> T {
        let transport = transport
        let response = try await withDeadline(deadline) { try await transport.send(request) }
        if response.status == 404 { throw ProviderError.notReady("model is not installed in Ollama") }
        if let error = providerError(forStatus: response.status) { throw error }
        guard let value = try? JSONDecoder().decode(T.self, from: response.body) else {
            throw ProviderError.badResponse("malformed body")
        }
        return value
    }

    private func note(_ error: ProviderError) {
        switch error {
        case .notReady(let reason): cachedHealth = .unavailable(reason: reason)
        case .connectionLost:
            verified = false
            cachedHealth = .unavailable(reason: "Ollama is not running")
        default: break
        }
    }

    // MARK: Wire format

    private struct Options: Encodable {
        var temperature = 0
        var numPredict: Int
        enum CodingKeys: String, CodingKey {
            case temperature
            case numPredict = "num_predict"
        }
    }

    private struct Body: Encodable {
        let model: String
        let messages: [ChatMessage]
        let keepAlive: String
        let keepAliveOverride: Int?
        let options: Options?

        enum CodingKeys: String, CodingKey {
            case model, messages, stream, think, options
            case keepAlive = "keep_alive"
        }

        func encode(to encoder: any Encoder) throws {
            var values = encoder.container(keyedBy: CodingKeys.self)
            try values.encode(model, forKey: .model)
            try values.encode(messages, forKey: .messages)
            try values.encode(false, forKey: .stream)
            try values.encode(false, forKey: .think)
            if let keepAliveOverride {
                try values.encode(keepAliveOverride, forKey: .keepAlive)
            } else {
                try values.encode(keepAlive, forKey: .keepAlive)
            }
            try values.encodeIfPresent(options, forKey: .options)
        }
    }

    private struct ChatReply: Decodable, Sendable {
        struct Message: Decodable, Sendable { let content: String }
        let model: String?
        let message: Message?
        let done: Bool?
        let doneReason: String?
        let remoteHost: String?
        let remoteModel: String?
        enum CodingKeys: String, CodingKey {
            case model, message, done
            case doneReason = "done_reason"
            case remoteHost = "remote_host"
            case remoteModel = "remote_model"
        }
    }

    private struct ModelList: Decodable, Sendable {
        struct Entry: Decodable, Sendable {
            let name: String?
            let model: String?
            let remoteHost: String?
            let remoteModel: String?
            var isLocal: Bool {
                (remoteHost ?? "").isEmpty && (remoteModel ?? "").isEmpty
                    && ![name, model].compactMap { $0 }.contains(where: OllamaCleanup.looksCloud)
            }
            enum CodingKeys: String, CodingKey {
                case name, model
                case remoteHost = "remote_host"
                case remoteModel = "remote_model"
            }
        }
        let models: [Entry]
    }
}
