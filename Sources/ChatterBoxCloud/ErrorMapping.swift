import ChatterBoxCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// Errors carry fixed text only: a server's error body may quote the request, and with it the dictation.

func providerError(forStatus status: Int) -> ProviderError? {
    switch status {
    case 200..<300: nil
    case 401, 403: .unauthorised
    case 402: .notReady("payment required")
    case 408: .timedOut
    case 429: .rateLimited
    case 500..<600: .badResponse("server error \(status)")
    default: .badResponse("HTTP \(status)")
    }
}

func providerError(from error: any Error) -> ProviderError {
    if let known = error as? ProviderError { return known }
    if error is CancellationError { return .cancelled }
    if let url = error as? URLError {
        switch url.code {
        case .timedOut: return .timedOut
        case .cancelled: return .cancelled
        default: return .connectionLost
        }
    }
    return .connectionLost
}
