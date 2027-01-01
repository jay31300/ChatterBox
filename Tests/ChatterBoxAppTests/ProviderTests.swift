@testable import ChatterBox
import ChatterBoxCloud
import ChatterBoxCore
import ChatterBoxStore
import ChatterBoxTestKit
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
    local: LocalCleanupChoice = .automatic, installed: [String] = ["tidy"], spend: SpendStatus.Level = .ok,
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

    @Test func aRemovedModelIsLetGo() {
        let workshop = Workshop()
        var registry = ProviderRegistry(builders: workshop.builders)
        _ = registry.adopt(ProviderPlan(inputs()))
        #expect(registry.adopt(ProviderPlan(inputs(installed: []))).count == 1)
        #expect(registry.localProviders.count == 1)
        #expect(registry.choices.cleanup == nil)
    }
}

@Suite struct MeteredProviderTests {
    private final class Bill: Sendable {
        private let entries = Mutex<[Double]>([])
        var total: Double { entries.withLock { $0.reduce(0, +) } }
        var count: Int { entries.withLock { $0.count } }
        func meter() -> CloudMeter {
            CloudMeter(health: ProviderHealthTracker()) { amount, _ in self.entries.withLock { $0.append(amount) } }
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
