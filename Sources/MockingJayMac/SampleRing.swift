import CoreAudio
import Foundation
import Synchronization

/// Carries samples from the real-time audio thread to ours. One writer, one reader, no locks and
/// no allocation on the writing side.
final class SampleRing: @unchecked Sendable {
    private let storage: UnsafeMutablePointer<Float>
    private let mask: Int
    private let written = Atomic<Int>(0)
    private let taken = Atomic<Int>(0)

    /// The default holds over five seconds at 48 kHz, far longer than our reader ever waits.
    init(powerOfTwo: Int = 18) {
        let capacity = 1 << powerOfTwo
        mask = capacity - 1
        storage = .allocate(capacity: capacity)
        storage.initialize(repeating: 0, count: capacity)
    }

    deinit { storage.deallocate() }

    /// Mixes the first two channels to one. Extra channels on audio interfaces are usually silent.
    /// If the reader has stalled, new samples are dropped rather than old ones overwritten.
    func write(_ samples: UnsafePointer<Float>, frames: Int, channels: Int) {
        guard frames > 0, channels > 0 else { return }
        let start = written.load(ordering: .relaxed)
        let free = mask + 1 - (start - taken.load(ordering: .acquiring))
        let count = min(frames, free)
        for frame in 0..<count {
            let base = frame * channels
            let sample = channels == 1 ? samples[base] : (samples[base] + samples[base + 1]) * 0.5
            storage[(start + frame) & mask] = sample
        }
        written.store(start + count, ordering: .releasing)
    }

    func takeAll() -> [Float] {
        let start = taken.load(ordering: .relaxed)
        let end = written.load(ordering: .acquiring)
        guard end > start else { return [] }
        let samples = [Float](unsafeUninitializedCapacity: end - start) { buffer, count in
            for index in 0..<(end - start) {
                buffer.initializeElement(at: index, to: storage[(start + index) & mask])
            }
            count = end - start
        }
        taken.store(end, ordering: .releasing)
        return samples
    }
}

/// The current loudness from 0 to 1. Written by the microphone, read by the pill when it draws.
public final class LevelMeter: Sendable {
    private let bits = Atomic<UInt32>(0)

    public init() {}

    public var level: Float { Float(bitPattern: bits.load(ordering: .relaxed)) }

    func set(_ level: Float) { bits.store(level.bitPattern, ordering: .relaxed) }

    /// Maps quiet speech to about 0.2 and loud speech to 1. Loudness is heard in decibels.
    static func level(of samples: [Float]) -> Float {
        guard !samples.isEmpty else { return 0 }
        let power = samples.reduce(Float(0)) { $0 + $1 * $1 } / Float(samples.count)
        guard power > 0, power.isFinite else { return 0 }
        let decibels = 10 * log10(power)
        return min(max((decibels + 52) / 38, 0), 1)
    }
}
