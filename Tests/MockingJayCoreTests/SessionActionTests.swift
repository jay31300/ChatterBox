import MockingJayCore
import MockingJayTestKit
import Testing

@Suite(.timeLimit(.minutes(1))) struct SessionCancelTests {
    /// Starting, listening, tail, transcribing, and cleaning up.
    @Test(arguments: [5, 1_000, 2_100, 2_200, 2_300])
    func cancelAtEachStageInsertsNothing(at time: Int) async throws {
        try await Simulation.run { sim in
            let cleaner = sim.cleanup("local", .text("Cleaned."), location: .inApp)
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech(), cleanup: cleaner))
            s.start()
            await sim.until(min(time, 2_000))
            if time > 2_000 { s.stop() }
            await sim.until(time)
            s.controller.send(.cancel(offerUndo: true))
            await sim.wait(1)
            let hasAudio = time > 40
            #expect(s.pills.values.last == (hasAudio ? .cancelled : .resting))
            await sim.until(20_000)
            #expect(await s.inserter.calls == 0)
            #expect(await s.store.record(0)?.outcome == .cancelled)
            #expect(s.pills.values.last == .resting)
            #expect(await s.audio.stops == 1)

            // Nothing is left behind to disturb the next one.
            await s.dictate()
            #expect(await s.inserted == ["Cleaned."])
        }
    }

    @Test func tooLateToCancelOnceInserting() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            await s.inserter.setInsertDelay(500)
            s.start()
            await sim.until(2_000)
            s.stop()
            await sim.until(2_400)
            s.controller.send(.cancel(offerUndo: true))
            await sim.until(5_000)
            #expect(await s.inserted == ["hello there"])
            #expect(await s.store.record(0)?.outcome == .inserted)
            #expect(!s.pillSteps.contains("cancelled"))
        }
    }

    @Test(arguments: [DictationCommand.discard, .cancel(offerUndo: false)], [5, 500])
    func strayTapsAndKeyCombinationsLeaveNoTrace(command: DictationCommand, at time: Int) async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            s.start()
            await sim.until(time)
            s.controller.send(command)
            await sim.until(5_000)
            #expect(await s.store.records.isEmpty)
            #expect(await s.store.discarded.count == 1)
            #expect(s.pillSteps == ["resting", "starting"] + (time > 40 ? ["listening"] : []) + ["resting"])
            #expect(await s.inserter.calls == 0)
            #expect(s.events.values.isEmpty)
        }
    }

    @Test(arguments: [DictationCommand.discard, .cancel(offerUndo: false)])
    func aLateDiscardNeverTouchesAFinishedRecording(command: DictationCommand) async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            s.start()
            await sim.until(2_000)
            s.stop()
            await sim.until(2_100)
            s.controller.send(command)
            await sim.until(5_000)
            #expect(await s.inserted == ["hello there"])
            #expect(await s.store.record(0)?.outcome == .inserted)
        }
    }

    @Test(arguments: [1_000, 2_300])
    func undoWithinThreeSecondsProcessesTheSavedAudio(cancelAt: Int) async throws {
        try await Simulation.run { sim in
            let speech = sim.speech()
            let cleaner = sim.cleanup("local", .text("Cleaned."), location: .inApp)
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: speech, cleanup: cleaner))
            s.start()
            await sim.until(min(cancelAt, 2_000))
            if cancelAt > 2_000 { s.stop() }
            await sim.until(cancelAt)
            s.controller.send(.cancel(offerUndo: true))
            await sim.until(cancelAt + 2_990)
            s.controller.send(.undoCancel)
            s.controller.send(.undoCancel)
            await sim.wait(5_000)
            #expect(await s.inserted == ["Cleaned."])
            #expect(await s.store.record(0)?.outcome == .inserted)
            #expect(await s.store.order.count == 1)
            #expect(await s.audio.starts == 1)
            // Text that was already recognised is reused. Otherwise all the audio is heard again.
            let received = await speech.received
            #expect(received.count == (cancelAt > 2_000 ? 1 : 2))
            #expect(Set(received).count == 1)
        }
    }

    @Test func undoAfterThreeSecondsDoesNothing() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            s.start()
            await sim.until(1_000)
            s.controller.send(.cancel(offerUndo: true))
            await sim.until(4_010)
            #expect(s.pills.values.last == .resting)
            s.controller.send(.undoCancel)
            await sim.until(9_000)
            #expect(await s.inserter.calls == 0)
        }
    }

    @Test func newDictationEndsTheUndoOffer() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            s.start()
            await sim.until(1_000)
            s.controller.send(.cancel(offerUndo: true))
            await sim.until(1_500)
            s.start()
            await sim.until(2_000)
            s.controller.send(.undoCancel)
            await sim.until(3_500)
            s.stop()
            await sim.until(9_000)
            #expect(await s.inserted == ["hello there"])
            #expect(await s.store.record(0)?.outcome == .cancelled)
            #expect(await s.store.record(1)?.outcome == .inserted)
        }
    }
}

