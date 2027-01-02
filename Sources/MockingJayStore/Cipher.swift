import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

/// Seals one stored value. `context` is authenticated but not stored, so a sealed value
/// moved to another row, column or audio position fails to open.
public protocol FieldCipher: Sendable {
    func seal(_ plaintext: Data, context: Data) throws -> Data
    func unseal(_ sealed: Data, context: Data) throws -> Data
}

/// Builds a cipher from the stored 32-byte key.
public typealias CipherFactory = @Sendable (Data) throws -> any FieldCipher

#if canImport(CryptoKit)
public struct AESGCMCipher: FieldCipher {
    private let key: SymmetricKey

    public init(key: Data) throws {
        guard key.count == 32 else { throw StoreError.wrongKey }
        self.key = SymmetricKey(data: key)
    }

    public func seal(_ plaintext: Data, context: Data) throws -> Data {
        guard let combined = try AES.GCM.seal(plaintext, using: key, authenticating: context).combined else {
            throw StoreError.corrupted("seal")
        }
        return combined
    }

    public func unseal(_ sealed: Data, context: Data) throws -> Data {
        do {
            return try AES.GCM.open(AES.GCM.SealedBox(combined: sealed), using: key, authenticating: context)
        } catch {
            throw StoreError.corrupted("unseal")
        }
    }
}
#endif
