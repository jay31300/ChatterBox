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
        if let id = plan.localSpeech, localSpeech[id] == nil { localSpeech[id] = builders.localSpeech(id).map { SharedSpeech($0) } }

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
        for choice in wanted where cleanup[choice] == nil { cleanup[choice] = make(choice) }

        choices = ProviderChoices(
            localSpeech: plan.localSpeech.flatMap { localSpeech[$0] }, cloudSpeech: cloudSpeech,
            cleanup: plan.cleanup.flatMap { cleanup[$0] },
            cleanupAlternates: plan.alternates.compactMap { cleanup[$0] })
        return retired
    }

    private func make(_ choice: CleanupChoice) -> (any CleanupProvider)? {
        guard let made = builders.cleanup(choice) else { return nil }
        return made.location == .inApp ? SharedCleanup(made) : made
    }

    /// Local tidying models to load before they are needed. The back-up for a cloud model is included
    /// when this Mac has room, because a fast takeover is the point of it.
    func cleanupToPreload(memory: UInt64) -> [any CleanupProvider] {
        let hasRoom = memory > 12 << 30
        let waiting = [choices.cleanup].compactMap { $0 } + (hasRoom ? choices.cleanupAlternates : [])
        return waiting.filter { !$0.location.leavesMac }
    }

    /// Models held in this app's own memory.
    var inMemory: [any SharedModel] {
        localSpeech.values.compactMap { $0 as? any SharedModel } + cleanup.values.compactMap { $0 as? any SharedModel }
    }
}