@Suite(.timeLimit(.minutes(1))) struct SessionBackToBackTests {
    /// The second press comes during the first one's tail, transcription, clean-up and insertion.
    @Test(arguments: [2_001, 2_100, 2_200, 2_300, 2_435])
    func rapidDictationsBothLandInOrder(second: Int) async throws {
        try await Simulation.run { sim in
            let cleaner = sim.cleanup("local", .text("One."), .text("Two."), location: .inApp)
            let s = await SessionScenario(sim, takes: [.speech(2_000), .speech(700)],
                                          providers: ProviderChoices(localSpeech: sim.speech(), cleanup: cleaner))
            s.start()
            await sim.until(2_000)
            s.stop()
            await sim.until(second)
            s.start()
            await sim.wait(700)
            s.stop()
            await sim.wait(3_000)
            #expect(await s.inserted == ["One.", "Two."])
            #expect(await s.audio.overlappingStarts == 0)
            // The new press takes the microphone at once, even during the first one's tail.
            #expect(await s.audio.stoppedAt.first == min(second, 2_180))
            #expect(await s.inserter.overlappingCalls == 0)
            #expect(await s.store.record(0)?.outcome == .inserted)
            #expect(await s.store.record(1)?.outcome == .inserted)
            #expect(s.pillSteps.last == "resting")
        }
    }

    @Test func slowFirstDictationIsNotOvertaken() async throws {
        try await Simulation.run { sim in
            let cleaner = sim.cleanup("local", .hang, .text("Two."), location: .inApp)
            let s = await SessionScenario(sim, takes: [.speech(2_000), .speech(300)],
                                          providers: ProviderChoices(localSpeech: sim.speech(), cleanup: cleaner))
            s.start()
            await sim.until(2_000)
            s.stop()
            await sim.until(2_200)
            s.start()
            await sim.until(2_550)
            s.stop()
            await sim.until(8_000)
            #expect(await s.inserted == ["hello there", "Two."])
        }
    }

    @Test func cancellingTheSecondLeavesTheFirst() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech(finish: 500)))
            s.start()
            await sim.until(2_000)
            s.stop()
            await sim.until(2_200)
            s.start()
            await sim.until(2_500)
            s.controller.send(.cancel(offerUndo: false))
            await sim.until(8_000)
            #expect(await s.inserted == ["hello there"])
            #expect(await s.store.records.count == 1)
            #expect(s.pillSteps.last == "resting")
        }
    }

    @Test func cardFromTheFirstAppearsAfterTheSecond() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, takes: [.speech(2_000)], providers: ProviderChoices(localSpeech: sim.speech()))
            s.start()
            await sim.until(1_900)
            await s.inserter.setFocus(FakeTextInserter.chat)
            await sim.until(2_000)
            s.stop()
            await sim.until(2_100)
            s.start()
            await sim.until(3_000)
            #expect(s.pillSteps.last == "listening")
            s.stop()
            await sim.until(9_000)
            #expect(await s.inserted == ["hello there"])
            #expect(s.pills.values.last == .notInserted(text: "hello there"))
        }
    }

    @Test func secondStartWhileRecordingIsIgnored() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            s.start()
            await sim.until(1_000)
            s.start()
            await sim.until(2_000)
            s.stop()
            s.stop()
            await sim.until(5_000)
            #expect(await s.audio.starts == 1)
            #expect(await s.inserted == ["hello there"])
        }
    }
}

@Suite(.timeLimit(.minutes(1))) struct SessionSwapTests {
    private func afterOneDictation(_ body: @escaping @Sendable (Simulation, SessionScenario) async throws -> Void) async throws {
        try await Simulation.run { sim in
            let cleaner = sim.cleanup("local", .text("Hello there."), location: .inApp)
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech(), cleanup: cleaner))
            await s.dictate(settle: 1_000)
            #expect(await s.inserted == ["Hello there."])
            try await body(sim, s)
        }
    }

    @Test func swapsToTheOriginalAndBack() async throws {
        try await afterOneDictation { sim, s in
            s.controller.send(.swapOriginal)
            await sim.wait(10)
            s.controller.send(.swapOriginal)
            await sim.wait(10)
            #expect(await s.inserter.replacements == ["um hello there", "Hello there."])
            #expect(await s.inserter.calls == 1)
            #expect(s.events.values == [.swapAvailable(true)])
            await sim.until(40_000)
            #expect(s.events.values == [.swapAvailable(true), .swapAvailable(false)])
        }
    }

    @Test func swapEndsAfterThirtySeconds() async throws {
        try await afterOneDictation { sim, s in
            await sim.until(2_440 + 30_001)
            s.controller.send(.swapOriginal)
            await sim.wait(10)
            #expect(await s.inserter.replacements.isEmpty)
        }
    }

    @Test func unsafeSwapShowsTheOtherVersionAndIsNotTriedAgain() async throws {
        try await afterOneDictation { sim, s in
            await s.inserter.setCanReplace(false)
            s.controller.send(.swapOriginal)
            await sim.wait(10)
            #expect(s.pills.values.last == .notInserted(text: "um hello there"))
            #expect(s.events.values.last == .swapAvailable(false))
            await s.inserter.setCanReplace(true)
            s.controller.send(.swapOriginal)
            await sim.wait(10)
            #expect(await s.inserter.replacements.isEmpty)
        }
    }

    @Test func pasteLastGoesToTheCurrentField() async throws {
        try await afterOneDictation { sim, s in
            await s.inserter.setFocus(FakeTextInserter.chat)
            s.controller.send(.pasteLast)
            await sim.wait(100)
            #expect(await s.inserted == ["Hello there.", "Hello there."])
            await s.inserter.setFocus(FakeTextInserter.password)
            s.controller.send(.pasteLast)
            await sim.wait(100)
            #expect(await s.inserter.calls == 2)
            #expect(s.pillSteps.last == "error")
        }
    }

    @Test func pasteLastAndSwapWithNothingToUse() async throws {
        try await Simulation.run { sim in
            let s = await SessionScenario(sim, providers: ProviderChoices(localSpeech: sim.speech()))
            s.controller.send(.pasteLast)
            s.controller.send(.swapOriginal)
            s.controller.send(.undoCancel)
            s.controller.send(.stop(releasedAt: sim.now))
            s.controller.send(.cancel(offerUndo: true))
            await sim.wait(100)
            #expect(await s.inserter.calls == 0)
            #expect(s.pills.values == [.resting])
        }
    }
}
