import MockingJayCloud
import MockingJayCore
import MockingJayMac
import MockingJayStore

/// The plain sentences in the menu and settings that say what is running and where.
enum StatusText {
    enum Condition: Equatable, Sendable {
        case starting, listening, working, paused, ready
        case needs(OnboardingStep)
        /// "Choose Apps" in System Settings, which looks granted but drops the key and the paste.
        case limitedControl
        /// The permission is there but no key presses arrive.
        case notHearingKeys
        case historyUnavailable
        case preparingSpeech, speechFailed

        var needsAttention: Bool {
            switch self {
            case .needs, .limitedControl, .notHearingKeys, .historyUnavailable, .speechFailed: true
            default: false
            }
        }
    }

    static func condition(
        pill: PillState, isPaused: Bool, hasStarted: Bool, historyIsOpen: Bool, flow: OnboardingFlow
    ) -> Condition {
        if pill.isRecording { return .listening }
        if pill == .working { return .working }
        guard hasStarted else { return .starting }
        if flow.isDone(.microphone), flow.facts.systemControl == .chosenAppsOnly { return .limitedControl }
        for step in [OnboardingStep.microphone, .systemControl] where !flow.isDone(step) { return .needs(step) }
        switch flow.facts.speech {
        case .missing: return .needs(.speechModel)
        case .failed: return .speechFailed
        case .preparing where !isPaused: return .preparingSpeech
        case .preparing, .ready: break
        }
        if !flow.facts.isHearingKeys { return .notHearingKeys }
        if !historyIsOpen { return .historyUnavailable }
        return isPaused ? .paused : .ready
    }

    static func sentence(_ condition: Condition, key: DictationKey, mode: HotkeyMode) -> String {
        switch condition {
        case .starting: "Starting"
        case .listening: "Listening"
        case .working: "Working"
        case .paused: "Paused"
        case .ready: mode == .hold ? "Ready. Hold \(key.name) and speak" : "Ready. Press \(key.name) and speak"
        case .needs(.microphone): "Needs permission to use the microphone"
        case .needs(.systemControl): "Needs permission to type into other apps"
        case .needs(.speechModel): "Needs its speech model"
        case .needs: "Set-up is not finished"
        case .preparingSpeech: "Getting the speech model ready"
        case .speechFailed: "The speech model could not be loaded"
        case .limitedControl: "macOS allows only chosen apps, so dictation cannot work"
        case .notHearingKeys: "Cannot hear the \(key.name) key"
        case .historyUnavailable: "Working, but history cannot be saved"
        }
    }

    static func speech(_ plan: ProviderPlan) -> String {
        if plan.usesCloudSpeech {
            return plan.localSpeech == nil ? "Speech: Deepgram, in the cloud"
                : "Speech: Deepgram in the cloud, with this Mac as back-up"
        }
        return plan.localSpeech == nil ? "Speech: no model yet" : "Speech: on this Mac"
    }

    static func cleanup(_ plan: ProviderPlan, level: CleanupLevel) -> String {
        switch plan.cleanup {
        case nil: level == .none ? "Tidying: off" : "Tidying: simple rules, on this Mac"
        case .installed(let id): "Tidying: \(ModelNames.name(id)), on this Mac"
        case .ollama: "Tidying: Ollama, on this Mac"
        case .cloud(let host): "Tidying: \(host.name), in the cloud"
        }
    }

    static func privacy(_ settings: AppSettings, plan: ProviderPlan) -> String {
        if settings.nothingLeavesThisMac { return "Nothing leaves this Mac" }
        switch (plan.usesCloudSpeech, plan.usesCloudCleanup) {
        case (false, false): return "Everything is running on this Mac"
        case (true, false): return "Your voice is sent to Deepgram"
        case (false, true): return "Your words are sent out for tidying"
        case (true, true): return "Your voice and words are sent to the cloud"
        }
    }

    static func skipped(_ count: Int) -> String? {
        switch count {
        case ...0: nil
        case 1: "One item is damaged and cannot be shown. The rest are fine."
        default: "\(count) items are damaged and cannot be shown. The rest are fine."
        }
    }

    static func spending(_ status: SpendStatus?, settings: AppSettings) -> String? {
        switch status?.level {
        case .ok: nil
        case nil:
            settings.allowsCloudSpeech || settings.allowsCloudCleanup
                ? "This month’s cloud use cannot be read, so only this Mac is being used" : nil
        case .warn: "Cloud use has passed A$\(Int(SpendStatus.warnAtAUD)) this month"
        case .stop: "Cloud use reached A$\(Int(SpendStatus.stopAtAUD)) this month, so this Mac has taken over"
        }
    }
}

extension DictationKey {
    var name: String { self == .fn ? "Fn" : "Right Option" }
}

extension DictationHotkey {
    var key: DictationKey { self == .fn ? .fn : .rightOption }
}

extension HotkeyMode {
    var gesture: GestureMode { self == .hold ? .hold : .toggle }
}

enum ModelNames {
    private static let names = [
        "parakeet-ultra": "Parakeet Ultra",
        "spokenly-cleanup-1-q8_0": "Spokenly Cleanup 1",
        "gemma-4-e2b-qat-q4_k_xl": "Gemma 4 E2B",
        "deepgram-nova-3-en-au": "Deepgram Nova-3",
        "ollama-gemma4-e2b": "Ollama",
        "cerebras-qwen-3.8-27b": "Cerebras (Qwen 3.8)",
        "groq-qwen-3.8-27b": "Groq (Qwen 3.8)",
    ]

    static func name(_ id: String) -> String { names[id] ?? id }
}
