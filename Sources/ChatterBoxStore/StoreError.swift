import Foundation

/// Errors carry codes and identifiers only, never dictated text, terms or keys.
public enum StoreError: Error, Sendable, Equatable {
    /// Data exists but its key does not. Nothing is written until the user decides what to do.
    case keyMissing
    case wrongKey
    /// A sealed value did not authenticate or did not decode.
    case corrupted(String)
    case database(code: Int32, message: String)
    case file(operation: String, code: Int32)
    case keychain(Int32)
    case unknownDictation(UUID)
    case unknownItem(UUID)
    case newerVersion(Int)
    /// `deleteEverything` has run. Make a new store to carry on.
    case erased
}
