import MockingJayCore
import MockingJayTestKit
import Testing

/// Speech in these tests lasts 2 s and the key is released at 2 s. The last sound arrives at 2,020 ms,
/// so the microphone stops at 2,180 ms, and the local transcript is ready at 2,230 ms.
@Suite(.timeLimit(.minutes(1))) struct SessionFlowTests {
    @Test func rulesOnlyDictationIsQuickAndSaved() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            await s.dictate()
            #expect(await s.inserted == ["hello there"])
            #expect(try #require(await s.landed()) == 240)
            #expect(s.pillSteps == ["resting", "starting", "listening", "inserted", "resting"])
            let record = try #require(await s.store.record(0))
            #expect(record.raw == "um hello there")
            #expect(record.final == "hello there")
            #expect(record.source == .rules)
            #expect(record.outcome == .inserted)
            #expect(record.target == FakeTextInserter.mail)
            #expect(record.samples == 108 * 320)
            #expect(record.timings?.firstAudio == 40)
            #expect(record.timings?.audioEnd == 180)
            #expect(record.timings?.transcript == 230)
            #expect(record.timings?.inserted == 240)
        }
    }

    @Test func cleanedTextIsInsertedAndRawSavedFirst() async throws {
        try await Simulation.run { sim in
            let cleaner = sim.cleanup("local", .text("Hello there."), location: .inApp)
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech(), cleanup: cleaner))
            await s.store.setDelay(5)
            await s.dictate()
            #expect(await s.inserted == ["Hello there."])
            let record = try #require(await s.store.record(0))
            #expect(record.source == .cleanup)
            #expect(record.cleanupProvider == "local")
            #expect(try #require(record.rawSavedAt) <= #require(await cleaner.requestedAt.first))
            #expect(await cleaner.requests.first?.transcript == "hello there")
            #expect(await cleaner.requests.first?.appCategory == .email)
            #expect(await cleaner.prepares == 1)
            #expect(s.pillSteps == ["resting", "starting", "listening", "working", "inserted", "resting"])
        }
    }

    @Test func levelNoneAndCleanTextSkipTheModel() async throws {
        for skip in [true, false] {
            try await Simulation.run { sim in
                let cleaner = sim.cleanup("local", .text("no"), location: .inApp)
                let s = await SessionScenario(
                    sim, providers: ProviderChoices(localSpeech: sim.speech(), cleanup: cleaner),
                    settings: DictationSettings(cleanupLevel: skip ? .light : .none),
                    pipeline: FakeTextPipeline(skipsCleanup: skip))
                await s.dictate()
                #expect(await cleaner.requests.isEmpty)
                #expect(await s.store.record(0)?.source == .rules)
                #expect(await s.inserted == ["hello there"])
            }
        }
    }

    // MARK: Microphone tail

    @Test func quietBeforeReleaseCounts() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, takes: [.speech(1_500)], providers: ProviderChoices(localSpeech: sim.speech()))
            await s.dictate()
            #expect(await s.audio.stoppedAt == [2_000])
            #expect(await s.landed() == 60)
        }
    }

    @Test func tailStopsAt350MillisecondsWhileStillTalking() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, takes: [.speech(9_000)], providers: ProviderChoices(localSpeech: sim.speech()))
            await s.dictate()
            #expect(await s.audio.stoppedAt == [2_350])
        }
    }

    // MARK: Nothing to insert

    @Test func noSpeechInsertsNothingQuietly() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, takes: [.silence], providers: ProviderChoices(localSpeech: sim.speech("local", .text(" "))))
            await s.dictate()
            #expect(await s.inserter.calls == 0)
            #expect(await s.store.record(0)?.outcome == .noSpeech)
            #expect(s.pillSteps.last == "resting")
            #expect(!s.pillSteps.contains("error"))
        }
    }

    @Test(arguments: [true, false])
    func sixSecondsOfSilenceNamesTheMicrophone(isDead: Bool) async throws {
        try await Simulation.run { sim in
            var take = FakeAudioCapture.Take([(0, 8_000), (0.2, 1_000)])
            take.isDead = isDead
            let s = await SessionScenario(sim, takes: [take], providers: ProviderChoices(localSpeech: sim.speech()))
            s.start()
            await sim.until(9_500)
            let shown = try #require(s.pills.all.first { $0.value == .noSound(device: "Test microphone") })
            #expect(shown.at == 6_000)
            #expect(s.pillSteps.last == (isDead ? "noSound" : "listening"))
        }
    }

    @Test func audioStartFailureExplainsAndResetsTheGesture() async throws {
        try await Simulation.run { sim in
            var broken = FakeAudioCapture.Take.silence
            broken.failsToStart = true
            let s = await SessionScenario(sim, takes: [broken, .speech(2_000)], providers: ProviderChoices(localSpeech: sim.speech()))
            await s.dictate()
            #expect(s.pillSteps.last == "error")
            #expect(s.events.values == [.recordingEndedEarly])
            #expect(await s.store.record(0)?.outcome == .failed)
            #expect(await s.inserter.calls == 0)
            await s.dictate()
            #expect(await s.inserted == ["hello there"])
        }
    }

    @Test func unpluggedMicrophoneStillInsertsWhatWasHeard() async throws {
        try await Simulation.run { sim in
            var take = FakeAudioCapture.Take.speech(5_000)
            take.breaksAfter = 1_000
            let s = await SessionScenario(sim, takes: [take], providers: ProviderChoices(localSpeech: sim.speech()))
            await s.dictate()
            #expect(await s.inserted == ["hello there"])
            #expect(s.events.values.contains(.recordingEndedEarly))
        }
    }

    @Test func microphoneThatWillNotStopCannotHoldUpTheText() async throws {
        try await Simulation.run { sim in
            var take = FakeAudioCapture.Take.speech(2_000)
            take.hangsOnStop = true
            let s = await SessionScenario(sim, takes: [take], providers: ProviderChoices(localSpeech: sim.speech()))
            await s.dictate()
            #expect(await s.landed() == 440)
        }
    }

    @Test func releaseBeforeTheMicrophoneStarts() async throws {
        try await Simulation.run { sim in
            var slow = FakeAudioCapture.Take.speech(2_000)
            slow.startDelay = 800
            let s = await SessionScenario(sim, takes: [slow], providers: ProviderChoices(localSpeech: sim.speech()))
            await s.dictate(hold: 100)
            #expect(await s.audio.stops == 1)
            #expect(await s.inserter.calls == 0)
            guard case .error(let message) = s.pills.values.last else { Issue.record("no explanation"); return }
            #expect(message.contains("still starting"))
        }
    }

    // MARK: Insertion

    @Test func changedFocusHoldsTheText() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            s.start()
            await sim.until(1_000)
            await s.inserter.setFocus(FakeTextInserter.chat)
            await sim.until(2_000)
            s.stop()
            await sim.until(60_000)
            #expect(await s.inserted.isEmpty)
            #expect(s.pills.values.last == .notInserted(text: "hello there"))
            #expect(await s.store.record(0)?.outcome == .notInserted)
            #expect(await s.store.record(0)?.raw == "um hello there")
            #expect(await s.inserter.clipboard == "hello there")
            s.controller.send(.dismissCard)
            await sim.wait(1)
            #expect(s.pills.values.last == .resting)
        }
    }

    @Test(arguments: [true, false])
    func unconfirmedPasteIsReportedAndNeverRepeated(hangs: Bool) async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            await s.inserter.setUnconfirmed(true)
            await s.inserter.setHangs(hangs)
            await s.dictate(settle: 120_000)
            #expect(await s.inserter.calls == 1)
            #expect(s.pills.values.last == .notInserted(text: "hello there"))
            #expect(await s.store.record(0)?.outcome == .insertedUnconfirmed)
            #expect(!s.events.values.contains(.swapAvailable(true)))
        }
    }

    @Test func noTargetHoldsTheText() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            await s.inserter.setFocus(nil)
            await s.dictate()
            #expect(await s.inserted.isEmpty)
            #expect(s.pills.values.last == .notInserted(text: "hello there"))
        }
    }

    @Test(arguments: [0, 200, 2_100])
    func passwordFieldIsRefusedAndNothingReachesTheCloud(targetDelay: Int) async throws {
        try await Simulation.run { sim in
            let cloud = sim.cloudSpeech()
            let s = await SessionScenario(
                sim, providers: ProviderChoices(localSpeech: sim.speech(), cloudSpeech: cloud), settings: SessionScenario.cloudOn)
            await s.inserter.setFocus(FakeTextInserter.password)
            await s.inserter.setTargetDelay(targetDelay)
            await s.dictate()
            #expect(await cloud.received.allSatisfy { $0 == 0 })
            #expect(await s.inserter.calls == 0)
            #expect(s.pillSteps.last == "error")
            #expect(await s.audio.stops == 1)
            if targetDelay < 500 {
                #expect(await s.store.order.isEmpty)
                #expect(s.events.values == [.recordingEndedEarly])
            }
        }
    }

    // MARK: Store

    @Test(arguments: FakeDictationStore.Call.allCases.filter { $0 != .discard })
    func storeFailureNeverLosesTheText(call: FakeDictationStore.Call) async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            await s.store.fail([call])
            await s.dictate()
            #expect(await s.inserted == ["hello there"])
            #expect(s.events.values.filter { $0 == .storeFailed }.count == 1)
        }
    }

    @Test func hungStoreDelaysTheTextOnlyBriefly() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            await s.store.setHangs(true)
            await s.dictate()
            #expect(await s.landed() == 440)
        }
    }

    // MARK: Hands-free

    @Test func handsFreeShowsItsOwnStateAndWarning() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            s.start()
            await sim.until(300)
            s.controller.send(.lockHandsFree)
            await sim.until(1_000)
            s.controller.send(.warnLongSession)
            await sim.until(2_000)
            s.stop()
            await sim.until(4_000)
            #expect(s.pillSteps == ["resting", "starting", "listening", "handsFree", "handsFree ending", "inserted", "resting"])
            #expect(await s.inserted == ["hello there"])
        }
    }

    @Test func gestureMachineDrivesTheController() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            var machine = GestureMachine()
            func send(_ event: GestureEvent) {
                machine.handle(event, at: sim.now).compactMap(DictationCommand.init).forEach(s.controller.send)
            }
            send(.dictationKeyDown)
            await sim.until(80)
            send(.dictationKeyUp)
            await sim.until(250)
            send(.dictationKeyDown)
            await sim.until(330)
            send(.dictationKeyUp)
            await sim.until(2_000)
            send(.dictationKeyDown)
            await sim.until(4_000)
            #expect(await s.inserted == ["hello there"])
            #expect(await s.audio.starts == 1)
            #expect(s.pillSteps.contains("handsFree"))
        }
    }
}
