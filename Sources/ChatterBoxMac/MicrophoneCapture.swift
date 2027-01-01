import ChatterBoxCore
import CoreAudio
import Foundation

public enum MicrophoneError: Error, Sendable, Equatable {
    case permissionMissing
    case noMicrophone
    case unsupportedFormat
    case deviceFailed(Int32)
    /// The microphone was started but sent nothing, and so did the alternative.
    case silentDevice
}

/// Records with Core Audio directly rather than AVAudioEngine, which picks devices poorly and can
/// hold a Bluetooth headset in phone quality while idle.
public final class MicrophoneCapture: AudioCapture, @unchecked Sendable {
    private struct Recording {
        let id = UUID()
        var input: MicrophoneInput
        var resampler: Resampler
        let output: AsyncThrowingStream<AudioChunk, any Error>.Continuation
        var pending: [Float] = []
        var hasDelivered = false
        var lastSamples = ContinuousClock.now
        var hasSamplesFromInput = false
        var recoveries = 0
    }

    /// Small enough for live recognition, large enough not to write to disk a hundred times a second.
    private static let chunkSamples = AudioChunk.sampleRate / 20
    private static let maximumRecoveries = 3

    public let meter: LevelMeter

    // Everything below is only touched on this queue.
    private let queue = DispatchQueue(label: "chatterbox.microphone", qos: .userInteractive)
    private var preferredUID: String?
    private var devices: AudioDeviceList?
    private var ready: MicrophoneInput?
    private var recording: Recording?
    private var timer: (any DispatchSourceTimer)?
    private var refreshIsDue = false
    private var stops = StopLedger()

    private let observer: HardwareObserver

    /// `preferredDeviceUID` is a microphone the user picked. Nil means choose automatically.
    public init(meter: LevelMeter = LevelMeter(), preferredDeviceUID: String? = nil) {
        self.meter = meter
        preferredUID = preferredDeviceUID
        observer = HardwareObserver()
        observer.onChange = { [weak self] in
            guard let self else { return }
            queue.async { self.hardwareChanged() }
        }
        observer.start()
    }

    deinit { observer.stop() }

    /// Finds the microphone and attaches to it without switching it on. Call at launch.
    public func prepare() async {
        await onQueue { $0.makeReady() }
    }

    public func setPreferredDevice(uid: String?) async {
        await onQueue {
            $0.preferredUID = uid
            $0.ready = nil
            $0.makeReady()
        }
    }

    /// Microphones to offer in settings.
    public func availableDevices() async -> [(uid: String, name: String)] {
        await withCheckedContinuation { continuation in
            queue.async {
                let list = self.devices ?? self.refreshDevices()
                continuation.resume(returning: list.inputs.map { (uid: $0.uid, name: $0.name) })
            }
        }
    }

    // MARK: AudioCapture

    public func start() async throws -> AsyncThrowingStream<AudioChunk, any Error> {
        // Without this check Core Audio would record silence and report no error.
        guard Permissions.microphone() == .granted else { throw MicrophoneError.permissionMissing }
        return try await withCheckedThrowingContinuation { continuation in
            queue.async { continuation.resume(with: Result { try self.begin() }) }
        }
    }

    /// Call once for each `start()` that succeeded. A late call for an earlier one is ignored.
    public func stop() async {
        await onQueue { if $0.stops.stopArrived(at: .now) { $0.end(throwing: nil) } }
    }

    public func deviceName() async -> String {
        await withCheckedContinuation { continuation in
            queue.async {
                let name = self.recording?.input.device.name ?? self.chooseDevice()?.name
                continuation.resume(returning: name ?? "No microphone")
            }
        }
    }

    // MARK: On the queue

