import ChatterBoxCore
import ChatterBoxTestKit
import Testing

/// Same timeline as `SessionFlowTests`: release at 2,000 ms, recognisers told to finish at 2,180 ms,
/// so a recogniser that takes 220 ms answers exactly 400 ms after release.
@Suite(.timeLimit(.minutes(1))) struct SessionSpeechRaceTests {
    private func run(local: FakeSpeechProvider.Reply? = .text("um local words"), localFinish: Int = 50,
                     cloud: FakeSpeechProvider.Reply? = .text("um cloud words"), cloudFinish: Int = 50,
                     cloudBreaksAfter: Int? = nil,
                     check: @escaping @Sendable (SessionScenario, FakeSpeechProvider, FakeSpeechProvider) async throws -> Void) async throws {
        try await Simulation.run { sim in
            let localProvider = sim.speech("local", local ?? .text("unused"), finish: localFinish)
            let cloudProvider = sim.cloudSpeech(cloud ?? .text("unused"), finish: cloudFinish, breaksAfterChunks: cloudBreaksAfter)
            let s = await SessionScenario(
                sim, providers: ProviderChoices(localSpeech: local == nil ? nil : localProvider,
                                                cloudSpeech: cloud == nil ? nil : cloudProvider),
                settings: SessionScenario.cloudOn)
            await s.dictate(settle: 20_000)
            try await check(s, localProvider, cloudProvider)
        }
    }

    @Test func cloudInTimeWins() async throws {
        try await run(localFinish: 10, cloudFinish: 150) { s, local, cloud in
            #expect(await s.inserted == ["cloud words"])
            #expect(await s.landed() == 340)
            // Both recognisers heard everything.
            #expect(await local.received == [108 * 320])
            #expect(await cloud.received == [108 * 320])
        }
    }

    @Test(arguments: [(219, "cloud words"), (221, "local words"), (5_000, "local words")])
    func cloudDeadlineIs400Milliseconds(finish: Int, expected: String) async throws {
        try await run(cloudFinish: finish) { s, _, cloud in
            #expect(await s.inserted == [expected])
            if expected == "local words" {
                #expect(await s.landed() == 410)
                #expect(await cloud.cancels == 1)
            }
        }
    }

    @Test func lateCloudIsIgnoredEvenIfLocalIsSlower() async throws {
        try await run(localFinish: 700, cloudFinish: 300) { s, _, _ in
            #expect(await s.inserted == ["local words"])
        }
    }

    @Test func cloudFailureUsesLocalAtOnce() async throws {
        try await run(cloud: .failure(.rateLimited), cloudFinish: 10) { s, _, _ in
            #expect(await s.inserted == ["local words"])
            #expect(await s.landed() == 240)
        }
    }

    @Test func connectionCutWhileSpeakingUsesLocal() async throws {
        try await run(cloudBreaksAfter: 20) { s, _, _ in
            #expect(await s.inserted == ["local words"])
            #expect(await s.landed() == 240)
        }
    }

    @Test func localFailureIsRescuedByALateCloudTheUserSwitchedOn() async throws {
        try await run(local: .failure(.badResponse("")), cloudFinish: 900) { s, _, _ in
            #expect(await s.inserted == ["cloud words"])
        }
    }

    @Test func cloudHearingNothingWaitsForLocal() async throws {
        try await run(cloud: .text(""), cloudFinish: 5) { s, _, _ in
            #expect(await s.inserted == ["local words"])
        }
    }

    @Test func bothFailingKeepsTheAudioAndExplains() async throws {
        try await run(local: .failure(.badResponse("")), cloud: .failure(.connectionLost)) { s, _, _ in
            #expect(await s.inserter.calls == 0)
            #expect(s.pillSteps.last == "error")
            #expect(await s.store.record(0)?.outcome == .failed)
            #expect(await s.store.record(0)?.samples == 108 * 320)
        }
    }

    @Test func hungRecogniserEndsInAnError() async throws {
        try await run(local: .hang, cloud: nil) { s, _, _ in
            #expect(s.pillSteps.last == "error")
            #expect(await s.store.record(0)?.outcome == .failed)
        }
    }

    @Test func cloudOnlyWorksWithoutALocalModel() async throws {
        try await run(local: nil, cloudFinish: 900) { s, _, _ in
            #expect(await s.inserted == ["cloud words"])
        }
    }
}

