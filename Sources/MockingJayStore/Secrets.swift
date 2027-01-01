import Foundation
#if canImport(Security)
import Security
#endif

/// Names of the secrets MockingJay keeps.
public enum SecretName: String, Sendable, CaseIterable {
    case databaseKey = "database-key"
    case deepgramAPIKey = "deepgram-api-key"
    case cerebrasAPIKey = "cerebras-api-key"
    case groqAPIKey = "groq-api-key"
}

public protocol SecretStore: Sendable {
    /// Returns nil only when there is no such secret. Any other failure throws.
    func read(_ name: SecretName) throws -> Data?
    func write(_ secret: Data, for name: SecretName) throws
    func delete(_ name: SecretName) throws
}

#if canImport(Security)
/// Keychain items that never sync or migrate, readable only while the Mac is unlocked.
public struct KeychainSecretStore: SecretStore {
    private let service: String
    private let useDataProtectionKeychain: Bool

    /// - Parameters:
    ///   - service: differs per environment, so development and production never share keys.
    ///   - useDataProtectionKeychain: macOS only enforces the accessibility class there, and it needs a
    ///     signed app with an application identifier. Unsigned builds fail rather than fall back.
    public init(service: String, useDataProtectionKeychain: Bool = true) {
        self.service = service
        self.useDataProtectionKeychain = useDataProtectionKeychain
    }

    public func read(_ name: SecretName) throws -> Data? {
        var query = baseQuery(name)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw StoreError.keychain(status) }
        return data
    }

    public func write(_ secret: Data, for name: SecretName) throws {
        let values: [String: Any] = [
            kSecValueData as String: secret,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        var status = SecItemUpdate(baseQuery(name) as CFDictionary, values as CFDictionary)
        if status == errSecItemNotFound {
            let item = baseQuery(name).merging(values) { _, new in new }
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw StoreError.keychain(status) }
    }

    public func delete(_ name: SecretName) throws {
        let status = SecItemDelete(baseQuery(name) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw StoreError.keychain(status) }
    }

    private func baseQuery(_ name: SecretName) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: name.rawValue,
            kSecAttrSynchronizable as String: false,
        ]
        if useDataProtectionKeychain { query[kSecUseDataProtectionKeychain as String] = true }
        return query
    }
}
#endif
