@testable import ChatterBox
import ChatterBoxCloud
import ChatterBoxCore
import ChatterBoxMac
import ChatterBoxStore
import ChatterBoxTestKit
import Foundation
import Testing

@Suite struct OnboardingFlowTests {
    private func finished() -> OnboardingFacts {
        OnboardingFacts(
            microphone: .granted, systemControl: .full, inputMonitoring: .notAsked, isHearingKeys: true, hotkey: .fn,
            globeKey: .action(.doNothing), speech: .ready, hasSettledCleanup: true, hasPractised: true, hasTypedInRealApp: true)
    }

    @Test func stepsComeInOrderAndResume() {
        var facts = OnboardingFacts()
        func current() -> OnboardingStep? { OnboardingFlow(facts: facts).current }
        #expect(current() == .microphone)
        facts.microphone = .granted
        #expect(current() == .systemControl)
        // Choosing single apps is not enough, and has to be noticed.
        facts.systemControl = .chosenAppsOnly
        #expect(current() == .systemControl)
        facts.systemControl = .full
        #expect(current() == .globeKey)
        facts.keepsGlobeKey = true
        #expect(current() == .speechModel)
        facts.speech = .preparing
        #expect(current() == .speechModel)
        facts.speech = .ready
        #expect(current() == .cleanupModel)
        facts.hasSettledCleanup = true
        #expect(current() == .practice)
        facts.hasPractised = true
        #expect(current() == .realApp)
        facts.hasTypedInRealApp = true
        #expect(current() == nil)
    }

    @Test func aPermissionTakenAwayReopensItsStep() {
        var facts = finished()
        #expect(OnboardingFlow(facts: facts).isComplete)
        facts.systemControl = .none
        #expect(OnboardingFlow(facts: facts).current == .systemControl)
        #expect(!OnboardingFlow(facts: facts).canDictate)
    }

    @Test func rightOptionNeedsNoGlobeKeyStep() {
        var facts = finished()
        facts.hotkey = .rightOption
        facts.globeKey = .action(.showEmoji)
        #expect(!OnboardingFlow(facts: facts).steps.contains(.globeKey))
        #expect(OnboardingFlow(facts: facts).isComplete)
    }

    @Test func aDeafListenerSuggestsARelaunch() {
        var facts = finished()
        #expect(!OnboardingFlow(facts: facts).mayNeedRelaunch)
        facts.isHearingKeys = false
        #expect(OnboardingFlow(facts: facts).mayNeedRelaunch)
        #expect(OnboardingFlow(facts: facts).offersRelaunch(at: nil))
        // An old permission that macOS refuses for a new build looks like no permission at all.
        facts.systemControl = .none
        #expect(OnboardingFlow(facts: facts).offersRelaunch(at: .systemControl))
    }

    @Test func aLaterLaunchDoesNotReopenSetUpWhileLoading() {
        var facts = finished()
        facts.speech = .preparing
        #expect(OnboardingFlow(facts: facts).isComplete)
        facts.speech = .failed
        #expect(OnboardingFlow(facts: facts).current == .speechModel)
    }
}

@Suite struct StatusTextTests {
    private func condition(_ change: (inout OnboardingFacts) -> Void = { _ in }, pill: PillState = .resting,
                           isPaused: Bool = false) -> StatusText.Condition {
        var facts = OnboardingFacts(microphone: .granted, systemControl: .full, isHearingKeys: true, speech: .ready)
        change(&facts)
        return StatusText.condition(
            pill: pill, isPaused: isPaused, hasStarted: true, historyIsOpen: true, flow: OnboardingFlow(facts: facts))
    }

    @Test func missingPermissionsComeBeforeReady() {
        #expect(condition() == .ready)
        #expect(condition(isPaused: true) == .paused)
        #expect(condition({ $0.microphone = .denied }) == .needs(.microphone))
        #expect(condition({ $0.systemControl = .chosenAppsOnly }) == .limitedControl)
        #expect(condition({ $0.speech = .missing }) == .needs(.speechModel))
        #expect(condition({ $0.speech = .preparing }) == .preparingSpeech)
        #expect(condition({ $0.speech = .failed }) == .speechFailed)
        #expect(condition({ $0.isHearingKeys = false }) == .notHearingKeys)
        #expect(condition(pill: .listening(level: 0)) == .listening)
    }

    @Test func privacyIsStatedTruthfully() {
        var inputs = ProviderPlan.Inputs()
        inputs.installedSpeech = ["parakeet-ultra"]
        inputs.savedKeys = [.deepgram]
        inputs.spend = .ok
        inputs.settings.cloudSpeechEnabled = true
        #expect(StatusText.privacy(inputs.settings, plan: ProviderPlan(inputs)) == "Nothing leaves this Mac")
        inputs.settings.nothingLeavesThisMac = false
        #expect(StatusText.privacy(inputs.settings, plan: ProviderPlan(inputs)) == "Your voice is sent to Deepgram")
    }
}

@Suite struct SpendingAndDamageTextTests {
    @Test func unknownSpendingIsSaidOnlyWhenTheCloudIsWanted() {
        var settings = AppSettings()
        #expect(StatusText.spending(nil, settings: settings) == nil)
        settings.nothingLeavesThisMac = false
        settings.cloudSpeechEnabled = true
        #expect(StatusText.spending(nil, settings: settings) != nil)
    }

    @Test func damageIsMentionedOnlyWhenThereIsSome() {
        #expect(StatusText.skipped(0) == nil)
        #expect(StatusText.skipped(1)?.hasPrefix("One") == true)
        #expect(StatusText.skipped(3)?.hasPrefix("3") == true)
    }
}