    private func onQueue(_ work: @escaping @Sendable (MicrophoneCapture) -> Void) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            queue.async {
                work(self)
                continuation.resume()
            }
        }
    }

    @discardableResult
    private func refreshDevices() -> AudioDeviceList {
        let list = AudioHardware.currentDevices()
        devices = list
        return list
    }

    private func chooseDevice(avoiding avoided: AudioObjectID? = nil) -> AudioInputDevice? {
        (devices ?? refreshDevices()).choose(preferredUID: preferredUID, avoiding: avoided)
    }

    private func makeReady() {
        guard recording == nil, let device = chooseDevice() else { return }
        if ready?.device == device, ready?.isStillValid == true { return }
        ready = try? MicrophoneInput(device: device)
    }

    private func begin() throws -> AsyncThrowingStream<AudioChunk, any Error> {
        end(throwing: nil)
        let (input, resampler) = try openInput(avoiding: nil)
        let (stream, continuation) = AsyncThrowingStream.makeStream(of: AudioChunk.self, throwing: (any Error).self)
        let new = Recording(input: input, resampler: resampler, output: continuation)
        let id = new.id
        continuation.onTermination = { [weak self] _ in
            guard let self else { return }
            // Nobody is listening any more, so do not leave the microphone on.
            queue.async { if self.recording?.id == id { self.end(throwing: nil) } }
        }
        recording = new
        stops.started(at: .now)
        startTimer()
        return stream
    }

    /// Starts the best microphone, or the next best if that one fails.
    private func openInput(avoiding avoided: AudioObjectID?) throws -> (MicrophoneInput, Resampler) {
        guard let first = chooseDevice(avoiding: avoided) else { throw MicrophoneError.noMicrophone }
        do {
            return try open(first)
        } catch {
            ready = nil
            refreshDevices()
            guard let second = chooseDevice(avoiding: first.id) else { throw error }
            return try open(second)
        }
    }

    private func open(_ device: AudioInputDevice) throws -> (MicrophoneInput, Resampler) {
        var input = ready?.device == device ? ready : nil
        ready = nil
        if input?.isStillValid != true { input = nil }
        let opened = try input ?? MicrophoneInput(device: device)
        guard let resampler = Resampler(inputRate: opened.sampleRate) else { throw MicrophoneError.unsupportedFormat }
        try opened.start()
        return (opened, resampler)
    }

    private func startTimer() {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: .milliseconds(10), leeway: .milliseconds(2))
        timer.setEventHandler { [weak self] in self?.collect() }
        self.timer = timer
        timer.resume()
    }

    private func collect() {
        guard var current = recording else { return }
        let samples = current.input.takeSamples()
        guard !samples.isEmpty else {
            if ContinuousClock.now - current.lastSamples > silenceLimit(current) { recover() }
            return
        }
        current.lastSamples = .now
        current.hasSamplesFromInput = true
        meter.set(LevelMeter.level(of: samples))
        current.pending += current.resampler.convert(samples)
        // The first audio goes out at once, because it is what turns the pill to "listening".
        let enough = current.hasDelivered ? Self.chunkSamples : 1
        if current.pending.count >= enough { deliver(&current) }
        recording = current
    }

    private func deliver(_ current: inout Recording) {
        guard !current.pending.isEmpty else { return }
        current.output.yield(AudioChunk(current.pending))
        current.pending = []
        current.hasDelivered = true
    }

    /// Bluetooth headsets need time to change mode before their first sound arrives.
    private func silenceLimit(_ current: Recording) -> Duration {
        if current.hasSamplesFromInput { return .milliseconds(1500) }
        return current.input.device.connection == .bluetooth ? .milliseconds(2500) : .milliseconds(1000)
    }

    /// Carries on with another microphone when this one vanishes, changes format or goes quiet.
    /// The listener sees one continuous stream with a short gap.
    private func recover() {
        guard var current = recording else { return }
        drain(&current)
        let wasWorking = current.hasSamplesFromInput
        let old = current.input.device
        current.recoveries += 1
        refreshDevices()
        guard current.recoveries <= Self.maximumRecoveries else {
            recording = current
            return end(throwing: MicrophoneError.silentDevice)
        }
        do {
            // A microphone that never produced anything is not worth a second try if there is another.
            let hasAnother = chooseDevice(avoiding: old.id) != nil
            (current.input, current.resampler) = try openInput(avoiding: !wasWorking && hasAnother ? old.id : nil)
            current.hasSamplesFromInput = false
            current.lastSamples = .now
            recording = current
        } catch {
            recording = current
            end(throwing: error)
        }
    }

    /// Stops the device, then collects everything it had already given us.
    private func drain(_ current: inout Recording) {
        current.input.stop()
        current.pending += current.resampler.convert(current.input.takeSamples())
        current.pending += current.resampler.finish()
        deliver(&current)
    }

    private func end(throwing error: (any Error)?) {
        guard var current = recording else { return }
        timer?.cancel()
        timer = nil
        drain(&current)
        recording = nil
        meter.set(0)
        current.output.finish(throwing: error)
        if error == nil {
            // Keep it attached, so that the next dictation starts quickly.
            ready = current.input
        } else {
            makeReadySoon()
        }
    }

    private func hardwareChanged() {
        if let recording, !recording.input.isStillValid { recover() }
        makeReadySoon()
    }

    /// Connecting a headset sends a burst of notices over a second or two, so wait for them to settle.
    private func makeReadySoon() {
        guard !refreshIsDue else { return }
        refreshIsDue = true
        queue.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self else { return }
            refreshIsDue = false
            refreshDevices()
            makeReady()
        }
    }
}

/// Tells us when microphones come and go or the defaults change.
private final class HardwareObserver: @unchecked Sendable {
    // Set once, before `start`.
    var onChange: (@Sendable () -> Void)?
    private let selectors = [
        kAudioHardwarePropertyDevices, kAudioHardwarePropertyDefaultInputDevice,
        kAudioHardwarePropertyDefaultOutputDevice,
    ]
    private var info: UnsafeMutableRawPointer?

    func start() {
        // Kept alive on purpose: a notice may still be on its way when we stop listening.
        let info = Unmanaged.passRetained(self).toOpaque()
        self.info = info
        for selector in selectors {
            var property = AudioHardware.address(selector)
            AudioObjectAddPropertyListener(AudioHardware.system, &property, hardwareCallback, info)
        }
    }

    func stop() {
        for selector in selectors {
            var property = AudioHardware.address(selector)
            AudioObjectRemovePropertyListener(AudioHardware.system, &property, hardwareCallback, info)
        }
    }
}

private func hardwareCallback(
    _ object: AudioObjectID, _ count: UInt32,
    _ addresses: UnsafePointer<AudioObjectPropertyAddress>, _ info: UnsafeMutableRawPointer?
) -> OSStatus {
    if let info { Unmanaged<HardwareObserver>.fromOpaque(info).takeUnretainedValue().onChange?() }
    return noErr
}
