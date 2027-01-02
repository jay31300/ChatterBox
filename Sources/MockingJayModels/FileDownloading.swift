import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct DownloadResponse: Sendable, Equatable {
    public var status: Int
    /// First byte offset named by Content-Range on a 206 reply.
    public var rangeStart: Int64?

    public init(status: Int, rangeStart: Int64? = nil) {
        self.status = status
        self.rangeStart = rangeStart
    }
}

public protocol FileDownloading: Sendable {
    /// Requests `url`, asking for bytes from `offset` when it is above zero.
    /// `onResponse` runs once before any data. If either callback throws, the transfer stops and that error is thrown.
    /// Callbacks are never concurrent and never run after this returns.
    func download(
        _ url: URL, from offset: Int64,
        onResponse: @escaping @Sendable (DownloadResponse) throws -> Void,
        onData: @escaping @Sendable (Data) throws -> Void
    ) async throws
}

/// Which addresses a model may come from, including after redirects.
public enum DownloadPolicy {
    public static func isAllowed(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", url.user == nil, url.password == nil,
              url.port == nil || url.port == 443,
              let host = url.host?.lowercased() else { return false }
        return host == "huggingface.co" || host.hasSuffix(".huggingface.co") || host.hasSuffix(".hf.co")
    }

    /// Fixed headers, so that nothing about the user or their Mac is sent.
    static func request(for url: URL, offset: Int64) -> URLRequest {
        var request = URLRequest(url: url)
        request.setValue("MockingJay", forHTTPHeaderField: "User-Agent")
        request.setValue("en", forHTTPHeaderField: "Accept-Language")
        // Sizes, hashes and byte ranges all refer to the uncompressed file.
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        if offset > 0 { request.setValue("bytes=\(offset)-", forHTTPHeaderField: "Range") }
        return request
    }
}

public struct URLSessionDownloader: FileDownloading {
    public init() {}

    public func download(
        _ url: URL, from offset: Int64,
        onResponse: @escaping @Sendable (DownloadResponse) throws -> Void,
        onData: @escaping @Sendable (Data) throws -> Void
    ) async throws {
        guard DownloadPolicy.isAllowed(url) else { throw ModelStoreError.blockedAddress }
        let delegate = TransferDelegate(offset: offset, onResponse: onResponse, onData: onData)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 60
        let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        let task = session.dataTask(with: DownloadPolicy.request(for: url, offset: offset))
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                delegate.start(task, continuation)
            }
        } onCancel: {
            task.cancel()
        }
        try Task.checkCancellation()
    }
}

private final class TransferDelegate: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let offset: Int64
    private let onResponse: @Sendable (DownloadResponse) throws -> Void
    private let onData: @Sendable (Data) throws -> Void
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Void, any Error>?
    private var failure: (any Error)?

    init(offset: Int64,
         onResponse: @escaping @Sendable (DownloadResponse) throws -> Void,
         onData: @escaping @Sendable (Data) throws -> Void) {
        self.offset = offset
        self.onResponse = onResponse
        self.onData = onData
    }

    func start(_ task: URLSessionDataTask, _ continuation: CheckedContinuation<Void, any Error>) {
        lock.withLock { self.continuation = continuation }
        task.resume()
    }

    private func fail(_ error: any Error, _ task: URLSessionTask) {
        lock.withLock { if failure == nil { failure = error } }
        task.cancel()
    }

    private var hasFailed: Bool { lock.withLock { failure != nil } }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        guard let url = request.url, DownloadPolicy.isAllowed(url) else {
            fail(ModelStoreError.blockedAddress, task)
            completionHandler(nil)
            return
        }
        // Rebuilt rather than reused, so the Range survives and nothing else is carried across hosts.
        completionHandler(DownloadPolicy.request(for: url, offset: offset))
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping @Sendable (URLSession.ResponseDisposition) -> Void) {
        do {
            guard let http = response as? HTTPURLResponse else { throw ModelStoreError.interrupted }
            let range = http.value(forHTTPHeaderField: "Content-Range")
            let start = range.flatMap { value in
                value.split(separator: " ").last?.split(separator: "-").first.flatMap { Int64($0) }
            }
            try onResponse(DownloadResponse(status: http.statusCode, rangeStart: start))
            completionHandler(.allow)
        } catch {
            fail(error, dataTask)
            completionHandler(.cancel)
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard !hasFailed else { return }
        do { try onData(data) } catch { fail(error, dataTask) }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        let (waiting, outcome) = lock.withLock {
            defer { continuation = nil }
            return (continuation, failure ?? error)
        }
        if let outcome { waiting?.resume(throwing: outcome) } else { waiting?.resume() }
    }
}
