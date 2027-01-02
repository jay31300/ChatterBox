import MockingJayCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import MockingJayCloud

private let model = "gemma4:e2b-it-qat"
private let tags = #"{"models":[{"name":"gemma4:e2b-it-qat","model":"gemma4:e2b-it-qat","size":4300000000}]}"#
private let loaded = #"{"models":[{"name":"gemma4:e2b-it-qat","model":"gemma4:e2b-it-qat","size_vram":1}]}"#
private let empty = #"{"models":[]}"#
private let loadReply = #"{"model":"gemma4:e2b-it-qat","message":{"role":"assistant","content":""},"done":true,"done_reason":"load"}"#

private func chat(_ content: String, reason: String = "stop", extra: String = "") -> String {
    #"{"model":"\#(model)","created_at":"2027-01-01T00:00:00Z","message":{"role":"assistant","content":"\#(content)"},"done":true,"done_reason":"\#(reason)"\#(extra)}"#
}

private func server(tags tagBody: String = tags, ps: String = loaded,
                    chat chatReply: FakeHTTP.Reply = .init(body: chat("Tidy."))) -> FakeHTTP {
    FakeHTTP(["api/tags": [.init(body: tagBody)], "api/ps": [.init(body: ps)], "api/chat": [chatReply]])
}

private func ollama(_ http: FakeHTTP, model name: String = model) throws -> OllamaCleanup {
    try OllamaCleanup(model: name, statusLimit: .seconds(60), transport: http, prompt: testPrompt)
}

@Suite struct LoopbackTests {
    @Test(arguments: [
        ("http://127.0.0.1:11434", "http://127.0.0.1:11434"),
        ("http://127.0.0.1", "http://127.0.0.1:11434"),
        ("http://127.1.2.3:8080/", "http://127.1.2.3:8080"),
        ("http://localhost:11434", "http://127.0.0.1:11434"),
        ("http://LOCALHOST", "http://127.0.0.1:11434"),
        ("http://[::1]:11434", "http://[::1]:11434"),
    ])
    func accepts(input: String, expected: String) throws {
        #expect(try LoopbackAddress(input).url.absoluteString == expected)
    }

    @Test(arguments: [
        "http://127.0.0.1.example.com", "http://127.0.0.1.nip.io:11434", "http://localhost.example.com",
        "http://127.0.0.1@example.com", "http://example.com@127.0.0.1", "http://example.com/127.0.0.1",
        "http://example.com#@127.0.0.1", "http://127.0.0.1\\@example.com", "http://127.0.0.1%2eexample.com",
        "http://0.0.0.0:11434", "http://192.168.1.10:11434", "http://10.0.0.1", "http://127.1",
        "http://127.0.0.01", "http://127.0.0.256", "http://2130706433", "http://0x7f.0.0.1",
        "http://[::]:11434", "http://[::ffff:127.0.0.1]", "http://localhost.:11434",
        "https://ollama.com", "ftp://127.0.0.1", "127.0.0.1:11434", "http://127.0.0.1/api?x=1", "",
    ])
    func refuses(input: String) {
        #expect(throws: LoopbackError.notLoopback) { try LoopbackAddress(input) }
    }

    @Test func providerRefusesRemoteAddress() {
        #expect(throws: LoopbackError.notLoopback) {
            try OllamaCleanup(baseURL: "http://127.0.0.1.example.com:11434", prompt: testPrompt)
        }
    }
}

@Suite struct OllamaCleanupTests {
    @Test func sendsDocumentedRequest() async throws {
        let http = server()
        let cleanup = try ollama(http)
        let result = try await cleanup.clean(request(maxTokens: 99))
        #expect(result == CleanupResult(text: "Tidy.", finishedNaturally: true, modelVersion: model))
        #expect(await http.paths() == ["/api/tags", "/api/chat"])
        let sent = try #require(await http.requests.last)
        #expect(sent.url?.absoluteString == "http://127.0.0.1:11434/api/chat")
        let body = try json(sent)
        #expect(body["think"] as? Bool == false)
        #expect(body["stream"] as? Bool == false)
        #expect(body["keep_alive"] as? String == "10m")
        let options = try #require(body["options"] as? [String: Any])
        #expect(options["temperature"] as? Int == 0)
        #expect(options["num_predict"] as? Int == 99)
        #expect(cleanup.location == .thisMac)
    }

