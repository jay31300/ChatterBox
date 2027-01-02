import MockingJayCore
import Foundation
import Testing
@testable import MockingJayMac

private func tone(rate: Double, seconds: Double, hertz: Double = 440) -> [Float] {
    (0..<Int(rate * seconds)).map { Float(0.5 * sin(2 * .pi * hertz * Double($0) / rate)) }
}

private func loudness(_ samples: some Collection<Float>) -> Double {
    sqrt(samples.reduce(0.0) { $0 + Double($1 * $1) } / Double(max(samples.count, 1)))
}

@Suite struct ResamplerTests {
    @Test(arguments: [8_000.0, 24_000, 44_100, 48_000, 96_000])
    func keepsLengthAndLoudness(rate: Double) throws {
        let resampler = try #require(Resampler(inputRate: rate))
        let source = tone(rate: rate, seconds: 2)
        var result: [Float] = []
        // Fed in small pieces, as the microphone delivers it.
        for start in stride(from: 0, to: source.count, by: 480) {
            result += resampler.convert(Array(source[start..<min(start + 480, source.count)]))
        }
        result += resampler.finish()
        #expect(abs(result.count - 32_000) < 400)
        // 0.5 peak is 0.354 on average for a sine wave.
        #expect(abs(loudness(result.dropFirst(2_000).dropLast(2_000)) - 0.354) < 0.02)
    }

    @Test func passesSixteenKilohertzThroughUntouched() throws {
        let resampler = try #require(Resampler(inputRate: 16_000))
        let source = tone(rate: 16_000, seconds: 0.1)
        #expect(resampler.convert(source) == source)
        #expect(resampler.finish().isEmpty)
    }

    @Test func rejectsAnImpossibleRate() {
        #expect(Resampler(inputRate: 0) == nil)
    }
}

@Suite struct SampleRingTests {
    @Test func mixesTwoChannelsAndIgnoresTheRest() {
        let ring = SampleRing(powerOfTwo: 4)
        ring.write([1, 0, 0.5, 0.5], frames: 2, channels: 2)
        ring.write([1, 1, 9, 9], frames: 1, channels: 4)
        #expect(ring.takeAll() == [0.5, 0.5, 1])
        #expect(ring.takeAll().isEmpty)
    }

    @Test func wrapsAroundWithoutLosingOrder() {
        let ring = SampleRing(powerOfTwo: 3)
        for round in 0..<5 {
            let samples = (0..<6).map { Float(round * 10 + $0) }
            ring.write(samples, frames: 6, channels: 1)
            #expect(ring.takeAll() == samples)
        }
    }

    @Test func dropsNewSamplesWhenFull() {
        let ring = SampleRing(powerOfTwo: 2)
        ring.write([1, 2, 3, 4, 5, 6], frames: 6, channels: 1)
        #expect(ring.takeAll() == [1, 2, 3, 4])
    }
}

@Suite struct LevelTests {
    @Test func silenceIsZeroAndLoudSpeechIsNearOne() {
        #expect(LevelMeter.level(of: []) == 0)
        #expect(LevelMeter.level(of: [Float](repeating: 0, count: 100)) == 0)
        #expect(LevelMeter.level(of: tone(rate: 16_000, seconds: 0.1)) > 0.9)
        let quiet = tone(rate: 16_000, seconds: 0.1).map { $0 * 0.02 }
        #expect((0.05...0.5).contains(LevelMeter.level(of: quiet)))
    }

    @Test func meterKeepsTheLastValue() {
        let meter = LevelMeter()
        meter.set(0.25)
        #expect(meter.level == 0.25)
    }
}

@Suite struct DeviceChoiceTests {
    private let builtIn = AudioInputDevice(id: 1, uid: "built-in", name: "MacBook Pro Microphone", connection: .builtIn)
    private let airPods = AudioInputDevice(id: 2, uid: "airpods", name: "AirPods", connection: .bluetooth)
    private let usb = AudioInputDevice(id: 3, uid: "usb", name: "Desk microphone", connection: .other)

    @Test func usesTheDefaultNormally() {
        let list = AudioDeviceList(inputs: [builtIn, usb], defaultInput: 3)
        #expect(list.choose() == usb)
    }

    @Test func avoidsTheHeadsetMicrophone() {
        #expect(AudioDeviceList(inputs: [airPods, builtIn], defaultInput: 2).choose() == builtIn)
        #expect(AudioDeviceList(inputs: [airPods, usb, builtIn], defaultInput: 3, outputIsBluetooth: true).choose() == builtIn)
    }

    @Test func usesTheHeadsetWhenItIsAllThereIs() {
        #expect(AudioDeviceList(inputs: [airPods], defaultInput: 2, outputIsBluetooth: true).choose() == airPods)
    }

    @Test func respectsTheUsersChoiceWhilePresent() {
        let list = AudioDeviceList(inputs: [airPods, builtIn], defaultInput: 1, outputIsBluetooth: true)
        #expect(list.choose(preferredUID: "airpods") == airPods)
        #expect(list.choose(preferredUID: "gone") == builtIn)
    }

    @Test func canAvoidAFailedDevice() {
        let list = AudioDeviceList(inputs: [builtIn, usb], defaultInput: 1)
        #expect(list.choose(avoiding: 1) == usb)
        #expect(AudioDeviceList().choose() == nil)
    }
}
