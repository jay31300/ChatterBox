import CoreAudio
import Foundation

/// One microphone with our callback attached. Creating it does not switch the microphone on, so
/// it can be kept ready without the orange dot or Bluetooth changing quality.
final class MicrophoneInput: @unchecked Sendable {
    let device: AudioInputDevice
    let sampleRate: Double
    private let ring = SampleRing()
    private var procedure: AudioDeviceIOProcID?
    private var isRunning = false

    init(device: AudioInputDevice) throws {
        guard let format = AudioHardware.inputFormat(of: device.id),
              format.mFormatID == kAudioFormatLinearPCM,
              format.mFormatFlags & kAudioFormatFlagIsFloat != 0, format.mBitsPerChannel == 32,
              format.mSampleRate > 0
        else { throw MicrophoneError.unsupportedFormat }
        self.device = device
        sampleRate = format.mSampleRate
        let status = AudioDeviceCreateIOProcID(
            device.id, microphoneCallback, Unmanaged.passUnretained(ring).toOpaque(), &procedure)
        guard status == noErr, procedure != nil else { throw MicrophoneError.deviceFailed(status) }
    }

    deinit {
        stop()
        if let procedure { AudioDeviceDestroyIOProcID(device.id, procedure) }
        // The callback should have finished by now. Keep its memory a little longer regardless.
        let ring = ring
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 1) { withExtendedLifetime(ring) {} }
    }

    /// Can take over a second when a Bluetooth headset has to change mode.
    func start() throws {
        guard !isRunning else { return }
        let status = AudioDeviceStart(device.id, procedure)
        guard status == noErr else { throw MicrophoneError.deviceFailed(status) }
        isRunning = true
    }

    func stop() {
        guard isRunning else { return }
        AudioDeviceStop(device.id, procedure)
        isRunning = false
    }

    func takeSamples() -> [Float] { ring.takeAll() }

    /// False once the device has gone or has changed speed, which makes our conversion wrong.
    var isStillValid: Bool {
        AudioHardware.isAlive(device.id) && AudioHardware.inputFormat(of: device.id)?.mSampleRate == sampleRate
    }
}

// Runs on Core Audio's real-time thread. It only copies samples into the ring.
private func microphoneCallback(
    _ device: AudioObjectID, _ now: UnsafePointer<AudioTimeStamp>,
    _ input: UnsafePointer<AudioBufferList>, _ inputTime: UnsafePointer<AudioTimeStamp>,
    _ output: UnsafeMutablePointer<AudioBufferList>, _ outputTime: UnsafePointer<AudioTimeStamp>,
    _ info: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let info else { return noErr }
    let ring = Unmanaged<SampleRing>.fromOpaque(info).takeUnretainedValue()
    let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
    for buffer in buffers {
        guard let data = buffer.mData, buffer.mNumberChannels > 0, buffer.mDataByteSize > 0 else { continue }
        let channels = Int(buffer.mNumberChannels)
        ring.write(
            data.assumingMemoryBound(to: Float.self),
            frames: Int(buffer.mDataByteSize) / (MemoryLayout<Float>.size * channels), channels: channels)
        break
    }
    return noErr
}
