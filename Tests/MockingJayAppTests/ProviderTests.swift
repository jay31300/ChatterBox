@testable import MockingJay
import MockingJayCloud
import MockingJayCore
import MockingJayStore
import MockingJayTestKit
import Synchronization
import Testing

/// Counts what is made, so a test can prove that a cloud provider never was.
private final class Workshop: Sendable {
    let simulation = Simulation()
    private let log = Mutex<[String]>([])
    var made: [String] { log.withLock { $0 } }

    var builders: ProviderBuilders {
        ProviderBuilders(
            localSpeech: { id in
                self.note("speech")
                return FakeSpeechProvider(self.simulation, id: id, reply: .text("hello"))
            },
            cloudSpeech: {
                self.note("cloud speech")
                return FakeSpeechProvider(self.simulation, id: "deepgram", location: .cloud, reply: .text("hello"))
            },
            cleanup: { choice in
                self.note(choice.leavesMac ? "cloud cleanup" : "cleanup")
                return FakeCleanupProvider(
                    self.simulation, id: "\(choice)", location: choice.leavesMac ? .cloud : .inApp, replies: [.text("x")])
            })
    }

    private func note(_ what: String) { log.withLock { $0.append(what) } }
}

private func inputs(
    private isPrivate: Bool = false, speech: Bool = false, cleanup: Bool = false, level: CleanupLevel = .light,
    local: LocalCleanupChoice = .automatic, installed: [String] = ["tidy"], spend: SpendStatus.Level? = .ok,
    keys: Set<KeyService> = Set(KeyService.allCases)
) -> ProviderPlan.Inputs {
    var settings = AppSettings()
    settings.nothingLeavesThisMac = isPrivate
    settings.cloudSpeechEnabled = speech
    settings.cloudCleanupEnabled = cleanup
    settings.cleanupLevel = level
    var preferences = AppPreferences()
    preferences.localCleanup = local
    return ProviderPlan.Inputs(settings: settings, preferences: preferences, installedSpeech: ["parakeet"],
                               installedCleanup: installed, savedKeys: keys, spend: spend)
}

@Suite struct ProviderPlanTests {
    @Test func aNewMacUsesLocalSpeechAndRules() {
        var fresh = ProviderPlan.Inputs()
        #expect(!ProviderPlan(fresh).canListen)
        fresh.installedSpeech = ["parakeet"]
        let plan = ProviderPlan(fresh)
        #expect(plan.localSpeech == "parakeet")
        #expect(plan.cleanup == nil)
        #expect(!plan.usesCloudSpeech)
    }

    @Test func anInstalledCleanupModelIsUsedAtOnce() {
        #expect(ProviderPlan(inputs()).cleanup == .installed("tidy"))
        #expect(ProviderPlan(inputs(local: .rulesOnly)).cleanup == nil)
        #expect(ProviderPlan(inputs(local: .installed("gone"))).cleanup == .installed("tidy"))
        #expect(ProviderPlan(inputs(level: .none)).cleanup == nil)
    }

    @Test func unknownSpendingBlocksTheCloud() {
        let plan = ProviderPlan(inputs(speech: true, cleanup: true, spend: nil))
        #expect(!plan.usesCloudSpeech)
        #expect(plan.cleanup == .installed("tidy"))
        #expect(plan.alternates.isEmpty)
    }

    @Test func cloudNeedsItsSwitchAndAKey() {
        let plan = ProviderPlan(inputs(speech: true, cleanup: true))
        #expect(plan.usesCloudSpeech)
        #expect(plan.cleanup == .cloud(.cerebras))
        #expect(plan.alternates == [.cloud(.groq), .installed("tidy")])

        let noKeys = ProviderPlan(inputs(speech: true, cleanup: true, keys: []))
        #expect(!noKeys.usesCloudSpeech)
        #expect(noKeys.cleanup == .installed("tidy"))
        #expect(ProviderPlan(inputs(speech: true)).cleanup == .installed("tidy"))
        #expect(!ProviderPlan(inputs(cleanup: true)).usesCloudSpeech)
    }

    @Test func aLocalChoiceNeverHasAnAlternate() {
        #expect(ProviderPlan(inputs(speech: true)).alternates.isEmpty)
    }

