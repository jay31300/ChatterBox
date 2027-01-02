import MockingJayMac

/// First-run steps, in the order they are shown.
enum OnboardingStep: Int, CaseIterable, Sendable, Identifiable {
    case microphone, systemControl, inputMonitoring, globeKey, speechModel, cleanupModel, practice, realApp

    var id: Int { rawValue }
}

/// Everything set-up depends on. Nearly all of it is read live from the Mac rather than remembered,
/// so set-up carries on in the right place after a relaunch and notices when something is taken away.
struct OnboardingFacts: Equatable, Sendable {
    var microphone = PermissionGrant.notAsked
    var systemControl = SystemControlState.none
    var inputMonitoring = PermissionGrant.notAsked
    /// Whether the key listener is really receiving events.
    var isHearingKeys = false
    var hotkey = DictationKey.fn
    var globeKey = GlobeKeySetting.Reading.systemDefault
    var keepsGlobeKey = false
    var speech = SpeechReadiness.missing
    /// A model is tidying, or the user has chosen to do without one.
    var hasSettledCleanup = false
    var hasPractised = false
    var hasTypedInRealApp = false
}

struct OnboardingFlow: Equatable, Sendable {
    var facts: OnboardingFacts

    /// Steps that do not apply on this Mac are left out rather than shown as done.
    var steps: [OnboardingStep] {
        OnboardingStep.allCases.filter { $0 != .globeKey || facts.hotkey == .fn }
    }

    func isDone(_ step: OnboardingStep) -> Bool {
        switch step {
        case .microphone: facts.microphone == .granted
        case .systemControl: facts.systemControl == .full
        // Full system control already covers hearing the key, so most people are never asked twice.
        case .inputMonitoring: facts.inputMonitoring == .granted || facts.systemControl == .full
        case .globeKey: facts.globeKey == .action(.doNothing) || facts.keepsGlobeKey
        // Every launch loads the model again. Once somebody has dictated, that is no reason to reopen set-up.
        case .speechModel: facts.speech == .ready || (facts.speech == .preparing && facts.hasPractised)
        case .cleanupModel: facts.hasSettledCleanup
        case .practice: facts.hasPractised
        case .realApp: facts.hasTypedInRealApp
        }
    }

    var current: OnboardingStep? { steps.first { !isDone($0) } }
    var isComplete: Bool { current == nil }

    /// What dictation itself cannot do without. The rest of set-up is teaching.
    var canDictate: Bool {
        isDone(.microphone) && facts.systemControl == .full && isDone(.speechModel)
    }

    /// macOS sometimes only applies a new permission to a fresh copy of the app.
    var mayNeedRelaunch: Bool { isDone(.systemControl) && isDone(.inputMonitoring) && !facts.isHearingKeys }

    /// A new build can look allowed in System Settings while macOS still refuses it, so the way out is
    /// offered whenever no keys arrive, whatever the permissions say.
    func offersRelaunch(at step: OnboardingStep?) -> Bool { !facts.isHearingKeys && step != .microphone }
}
