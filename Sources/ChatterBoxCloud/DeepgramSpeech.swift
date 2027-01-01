import ChatterBoxCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Streaming speech recognition on Deepgram's Australian endpoint.
public actor DeepgramSpeech: SpeechProvider {
    public nonisolated let id: String
    public nonisolated let location = ProviderLocation.cloud
    private let keys: any KeyProvider
    private let transport: any WebSocketTransport
    private let keepAliveInterval: Duration
    private var cachedHealth = ProviderHealth.cold

    public init(id: String = "deepgram-nova-3-en-au", keys: any KeyProvider,
                transport: any WebSocketTransport = URLSessionWebSocketTransport(),
                keepAliveInterval: Duration = .seconds(4)) {
        self.id = id
        self.keys = keys
        self.transport = transport
        self.keepAliveInterval = keepAliveInterval
    }

    public func health() -> ProviderHealth { cachedHealth }

    /// Only checks for a key. The socket is opened by `start`, so that no idle stream is billed or held.
    public func prepare() async throws {
        do {
            _ = try await keys.requiredKey(for: .deepgram)
            if cachedHealth != .ready { cachedHealth = .ready }
        } catch {
            cachedHealth = .unavailable(reason: "no deepgram API key")
            throw error
        }
    }

    public func unload() { cachedHealth = .cold }

    public func start(vocabulary: [String]) async throws -> any SpeechSession {
        var request = URLRequest(url: try Self.listenURL(vocabulary: vocabulary))
        request.setValue("Token \(try await keys.requiredKey(for: .deepgram))", forHTTPHeaderField: "Authorization")
        let transport = transport, connecting = request
        do {
            let connection = try await withDeadline(.now + .seconds(5)) {
                try await transport.connect(connecting)
            }
            let session = DeepgramSession(connection: connection) { [weak self] error in
                await self?.note(error)
            }
            await session.begin(keepAliveInterval: keepAliveInterval)
            return session
        } catch {
            let mapped = providerError(from: error)
            note(mapped)
            throw mapped
        }
    }

    private func note(_ error: ProviderError) {
        if error == .unauthorised { cachedHealth = .unavailable(reason: "API key rejected") }
    }

    // MARK: Request

    static let endpoint = "wss://api.au.deepgram.com/v1/listen"

    static func listenURL(vocabulary: [String]) throws -> URL {
        var query = [
            ("model", "nova-3"), ("language", "en-AU"),
            ("encoding", "linear16"), ("sample_rate", String(AudioChunk.sampleRate)), ("channels", "1"),
            ("interim_results", "true"), ("smart_format", "true"),
            ("mip_opt_out", "true"),
        ]
        let terms = keyterms(from: vocabulary)
        // Keeps names in the dictionary out of Deepgram's usage records.
        if !terms.isEmpty { query.append(("redact_usage", "true")) }
        query += terms.map { ("keyterm", $0) }

        // Stricter than .urlQueryAllowed, which would let "&" and "+" inside a term change the query.
        let safe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        let encoded = query.map { name, value in
            "\(name)=\(value.addingPercentEncoding(withAllowedCharacters: safe) ?? "")"
        }.joined(separator: "&")
        guard let url = URL(string: "\(endpoint)?\(encoded)") else {
            throw ProviderError.badResponse("could not build the request")
        }
        return url
    }

    /// Deepgram rejects a connection over 500 keyterm tokens. Its tokeniser is not public, so each
    /// term is counted generously and the total stops short of the limit.
    static func keyterms(from vocabulary: [String], maxTerms: Int = 100, maxTokens: Int = 450) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        var tokens = 0
        for raw in vocabulary {
            let term = raw.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            guard !term.isEmpty, seen.insert(term.lowercased()).inserted else { continue }
            let words = term.split(separator: " ").count
            let cost = max(words, (term.utf8.count + 2) / 3)
            guard tokens + cost <= maxTokens else { continue }
            tokens += cost
            result.append(term)
            if result.count == maxTerms { break }
        }
        return result
    }
}

