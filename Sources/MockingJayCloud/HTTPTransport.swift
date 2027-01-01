import MockingJayCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct HTTPResponse: Sendable, Equatable {
    public var status: Int
    public var body: Data
    public init(status: Int, body: Data) {
        self.status = status
        self.body = body
    }
}

public protocol HTTPTransport: Sendable {
    /// Returns any HTTP status as a response; throws only when no response arrived.
    func send(_ request: URLRequest) async throws -> HTTPResponse
}

/// A redirect could carry the transcript or key to another host, so none is followed.
final class RedirectRefuser: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

public final class URLSessionHTTPTransport: HTTPTransport {
    private let session: URLSession

    /// `bypassProxies` is for loopback, where a system proxy would take the text off the Mac.
    public init(bypassProxies: Bool = false) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        if bypassProxies { configuration.connectionProxyDictionary = [:] }
        session = URLSession(configuration: configuration, delegate: RedirectRefuser(), delegateQueue: nil)
    }

    deinit { session.finishTasksAndInvalidate() }

    public func send(_ request: URLRequest) async throws -> HTTPResponse {
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw ProviderError.badResponse("not an HTTP response")
            }
            return HTTPResponse(status: http.statusCode, body: data)
        } catch {
            throw providerError(from: error)
        }
    }
}
