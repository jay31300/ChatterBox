import Foundation

/// Runs the clean-up model, and at most one alternate, against a hard limit.
struct SessionCleanupRace: Sendable {
    struct Alternate: Sendable {
        let provider: any CleanupProvider
        /// From its recent timings.
        let expectedTime: Duration
    }

    enum Outcome: Sendable, Equatable {
        case accepted(String, providerID: String)
        /// Every attempt failed, was cut off, was rejected or ran late. Use the rules' text.
        case useRules
    }

    struct Result: Sendable {
        var outcome = Outcome.useRules
        /// How long each provider took, or had taken at the limit. Feeds the next estimate. Quick
        /// failures and losers are left out, as they would make a provider look faster than it is.
        var times: [(providerID: String, time: Duration)] = []
    }

    let runtime: SessionRuntime
    let primary: any CleanupProvider
    let alternate: Alternate?
    let alternateDelay: Duration
    /// `deadline` is the hard limit.
    let request: CleanupRequest
    /// Asked at the last moment, so a privacy change made during the first request is respected.
    let mayUseAlternate: @Sendable () async -> Bool
    let check: @Sendable (String) -> GuardVerdict

    private enum Event: Sendable {
        case reply(Attempt, CleanupResult?)
        case alternateDue, limit
    }
    private enum Attempt: Sendable { case primary, alternate }

    func run() async -> Result {
        let (events, continuation) = AsyncStream<Event>.makeStream()
        var tasks: [Task<Void, Never>] = []
        defer { tasks.forEach { $0.cancel() } }
        var running: [Attempt: ContinuousClock.Instant] = [:]
        var alternateUsed = false
        var result = Result()

        func launch(_ attempt: Attempt, _ provider: any CleanupProvider) {
            running[attempt] = runtime.now
            tasks.append(runtime.spawn { [request] in
                continuation.yield(.reply(attempt, try? await provider.clean(request)))
            })
        }
        func launchAlternate() async {
            guard await mayUseAlternate() else { return }
            guard !alternateUsed, let alternate, runtime.now + alternate.expectedTime <= request.deadline else { return }
            alternateUsed = true
            launch(.alternate, alternate.provider)
        }
        func id(of attempt: Attempt) -> String {
            attempt == .primary ? primary.id : alternate?.provider.id ?? primary.id
        }
        func record(_ attempt: Attempt) {
            guard let started = running[attempt] else { return }
            result.times.append((id(of: attempt), started.duration(to: runtime.now)))
        }

        launch(.primary, primary)
        tasks.append(runtime.spawn(at: runtime.now + alternateDelay) { continuation.yield(.alternateDue) })
        tasks.append(runtime.spawn(at: request.deadline) { continuation.yield(.limit) })

        events: for await event in events {
            switch event {
            case .alternateDue:
                await launchAlternate()
            case .limit:
                for attempt in Array(running.keys) { record(attempt) }
                break events
            case .reply(let attempt, let reply):
                if reply != nil { record(attempt) }
                running[attempt] = nil
                if let reply, reply.finishedNaturally, check(reply.text) == .accepted {
                    result.outcome = .accepted(reply.text, providerID: id(of: attempt))
                    break events
                }
                // An outright failure need not wait for the usual delay. A bad answer does not earn
                // a second try, but an alternate that is already running may still win.
                if reply == nil { await launchAlternate() }
                if running.isEmpty { break events }
            }
        }
        return result
    }
}
