@testable import MockingJayCore
import MockingJayTestKit
import Testing

/// The first dictations after installing, while macOS is still preparing the speech model.
@Suite(.timeLimit(.minutes(1))) struct SessionModelLoadTests {
    private func loading(_ sim: Simulation, _ milliseconds: Int, reply: FakeSpeechProvider.Reply = .text("um hello there")) -> FakeSpeechProvider {
        FakeSpeechProvider(sim, id: "local", reply: reply, loadDelay: milliseconds)
    }

    @Test(arguments: [3_000, 60_000, 290_000])
    func textArrivesOnceTheModelHasLoaded(load: Int) async throws {
        try await Simulation.run { sim in
            let speech = loading(sim, load)
            let cleaner = sim.cleanup("local", .text("Hello there."), location: .inApp)
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: speech, cleanup: cleaner))
            s.start()
            await sim.until(2_000)
            s.stop()
            await sim.until(load - 10)
            #expect(s.pillSteps.last == "working")
            await sim.until(load + 2_000)
            // Loaded, started (10), transcribed (50), cleaned (200) and inserted (10).
            #expect(await s.inserted == ["Hello there."])
            #expect(await s.landed(release: load) == 270)
            #expect(await speech.received == [108 * 320])
            #expect(await s.store.record(0)?.samples == 108 * 320)
        }
    }

    @Test func aModelThatNeverLoadsEndsInAnErrorWithTheAudioKept() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: loading(sim, 10_000_000)))
            await s.dictate(settle: 299_000)
            #expect(s.pillSteps.last == "working")
            await sim.wait(2_000)
            #expect(s.pillSteps.last == "error")
            #expect(await s.store.record(0)?.outcome == .failed)
            #expect(await s.store.record(0)?.samples == 108 * 320)
        }
    }

    @Test func theRecogniserStillHasItsOwnLimitAfterLoading() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: loading(sim, 30_000, reply: .hang)))
            await s.dictate(settle: 28_000 + 10_000)
            #expect(s.pillSteps.last == "working")
            await sim.wait(1_000)
            #expect(s.pillSteps.last == "error")
        }
    }

    @Test func aSecondDictationWhileLoadingLandsAfterTheFirst() async throws {
        try await Simulation.run { sim in
            let cleaner = sim.cleanup("local", .text("One."), .text("Two."), location: .inApp)
            let s = await SessionScenario(sim, takes: [.speech(2_000), .speech(1_000)],
                                          providers: ProviderChoices(localSpeech: loading(sim, 20_000), cleanup: cleaner))
            s.start()
            await sim.until(2_000)
            s.stop()
            await sim.until(5_000)
            s.start()
            await sim.until(5_500)
            #expect(s.pillSteps.last == "listening")
            await sim.until(6_000)
            s.stop()
            await sim.until(25_000)
            #expect(await s.inserted == ["One.", "Two."])
            #expect(s.pillSteps.last == "resting")
        }
    }

    /// Stray tap, and a proper cancel whose Undo runs out.
    @Test(arguments: [DictationCommand.discard, .cancel(offerUndo: true)])
    func abandoningTheSecondGivesThePillBackToTheFirst(command: DictationCommand) async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: loading(sim, 20_000)))
            s.start()
            await sim.until(2_000)
            s.stop()
            await sim.until(5_000)
            s.start()
            await sim.until(5_300)
            s.controller.send(command)
            await sim.until(10_000)
            #expect(s.pillSteps.last == "working")
            await sim.until(25_000)
            #expect(await s.inserted == ["hello there"])
            #expect(s.pillSteps.last == "resting")
        }
    }

    @Test func escStopsTheWaitAndUndoResumesIt() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: loading(sim, 20_000)))
            s.start()
            await sim.until(2_000)
            s.stop()
            await sim.until(8_000)
            s.controller.send(.cancel(offerUndo: true))
            await sim.until(9_000)
            #expect(s.pillSteps.last == "cancelled")
            s.controller.send(.undoCancel)
            await sim.until(25_000)
            #expect(await s.inserted == ["hello there"])
        }
    }

    @Test func lateCloudTextIsUsedWhileTheLocalModelLoads() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(
                sim, providers: ProviderChoices(localSpeech: loading(sim, 60_000), cloudSpeech: sim.cloudSpeech(finish: 900)),
                settings: SessionScenario.cloudOn)
            await s.dictate()
            #expect(await s.inserted == ["cloud words"])
        }
    }
}

