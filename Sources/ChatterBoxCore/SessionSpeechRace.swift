import Foundation

/// Chooses between the local and the cloud transcript.
///
/// The cloud one wins only if it arrives by `cloudDeadline`. After that the local one is used, even
/// if the cloud text turns up first, unless the local recogniser fails or hears nothing.
struct SessionSpeechRace: Sendable {
    enum Outcome: Sendable, Equatable {
        case text(String, providerID: String)
        case nothingHeard
        case failed
    }

    let runtime: SessionRuntime
    let hasLocal: Bool
    let hasCloud: Bool
    let cloudDeadline: ContinuousClock.Instant
    /// When to give up altogether.
    let limit: ContinuousClock.Instant

    private enum Lane {
        case pending, failed
        case heard(String, providerID: String)

        init(_ report: SessionSpeechLane.Report) {
            self = report.text.map {
                .heard($0.trimmingCharacters(in: .whitespacesAndNewlines), providerID: report.providerID)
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
            runtime.spawn(at: limit) { continuation.yield(.limit) },
        ]
        defer { tasks.forEach { $0.cancel() } }

        var local = hasLocal ? Lane.pending : .failed
        var cloud = hasCloud ? Lane.pending : .failed
        var cloudIsLate = false
        var cloudWasInTime = false
        if !hasLocal, !hasCloud { return .failed }

        for await event in events {
            switch event {
            case .report(let report) where report.isCloud:
                cloud = Lane(report)
                cloudWasInTime = !cloudIsLate && runtime.now <= cloudDeadline
            case .report(let report): local = Lane(report)
            case .cloudDeadline: cloudIsLate = true
            case .limit: return local.outcome ?? cloud.outcome ?? .failed
            }
            if cloudWasInTime, let outcome = cloud.outcome { return outcome }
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
