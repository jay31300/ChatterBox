import ChatterBoxCore
import Synchronization

/// Whether the cloud may be used right now. Every cloud provider asks this again just before each
/// thing it sends, so work that began while the cloud was allowed cannot carry on afterwards.
final class CloudPermit: Sendable {
    struct Allowed: Sendable, Equatable {
        var speech = false
        var cleanup = false
    }

    static let refusal = ProviderError.notReady("cloud use is switched off")

    private let allowed = Mutex(Allowed())

    var allowsSpeech: Bool { allowed.withLock { $0.speech } }
    var allowsCleanup: Bool { allowed.withLock { $0.cleanup } }

    /// Returns true when something that was allowed no longer is.
    func update(_ new: Allowed) -> Bool {
        allowed.withLock { old in
            defer { old = new }
            return (old.speech && !new.speech) || (old.cleanup && !new.cleanup)
        }
    }
}
