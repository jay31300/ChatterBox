import MockingJayCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum WebSocketMessage: Sendable, Equatable {
    case text(String)
    case data(Data)
}

public protocol WebSocketConnection: Sendable {
    func send(_ message: WebSocketMessage) async throws
    /// Throws once the connection has closed, for any reason.
    func receive() async throws -> WebSocketMessage
    func close() async
}

public protocol WebSocketTransport: Sendable {
    func connect(_ request: URLRequest) async throws -> any WebSocketConnection
}

#if canImport(Darwin)
public final class URLSessionWebSocketTransport: WebSocketTransport {
    private let session: URLSession

    public init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        session = URLSession(configuration: configuration, delegate: RedirectRefuser(), delegateQueue: nil)
    }

    deinit { session.finishTasksAndInvalidate() }

    public func connect(_ request: URLRequest) async throws -> any WebSocketConnection {
        let task = session.webSocketTask(with: request)
        task.resume()
        // Sends are queued until the handshake completes, so key-down is not held up here.
        return Connection(task: task)
    }

    private struct Connection: WebSocketConnection {
        let task: URLSessionWebSocketTask

        func send(_ message: WebSocketMessage) async throws {
            do {
                switch message {
                case .text(let text): try await task.send(.string(text))
                case .data(let data): try await task.send(.data(data))
                }
            } catch {
                throw mapped(error)
            }
        }

        func receive() async throws -> WebSocketMessage {
            do {
                switch try await task.receive() {
                case .string(let text): return .text(text)
                case .data(let data): return .data(data)
                @unknown default: throw ProviderError.badResponse("unknown WebSocket frame")
                }
            } catch {
                throw mapped(error)
            }
        }

        func close() async { task.cancel(with: .normalClosure, reason: nil) }

        /// A refused handshake only shows up as the task's HTTP status.
        private func mapped(_ error: any Error) -> ProviderError {
            if let status = (task.response as? HTTPURLResponse)?.statusCode, status >= 300,
               let refused = providerError(forStatus: status) {
                return refused
            }
            return providerError(from: error)
        }
    }
}
#else
/// swift-corelibs-foundation's WebSocket support depends on how libcurl was built, so Linux
/// (used only for tests, with fakes) has no real transport.
public struct URLSessionWebSocketTransport: WebSocketTransport {
    public init() {}
    public func connect(_ request: URLRequest) async throws -> any WebSocketConnection {
        throw ProviderError.notReady("WebSockets are not available on this platform")
    }
}
#endif