actor DeepgramSession: SpeechSession {
    private enum State: Equatable {
        case streaming, finishing, complete
        case failed(ProviderError)
    }

    private let connection: any WebSocketConnection
    private let onError: @Sendable (ProviderError) async -> Void
    private let outbound: AsyncStream<WebSocketMessage>
    private let outboundInput: AsyncStream<WebSocketMessage>.Continuation
    private var tasks: [Task<Void, Never>] = []
    private var state = State.streaming
    private var finals: [String] = []
    private var interim = ""
    private var sawFromFinalize = false
    private var lastAudio = ContinuousClock.Instant.now
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(connection: any WebSocketConnection, onError: @escaping @Sendable (ProviderError) async -> Void) {
        self.connection = connection
        self.onError = onError
        (outbound, outboundInput) = AsyncStream.makeStream(of: WebSocketMessage.self)
    }

    func begin(keepAliveInterval: Duration) {
        let connection = connection, outbound = outbound
        // One sender keeps audio and control messages in order without making `append` wait on the network.
        tasks.append(Task { [weak self] in
            for await message in outbound {
                do {
                    try await connection.send(message)
                } catch {
                    await self?.connectionEnded(providerError(from: error))
                    return
                }
            }
        })
        tasks.append(Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let message = try await connection.receive()
                    guard let self else { return }
                    await self.handle(message)
                } catch {
                    await self?.connectionEnded(providerError(from: error))
                    return
                }
            }
        })
        tasks.append(Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: keepAliveInterval) } catch { return }
                await self?.keepAliveIfQuiet(keepAliveInterval)
            }
        })
    }

    func append(_ chunk: AudioChunk) throws {
        switch state {
        case .streaming: break
        case .failed(let error): throw error
        case .finishing, .complete: throw ProviderError.notReady("session has finished")
        }
        // An empty binary frame is read by Deepgram as the end of the stream.
        guard !chunk.samples.isEmpty else { return }
        lastAudio = .now
        outboundInput.yield(.data(Self.linear16(chunk.samples)))
    }

    func partial() -> String {
        (finals + [interim]).filter { !$0.isEmpty }.joined(separator: " ")
    }

    func finish(by deadline: ContinuousClock.Instant) async throws -> String {
        switch state {
        case .failed(let error): throw error
        case .complete: return transcript
        case .streaming:
            state = .finishing
            outboundInput.yield(.text(#"{"type":"Finalize"}"#))
            outboundInput.yield(.text(#"{"type":"CloseStream"}"#))
        case .finishing: break
        }
        do {
            try await withDeadline(deadline) { await self.settled() }
        } catch {
            let mapped = providerError(from: error)
            // Everything flushed by Finalize has arrived; only the closing metadata is late.
            if mapped == .timedOut && sawFromFinalize && state == .finishing {
                end(.complete)
            } else if state != .complete {
                if state == .finishing { end(.failed(mapped)) }
                throw mapped
            }
        }
        if case .failed(let error) = state { throw error }
        return transcript
    }

    func cancel() {
        finals = []
        interim = ""
        end(.failed(.cancelled))
    }

    // MARK: Internals

    private var transcript: String { finals.filter { !$0.isEmpty }.joined(separator: " ") }

    private func settled() async {
        guard state == .finishing else { return }
        await withCheckedContinuation { waiters.append($0) }
    }

    private func end(_ final: State) {
        switch state {
        case .complete: return
        case .failed where final != .failed(.cancelled): return
        default: break
        }
        state = final
        outboundInput.finish()
        tasks.forEach { $0.cancel() }
        tasks = []
        waiters.forEach { $0.resume() }
        waiters = []
        let connection = connection
        Task { await connection.close() }
    }

    private func fail(_ error: ProviderError) async {
        guard state == .streaming || state == .finishing else { return }
        end(.failed(error))
        await onError(error)
    }

    /// A close is only a success if Deepgram had already confirmed the flush. Reconnecting would
    /// lose audio already sent, so the caller falls back to the local recogniser instead.
    private func connectionEnded(_ error: ProviderError) async {
        if state == .finishing && sawFromFinalize {
            end(.complete)
        } else {
            await fail(error == .cancelled ? .connectionLost : error)
        }
    }

    private func keepAliveIfQuiet(_ interval: Duration) {
        guard state == .streaming, ContinuousClock.now - lastAudio >= interval else { return }
        outboundInput.yield(.text(#"{"type":"KeepAlive"}"#))
    }

    private func handle(_ message: WebSocketMessage) async {
        guard state == .streaming || state == .finishing else { return }
        let data: Data
        switch message {
        case .text(let text): data = Data(text.utf8)
        case .data(let bytes): data = bytes
        }
        guard let header = try? JSONDecoder().decode(Header.self, from: data) else {
            return await fail(.badResponse("malformed message"))
        }
        switch header.type {
        case "Results":
            guard let results = try? JSONDecoder().decode(Results.self, from: data),
                  let text = results.channel.alternatives.first?.transcript else {
                return await fail(.badResponse("malformed results"))
            }
            if results.isFinal == true {
                if !text.isEmpty { finals.append(text) }
                interim = ""
            } else {
                interim = text
            }
            if results.fromFinalize == true && state == .finishing { sawFromFinalize = true }
        case "Metadata":
            if state == .finishing { end(.complete) }
        case "Error":
            // The description can echo what was sent, so it is not passed on.
            await fail(.badResponse("Deepgram reported an error"))
        default:
            break
        }
    }

    static func linear16(_ samples: [Float]) -> Data {
        var data = Data(capacity: samples.count * 2)
        for sample in samples {
            let clamped = sample.isNaN ? 0 : min(max(sample, -1), 1)
            let value = UInt16(bitPattern: Int16((clamped * 32767).rounded()))
            data.append(UInt8(truncatingIfNeeded: value))
            data.append(UInt8(truncatingIfNeeded: value >> 8))
        }
        return data
    }

    private struct Header: Decodable { let type: String }

    private struct Results: Decodable {
        struct Channel: Decodable {
            struct Alternative: Decodable { let transcript: String }
            let alternatives: [Alternative]
        }
        let channel: Channel
        let isFinal: Bool?
        let fromFinalize: Bool?
        enum CodingKeys: String, CodingKey {
            case channel
            case isFinal = "is_final"
            case fromFinalize = "from_finalize"
        }
    }
}