@Suite(.timeLimit(.minutes(1))) struct SessionNoSoundTests {
    @Test(arguments: [true, false], [true, false])
    func dismissingReturnsToTheRecording(handsFree: Bool, isDead: Bool) async throws {
        try await Simulation.run { sim in
            var take = FakeAudioCapture.Take([(0, 20_000), (0.2, 1_000)])
            take.isDead = isDead
            let s = await SessionScenario(sim, takes: [take], providers: ProviderChoices(localSpeech: sim.speech()))
            s.start()
            if handsFree { s.controller.send(.lockHandsFree) }
            await sim.until(7_000)
            #expect(s.pillSteps.last == "noSound")
            s.controller.send(.dismissCard)
            await sim.until(19_000)
            #expect(s.pillSteps.last == (handsFree ? "handsFree" : isDead ? "starting" : "listening"))
            #expect(await s.audio.stops == 0)
            s.controller.send(.dismissCard)
            await sim.wait(10)
            #expect(s.pillSteps.last != "resting")
        }
    }

    @Test func itReturnsAfterSoundAndThenSilence() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, takes: [FakeAudioCapture.Take([(0, 8_000), (0.2, 1_000)])],
                                          providers: ProviderChoices(localSpeech: sim.speech()))
            s.start()
            await sim.until(7_000)
            s.controller.send(.dismissCard)
            await sim.until(14_500)
            #expect(s.pillSteps.last == "listening")
            await sim.until(15_500)
            #expect(s.pillSteps.last == "noSound")
        }
    }

    @Test(arguments: [true, false])
    func stopAndCancelWorkWhileItShows(stops: Bool) async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, takes: [.speech(1_000)], providers: ProviderChoices(localSpeech: sim.speech()))
            s.start()
            await sim.until(8_000)
            #expect(s.pillSteps.last == "noSound")
            if stops { s.stop() } else { s.controller.send(.cancel(offerUndo: true)) }
            await sim.wait(1)
            #expect(s.pillSteps.last == (stops ? "working" : "cancelled"))
            await sim.wait(5_000)
            #expect(await s.inserted == (stops ? ["hello there"] : []))
        }
    }
}

@Suite(.timeLimit(.minutes(1))) struct SessionSlowMicrophoneTests {
    /// The first press ends before its microphone has started, and the second comes straight after.
    @Test(arguments: [1_500, 4_000])
    func aLateStopNeverEndsTheNextRecording(startDelay: Int) async throws {
        try await Simulation.run { sim in
            var slow = FakeAudioCapture.Take.speech(2_000)
            slow.startDelay = startDelay
            let s = await SessionScenario(sim, takes: [slow, .speech(3_000)], providers: ProviderChoices(localSpeech: sim.speech()))
            s.start()
            await sim.until(600)
            s.stop()
            await sim.until(700)
            s.start()
            let begins = startDelay + 20
            await sim.until(begins + 2_500)
            #expect(s.pillSteps.last == "listening")
            #expect(await s.audio.stoppedAt == [startDelay])
            s.stop()
            await sim.wait(3_000)
            #expect(await s.inserted == ["hello there"])
            #expect(await s.audio.overlappingStarts == 0)
            // Advice about the first press would be stale by now.
            #expect(s.pillSteps.last == "resting")
        }
    }

    @Test func aMicrophoneStuckStartingCannotStopALaterRecording() async throws {
        try await Simulation.run { sim in
            var stuck = FakeAudioCapture.Take.speech(2_000)
            stuck.startDelay = 15_000
            let s = await SessionScenario(sim, takes: [stuck, .speech(9_000)], providers: ProviderChoices(localSpeech: sim.speech()))
            s.start()
            await sim.until(600)
            s.stop()
            await sim.until(1_000)
            s.start()
            // Gives up waiting after 10 s. The first start then succeeds at 15 s, during this recording.
            await sim.until(16_000)
            // Its one stop is its own, so the microphone's count stays right and this recording goes on.
            #expect(await s.audio.stops == 1)
            #expect(s.pillSteps.last == "listening")
        }
    }

    @Test func aMicrophoneSilentForSecondsIsReportedAsAFault() async throws {
        try await Simulation.run { sim in
            var dead = FakeAudioCapture.Take.silence
            dead.isDead = true
            let s = await SessionScenario(sim, takes: [dead], providers: ProviderChoices(localSpeech: sim.speech()))
            await s.dictate(hold: 7_000)
            guard case .error(let message) = s.pills.values.last else { Issue.record("no explanation"); return }
            #expect(message.contains("System Settings"))
        }
    }
}