    /// Every combination of switches, keys and limits with the privacy switch on, or over the limit.
    @Test(arguments: [true, false], [true, false])
    func noCloudProviderIsEverMadeWhenItIsNotAllowed(isPrivate: Bool, overLimit: Bool) {
        guard isPrivate || overLimit else { return }
        for speech in [true, false] {
            for cleanup in [true, false] {
                for level in CleanupLevel.allCases {
                    for local in [LocalCleanupChoice.automatic, .rulesOnly, .installed("tidy"), .ollama] {
                        let workshop = Workshop()
                        var registry = ProviderRegistry(builders: workshop.builders)
                        let chosen = inputs(private: isPrivate, speech: speech, cleanup: cleanup, level: level,
                                            local: local, spend: overLimit ? .stop : .ok)
                        let plan = ProviderPlan(chosen)
                        _ = registry.adopt(plan)
                        #expect(!workshop.made.contains { $0.hasPrefix("cloud") })
                        #expect(registry.choices.cloudSpeech == nil)
                        #expect(registry.choices.cleanup?.location != .cloud)
                        #expect(registry.choices.cleanupAlternates.isEmpty)
                        let told = DictationSettings(chosen.settings, plan: plan, vocabulary: [])
                        #expect(!told.cloudSpeechEnabled && !told.cloudCleanupEnabled)
                        #expect(told.nothingLeavesThisMac == isPrivate)
                    }
                }
            }
        }
    }
}

@Suite struct ProviderRegistryTests {
    @Test func loadedModelsSurviveUnrelatedChanges() {
        let workshop = Workshop()
        var registry = ProviderRegistry(builders: workshop.builders)
        _ = registry.adopt(ProviderPlan(inputs()))
        let retired = registry.adopt(ProviderPlan(inputs(speech: true)))
        #expect(retired.isEmpty)
        #expect(workshop.made == ["speech", "cleanup", "cloud speech"])
    }

    @Test func turningPrivacyOnHandsBackTheCloud() {
        let workshop = Workshop()
        var registry = ProviderRegistry(builders: workshop.builders)
        _ = registry.adopt(ProviderPlan(inputs(speech: true, cleanup: true)))
        let retired = registry.adopt(ProviderPlan(inputs(private: true, speech: true, cleanup: true)))
        #expect(retired.count == 3)
        #expect(retired.allSatisfy { $0.location == .cloud })
        #expect(registry.choices.cleanup?.location == .inApp)
    }

    @Test func theBackUpIsLoadedOnlyWhereThereIsRoom() {
        var registry = ProviderRegistry(builders: Workshop().builders)
        _ = registry.adopt(ProviderPlan(inputs(cleanup: true)))
        #expect(registry.cleanupToPreload(memory: 8 << 30).isEmpty)
        #expect(registry.cleanupToPreload(memory: 16 << 30).map(\.location) == [.inApp])
        _ = registry.adopt(ProviderPlan(inputs()))
        #expect(registry.cleanupToPreload(memory: 8 << 30).count == 1)
    }

    @Test func aRemovedModelIsLetGo() {
        let workshop = Workshop()
        var registry = ProviderRegistry(builders: workshop.builders)
        _ = registry.adopt(ProviderPlan(inputs()))
        #expect(registry.adopt(ProviderPlan(inputs(installed: []))).count == 1)
        #expect(registry.inMemory.count == 1)
        #expect(registry.choices.cleanup == nil)
    }
}

@Suite struct MeteredProviderTests {
    private final class Bill: Sendable {
        private let entries = Mutex<[Double]>([])
        var total: Double { entries.withLock { $0.reduce(0, +) } }
        var count: Int { entries.withLock { $0.count } }
        let permit = CloudPermit()
        init() { _ = permit.update(.init(speech: true, cleanup: true)) }
        func meter() -> CloudMeter {
            CloudMeter(health: ProviderHealthTracker(), spent: { amount, _ in self.entries.withLock { $0.append(amount) } },
                       permit: permit)
        }
    }

    @Test func speechIsChargedOnceForWhatWasSent() async throws {
        try await Simulation.run { simulation in
            let bill = Bill()
            let base = FakeSpeechProvider(simulation, id: "deepgram", location: .cloud, reply: .text("hi"))
            let provider = MeteredSpeech(base: base, meter: bill.meter())
            #expect(provider.location == .cloud)
            let session = try await provider.start(vocabulary: [])
            try await session.append(AudioChunk([Float](repeating: 0, count: 16_000 * 36)))
            #expect(try await session.finish(by: simulation.now + .seconds(1)) == "hi")
            await session.cancel()
            #expect(bill.count == 1)
            // 36 seconds is a hundredth of an hour.
            #expect(abs(bill.total - 0.00834) < 0.0001)
        }
    }

