import MockingJayCore
import Foundation
@testable import MockingJayStore

final class MemorySecretStore: SecretStore, @unchecked Sendable {
    private let lock = NSLock()
    private var values: [SecretName: Data] = [:]
    func read(_ name: SecretName) throws -> Data? { lock.withLock { values[name] } }
    func write(_ secret: Data, for name: SecretName) throws { lock.withLock { values[name] = secret } }
    func delete(_ name: SecretName) throws { lock.withLock { values[name] = nil } }
}

#if !canImport(CryptoKit)
/// TEST ONLY. NOT ENCRYPTION. It stands in for AES-GCM on Linux: it scrambles bytes and
/// detects a wrong key or altered data, and offers no security at all.
struct InsecureTestOnlyCipher: FieldCipher {
    let key: Data

    private func hash(_ parts: [Data]) -> UInt64 {
        var value: UInt64 = 0xcbf2_9ce4_8422_2325
        for part in parts {
            for byte in part { value = (value ^ UInt64(byte)) &* 0x100_0000_01b3 }
            value = (value ^ UInt64(part.count)) &* 0x100_0000_01b3
        }
        return value
    }

    private func scramble(_ data: Data, nonce: Data) -> Data {
        var state = hash([key, nonce])
        return Data(data.map { byte in
            state &+= 0x9e37_79b9_7f4a_7c15
            var z = (state ^ (state >> 30)) &* 0xbf58_476d_1ce4_e5b9
            z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
            return byte ^ UInt8(truncatingIfNeeded: z ^ (z >> 31))
        })
    }

    private func tag(_ nonce: Data, _ body: Data, _ context: Data) -> Data {
        withUnsafeBytes(of: hash([key, nonce, body, context])) { Data($0) }
    }

    func seal(_ plaintext: Data, context: Data) throws -> Data {
        let nonce = Data((0..<12).map { _ in UInt8.random(in: .min ... .max) })
        let body = scramble(plaintext, nonce: nonce)
        return nonce + body + tag(nonce, body, context)
    }

    func unseal(_ sealed: Data, context: Data) throws -> Data {
        let bytes = Data([UInt8](sealed))
        guard bytes.count >= 20 else { throw StoreError.corrupted("unseal") }
        let nonce = Data(bytes.prefix(12)), body = Data(bytes.dropFirst(12).dropLast(8))
        guard Data(bytes.suffix(8)) == tag(nonce, body, context) else { throw StoreError.corrupted("unseal") }
        return scramble(body, nonce: nonce)
    }
}
#endif

let testCipher: CipherFactory = { key in
    #if canImport(CryptoKit)
    return try AESGCMCipher(key: key)
    #else
    return InsecureTestOnlyCipher(key: key)
    #endif
}

final class TestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var value = Date(timeIntervalSince1970: 1_800_000_000)
    var now: Date { lock.withLock { value } }
    func advance(days: Double) { lock.withLock { value += days * 86_400 } }
}

/// A temporary directory with its own key, removed when the test ends.
final class Fixture: Sendable {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("cb-store-\(UUID().uuidString)")
    let secrets = MemorySecretStore()
    let clock = TestClock()
    deinit { try? FileManager.default.removeItem(at: directory) }

    func open() throws -> HistoryStore {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let clock = clock
        return try HistoryStore(directory: directory, secrets: secrets, makeCipher: testCipher,
                                calendar: calendar, now: { clock.now })
    }

    func audioFile(_ id: UUID) -> URL { directory.appendingPathComponent("audio/\(id.uuidString).cba") }

    func files() -> [URL] {
        let walker = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: [.isRegularFileKey])
        return (walker?.allObjects as? [URL] ?? []).filter {
            (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
        }
    }
}

func tone(_ count: Int, _ level: Float = 0.5) -> AudioChunk {
    AudioChunk((0..<count).map { $0 % 2 == 0 ? level : -level })
}

extension HistoryStore {
    /// A finished dictation with audio and text.
    @discardableResult
    func add(_ text: String, at date: Date, outcome: DictationOutcome? = .inserted) throws -> UUID {
        let id = UUID()
        try begin(id: id, startedAt: date, target: nil)
        try appendAudio(id: id, tone(1600))
        try saveRaw(id: id, text: text, speechProvider: "parakeet")
        if let outcome { try saveOutcome(id: id, outcome) }
        return id
    }
}