    @Test func cutOffOutputIsNotNatural() async throws {
        let cleanup = try ollama(server(chat: .init(body: chat("Tid", reason: "length"))))
        #expect(try await cleanup.clean(request()).finishedNaturally == false)
    }

    @Test(arguments: ["gpt-oss:120b-cloud", "clef:cloud"])
    func refusesCloudNamesWithoutAnyRequest(name: String) async throws {
        let http = server()
        let cleanup = try ollama(http, model: name)
        #expect(await thrown { try await cleanup.clean(request()) } == .notReady("cloud models are refused"))
        #expect(await http.requests.isEmpty)
    }

    @Test func refusesLocalAliasOfCloudModelBeforeSendingText() async throws {
        let alias = #"{"models":[{"name":"mine:latest","model":"mine:latest","remote_model":"big","remote_host":"https://ollama.com:443"}]}"#
        let http = server(tags: alias)
        let cleanup = try ollama(http, model: "mine")
        #expect(await thrown { try await cleanup.clean(request()) } == .notReady("cloud models are refused"))
        #expect(await http.paths() == ["/api/tags"])
    }

    @Test func rejectsReplyMarkedRemote() async throws {
        let cleanup = try ollama(server(chat: .init(body: chat("x", extra: #","remote_host":"https://ollama.com""#))))
        #expect(await thrown { try await cleanup.clean(request()) } == .notReady("cloud models are refused"))
    }

    @Test func healthComesFromTagsAndPs() async throws {
        let ready = try ollama(server())
        #expect(await ready.health() == .cold)
        #expect(await ready.refreshHealth() == .ready)
        let cold = try ollama(server(ps: empty))
        #expect(await cold.refreshHealth() == .cold)
        let missing = try ollama(server(tags: empty))
        #expect(await missing.refreshHealth() == .unavailable(reason: "model is not installed in Ollama"))
        let down = try ollama(FakeHTTP(["api/tags": [.init(error: .cannotConnectToHost)]]))
        #expect(await down.refreshHealth() == .unavailable(reason: "Ollama is not running"))
    }

    @Test func prepareLoadsColdModelAndUnloadReleasesIt() async throws {
        let http = server(ps: empty, chat: .init(body: loadReply))
        let cleanup = try ollama(http)
        try await cleanup.prepare()
        #expect(await cleanup.health() == .ready)
        var body = try json(try #require(await http.requests.last))
        #expect((body["messages"] as? [Any])?.isEmpty == true)
        #expect(body["keep_alive"] as? String == "10m")
        await cleanup.unload()
        body = try json(try #require(await http.requests.last))
        #expect(body["keep_alive"] as? Int == 0)
        #expect(await cleanup.health() == .cold)
    }

    @Test(arguments: [(401, ProviderError.unauthorised), (429, .rateLimited),
                      (500, .badResponse("server error 500")),
                      (404, .notReady("model is not installed in Ollama"))])
    func mapsStatuses(status: Int, expected: ProviderError) async throws {
        let cleanup = try ollama(server(chat: .init(status: status, body: dictated)))
        let error = await thrown { try await cleanup.clean(request()) }
        #expect(error == expected)
        #expect(!String(reflecting: error).contains(dictated))
    }

    @Test func malformedAndSlowReplies() async throws {
        let malformed = try ollama(server(chat: .init(body: #"{"done":true}"#)))
        #expect(await thrown { try await malformed.clean(request()) } == .badResponse("malformed body"))
        let slow = try ollama(server(chat: .init(body: chat("x"), delay: .seconds(60))))
        #expect(await thrown { try await slow.clean(request(deadline: .milliseconds(100))) } == .timedOut)
    }
}
