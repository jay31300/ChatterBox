import Foundation

/// Chooses between the local and the cloud transcript.
///
/// The cloud one wins only if it arrives by `cloudDeadline`. After that the local one is used, even
/// if the cloud text turns up first, unless the local recogniser fails, hears nothing or is still
/// loading its model.
struct SessionSpeechRace: Sendable {
    enum Outcome: Sendable, Equatable {
        case text(String, providerID: String)
        case nothingHeard
        case failed
    }

    let runtime: SessionRuntime
    let hasLocal: Bool
    let hasCloud: Bool
    let releasedAt: ContinuousClock.Instant
    let cloudDeadline: ContinuousClock.Instant
    /// Given to the recogniser from release, or from when its model finished loading if later.
    let allowance: Duration
    /// Longest wait for the local model to load, from release.
    let loadLimit: Duration

    private enum Lane {
        case pending, failed
        case heard(String, providerID: String)

        init(_ text: String?, from providerID: String) {
            self = text.map {
                .heard($0.trimmingCharacters(in: .whitespacesAndNewlines), providerID: providerID)
            } ?? .failed
        }

        var outcome: Outcome? {
            guard case .heard(let text, let id) = self, !text.isEmpty else { return nil }
            return .text(text, providerID: id)
        }
        var isPending: Bool { if case .pending = self { true } else { false } }
        var heardNothing: Bool { if case .heard("", _) = self { true } else { false } }
    }

    private enum Event: Sendable {
        case report(SessionSpeechLane.Report)
        case cloudDeadline, limit
    }

    func run(_ reports: AsyncStream<SessionSpeechLane.Report>) async -> Outcome {
        let (events, continuation) = AsyncStream<Event>.makeStream()
        let tasks = [
            runtime.spawn { for await report in reports { continuation.yield(.report(report)) } },
            runtime.spawn(at: cloudDeadline) { continuation.yield(.cloudDeadline) },
        ]
        func giveUp(at time: ContinuousClock.Instant) -> Task<Void, Never> {
            runtime.spawn(at: time) { continuation.yield(.limit) }
        }
        var limit = giveUp(at: releasedAt + (hasLocal ? loadLimit : allowance))
        defer {
            tasks.forEach { $0.cancel() }
            limit.cancel()
        }

        var local = hasLocal ? Lane.pending : .failed
        var cloud = hasCloud ? Lane.pending : .failed
        var localIsLoading = hasLocal
        var cloudIsLate = false
        var cloudWasInTime = false
        if !hasLocal, !hasCloud { return .failed }

        for await event in events {
            switch event {
            case .report(let report):
                if !report.isCloud, localIsLoading {
                    // Loaded, or failed to. Either way the ordinary limit takes over.
                    localIsLoading = false
                    limit.cancel()
                    limit = giveUp(at: max(releasedAt, report.at) + allowance)
                }
                guard case .ended(let text) = report.progress else { break }
                if report.isCloud {
                    cloud = Lane(text, from: report.providerID)
                    cloudWasInTime = !cloudIsLate && runtime.now <= cloudDeadline
                } else {
                    local = Lane(text, from: report.providerID)
                }
            case .cloudDeadline: cloudIsLate = true
            case .limit: return local.outcome ?? cloud.outcome ?? .failed
            }
            if cloudWasInTime || (cloudIsLate && localIsLoading), let outcome = cloud.outcome { return outcome }
            if let outcome = local.outcome, cloudIsLate || !cloud.isPending { return outcome }
            if !local.isPending {
                if let outcome = cloud.outcome { return outcome }
                if !cloud.isPending { return local.heardNothing || cloud.heardNothing ? .nothingHeard : .failed }
                // Silence from the local recogniser is believed once the cloud one is late.
                if cloudIsLate, local.heardNothing { return .nothingHeard }
            }
        }
        return .failed
    }
}
