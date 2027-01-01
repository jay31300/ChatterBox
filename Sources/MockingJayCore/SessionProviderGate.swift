/// The models the user has chosen. `DictationController` can only reach them through `ProviderGate`.
public struct ProviderChoices: Sendable {
    public var localSpeech: (any SpeechProvider)?
    public var cloudSpeech: (any SpeechProvider)?
    public var cleanup: (any CleanupProvider)?
    /// In order of preference. At most one is used in a dictation.
    public var cleanupAlternates: [any CleanupProvider]

    public init(localSpeech: (any SpeechProvider)? = nil, cloudSpeech: (any SpeechProvider)? = nil,
                cleanup: (any CleanupProvider)? = nil, cleanupAlternates: [any CleanupProvider] = []) {
        self.localSpeech = localSpeech
        self.cloudSpeech = cloudSpeech
        self.cleanup = cleanup
        self.cleanupAlternates = cleanupAlternates
    }
}

/// The one place that enforces "Nothing leaves this Mac" and the two cloud switches.
///
/// It decides by `ProviderLocation`, not by which slot a provider sits in, so a provider put in the
/// wrong slot still cannot send anything. Nothing here ever adds a cloud provider to replace a local one.
struct ProviderGate: Sendable {
    private var choices: ProviderChoices
    var settings: DictationSettings

    struct Permitted: Sendable {
        var localSpeech: (any SpeechProvider)?
        var cloudSpeech: (any SpeechProvider)?
        var cleanup: (any CleanupProvider)?
        var cleanupAlternates: [any CleanupProvider]
    }

    init(choices: ProviderChoices, settings: DictationSettings) {
        self.choices = choices
        self.settings = settings
    }

    mutating func replace(_ choices: ProviderChoices) { self.choices = choices }

    var permitted: Permitted {
        let speech = { (provider: any ModelProvider) in
            allows(provider.location, cloudSwitch: settings.cloudSpeechEnabled)
        }
        let cleanup = { (provider: any ModelProvider) in
            allows(provider.location, cloudSwitch: settings.cloudCleanupEnabled)
        }
        var result = Permitted(
            localSpeech: choices.localSpeech.flatMap { $0.location.leavesMac ? nil : $0 },
            cloudSpeech: choices.cloudSpeech.flatMap { speech($0) ? $0 : nil },
            cleanup: nil, cleanupAlternates: [])
        guard settings.cleanupLevel != .none else { return result }

        var cleaners = ([choices.cleanup].compactMap { $0 } + choices.cleanupAlternates).filter(cleanup)
        guard !cleaners.isEmpty, choices.cleanup != nil else { return result }
        let first = cleaners.removeFirst()
        result.cleanup = first
        // A local provider has no alternate, so a slow one can never lead to a cloud request.
        result.cleanupAlternates = first.location.leavesMac ? cleaners : []
        return result
    }

    private func allows(_ location: ProviderLocation, cloudSwitch: Bool) -> Bool {
        !location.leavesMac || (cloudSwitch && !settings.nothingLeavesThisMac)
    }
}
