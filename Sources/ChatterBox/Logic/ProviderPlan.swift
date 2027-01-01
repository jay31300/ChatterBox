import ChatterBoxCloud
import ChatterBoxCore
import ChatterBoxStore

enum CleanupChoice: Hashable, Sendable {
    case installed(String)
    case ollama(model: String)
    case cloud(CloudCleanupHost)

    var leavesMac: Bool {
        if case .cloud = self { return true }
        return false
    }
}

/// Which models should run, worked out from settings alone. Nothing is created here.
struct ProviderPlan: Equatable, Sendable {
    struct Inputs: Equatable, Sendable {
        var settings = AppSettings()
        var preferences = AppPreferences()
        /// Installed models that this build knows how to run.
        var installedSpeech: [String] = []
        var installedCleanup: [String] = []
        var savedKeys: Set<KeyService> = []
        /// Nil while this month's spending is not known, which counts as over the limit.
        var spend: SpendStatus.Level?
    }

    var localSpeech: String?
    var usesCloudSpeech = false
    /// Nil means plain rules.
    var cleanup: CleanupChoice?
    var alternates: [CleanupChoice] = []

    var canListen: Bool { localSpeech != nil || usesCloudSpeech }
    var usesCloudCleanup: Bool { cleanup?.leavesMac == true }

    init(_ inputs: Inputs) {
        let settings = inputs.settings
        // Over the monthly limit the cloud is treated exactly as if it were switched off.
        let affordable = inputs.spend == .ok || inputs.spend == .warn

        localSpeech = inputs.installedSpeech.first
        usesCloudSpeech = settings.allowsCloudSpeech && affordable && inputs.savedKeys.contains(.deepgram)

        guard settings.cleanupLevel != .none else { return }
        let local = Self.local(inputs)
        var order = [local].compactMap { $0 }
        if settings.allowsCloudCleanup, affordable {
            let preferred = inputs.preferences.cloudCleanupHost
            let hosts = [preferred] + CloudCleanupHost.allCases.filter { $0 != preferred }
            order = hosts.filter { inputs.savedKeys.contains($0.service) }.map(CleanupChoice.cloud) + order
        }
        cleanup = order.first
        // The app never moves from local to cloud by itself, so a local choice has no alternate.
        alternates = cleanup?.leavesMac == true ? Array(order.dropFirst()) : []
    }

    private static func local(_ inputs: Inputs) -> CleanupChoice? {
        switch inputs.preferences.localCleanup {
        case .rulesOnly: return nil
        case .ollama: return .ollama(model: inputs.preferences.ollamaModel)
        case .automatic: return inputs.installedCleanup.first.map(CleanupChoice.installed)
        case .installed(let id):
            // A model that was removed falls back to whatever is left.
            return (inputs.installedCleanup.contains(id) ? id : inputs.installedCleanup.first)
                .map(CleanupChoice.installed)
        }
    }
}

extension CloudCleanupHost {
    var service: KeyService { self == .cerebras ? .cerebras : .groq }
    var name: String { self == .cerebras ? "Cerebras" : "Groq" }
}

extension DictationSettings {
    /// What the session is told. The cloud switches follow the plan, so the session's own privacy
    /// check also refuses a cloud provider that the plan left out.
    init(_ settings: AppSettings, plan: ProviderPlan, vocabulary: [String]) {
        self.init(
            nothingLeavesThisMac: settings.nothingLeavesThisMac,
            cloudSpeechEnabled: plan.usesCloudSpeech, cloudCleanupEnabled: plan.usesCloudCleanup,
            cleanupLevel: settings.cleanupLevel, vocabulary: vocabulary)
    }
}
