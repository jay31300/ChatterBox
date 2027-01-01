import ChatterBoxCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import ChatterBoxCloud

private func results(_ text: String, final: Bool, fromFinalize: Bool = false) -> String {
    """
    {"type":"Results","channel_index":[0,1],"duration":1.0,"start":0.0,"is_final":\(final),
     "speech_final":false,"from_finalize":\(fromFinalize),
     "channel":{"alternatives":[{"transcript":"\(text)","confidence":0.98,"words":[]}]},
     "metadata":{"request_id":"r"}}
    """
}

private let metadata = #"{"type":"Metadata","transaction_key":"deprecated","request_id":"r","sha256":"e3","created":"2027-01-01T00:00:00Z","duration":2.0,"channels":1}"#
private let finalizeText = #"{"type":"Finalize"}"#
private let closeText = #"{"type":"CloseStream"}"#

private func open(_ socket: FakeSocket, vocabulary: [String] = [], keepAlive: Duration = .seconds(60))
    async throws -> (DeepgramSpeech, any SpeechSession, FakeSocketTransport) {
    let transport = FakeSocketTransport(socket)
    let speech = DeepgramSpeech(keys: FakeKeys(), transport: transport, keepAliveInterval: keepAlive)
    return (speech, try await speech.start(vocabulary: vocabulary), transport)
}

private let chunk = AudioChunk([0, 1, -1, 0.5, 2])

