import CoreAudio
import Foundation

struct AudioInputDevice: Sendable, Equatable {
    enum Connection: Sendable, Equatable { case builtIn, bluetooth, other }

    var id: AudioObjectID
    var uid: String
    var name: String
    var connection: Connection
}

/// A snapshot, so that pressing the key never has to ask every device a question.
struct AudioDeviceList: Sendable, Equatable {
    var inputs: [AudioInputDevice] = []
    var defaultInput: AudioObjectID?
    var outputIsBluetooth = false

    /// Using a Bluetooth headset's microphone drops its sound to phone quality and starts slowly,
    /// so the built-in one is used instead unless the user picked a microphone themselves.
    func choose(preferredUID: String? = nil, avoiding avoided: AudioObjectID? = nil) -> AudioInputDevice? {
        let usable = inputs.filter { $0.id != avoided }
        if let preferredUID, let preferred = usable.first(where: { $0.uid == preferredUID }) { return preferred }
        let standard = usable.first { $0.id == defaultInput }
        let builtIn = usable.first { $0.connection == .builtIn }
        if outputIsBluetooth || standard?.connection == .bluetooth, let builtIn { return builtIn }
        return standard ?? builtIn ?? usable.first
    }
}

enum AudioHardware {
    static let system = AudioObjectID(kAudioObjectSystemObject)

    static func address(
        _ selector: AudioObjectPropertySelector,
        _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    static func currentDevices() -> AudioDeviceList {
        let output: AudioObjectID? = value(system, address(kAudioHardwarePropertyDefaultOutputDevice), default: 0)
        return AudioDeviceList(
            inputs: objectIDs(system, address(kAudioHardwarePropertyDevices)).compactMap(inputDevice),
            defaultInput: value(system, address(kAudioHardwarePropertyDefaultInputDevice), default: 0),
            outputIsBluetooth: output.map { connection(of: $0) == .bluetooth } ?? false)
    }

    static func isAlive(_ device: AudioObjectID) -> Bool {
        let alive: UInt32? = value(device, address(kAudioDevicePropertyDeviceIsAlive), default: 0)
        return alive == 1
    }

    /// The format the device hands to our callback.
    static func inputFormat(of device: AudioObjectID) -> AudioStreamBasicDescription? {
        let streams = objectIDs(device, address(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeInput))
        guard let first = streams.first else { return nil }
        return value(first, address(kAudioStreamPropertyVirtualFormat), default: AudioStreamBasicDescription())
    }

    private static func objectIDs(
        _ object: AudioObjectID, _ property: AudioObjectPropertyAddress
    ) -> [AudioObjectID] {
        var property = property
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &property, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(object, &property, 0, nil, &size, &ids) == noErr else { return [] }
        return Array(ids.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
    }

    private static func inputDevice(_ id: AudioObjectID) -> AudioInputDevice? {
        guard inputFormat(of: id) != nil, let uid = string(id, kAudioDevicePropertyDeviceUID) else { return nil }
        return AudioInputDevice(
            id: id, uid: uid, name: string(id, kAudioObjectPropertyName) ?? "Microphone", connection: connection(of: id))
    }

    private static func connection(of device: AudioObjectID) -> AudioInputDevice.Connection {
        let transport: UInt32? = value(device, address(kAudioDevicePropertyTransportType), default: 0)
        switch transport ?? 0 {
        case kAudioDeviceTransportTypeBuiltIn: return .builtIn
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: return .bluetooth
        default: return .other
        }
    }

    /// Only for plain C values. Strings go through `string`.
    private static func value<T>(
        _ object: AudioObjectID, _ property: AudioObjectPropertyAddress, default initial: T
    ) -> T? {
        var property = property
        var result = initial
        var size = UInt32(MemoryLayout<T>.size)
        let status = withUnsafeMutablePointer(to: &result) {
            AudioObjectGetPropertyData(object, &property, 0, nil, &size, $0)
        }
        return status == noErr ? result : nil
    }

    private static func string(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var property = address(selector)
        var result: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = withUnsafeMutablePointer(to: &result) {
            AudioObjectGetPropertyData(object, &property, 0, nil, &size, $0)
        }
        // The caller owns the string Core Audio returns.
        guard status == noErr, let result else { return nil }
        return result.takeRetainedValue() as String
    }
}
