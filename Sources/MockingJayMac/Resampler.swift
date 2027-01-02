import AVFAudio
import MockingJayCore
import Foundation

/// Converts a mono stream at any rate to 16 kHz. Not for the real-time thread.
final class Resampler {
    /// Hands the converter one buffer, then says whether more will follow.
    private final class Feed: @unchecked Sendable {
        var buffer: AVAudioPCMBuffer?
        let isLast: Bool

        init(buffer: AVAudioPCMBuffer?, isLast: Bool) {
            self.buffer = buffer
            self.isLast = isLast
        }

        func next(_ status: UnsafeMutablePointer<AVAudioConverterInputStatus>) -> AVAudioBuffer? {
            if let buffer {
                self.buffer = nil
                status.pointee = .haveData
                return buffer
            }
            status.pointee = isLast ? .endOfStream : .noDataNow
            return nil
        }
    }

    private let input: AVAudioFormat
    private let output: AVAudioFormat
    /// Nil when the device already runs at 16 kHz.
    private let converter: AVAudioConverter?

    init?(inputRate: Double) {
        let wanted = Double(AudioChunk.sampleRate)
        guard inputRate > 0,
              let input = AVAudioFormat(
                commonFormat: .pcmFormatFloat32, sampleRate: inputRate, channels: 1, interleaved: false),
              let output = AVAudioFormat(
                commonFormat: .pcmFormatFloat32, sampleRate: wanted, channels: 1, interleaved: false)
        else { return nil }
        self.input = input
        self.output = output
        if inputRate == wanted {
            converter = nil
        } else {
            guard let made = AVAudioConverter(from: input, to: output) else { return nil }
            made.sampleRateConverterQuality = AVAudioQuality.high.rawValue
            converter = made
        }
    }

    func convert(_ samples: [Float]) -> [Float] {
        guard !samples.isEmpty else { return [] }
        guard let converter else { return samples }
        guard let buffer = AVAudioPCMBuffer(pcmFormat: input, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { return [] }
        samples.withUnsafeBufferPointer { source in
            if let base = source.baseAddress { channel.update(from: base, count: source.count) }
        }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        return run(converter, Feed(buffer: buffer, isLast: false))
    }

    /// Returns the last few milliseconds the converter was holding back.
    func finish() -> [Float] {
        guard let converter else { return [] }
        let tail = run(converter, Feed(buffer: nil, isLast: true))
        converter.reset()
        return tail
    }

    private func run(_ converter: AVAudioConverter, _ feed: Feed) -> [Float] {
        var result: [Float] = []
        while true {
            guard let buffer = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: 4096) else { return result }
            var error: NSError?
            let status = converter.convert(to: buffer, error: &error) { _, inputStatus in feed.next(inputStatus) }
            if let channel = buffer.floatChannelData?[0], buffer.frameLength > 0 {
                result.append(contentsOf: UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
            }
            // Anything but a full buffer means there is no more to come for now.
            guard status == .haveData, buffer.frameLength > 0 else { return result }
        }
    }
}
