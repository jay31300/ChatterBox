import ChatterBoxCore

/// How to make each kind of provider. Tests replace these to prove what is never made.
struct ProviderBuilders: Sendable {
    var localSpeech: @Sendable (String) -> (any SpeechProvider)?
    var cloudSpeech: @Sendable () -> any SpeechProvider
    var cleanup: @Sendable (CleanupChoice) -> (any CleanupProvider)?
}

/// Makes the providers a plan asks for, and keeps them while plans still want them, so that changing
/// an unrelated setting does not load a model again.
struct ProviderRegistry {
    private let builders: ProviderBuilders
    private var localSpeech: [String: any SpeechProvider] = [:]
    private var cloudSpeech: (any SpeechProvider)?
    private var cleanup: [CleanupChoice: any CleanupProvider] = [:]
    private(set) var choices = ProviderChoices()

    init(builders: ProviderBuilders) { self.builders = builders }

    /// Returns the providers no longer wanted, for the caller to unload.
    mutating func adopt(_ plan: ProviderPlan) -> [any ModelProvider] {
        var retired: [any ModelProvider] = []

        for (id, provider) in localSpeech where id != plan.localSpeech {
            retired.append(provider)
            localSpeech[id] = nil
        }
        if let id = plan.localSpeech, localSpeech[id] == nil { localSpeech[id] = builders.localSpeech(id) }

        if plan.usesCloudSpeech {
            if cloudSpeech == nil { cloudSpeech = builders.cloudSpeech() }
        } else if let provider = cloudSpeech {
            retired.append(provider)
            cloudSpeech = nil
        }

        let wanted = [plan.cleanup].compactMap { $0 } + plan.alternates
        for (choice, provider) in cleanup where !wanted.contains(choice) {
            retired.append(provider)
            cleanup[choice] = nil
        }
        for choice in wanted where cleanup[choice] == nil { cleanup[choice] = builders.cleanup(choice) }

        choices = ProviderChoices(
            localSpeech: plan.localSpeech.flatMap { localSpeech[$0] }, cloudSpeech: cloudSpeech,
            cleanup: plan.cleanup.flatMap { cleanup[$0] },
            cleanupAlternates: plan.alternates.compactMap { cleanup[$0] })
        return retired
    }

    var localProviders: [any ModelProvider] {
        Array(localSpeech.values) + cleanup.values.filter { !$0.location.leavesMac }
    }
}
