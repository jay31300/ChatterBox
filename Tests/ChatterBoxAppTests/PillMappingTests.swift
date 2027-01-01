@testable import ChatterBox
import ChatterBoxCore
import ChatterBoxMac
import ChatterBoxTestKit
import Testing

@Suite struct PillMappingTests {
    private let normal = PillMapping.Context()

    @Test func closingACardNeverHidesALiveMicrophone() {
        let silent = PillState.noSound(device: "Desk")
        #expect(PillMapping.afterClosing(silent, context: .init()) == nil)
        #expect(PillMapping.afterClosing(.error(message: "x"), context: .init()) == .resting)
        #expect(PillMapping.intent(for: .stop, in: silent) == .stop)
        #expect(PillMapping.intent(for: .cancel, in: silent) == .cancel)
    }

    @Test func statesBecomeDisplays() {
        func display(_ state: PillState) -> PillDisplay { PillMapping.display(for: state, context: normal) }
        #expect(display(.resting) == .resting)
        #expect(display(.starting) == .starting)
        #expect(display(.listening(level: 0.4)) == .listening)
        #expect(display(.handsFree(level: 0, endingSoon: true)) == .handsFree(nearlyOutOfTime: true))
        #expect(display(.working) == .working)
        #expect(display(.inserted) == .resting)
        #expect(display(.originalUsed) == .originalUsed)
        #expect(display(.noSound(device: "Desk")) == .noSound(microphone: "Desk"))
        #expect(display(.notInserted(text: "Hi")) == .notInserted(text: "Hi"))
        #expect(display(.cancelled) == .message("Cancelled.", action: "Undo"))
    }

    @Test func aHiddenPillStillShowsDictation() {
        let hidden = PillMapping.Context(showsRestingPill: false)
        #expect(PillMapping.display(for: .resting, context: hidden) == .hidden)
        #expect(PillMapping.display(for: .starting, context: hidden) == .starting)
    }

    @Test func secureInputPutsCancelOnScreen() {
        let secure = PillMapping.Context(secureInputIsOn: true)
        #expect(PillMapping.display(for: .listening(level: 0), context: secure) == .listeningWithCancel)
    }

    @Test func buttonsDoWhatTheySay() {
        #expect(PillMapping.intent(for: .messageAction, in: .cancelled) == .undo)
        #expect(PillMapping.intent(for: .copy, in: .notInserted(text: "Hi")) == .copy("Hi"))
        #expect(PillMapping.intent(for: .copy, in: .resting) == nil)
        #expect(PillMapping.intent(for: .messageAction, in: .resting) == .openSetUp)
        #expect(PillMapping.intent(for: .messageAction, in: .error(message: "Something else.")) == nil)
    }

    /// The buttons are chosen from the session's own sentences, so a change of wording must be seen here.
    @Test func realErrorsGetTheRightButton() async throws {
        let microphone = try await errorShown(audio: { var take = FakeAudioCapture.Take.silence
            take.failsToStart = true
            return take
        }(), reply: .text("hello"))
        #expect(PillMapping.intent(for: .messageAction, in: microphone) == .openMicrophoneSettings)
        let speech = try await errorShown(audio: .speech(1_000), reply: .failure(.badResponse("test")))
        #expect(PillMapping.intent(for: .messageAction, in: speech) == .openHistory)
    }

    private func errorShown(audio: FakeAudioCapture.Take, reply: FakeSpeechProvider.Reply) async throws -> PillState {
        try await Simulation.run { simulation in
            let controller = DictationController(
                dependencies: .init(
                    audio: FakeAudioCapture(simulation, takes: [audio]), inserter: FakeTextInserter(simulation),
                    store: FakeDictationStore(simulation), pipeline: FakeTextPipeline()),
                providers: ProviderChoices(localSpeech: FakeSpeechProvider(simulation, id: "local", reply: reply)),
                settings: DictationSettings(), clock: simulation, executor: simulation)
            let states = await controller.pillStates()
            controller.send(.start(at: simulation.now))
            await simulation.wait(1_000)
            controller.send(.stop(releasedAt: simulation.now))
            for await state in states {
                if case .error = state { return state }
            }
            return .resting
        }
    }
}
