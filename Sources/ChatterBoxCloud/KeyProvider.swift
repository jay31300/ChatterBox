import Foundation
import ChatterBoxCore

public enum KeyService: String, Sendable, CaseIterable {
    case deepgram, cerebras, groq
}

/// Keys are fetched for each request and never held by a provider, so the app can keep them in Keychain.
public protocol KeyProvider: Sendable {
    func key(for service: KeyService) async throws -> String?
}

extension KeyProvider {
    /// The underlying error is dropped because it could quote the key.
    func requiredKey(for service: KeyService) async throws -> String {
        let value: String?
        do {
            value = try await key(for: service)
        } catch {
            throw ProviderError.notReady("\(service.rawValue) API key could not be read")
        }
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmed.isEmpty else { throw ProviderError.notReady("no \(service.rawValue) API key") }
        return trimmed
    }
}
