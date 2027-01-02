import MockingJayCloud
import MockingJayCore
import MockingJayMac
import MockingJayModels
import MockingJayStore
import Foundation
import Observation

enum AppWindow: String, CaseIterable {
    case setUp, settings, history, recovery
}

enum StoreProblem: Equatable {
    /// The history is there but its key is not, or does not fit.
    case cannotUnlock
    case newerVersion
    /// Keychain or the disk refused. Trying again may work.
    case unavailable
}

/// The app's state, and the one place where settings, models and dictations meet.
///
/// Work is split by subject across the `AppModel+` files. Properties are readable by every window,
/// and changed only from those files.
@MainActor @Observable
final class AppModel {
    var pill = PillState.resting
    var isPaused = false
    var hasStarted = false
    var flow = OnboardingFlow(facts: OnboardingFacts())
    /// Dictation keys that have arrived since launch, which is the proof set-up asks for.
    var heardKeys: Set<DictationKey> = []
    var canSwap = false

    var plan = ProviderPlan(ProviderPlan.Inputs())
    var modelStates: [String: ModelState] = [:]
    var savedKeys: Set<KeyService> = []
    var spend: SpendStatus?
    var speechLoading = SpeechLoading()

    var storeProblem: StoreProblem?
    var historyFailed = false
    var recent: [DictationRecord] = []
    var terms: [DictionaryTerm] = []
    var unfinished: [DictationRecord] = []
    /// Damaged dictations the store had to leave out of its lists.
    var skippedRows = 0
    /// Goes up whenever history changes, so an open history window knows to read it again.
    var historyVersion = 0
    /// Corrected words waiting for a yes or no. The first is on the pill when `isAsking`.
    var suggestions: [LearnedWord] = []
    var isAsking = false
    /// One sentence for the settings window, such as a change that could not be saved.
    var notice: String?

    var savedSettings = AppSettings()
    var savedPreferences = AppPreferences.load()

    @ObservationIgnored let services: AppServices
    @ObservationIgnored var registry: ProviderRegistry
    @ObservationIgnored var openWindow: @MainActor (AppWindow) -> Void = { _ in }
    /// Missing when running outside an app bundle.
    @ObservationIgnored var updater: Updater?
    @ObservationIgnored var hotKeys: HotKeys?
    @ObservationIgnored let sounds = Sounds()
    @ObservationIgnored let notices = NoticeCentre()
    @ObservationIgnored var clickMonitor: Any?
    @ObservationIgnored var swap = SwapTracker()
    @ObservationIgnored var shown = PillDisplay.hidden
    /// Shown instead of the session's state until that next changes.
    @ObservationIgnored var standIn: PillDisplay?
    @ObservationIgnored var asking: Task<Void, Never>?
    /// Answered or ignored since MockingJay opened, so that one correction never asks twice.
    @ObservationIgnored var asked: Set<LearnedWord> = []
    /// Whether there is text to paste again, even when history is not being kept.
    @ObservationIgnored var sessionHasResult = false
    @ObservationIgnored var applying: Task<Void, Never>?
    /// Recordings being put through again, so that they can be stopped.
    @ObservationIgnored var retries: [UUID: Retry] = [:]
    @ObservationIgnored var writing: Task<Void, Never>?
    @ObservationIgnored var pressure = MemoryPressure.normal
    @ObservationIgnored var pressureSource: (any DispatchSourceMemoryPressure)?

    init(services: AppServices) {
        self.services = services
        registry = ProviderRegistry(builders: services.makeBuilders())
        services.panel.dock = savedPreferences.pillDock
        services.corrections.isOn = savedPreferences.suggestsWords
    }

    /// Changing either of these takes effect at once.
    var settings: AppSettings {
        get { savedSettings }
        set {
            guard newValue != savedSettings else { return }
            // A download the user starts afterwards, by clicking, is a new decision and is allowed.
            if newValue.nothingLeavesThisMac, !savedSettings.nothingLeavesThisMac { cancelDownloads() }
            savedSettings = newValue
            replan()
            save { try await $0.saveSettings(newValue) }
            Task { await services.driver.update(hotkey: hotkey, settings: GestureSettings(mode: newValue.hotkeyMode.gesture)) }
            refreshFacts()
        }
    }

