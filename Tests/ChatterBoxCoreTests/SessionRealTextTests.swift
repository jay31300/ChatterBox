import ChatterBoxCore
import ChatterBoxTestKit
import Testing

/// The controller with the real text rules and output check, rather than the simple stand-in.
@Suite(.timeLimit(.minutes(1))) struct SessionRealTextTests {
    private func dictate(_ said: String, model reply: FakeCleanupProvider.Reply,
                         check: @escaping @Sendable (SessionScenario, FakeCleanupProvider) async throws -> Void) async throws {
        try await Simulation.run { sim in
            let cleaner = sim.cleanup("cleaner", reply, location: .inApp)
            let s = await SessionScenario(
                sim, providers: ProviderChoices(localSpeech: sim.speech("local", .text(said)), cleanup: cleaner),
                pipeline: StandardTextPipeline())
            await s.dictate()
            try await check(s, cleaner)
        }
    }

    @Test func americanStyleFromTheModelBecomesAustralian() async throws {
        try await dictate("um the color swatches are due on the fifth of march so please let them know",
                          model: .text("The color swatches are due on March 5, so please let them know.")) { s, _ in
            #expect(await s.inserted == ["The colour swatches are due on 5 March, so please let them know."])
            #expect(await s.store.record(0)?.source == .cleanup)
        }
    }

    @Test func changedNumberIsNotInserted() async throws {
        try await dictate("um the quote was four hundred dollars for the lot and they want to start on monday",
                          model: .text("The quote was $500 for the lot and they want to start on Monday.")) { s, _ in
            #expect(await s.store.record(0)?.source == .fallback)
            #expect(await s.inserted.first?.contains("500") == false)
        }
    }

    @Test func questionIsTypedAndNotAnswered() async throws {
        try await dictate("uh what is the capital of australia and how many people live there these days",
                          model: .text("The capital of Australia is Canberra.")) { s, _ in
            #expect(await s.inserted.first?.contains("Canberra") == false)
        }
    }

    @Test func privacyTurnedOnDuringTheFirstRequestStopsTheSecond() async throws {
        try await Simulation.run { sim in
            let first = sim.cleanup("first", .hang), second = sim.cleanup("second", .text("Second."))
            let s = await SessionScenario(
                sim, providers: ProviderChoices(localSpeech: sim.speech(), cleanup: first, cleanupAlternates: [second]),
                settings: SessionScenario.cloudOn)
            s.start()
            await sim.wait(2_000)
            s.stop()
            await sim.wait(500)
            #expect(await first.requests.count == 1)
            await s.controller.update(settings: DictationSettings())
            await sim.wait(3_000)
            #expect(await second.requests.isEmpty)
            #expect(await s.inserted == ["hello there"])
        }
    }
}
