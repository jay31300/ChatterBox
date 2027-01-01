import ChatterBoxCore

/// How far the local speech model has got. Files on disk are not enough: after a download macOS
/// spends anything from seconds to minutes preparing the model for this Mac.
enum SpeechReadiness: Equatable, Sendable {
    case missing, preparing, ready, failed
}

/// Follows loads that may overlap. Only the newest one decides the answer.
struct SpeechLoading: Equatable, Sendable {
    private(set) var readiness = SpeechReadiness.missing
    private var newest = 0

    mutating func begin() -> Int {
        newest += 1
        // Loading again after memory ran short is quick, and dictation goes on working meanwhile.
        if readiness != .ready { readiness = .preparing }
        return newest
    }

    /// An unload in the middle of a load says nothing about whether the model works.
    mutating func end(_ load: Int, error: (any Error)?) {
        guard load == newest else { return }
        switch error {
        case nil: readiness = .ready
        case is CancellationError: break
        case let problem as ProviderError where problem == .cancelled: break
        default: readiness = .failed
        }
    }

    mutating func forget() {
        newest += 1
        readiness = .missing
    }
}