@Suite struct DeepgramSpeechTests {
    @Test func requestFollowsTheDocumentation() async throws {
        let socket = FakeSocket()
        let (speech, session, transport) = try await open(socket, vocabulary: ["Ngunnawal", "AC/DC & co+"])
        let sent = try #require(await transport.requests.first)
        #expect(sent.value(forHTTPHeaderField: "Authorization") == "Token \(secretKey)")
        #expect(sent.url?.absoluteString == "wss://api.au.deepgram.com/v1/listen?model=nova-3&language=en-AU"
            + "&encoding=linear16&sample_rate=16000&channels=1&interim_results=true&smart_format=true"
            + "&mip_opt_out=true&redact_usage=true&keyterm=Ngunnawal&keyterm=AC%2FDC%20%26%20co%2B")
        #expect(speech.location == .cloud)
        await session.cancel()
    }

    @Test func keytermsAreLimited() {
        let many = (0..<300).map { "n\($0)" }
        #expect(DeepgramSpeech.keyterms(from: many).count == 100)
        let long = (0..<100).map { "\($0) " + String(repeating: "word ", count: 20) }
        #expect(DeepgramSpeech.keyterms(from: long).count < 25)
        #expect(DeepgramSpeech.keyterms(from: [" A ", "a", "", "  ", "b\nc"]) == ["A", "b c"])
    }

    @Test func sendsLittleEndianPCMAndNoEmptyFrames() async throws {
        let socket = FakeSocket()
        let (_, session, _) = try await open(socket)
        try await session.append(AudioChunk([]))
        try await session.append(chunk)
        #expect(await eventually { await !socket.sent.isEmpty })
        #expect(await socket.sent == [.data(Data([0, 0, 0xFF, 0x7F, 0x01, 0x80, 0x00, 0x40, 0xFF, 0x7F]))])
        await session.cancel()
    }

    @Test func assemblesFinalsInOrder() async throws {
        let socket = FakeSocket { message in
            message == .text(closeText)
                ? [.success(results("there mate.", final: true, fromFinalize: true)), .success(metadata),
                   .failure(.connectionLost)]
                : []
        }
        let (_, session, _) = try await open(socket)
        try await session.append(chunk)
        await socket.push(.success(results("G'day", final: false)))
        #expect(await eventually { await session.partial() == "G'day" })
        await socket.push(.success(results("G'day,", final: true)))
        await socket.push(.success(results("ther", final: false)))
        #expect(await eventually { await session.partial() == "G'day, ther" })
        let text = try await session.finish(by: .now + .seconds(60))
        #expect(text == "G'day, there mate.")
        #expect(await socket.sentTexts() == [finalizeText, closeText])
        #expect(await eventually { await socket.closed })
    }

    @Test func lateFinalWithinTheDeadlineIsIncluded() async throws {
        let socket = FakeSocket()
        let (_, session, _) = try await open(socket)
        let finishing = Task { try await session.finish(by: .now + .seconds(60)) }
        #expect(await eventually { await socket.sentTexts().contains(closeText) })
        try await Task.sleep(for: .milliseconds(100))
        await socket.push(.success(results("late words", final: true)))
        await socket.push(.success(metadata))
        #expect(try await finishing.value == "late words")
    }

    @Test func missingFinalTimesOut() async throws {
        let socket = FakeSocket()
        let (_, session, _) = try await open(socket)
        await socket.push(.success(results("early", final: true)))
        let start = ContinuousClock.now
        #expect(await thrown { try await session.finish(by: .now + .milliseconds(100)) } == .timedOut)
        #expect(ContinuousClock.now - start < .seconds(30))
        #expect(await eventually { await socket.closed })
    }

    @Test func flushedTextSurvivesLateMetadata() async throws {
        let socket = FakeSocket { message in
            message == .text(finalizeText) ? [.success(results("all of it", final: true, fromFinalize: true))] : []
        }
        let (_, session, _) = try await open(socket)
        #expect(try await session.finish(by: .now + .milliseconds(200)) == "all of it")
    }

    @Test func disconnectMidDictationIsNotRetried() async throws {
        let socket = FakeSocket()
        let (_, session, transport) = try await open(socket)
        await socket.push(.success(results("half", final: true)))
        await socket.push(.failure(.connectionLost))
        #expect(await eventually { await socket.closed })
        #expect(await thrown { try await session.append(chunk) } == .connectionLost)
        #expect(await thrown { try await session.finish(by: .now + .seconds(60)) } == .connectionLost)
        #expect(await session.partial() == "half")
        #expect(await transport.requests.count == 1)
    }

    @Test func closeDuringFinishWithoutConfirmationIsAFailure() async throws {
        let socket = FakeSocket { $0 == .text(closeText) ? [.failure(.connectionLost)] : [] }
        let (_, session, _) = try await open(socket)
        await socket.push(.success(results("half", final: true)))
        #expect(await thrown { try await session.finish(by: .now + .seconds(60)) } == .connectionLost)
    }

    @Test(arguments: [ProviderError.unauthorised, .rateLimited, .badResponse("server error 500")])
    func handshakeRefusal(error: ProviderError) async throws {
        let socket = FakeSocket()
        let (speech, session, _) = try await open(socket)
        await socket.push(.failure(error))
        #expect(await eventually { await socket.closed })
        let caught = await thrown { try await session.finish(by: .now + .seconds(60)) }
        #expect(caught == error)
        #expect(!String(reflecting: caught).contains(secretKey))
        if error == .unauthorised {
            #expect(await eventually { await speech.health() == .unavailable(reason: "API key rejected") })
        }
    }

    @Test(arguments: ["junk", #"{"type":"Results"}"#,
                      #"{"type":"Error","variant":"SchemaError","description":"private dictated words"}"#])
    func malformedAndErrorMessagesFail(message: String) async throws {
        let socket = FakeSocket()
        let (_, session, _) = try await open(socket)
        await socket.push(.success(message))
        #expect(await eventually { await socket.closed })
        let error = await thrown { try await session.finish(by: .now + .seconds(60)) }
        guard case .badResponse = error else {
            Issue.record("got \(String(describing: error))")
            return
        }
        #expect(!String(reflecting: error).contains(dictated))
    }

    @Test func cancelReleasesAPendingFinishAndDropsText() async throws {
        let socket = FakeSocket()
        let (_, session, _) = try await open(socket)
        await socket.push(.success(results("words", final: true)))
        #expect(await eventually { await session.partial() == "words" })
        let finishing = Task { await thrown { try await session.finish(by: .now + .seconds(5)) } }
        #expect(await eventually { await socket.sentTexts().contains(closeText) })
        await session.cancel()
        #expect(await finishing.value == .cancelled)
        #expect(await session.partial() == "")
        #expect(await eventually { await socket.closed })
    }

    @Test func keepsAQuietStreamAlive() async throws {
        let socket = FakeSocket()
        let (_, session, _) = try await open(socket, keepAlive: .milliseconds(20))
        #expect(await eventually { await socket.sentTexts().contains(#"{"type":"KeepAlive"}"#) })
        await session.cancel()
    }

    @Test func missingKeyDoesNotConnect() async {
        let transport = FakeSocketTransport(FakeSocket())
        let speech = DeepgramSpeech(keys: FakeKeys(value: "  "), transport: transport)
        #expect(await thrown { try await speech.start(vocabulary: []) } == .notReady("no deepgram API key"))
        #expect(await transport.requests.isEmpty)
    }
}
