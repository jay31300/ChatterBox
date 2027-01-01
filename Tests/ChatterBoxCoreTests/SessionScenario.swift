import ChatterBoxCore
import ChatterBoxTestKit
import Testing

/// One controller wired to fakes, driven by a script in virtual time.
struct SessionScenario: Sendable {
    let simulation: Simulation
    let audio: FakeAudioCapture
    let inserter: FakeTextInserter
    let store: FakeDictationStore
    let controller: DictationController
    let pills: StreamRecorder<PillState>
    let events: StreamRecorder<DictationEvent>

    static let cloudOn = DictationSettings(nothingLeavesThisMac: false, cloudSpeechEnabled: true, cloudCleanupEnabled: true)

    init(_ simulation: Simulation, takes: [FakeAudioCapture.Take] = [.speech(2_000)], providers: ProviderChoices,
         settings: DictationSettings = DictationSettings(), pipeline: any TextPipeline = FakeTextPipeline()) async {
        self.simulation = simulation
        audio = FakeAudioCapture(simulation, takes: takes)
        inserter = FakeTextInserter(simulation)
        store = FakeDictationStore(simulation)
        controller = DictationController(
            dependencies: .init(audio: audio, inserter: inserter, store: store, pipeline: pipeline),
            providers: providers, settings: settings, clock: simulation, executor: simulation)
        pills = StreamRecorder(await controller.pillStates(), in: simulation)
        events = StreamRecorder(await controller.events(), in: simulation)
    }

    func start() { controller.send(.start(at: simulation.now)) }
    func stop() { controller.send(.stop(releasedAt: simulation.now)) }

    /// Presses now, releases after `hold`, then waits for everything to finish.
    func dictate(hold: Int = 2_000, settle: Int = 3_000) async {
        start()
        await simulation.wait(hold)
        stop()
        await simulation.wait(settle)
    }

    var inserted: [String] { get async { await inserter.insertions.map(\.text) } }
    /// Milliseconds from the release at `release` to the first insertion.
    func landed(release: Int = 2_000) async -> Int? { await inserter.insertions.first.map { $0.at - release } }

    /// Pill states without the changing levels.
    var pillSteps: [String] {
        pills.values.map { state in
            switch state {
            case .listening: "listening"
            case .handsFree(_, let endingSoon): endingSoon ? "handsFree ending" : "handsFree"
            case .notInserted: "notInserted"
            case .noSound: "noSound"
            case .error: "error"
            default: "\(state)"
            }
        }.reduce(into: []) { if $0.last != $1 { $0.append($1) } }
    }
}

extension Simulation {
    func speech(_ id: String = "local", _ reply: FakeSpeechProvider.Reply = .text("um hello there"),
                finish: Int = 50, location: ProviderLocation = .inApp, breaksAfterChunks: Int? = nil) -> FakeSpeechProvider {
        FakeSpeechProvider(self, id: id, location: location, reply: reply, finishDelay: finish,
                           breaksAfterChunks: breaksAfterChunks)
    }

    func cloudSpeech(_ reply: FakeSpeechProvider.Reply = .text("um cloud words"), finish: Int = 50,
                     breaksAfterChunks: Int? = nil) -> FakeSpeechProvider {
        speech("cloud", reply, finish: finish, location: .cloud, breaksAfterChunks: breaksAfterChunks)
    }

    func cleanup(_ id: String = "cleaner", _ replies: FakeCleanupProvider.Reply..., delay: Int = 200,
                 location: ProviderLocation = .cloud, health: ProviderHealth = .ready) -> FakeCleanupProvider {
        FakeCleanupProvider(self, id: id, location: location, replies: replies, delay: delay, health: health)
    }
}
