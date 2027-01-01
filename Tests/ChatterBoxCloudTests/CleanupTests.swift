import ChatterBoxCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import ChatterBoxCloud

private func completion(_ content: String, reason: String = "stop") -> String {
    """
    {"id":"chatcmpl-1","object":"chat.completion","created":1,"model":"qwen-3.8-27b",
     "choices":[{"index":0,"message":{"role":"assistant","content":"\(content)"},"finish_reason":"\(reason)"}],
     "usage":{"prompt_tokens":10,"completion_tokens":3,"total_tokens":13}}
    """
}

private func provider(_ reply: FakeHTTP.Reply, host: OpenAICompatibleCleanup.Host = .cerebras,
                      keys: FakeKeys = FakeKeys()) -> (OpenAICompatibleCleanup, FakeHTTP) {
    let http = FakeHTTP(["chat/completions": [reply], "models": [reply]])
    return (OpenAICompatibleCleanup(host: host, keys: keys, transport: http, statusLimit: .seconds(60), prompt: testPrompt), http)
}

@Suite struct OpenAICompatibleCleanupTests {
    @Test(arguments: [
        (OpenAICompatibleCleanup.Host.cerebras, "https://api.cerebras.ai/v1/chat/completions", "qwen-3.8-27b"),
        (OpenAICompatibleCleanup.Host.groq, "https://api.groq.com/openai/v1/chat/completions", "qwen/qwen3.8-27b"),
    ])
    func sendsDocumentedRequest(host: OpenAICompatibleCleanup.Host, url: String, model: String) async throws {
        let (cleanup, http) = provider(.init(body: completion("Tidy.")), host: host)
        let result = try await cleanup.clean(request(maxTokens: 123))
        #expect(result == CleanupResult(text: "Tidy.", finishedNaturally: true, modelVersion: "qwen-3.8-27b"))
        let sent = try #require(await http.requests.first)
        #expect(sent.url?.absoluteString == url)
        #expect(sent.httpMethod == "POST")
        #expect(sent.value(forHTTPHeaderField: "Authorization") == "Bearer \(secretKey)")
        let body = try json(sent)
        #expect(body["model"] as? String == model)
        #expect(body["temperature"] as? Int == 0)
        #expect(body["reasoning_effort"] as? String == "none")
        #expect(body["max_completion_tokens"] as? Int == 123)
        #expect(body["stream"] as? Bool == false)
        #expect((body["messages"] as? [[String: String]])?.last?["content"] == dictated)
        #expect(cleanup.location == .cloud)
        #expect(await cleanup.health() == .ready)
    }

    @Test(arguments: ["length", "content_filter", "tool_calls"])
    func cutOffOutputIsNotNatural(reason: String) async throws {
        let (cleanup, _) = provider(.init(body: completion("Tid", reason: reason)))
        #expect(try await cleanup.clean(request()).finishedNaturally == false)
    }

    @Test(arguments: [
        (401, ProviderError.unauthorised), (403, .unauthorised), (429, .rateLimited),
        (500, .badResponse("server error 500")), (503, .badResponse("server error 503")),
        (400, .badResponse("HTTP 400")),
    ])
    func mapsStatuses(status: Int, expected: ProviderError) async {
        // The error body echoes the request, as a server might.
        let (cleanup, _) = provider(.init(status: status, body: #"{"error":{"message":"\#(secretKey) \#(dictated)"}}"#))
        let error = await thrown { try await cleanup.clean(request()) }
        #expect(error == expected)
        let described = "\(String(describing: error)) \(String(reflecting: error)) \(await cleanup.health())"
        #expect(!described.contains(secretKey))
        #expect(!described.contains(dictated))
    }

    @Test(arguments: ["not json", "{}", #"{"choices":[]}"#, #"{"choices":[{"message":{"content":"x"}}]}"#,
                      #"{"choices":[{"message":{"content":""},"finish_reason":"stop"}]}"#])
    func rejectsMalformedBodies(body: String) async {
        let (cleanup, _) = provider(.init(body: body))
        let error = await thrown { try await cleanup.clean(request()) }
        guard case .badResponse = error else {
            Issue.record("got \(String(describing: error))")
            return
        }
    }

    @Test(arguments: [false, true])
    func slowReplyTimesOutAtTheDeadline(ignoresCancellation: Bool) async {
        let (cleanup, _) = provider(.init(body: completion("late"), delay: .seconds(60),
                                          ignoresCancellation: ignoresCancellation))
        let start = ContinuousClock.now
        #expect(await thrown { try await cleanup.clean(request(deadline: .milliseconds(100))) } == .timedOut)
        #expect(ContinuousClock.now - start < .seconds(30))
    }

    @Test func pastDeadlineSendsNothing() async {
        let (cleanup, http) = provider(.init(body: completion("x")))
        #expect(await thrown { try await cleanup.clean(request(deadline: .seconds(-1))) } == .timedOut)
        #expect(await http.requests.isEmpty)
    }

    @Test(arguments: [(URLError.Code.timedOut, ProviderError.timedOut),
                      (.networkConnectionLost, .connectionLost), (.notConnectedToInternet, .connectionLost)])
    func mapsTransportErrors(code: URLError.Code, expected: ProviderError) async {
        let (cleanup, _) = provider(.init(error: code))
        #expect(await thrown { try await cleanup.clean(request()) } == expected)
    }

    @Test func cancellingTheCallerCancels() async {
        let (cleanup, _) = provider(.init(body: completion("x"), delay: .seconds(60)))
        let task = Task { await thrown { try await cleanup.clean(request()) } }
        try? await Task.sleep(for: .milliseconds(50))
        task.cancel()
        #expect(await task.value == .cancelled)
    }

    @Test func missingKeyIsNotReadyAndSendsNothing() async {
        let (cleanup, http) = provider(.init(), keys: FakeKeys(value: nil))
        #expect(await thrown { try await cleanup.prepare() } == .notReady("no cerebras API key"))
        #expect(await cleanup.health() == .unavailable(reason: "no cerebras API key"))
        #expect(await http.requests.isEmpty)
    }

    @Test func prepareListsModelsWithoutText() async throws {
        let (cleanup, http) = provider(.init(body: #"{"data":[]}"#))
        try await cleanup.prepare()
        #expect(await http.paths() == ["/v1/models"])
        #expect(await http.requests.first?.httpBody == nil)
        #expect(await cleanup.health() == .ready)
    }
}
