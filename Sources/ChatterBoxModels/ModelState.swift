import Foundation

public enum ModelState: Sendable, Equatable {
    case notInstalled
    case downloading(Double)
    case verifying
    case installed
    case failed(String)
}

public struct ModelStateChange: Sendable, Equatable {
    public let id: String
    public let state: ModelState

    public init(id: String, state: ModelState) {
        self.id = id
        self.state = state
    }
}

public enum ModelStoreError: Error, Sendable, Equatable, LocalizedError {
    case unknownModel(String)
    case notDownloadable(String)
    case unsafePath(String)
    case downloadsNotAllowed
    case notEnoughSpace(needed: Int64)
    case interrupted
    case serverError(Int)
    case blockedAddress
    case mismatch(file: String)
    case diskFailure
    case notInstalled

    public var errorDescription: String? {
        switch self {
        case .unknownModel(let id): "There is no model called \(id)."
        case .notDownloadable(let id): "The model \(id) cannot be downloaded by ChatterBox."
        case .unsafePath(let path): "The model list contains an unsafe file path (\(path)), so nothing was downloaded."
        case .downloadsNotAllowed: "Downloads are off while nothing is allowed to leave this Mac."
        case .notEnoughSpace(let needed):
            "There is not enough free disk space. About \(max(1, needed / 1_000_000)) MB is needed."
        case .interrupted: "The download was interrupted. Try again to carry on where it stopped."
        case .serverError(let status): "The download server replied with an error (\(status))."
        case .blockedAddress: "The download was sent to an address that is not allowed, so it was stopped."
        case .mismatch(let file): "The file \(file) was damaged or altered, so it was deleted. Download the model again."
        case .diskFailure: "The model could not be saved to disk."
        case .notInstalled: "The model is not installed."
        }
    }
}
