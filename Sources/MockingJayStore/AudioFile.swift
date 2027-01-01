import MockingJayCore
import Foundation

/// Audio recovered from a dictation's file.
public struct AudioRecording: Sendable, Equatable {
    /// 16 kHz mono.
    public var samples: [Int16]
    /// False when the file ended in a partial or damaged chunk, which was left out.
    public var isComplete: Bool

    public var duration: Duration { .milliseconds(samples.count * 1000 / 16_000) }

    /// In the form every recogniser takes.
    public var chunk: AudioChunk { AudioChunk(samples.map { Float($0) / 32767 }) }

    public func wav() -> Data {
        var data = Data()
        let byteCount = UInt32(samples.count * 2)
        func append<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        data.append(contentsOf: Array("RIFF".utf8))
        append(36 + byteCount)
        data.append(contentsOf: Array("WAVEfmt ".utf8))
        append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
        append(UInt32(16_000)); append(UInt32(32_000)); append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: Array("data".utf8))
        append(byteCount)
        for sample in samples { append(sample) }
        return data
    }
}

// Layout: 8-byte header, then repeated [UInt32 LE length][sealed Int16 LE samples].
enum AudioFormat {
    static let header = Data("CBAUDIO1".utf8)
    /// A length above this can only be damage.
    static let maxSealedLength = 4 * 1024 * 1024
    static let maxSamplesPerChunk = 16_000

    static func context(_ id: UUID, _ index: Int) -> Data { Data("audio:\(id.uuidString):\(index)".utf8) }

    static func encode(_ samples: ArraySlice<Float>) -> Data {
        var data = Data(capacity: samples.count * 2)
        for sample in samples {
            let value = sample.isNaN ? 0 : Int16((max(-1, min(1, sample)) * 32767).rounded())
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        return data
    }

    /// Reads up to the last chunk that is whole and authentic.
    static func read(_ data: Data, id: UUID, cipher: any FieldCipher)
        -> (samples: [Int16], chunks: Int, validLength: Int, isComplete: Bool) {
        let bytes = [UInt8](data)
        var samples: [Int16] = []
        var chunks = 0
        guard bytes.count >= header.count, Data(bytes[0..<header.count]) == header else {
            return ([], 0, 0, bytes.isEmpty)
        }
        var offset = header.count
        while offset + 4 <= bytes.count {
            let length = (0..<4).reduce(0) { $0 | Int(bytes[offset + $1]) << (8 * $1) }
            guard length > 0, length <= maxSealedLength, offset + 4 + length <= bytes.count,
                  let plain = try? cipher.unseal(Data(bytes[(offset + 4)..<(offset + 4 + length)]),
                                                 context: context(id, chunks))
            else { break }
            let pcm = [UInt8](plain)
            for i in stride(from: 0, to: pcm.count - 1, by: 2) {
                samples.append(Int16(bitPattern: UInt16(pcm[i]) | UInt16(pcm[i + 1]) << 8))
            }
            offset += 4 + length
            chunks += 1
        }
        return (samples, chunks, offset, offset == bytes.count)
    }
}

/// Appends sealed chunks to one file. Each append is synced before it returns.
final class AudioWriter {
    private let descriptor: Int32
    private let id: UUID
    private let cipher: any FieldCipher
    private var length: Int
    private var chunks: Int

    init(url: URL, id: UUID, cipher: any FieldCipher) throws {
        let existing = FileManager.default.fileExists(atPath: url.path) ? try Data(contentsOf: url) : Data()
        let recovered = AudioFormat.read(existing, id: id, cipher: cipher)
        let descriptor = open(url.path, O_WRONLY | O_CREAT, mode_t(0o600))
        guard descriptor >= 0 else { throw StoreError.file(operation: "open", code: errno) }
        self.descriptor = descriptor
        self.id = id
        self.cipher = cipher
        length = recovered.validLength
        chunks = recovered.chunks
        // Drop any damaged tail, otherwise everything appended after it would be unreadable.
        guard ftruncate(descriptor, off_t(length)) == 0, lseek(descriptor, 0, SEEK_END) >= 0 else {
            throw StoreError.file(operation: "truncate", code: errno)
        }
        if length == 0 { try write(AudioFormat.header) }
    }

    deinit { _ = close(descriptor) }

    func append(_ samples: [Float]) throws {
        var start = 0
        while start < samples.count {
            let end = min(start + AudioFormat.maxSamplesPerChunk, samples.count)
            let sealed = try cipher.seal(AudioFormat.encode(samples[start..<end]),
                                         context: AudioFormat.context(id, chunks))
            var record = Data()
            withUnsafeBytes(of: UInt32(sealed.count).littleEndian) { record.append(contentsOf: $0) }
            record.append(sealed)
            try write(record)
            chunks += 1
            start = end
        }
    }

    private func write(_ data: Data) throws {
        do {
            try data.withUnsafeBytes { buffer in
                var written = 0
                while written < buffer.count {
                    #if canImport(Darwin)
                    let count = Darwin.write(descriptor, buffer.baseAddress?.advanced(by: written), buffer.count - written)
                    #else
                    let count = Glibc.write(descriptor, buffer.baseAddress?.advanced(by: written), buffer.count - written)
                    #endif
                    if count < 0, errno == EINTR { continue }
                    guard count > 0 else { throw StoreError.file(operation: "write", code: errno) }
                    written += count
                }
            }
            guard fsync(descriptor) == 0 else { throw StoreError.file(operation: "sync", code: errno) }
            length += data.count
        } catch {
            // Leave the file ending on a whole chunk.
            _ = ftruncate(descriptor, off_t(length))
            _ = lseek(descriptor, 0, SEEK_END)
            throw error
        }
    }
}