    /// The switch is turned off between two pieces of sound, and while a tidying request is being made.
    @Test func switchingTheCloudOffStopsWorkAlreadyUnderWay() async throws {
        try await Simulation.run { simulation in
            let bill = Bill()
            let base = FakeSpeechProvider(simulation, id: "deepgram", location: .cloud, reply: .text("hi"))
            let session = try await MeteredSpeech(base: base, meter: bill.meter()).start(vocabulary: [])
            try await session.append(AudioChunk([0]))
            #expect(bill.permit.update(.init()))
            await #expect(throws: CloudPermit.refusal) { try await session.append(AudioChunk([0])) }
            await #expect(throws: CloudPermit.refusal) { _ = try await session.finish(by: simulation.now) }
            await #expect(throws: CloudPermit.refusal) {
                _ = try await MeteredSpeech(base: base, meter: bill.meter()).start(vocabulary: [])
            }
            #expect(!bill.permit.update(.init()))
        }
    }

    @Test func aRetryDoesNotSendTextAfterTheCloudIsSwitchedOff() async throws {
        try await Simulation.run { simulation in
            let bill = Bill()
            let cloud = MeteredCleanup(
                base: FakeCleanupProvider(simulation, id: "cerebras", location: .cloud, replies: [.text("SENT")]),
                host: .cerebras, meter: bill.meter())
            let reprocessor = Reprocessor(
                speech: FakeSpeechProvider(simulation, id: "local", reply: .text("um hello there")),
                cleanup: {
                    // The moment between choosing the model and calling it.
                    _ = bill.permit.update(.init())
                    return cloud
                }, pipeline: FakeTextPipeline())
            let output = try await reprocessor.run(AudioChunk([0.1]), context: TextContext())
            #expect(output.text == "hello there")
            #expect(output.source == .fallback)
            #expect(bill.count == 0)
        }
    }

    @Test func theCloudIsToldOnlyOfDictionaryWordsThatWereNearlySaid() async throws {
        try await Simulation.run { simulation in
            let base = FakeCleanupProvider(simulation, id: "cerebras", location: .cloud, replies: [.text("ok")])
            let provider = MeteredCleanup(base: base, host: .cerebras, meter: Bill().meter())
            _ = try? await provider.clean(CleanupRequest(
                transcript: "can we move the meeting in paramatta", vocabulary: ["Ketamine", "Parramatta", "Lithium"],
                deadline: simulation.now + .seconds(1)))
            #expect(await base.requests.map(\.vocabulary) == [["Parramatta"]])
        }
    }

    @Test func repeatedFailuresPauseACloudModel() async throws {
        try await Simulation.run { simulation in
            let base = FakeCleanupProvider(
                simulation, id: "cerebras", location: .cloud, replies: [.failure(.connectionLost)])
            let provider = MeteredCleanup(base: base, host: .cerebras, meter: Bill().meter())
            let request = CleanupRequest(transcript: "hello there", deadline: simulation.now + .seconds(1))
            for _ in 0..<3 { _ = try? await provider.clean(request) }
            guard case .unavailable = await provider.health() else {
                Issue.record("Three failures should pause the provider")
                return
            }
        }
    }

    @Test func aMonthOfCleanupCostsWhatTheDesignSays() {
        // 5,000 words a day in dictations of 40 words, with about 1,000 tokens of instructions each.
        let one = CloudPrices.cleanup(host: .cerebras, promptCharacters: 4_200, replyCharacters: 220)
        #expect((6...8).contains(one * 125 * 30))
    }

    @Test func thePromptIsSentAsMessages() {
        let request = CleanupRequest(transcript: "hello", deadline: .now)
        let messages = cleanupMessages(for: request)
        #expect(messages.first?.role == .system)
        #expect(messages.last?.role == .user)
        #expect(messages.last?.content.contains("hello") == true)
    }
}

@Suite struct SharedModelTests {
    /// Counts unloads and otherwise does as little as possible.
    private final class Model: SpeechProvider, CleanupProvider {
        private struct Session: SpeechSession {
            func append(_ chunk: AudioChunk) async throws {}
            func partial() async -> String { "" }
            func finish(by deadline: ContinuousClock.Instant) async throws -> String { "hi" }
            func cancel() async {}
        }

        let id = "model"
        let location = ProviderLocation.inApp
        let unloads = Mutex(0)
        var unloadCount: Int { unloads.withLock { $0 } }

        func health() async -> ProviderHealth { .ready }
        func prepare() async throws {}
        func unload() async { unloads.withLock { $0 += 1 } }
        func start(vocabulary: [String]) async throws -> any SpeechSession { Session() }
        func clean(_ request: CleanupRequest) async throws -> CleanupResult { throw ProviderError.timedOut }
    }

    @Test func aModelInUseIsUnloadedWhenTheLastUserFinishes() async throws {
        let model = Model()
        let shared = SharedSpeech(model)
        let first = try await shared.start(vocabulary: [])
        let second = try await shared.start(vocabulary: [])
        await shared.unload()
        #expect(model.unloadCount == 0)
        _ = try await first.finish(by: .now)
        // Cancelling something already finished must not count twice.
        await first.cancel()
        #expect(model.unloadCount == 0)
        await second.cancel()
        await shared.unload()
        // The one that was waiting, and the one just asked for.
        #expect(model.unloadCount == 2)
    }

    @Test func failedWorkAlsoLetsGo() async {
        let model = Model()
        let shared = SharedCleanup(model)
        _ = try? await shared.clean(CleanupRequest(transcript: "x", deadline: .now))
        await shared.unload()
        #expect(model.unloadCount == 1)
        #expect(shared.location == .inApp)
    }
}