    var preferences: AppPreferences {
        get { savedPreferences }
        set {
            let old = savedPreferences
            guard newValue != old else { return }
            savedPreferences = newValue
            newValue.save()
            services.panel.dock = newValue.pillDock
            if newValue.suggestsWords != old.suggestsWords { setSuggesting(newValue.suggestsWords) }
            if newValue.microphoneUID != old.microphoneUID {
                Task { await services.microphone.setPreferredDevice(uid: newValue.microphoneUID) }
            }
            replan()
            refreshFacts()
            refreshPill()
        }
    }

    /// Deepgram needs no preparing, so a slow or broken local model does not hold anybody up.
    var speechReadiness: SpeechReadiness { plan.usesCloudSpeech ? .ready : speechLoading.readiness }

    var hotkey: DictationKey { settings.hotkey.key }

    var condition: StatusText.Condition {
        StatusText.condition(pill: pill, isPaused: isPaused, hasStarted: hasStarted,
                             historyIsOpen: storeProblem == nil && !historyFailed, flow: flow)
    }

    var statusSentence: String { StatusText.sentence(condition, key: hotkey, mode: settings.hotkeyMode) }

    // MARK: Start and stop

    func start() async {
        followSession()
        services.followKeys()
        setUpHotKeys()
        followCorrections()
        watchMac()
        refreshPill()
        await followModels()
        await refreshModels()
        await openHistory()
        await services.driver.update(hotkey: hotkey, settings: GestureSettings(mode: settings.hotkeyMode.gesture))
        if let uid = preferences.microphoneUID { await services.microphone.setPreferredDevice(uid: uid) }
        if Permissions.microphone() == .granted { await services.microphone.prepare() }
        services.context.startPreparingApps()
        // Last, so that nothing can be recorded before crashed dictations have been looked for.
        services.listener.start()
        refreshFacts()
        hasStarted = true
        keepTidy()
    }

    func shutDown() async {
        await services.driver.setGate(.paused)
        for _ in 0..<60 where !pill.isIdle { try? await Task.sleep(for: .milliseconds(50)) }
        services.listener.stop()
        hotKeys?.unregisterAll()
        services.context.stopPreparingApps()
        services.corrections.stop()
        services.panel.close()
        await writing?.value
        // Not waiting for a slow app to read the clipboard, because this process may be ended meanwhile.
        services.inserter.settleNow()
        // The clean-up engine must be taken down in an orderly way, or it crashes as the app ends.
        for model in registry.inMemory { await model.unloadNow() }
    }

    func setPaused(_ paused: Bool) {
        isPaused = paused
        updateGate()
    }

    func updateGate() {
        let gate: GestureDriver.Gate = isPaused ? .paused : plan.canListen ? .open : .needsSpeechModel
        Task { await services.driver.setGate(gate) }
    }

    // MARK: Set-up

    func refreshFacts() {
        let old = flow.facts
        var facts = old
        facts.microphone = Permissions.microphone()
        facts.systemControl = Permissions.systemControl()
        facts.inputMonitoring = Permissions.inputMonitoring()
        facts.hotkey = hotkey
        facts.globeKey = GlobeKeySetting().read()
        facts.keepsGlobeKey = preferences.keepsGlobeKey
        facts.speech = speechReadiness
        facts.hasSettledCleanup = plan.cleanup != nil || settings.cleanupLevel == .none
            || preferences.localCleanup == .rulesOnly || preferences.skipsCleanupModel
        facts.hasPractised = preferences.hasPractised
        facts.hasTypedInRealApp = preferences.hasTypedInRealApp
        guard facts != old else { return }
        flow.facts = facts
        if facts.microphone == .granted, old.microphone != .granted {
            Task { await services.microphone.prepare() }
        }
        if facts.systemControl != old.systemControl || facts.inputMonitoring != old.inputMonitoring {
            services.listener.restart()
        }
    }

    // MARK: Writing

    /// Writes happen one after another, so a later change can never be overtaken by an earlier one.
    func save(_ work: @escaping @Sendable (HistoryStore) async throws -> Void) {
        let previous = writing
        let store = services.store
        writing = Task {
            await previous?.value
            do {
                try await work(store.current())
            } catch {
                notice = "That change could not be saved, so it will last only until MockingJay quits."
            }
        }
    }
}