/// With a 50 ms recogniser the first clean-up request goes out 230 ms after release, so its
/// alternate is due at 680 ms and the limit is 1,400 ms.
@Suite(.timeLimit(.minutes(1))) struct SessionCleanupRaceTests {
    private func run(_ primary: FakeCleanupProvider.Reply, delay: Int = 200, primaryHealth: ProviderHealth = .ready,
                     alternate: FakeCleanupProvider.Reply? = nil, alternateDelay: Int = 200,
                     alternateLocation: ProviderLocation = .cloud, alternateHealth: ProviderHealth = .ready,
                     recentAlternateTimes: [Duration] = [], speech: Int = 50,
                     check: @escaping @Sendable (SessionScenario, FakeCleanupProvider, FakeCleanupProvider) async throws -> Void) async throws {
        try await Simulation.run { sim in
            let first = sim.cleanup("first", primary, delay: delay, health: primaryHealth)
            let second = sim.cleanup("second", alternate ?? .text("unused"), delay: alternateDelay,
                                     location: alternateLocation, health: alternateHealth)
            let s = await SessionScenario(
                sim, providers: ProviderChoices(localSpeech: sim.speech(finish: speech), cleanup: first,
                                                cleanupAlternates: alternate == nil ? [] : [second]),
                settings: SessionScenario.cloudOn)
            await s.controller.seedCleanupTimes(["second": recentAlternateTimes])
            await s.dictate(settle: 1_650)
            try await check(s, first, second)
        }
    }

    private func expectOriginal(_ s: SessionScenario, by limit: Int = 1_500) async throws {
        #expect(await s.inserted == ["hello there"])
        #expect(try #require(await s.landed()) <= limit)
        #expect(s.pills.values.last == .originalUsed)
        #expect(await s.store.record(0)?.source == .fallback)
    }

    @Test func quickPrimaryNeedsNoAlternate() async throws {
        try await run(.text("First."), delay: 449, alternate: .text("Second.")) { s, _, second in
            #expect(await s.inserted == ["First."])
            #expect(await second.requests.isEmpty)
        }
    }

    @Test func alternateStartsAfter450MillisecondsAndCanWin() async throws {
        try await run(.text("First."), delay: 1_000, alternate: .text("Second.")) { s, first, second in
            #expect(await first.requestedAt == [2_230])
            #expect(await second.requestedAt == [2_680])
            #expect(await s.inserted == ["Second."])
            #expect(await s.landed() == 890)
            #expect(await first.cancels == 1)
            #expect(await s.store.record(0)?.cleanupProvider == "second")
        }
    }

    @Test func primaryCanStillWinAfterTheAlternateStarts() async throws {
        try await run(.text("First."), delay: 500, alternate: .text("Second."), alternateDelay: 400) { s, _, second in
            #expect(await s.inserted == ["First."])
            #expect(await second.cancels == 1)
            #expect(await s.inserter.calls == 1)
        }
    }

    @Test(arguments: [(720, true), (721, false)])
    func alternateStartsOnlyIfItsRecentSpeedFits(recent: Int, starts: Bool) async throws {
        try await run(.hang, alternate: .text("Second."), recentAlternateTimes: [.milliseconds(recent)]) { s, _, second in
            #expect(await second.requests.count == (starts ? 1 : 0))
            #expect(await s.inserted == [starts ? "Second." : "hello there"])
        }
    }

    @Test func lateCleanupUsesTheOriginalByOneAndAHalfSeconds() async throws {
        try await run(.text("First."), delay: 5_000) { s, _, _ in
            try await expectOriginal(s)
            #expect(await s.landed() == 1_410)
        }
    }

    @Test func hungProvidersCannotHoldUpTheText() async throws {
        try await run(.hang, alternate: .hang) { s, _, _ in try await expectOriginal(s) }
    }

    @Test func rejectedCleanupUsesTheOriginalAtOnce() async throws {
        try await run(.text("WRONG"), alternate: .text("Second.")) { s, _, second in
            try await expectOriginal(s, by: 440)
            #expect(await second.requests.isEmpty)
        }
    }

    @Test func cutOffCleanupUsesTheOriginal() async throws {
        try await run(.cutOff("Hello")) { s, _, _ in try await expectOriginal(s, by: 440) }
    }

    @Test func rejectedPrimaryStillWaitsForARunningAlternate() async throws {
        try await run(.text("WRONG"), delay: 500, alternate: .text("Second."), alternateDelay: 300) { s, _, _ in
            #expect(await s.inserted == ["Second."])
        }
    }

    @Test func outrightFailureStartsTheAlternateAtOnce() async throws {
        try await run(.failure(.unauthorised), delay: 20, alternate: .text("Second.")) { s, _, second in
            #expect(await second.requestedAt == [2_250])
            #expect(await s.inserted == ["Second."])
        }
    }

    @Test func bothFailingUsesTheOriginal() async throws {
        try await run(.failure(.rateLimited), alternate: .failure(.connectionLost)) { s, _, _ in
            try await expectOriginal(s, by: 700)
        }
    }

    @Test func unavailablePrimaryIsReplacedByTheAlternate() async throws {
        try await run(.text("First."), primaryHealth: .unavailable(reason: ""), alternate: .text("Second.")) { s, first, _ in
            #expect(await first.requests.isEmpty)
            #expect(await s.inserted == ["Second."])
        }
    }

    @Test func localAlternateIsUsedOnlyIfAlreadyLoaded() async throws {
        try await run(.hang, alternate: .text("Second."), alternateLocation: .inApp, alternateHealth: .cold) { s, _, second in
            try await expectOriginal(s)
            #expect(await second.prepares == 0)
            #expect(await second.requests.isEmpty)
        }
    }

    @Test func transcriptAfterTheLimitGoesInWithoutCleanup() async throws {
        try await run(.text("First."), speech: 1_300) { s, first, _ in
            #expect(await first.requests.isEmpty)
            #expect(await s.inserted == ["hello there"])
            #expect(s.pills.values.last == .originalUsed)
        }
    }

    @Test func longDictationsGetProportionallyLonger() async throws {
        try await Simulation.run { sim in
            let cleaner = sim.cleanup("first", .text("Long."), delay: 2_400)
            let s = await SessionScenario(
                sim, takes: [.speech(120_000)], providers: ProviderChoices(localSpeech: sim.speech(), cleanup: cleaner),
                settings: SessionScenario.cloudOn)
            await s.dictate(hold: 120_000, settle: 5_000)
            #expect(await s.inserted == ["Long."])
        }
    }

    @Test func scaleFormula() {
        let timing = SessionTiming()
        #expect(timing.scale(forAudio: .seconds(5)) == 1)
        #expect(timing.scale(forAudio: .seconds(60)) == 1)
        #expect(timing.scale(forAudio: .seconds(150)) == 2.5)
        #expect(timing.scale(forAudio: .seconds(1_200)) == 6)
    }
}