@Suite struct PreferencesTests {
    @Test func oneBadValueDoesNotLoseTheRest() throws {
        let data = Data(#"{"playsSounds":false,"pillDock":"ceiling","localCleanup":{"installed":{"_0":"tidy"}}}"#.utf8)
        let read = try JSONDecoder().decode(AppPreferences.self, from: data)
        #expect(!read.playsSounds)
        #expect(read.pillDock == .bottom)
        #expect(read.localCleanup == .installed("tidy"))
        #expect(try JSONDecoder().decode(AppPreferences.self, from: JSONEncoder().encode(read)) == read)
    }
}

@Suite struct ModelListTests {
    @Test func onlyModelsThatCanRunAreOffered() throws {
        let file = try #require(CatalogueFile.locate())
        let list = ModelList(try ModelCatalogue.load(from: file))
        #expect(Set(list.items.map(\.id)) == ModelList.runnable)
        #expect(list.items.allSatisfy { $0.bytes > 1_000_000 && $0.source != nil && $0.credit != nil })
    }

    @Test func theSpeechEngineFindsTheInstalledFolder() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? files.removeItem(at: root) }
        let engines = root.appendingPathComponent("Engines")
        for name in ["first", "second"] {
            let installed = root.appendingPathComponent("\(name)/parakeet-ultra")
            try files.createDirectory(at: installed, withIntermediateDirectories: true)
            try Data(name.utf8).write(to: installed.appendingPathComponent("config.json"))
            // Twice, because it runs at every launch.
            _ = try SpeechModelFolder.linked(to: installed, under: engines)
            let folder = try SpeechModelFolder.linked(to: installed, under: engines)
            #expect(folder.lastPathComponent == SpeechModelFolder.expectedName)
            #expect(try Data(contentsOf: folder.appendingPathComponent("config.json")) == Data(name.utf8))
        }
    }
}

@Suite struct ReprocessorTests {
    private func run(_ cleanup: FakeCleanupProvider.Reply?, heard: String = "um hello there") async throws
        -> Reprocessor.Output {
        try await Simulation.run { simulation in
            let reprocessor = Reprocessor(
                speech: FakeSpeechProvider(simulation, id: "local", reply: .text(heard)),
                cleanup: { cleanup.map { FakeCleanupProvider(simulation, id: "tidy", replies: [$0]) } },
                pipeline: FakeTextPipeline())
            return try await reprocessor.run(AudioChunk([Float](repeating: 0.1, count: 40_000)), context: TextContext())
        }
    }

    @Test func savedSoundBecomesTidyText() async throws {
        let output = try await run(.text("Hello there."))
        #expect(output.raw == "um hello there")
        #expect(output.text == "Hello there.")
        #expect(output.source == .cleanup)
    }

    @Test func aRejectedRewriteKeepsTheRules() async throws {
        let output = try await run(.text("WRONG"))
        #expect(output.text == "hello there")
        #expect(output.source == .fallback)
        #expect(try await run(nil).source == .rules)
    }

    @Test func silenceIsReported() async throws {
        await #expect(throws: Reprocessor.Failure.nothingHeard) { _ = try await run(nil, heard: "") }
    }
}

@Suite struct SpeechLoadingTests {
    @Test func onlyTheNewestLoadDecides() {
        var loading = SpeechLoading()
        #expect(loading.readiness == .missing)
        let first = loading.begin()
        #expect(loading.readiness == .preparing)
        let second = loading.begin()
        loading.end(first, error: ProviderError.notReady("old"))
        #expect(loading.readiness == .preparing)
        loading.end(second, error: nil)
        #expect(loading.readiness == .ready)
    }

    @Test func aStoppedLoadIsNotAFailure() {
        var loading = SpeechLoading()
        loading.end(loading.begin(), error: ProviderError.cancelled)
        #expect(loading.readiness == .preparing)
        loading.end(loading.begin(), error: ProviderError.notReady("damaged"))
        #expect(loading.readiness == .failed)
        _ = loading.begin()
        #expect(loading.readiness == .preparing)
        loading.forget()
        #expect(loading.readiness == .missing)
    }
}

@Suite struct SmallPartsTests {
    @Test func thePracticeSentenceSuitsTheRules() {
        let text = StandardTextPipeline().applyRules(PracticeSentence.words(hasModel: false), context: TextContext())
        #expect(!text.contains("two") && !text.contains("actually") && !text.lowercased().contains("um"))
        #expect(text.contains("three") || text.contains("3"))
    }

    @Test func recordingsCanBeKeptOrNot() {
        var settings = AppSettings()
        #expect(settings.audioDays == 14)
        settings.audioDays = 0
        #expect(settings.audioRetention == .never)
        #expect(settings.audioDays == 0)
    }

    @Test func aToneIsAValidSoundFile() {
        let wav = Tone.wav([(440, 0.1)])
        #expect(wav.count == 44 + 4_410 * 2)
        #expect(wav.prefix(4) == Data("RIFF".utf8))
    }

    @Test func dictionaryPhrasesAreSplitAtCommas() async throws {
        let pipeline = LivePipeline()
        pipeline.update(dictionary: [DictionaryEntry(term: "Siobhan", soundsLike: ["shivon", "chivorn"])])
        #expect(pipeline.applyRules("ask shivon", context: TextContext()).contains("Siobhan"))
    }

    @Test func historyThatIsNotOpenDoesNotHideAnInsertion() async {
        let store = LiveStore()
        let id = UUID()
        try? await store.begin(id: id, startedAt: .now, target: FakeTextInserter.mail)
        try? await store.saveOutcome(id: id, .inserted)
        var saved = store.saved.makeAsyncIterator()
        #expect(await saved.next() == .init(bundleID: FakeTextInserter.mail.bundleID, outcome: .inserted, wasWritten: false))
    }
}
