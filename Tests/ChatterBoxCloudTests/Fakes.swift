import ChatterBoxCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import ChatterBoxCloud

let secretKey = "sk-SECRET-KEY-123"
let dictated = "private dictated words"

struct FakeKeys: KeyProvider {
    var value: String? = secretKey
    func key(for service: KeyService) async throws -> String? { value }
}

actor FakeHTTP: HTTPTransport {
    struct Reply: Sendable {
        var status = 200
        var body = ""
        var delay: Duration = .zero
        var error: URLError.Code?
        /// A transport that does not notice cancellation must not defeat the deadline.
        var ignoresCancellation = false
    }

    private var routes: [String: [Reply]]
    private(set) var requests: [URLRequest] = []

    /// Keys are path suffixes. The last reply for a path repeats.
    init(_ routes: [String: [Reply]]) { self.routes = routes }

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        requests.append(request)
        let path = request.url?.path ?? ""
        guard let key = routes.keys.first(where: { path.hasSuffix($0) }), let queue = routes[key],
              let reply = queue.first else { throw URLError(.unsupportedURL) }
        if queue.count > 1 { routes[key] = Array(queue.dropFirst()) }
        if reply.ignoresCancellation {
            let delay = reply.delay
            await Task.detached { try? await Task.sleep(for: delay) }.value
        } else {
            try await Task.sleep(for: reply.delay)
        }
        if let code = reply.error { throw URLError(code) }
        return HTTPResponse(status: reply.status, body: Data(reply.body.utf8))
    }

    func paths() -> [String] { requests.compactMap { $0.url?.path } }
}

/// A scripted server: each text or data frame sent is recorded, and may trigger replies.
actor FakeSocket: WebSocketConnection {
    private(set) var sent: [WebSocketMessage] = []
    private(set) var closed = false
    private let incoming: AsyncStream<Result<String, ProviderError>>
    private let input: AsyncStream<Result<String, ProviderError>>.Continuation
    private let script: @Sendable (WebSocketMessage) -> [Result<String, ProviderError>]

    init(script: @escaping @Sendable (WebSocketMessage) -> [Result<String, ProviderError>] = { _ in [] }) {
        self.script = script
        (incoming, input) = AsyncStream.makeStream(of: Result<String, ProviderError>.self)
    }

    func send(_ message: WebSocketMessage) async throws {
        if closed { throw ProviderError.connectionLost }
        sent.append(message)
        script(message).forEach { input.yield($0) }
    }

    func push(_ item: Result<String, ProviderError>) { input.yield(item) }

    func receive() async throws -> WebSocketMessage {
        var iterator = incoming.makeAsyncIterator()
        guard let next = await iterator.next() else { throw ProviderError.connectionLost }
        return .text(try next.get())
    }

    func close() async {
        closed = true
        input.finish()
    }

    func sentTexts() -> [String] {
        sent.compactMap { if case .text(let text) = $0 { text } else { nil } }
    }
}

actor FakeSocketTransport: WebSocketTransport {
    let socket: FakeSocket
    private(set) var requests: [URLRequest] = []
    init(_ socket: FakeSocket) { self.socket = socket }
    func connect(_ request: URLRequest) async throws -> any WebSocketConnection {
        requests.append(request)
        return socket
    }
}

func request(deadline: Duration = .seconds(60), maxTokens: Int = 200) -> CleanupRequest {
    CleanupRequest(transcript: dictated, maxOutputTokens: maxTokens, deadline: .now + deadline)
}

let testPrompt: CleanupMessageBuilder = { [ChatMessage(role: .system, content: "tidy"),
                                   ChatMessage(role: .user, content: $0.transcript)] }

func json(_ request: URLRequest) throws -> [String: Any] {
    let object = try JSONSerialization.jsonObject(with: request.httpBody ?? Data())
    return object as? [String: Any] ?? [:]
}

func thrown(_ operation: () async throws -> some Sendable) async -> ProviderError? {
    do {
        _ = try await operation()
        return nil
    } catch {
        return error as? ProviderError
    }
}

func eventually(_ condition: () async -> Bool) async -> Bool {
    for _ in 0..<400 {
        if await condition() { return true }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return false
}