@Suite(.timeLimit(.minutes(1))) struct SessionVocabularyTests {
    @Test func cleanupGetsTheTermsThatSuitTheTranscript() async throws {
        try await Simulation.run { sim in
            let speech = sim.speech("local", .text("ask siobhan about it"))
            let cleaner = sim.cleanup("local", .text("Ask Siobhan about it."), location: .inApp)
            let others = (0..<250).map { "Zqx\($0)" }
            let s = await SessionScenario(
                sim, providers: ProviderChoices(localSpeech: speech, cleanup: cleaner),
                settings: DictationSettings(vocabulary: others + ["Siobhan"]))
            await s.dictate()
            let sent = try #require(await cleaner.requests.first?.vocabulary)
            #expect(sent.first == "Siobhan")
            #expect(sent.count <= 100)
            #expect(await speech.vocabularies == [Array(others.prefix(100))])
            #expect(s.events.values.filter { $0 == .termsUsed(["Siobhan"]) }.count == 1)
        }
    }

    @Test func standardPipelineUsesSoundsLike() {
        let pipeline = StandardTextPipeline(dictionary: [DictionaryEntry(term: "Siobhan", soundsLike: ["shiv on"])])
        let context = TextContext(vocabulary: (0..<150).map { "Zqx\($0)" } + ["Siobhan"])
        #expect(pipeline.relevantTerms(for: "tell shiv on today", context: context).first == "Siobhan")
    }

    @Test func termsInAText() {
        func used(_ terms: [String], _ text: String) -> [String] { DictionaryUse.terms(terms, in: text) }
        #expect(used(["Siobhan", "Mark"], "Siobhan's here.") == ["Siobhan"])
        #expect(used(["Will"], "It will rain.") == [])
        #expect(used(["kubectl"], "Kubectl works.") == ["kubectl"])
        #expect(used(["Ann"], "Annual leave") == [])
        #expect(used(["C++", ".NET"], "Use C++ and .NET.") == ["C++", ".NET"])
        #expect(used(["New Farm"], "In New Farm, then New York") == ["New Farm"])
        #expect(used(["New Farm"], "A New idea") == [])
        #expect(used(["", "..."], "Hello...") == [])
    }
}

@Suite(.timeLimit(.minutes(1))) struct SessionLastResultTests {
    @Test func aSeededResultIsPastedThroughTheQueue() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            await s.controller.seedLastResult(text: "From yesterday")
            s.controller.send(.pasteLast)
            s.controller.send(.swapOriginal)
            await sim.wait(100)
            #expect(await s.inserted == ["From yesterday"])
            #expect(await s.inserter.replacements.isEmpty)
            await s.dictate()
            await s.controller.seedLastResult(text: "Too late")
            s.controller.send(.pasteLast)
            await sim.wait(100)
            #expect(await s.inserted == ["From yesterday", "hello there", "hello there"])
        }
    }

    @Test func forgettingLeavesNothingToPasteSwapOrShow() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            await s.dictate()
            #expect(s.events.values.last == .swapAvailable(true))
            // Forgotten while the paste is on its way.
            s.controller.send(.pasteLast)
            await sim.wait(5)
            await s.controller.forgetLastResult()
            await sim.wait(100)
            #expect(s.events.values.last == .swapAvailable(false))
            s.controller.send(.pasteLast)
            s.controller.send(.swapOriginal)
            await sim.wait(100)
            #expect(await s.inserter.calls == 2)
            #expect(await s.inserter.replacements.isEmpty)
        }
    }

    @Test func forgettingClosesACardAndAnUndoOffer() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            await s.inserter.setUnconfirmed(true)
            await s.dictate()
            #expect(s.pillSteps.last == "notInserted")
            await s.controller.forgetLastResult()
            await sim.wait(1)
            #expect(s.pillSteps.last == "resting")
            s.start()
            await sim.wait(1_000)
            s.controller.send(.cancel(offerUndo: true))
            await sim.wait(10)
            await s.controller.forgetLastResult()
            s.controller.send(.undoCancel)
            await sim.wait(3_000)
            #expect(s.pillSteps.last == "resting")
            #expect(await s.inserter.calls == 1)
        }
    }
}