@Suite(.timeLimit(.minutes(1))) struct SessionPrivacyTests {
    private static let everySetting: [DictationSettings] = [true, false].flatMap { nothingLeaves in
        [true, false].flatMap { speech in
            [true, false].map {
                DictationSettings(nothingLeavesThisMac: nothingLeaves, cloudSpeechEnabled: speech, cloudCleanupEnabled: $0)
            }
        }
    }

    /// Cloud providers sit in every slot, including the local one, and local work always fails.
    @Test(arguments: everySetting)
    func cloudProvidersAreTouchedOnlyWhenAllowed(settings: DictationSettings) async throws {
        try await Simulation.run { sim in
            let misplaced = sim.speech("misplaced", .text("leak"), location: .cloud)
            let cloud = sim.cloudSpeech()
            let cleaner = sim.cleanup("cleaner", .failure(.connectionLost))
            let alternate = sim.cleanup("alternate", .text("Alternate."))
            let s = await SessionScenario(
                sim, providers: ProviderChoices(localSpeech: misplaced, cloudSpeech: cloud, cleanup: cleaner,
                                                cleanupAlternates: [alternate]), settings: settings)
            await s.dictate()
            let speechAllowed = settings.cloudSpeechEnabled && !settings.nothingLeavesThisMac
            let cleanupAllowed = settings.cloudCleanupEnabled && !settings.nothingLeavesThisMac
            #expect(await misplaced.starts + misplaced.prepares == 0)
            #expect(await (cloud.starts > 0) == speechAllowed)
            #expect(await (cleaner.prepares > 0) == cleanupAllowed)
            #expect(await (alternate.prepares > 0) == cleanupAllowed)
            if !cleanupAllowed {
                #expect(await cleaner.requests.isEmpty)
                #expect(await alternate.requests.isEmpty)
            }
        }
    }

    @Test func localFailureNeverReachesForTheCloud() async throws {
        try await Simulation.run { sim in
            let local = sim.cleanup("local", .failure(.notReady("")), location: .inApp)
            let cloud = sim.cleanup("cloud", .text("Cloud."))
            let s = await SessionScenario(
                sim, providers: ProviderChoices(localSpeech: sim.speech(), cleanup: local, cleanupAlternates: [cloud]),
                settings: SessionScenario.cloudOn)
            await s.dictate()
            #expect(await cloud.requests.isEmpty)
            #expect(await cloud.prepares == 0)
            #expect(await s.inserted == ["hello there"])
        }
    }

    @Test func switchingPrivacyOnWhileSpeakingStopsTheCloud() async throws {
        try await Simulation.run { sim in
            let cloud = sim.cloudSpeech()
            let cleaner = sim.cleanup("cleaner", .text("Cleaned."))
            let s = await SessionScenario(
                sim, providers: ProviderChoices(localSpeech: sim.speech(), cloudSpeech: cloud, cleanup: cleaner),
                settings: SessionScenario.cloudOn)
            s.start()
            await sim.until(1_000)
            await s.controller.update(settings: DictationSettings())
            await sim.wait(1)
            let sent = await cloud.received
            await sim.until(2_000)
            s.stop()
            await sim.until(4_000)
            #expect(await cloud.received == sent)
            #expect(await cleaner.requests.isEmpty)
            #expect(await s.inserted == ["hello there"])
        }
    }

    @Test func recogniserGets100TermsAndCleanupOnlyTheOnesThatMatch() async throws {
        try await Simulation.run { sim in
            let speech = sim.speech()
            let cleaner = sim.cleanup("local", .text("Hi."), location: .inApp)
            let s = await SessionScenario(
                sim, providers: ProviderChoices(localSpeech: speech, cleanup: cleaner),
                settings: DictationSettings(vocabulary: (0..<250).map { "term\($0)" } + ["Hello"]))
            await s.dictate()
            #expect(await speech.vocabularies.first?.count == 100)
            #expect(await cleaner.requests.first?.vocabulary == ["Hello"])
        }
    }
}
