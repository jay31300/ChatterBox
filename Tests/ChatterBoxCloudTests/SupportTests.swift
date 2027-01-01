import ChatterBoxCore
import Foundation
import Testing
@testable import ChatterBoxCloud

private final class Clock: @unchecked Sendable {
    // Only touched between awaits by a single test.
    var now = ContinuousClock.now
}

@Suite struct HealthTrackerTests {
    @Test func threeFailuresInFiveMinutesPauseForTwo() async {
        let clock = Clock()
        let tracker = ProviderHealthTracker { clock.now }
        await tracker.store(.ready, for: "p")
        await tracker.recordFailure(for: "p", error: .timedOut)
        await tracker.recordFailure(for: "p", error: .cancelled)
        await tracker.recordFailure(for: "p", error: .rateLimited)
        #expect(await tracker.isPaused("p") == false)
        await tracker.recordFailure(for: "p", error: .connectionLost)
        #expect(await tracker.health(for: "p") == .unavailable(reason: "paused after repeated failures"))
        clock.now += .seconds(119)
        #expect(await tracker.isPaused("p"))
        clock.now += .seconds(1)
        #expect(await tracker.health(for: "p") == .ready)
    }

    @Test func oldFailuresExpire() async {
        let clock = Clock()
        let tracker = ProviderHealthTracker { clock.now }
        await tracker.recordFailure(for: "p", error: .timedOut)
        await tracker.recordFailure(for: "p", error: .timedOut)
        clock.now += .seconds(301)
        await tracker.recordFailure(for: "p", error: .timedOut)
        #expect(await tracker.isPaused("p") == false)
    }

    @Test func percentilesRollOver() async {
        let tracker = ProviderHealthTracker()
        #expect(await tracker.p50(for: "p") == nil)
        for value in 1...100 { await tracker.recordSuccess(for: "p", latency: .milliseconds(value)) }
        // Only the last 50 samples, 51 to 100, remain.
        #expect(await tracker.p50(for: "p") == .milliseconds(75))
        #expect(await tracker.p95(for: "p") == .milliseconds(98))
    }
}

private let catalogueURL = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appending(path: "models/catalogue.json")

@Suite struct ModelCatalogueTests {
    @Test func shippedCatalogueIsValid() throws {
        let catalogue = try ModelCatalogue.load(from: catalogueURL)
        #expect(catalogue.defaultEntry(for: .speech, cloud: false)?.id == "parakeet-ultra")
        #expect(catalogue.defaultEntry(for: .cleanup, cloud: false)?.id == "gemma-4-e2b-qat-q4_k_xl")
        #expect(catalogue.defaultEntry(for: .speech, cloud: true)?.id == "deepgram-nova-3-en-au")
        #expect(catalogue.defaultEntry(for: .cleanup, cloud: true)?.id == "cerebras-qwen-3.8-27b")
        for host in [OpenAICompatibleCleanup.Host.cerebras, .groq] {
            #expect(catalogue[host.id]?.model == host.model)
            #expect(catalogue[host.id]?.host == host.baseURL.host)
        }
    }

    @Test func rejectsBadCatalogues() throws {
        let good = try ModelCatalogue.load(from: catalogueURL)
        func check(_ id: String, _ expected: ModelCatalogue.ValidationError,
                   _ change: (inout ModelCatalogue.Entry) -> Void) throws {
            var copy = good
            let index = try #require(copy.models.firstIndex { $0.id == id })
            change(&copy.models[index])
            #expect(throws: expected) { try copy.validate() }
        }
        let cloud = "groq-qwen-3.8-27b", local = "gemma-4-e2b-qat-q4_k_xl", ollama = "ollama-gemma4-e2b"
        try check(cloud, .hostContradictsLocation(id: cloud)) { $0.location = .thisMac }
        try check(ollama, .hostContradictsLocation(id: ollama)) { $0.host = "127.0.0.1.example.com" }
        try check(cloud, .severalDefaults(.cleanup)) { $0.status = .default }
        try check(cloud, .badSourceURL(id: cloud)) { $0.sourceURL = "http://example.com" }
        try check(local, .missingDownload(id: local)) { $0.files = nil }
        try check(local, .badFile(id: local, name: "../x")) { $0.files?[0].name = "../x" }
        try check(local, .badFile(id: local, name: "gemma-4-E2B-it-qat-UD-Q4_K_XL.gguf")) { $0.files?[0].sha256 = "abc" }
        try check(local, .emptyField(id: local, field: "licence")) { $0.licence = "" }
        var duplicate = good
        duplicate.models.append(good.models[0])
        #expect(throws: ModelCatalogue.ValidationError.duplicateID(good.models[0].id)) { try duplicate.validate() }
    }
}
