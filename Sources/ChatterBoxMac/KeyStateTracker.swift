import Foundation

public enum DictationKey: String, Sendable, Codable, CaseIterable {
    case fn, rightOption

    public var keyCode: Int64 { self == .fn ? 63 : 61 }

    func isDown(flags: UInt64) -> Bool {
        switch self {
        case .fn:
            return flags & ModifierBits.fn != 0
        case .rightOption:
            // Some keyboards do not say which Option key it was. Fall back to "an Option key".
            if flags & (ModifierBits.leftOption | ModifierBits.rightOption) == 0 {
                return flags & ModifierBits.anyOption != 0
            }
            return flags & ModifierBits.rightOption != 0
        }
    }
}

/// Bits in an event's flags. The low ones say which side of the keyboard was pressed.
enum ModifierBits {
    static let leftControl: UInt64 = 0x1
    static let leftShift: UInt64 = 0x2
    static let rightShift: UInt64 = 0x4
    static let leftCommand: UInt64 = 0x8
    static let rightCommand: UInt64 = 0x10
    static let leftOption: UInt64 = 0x20
    static let rightOption: UInt64 = 0x40
    static let rightControl: UInt64 = 0x2000
    static let anyOption: UInt64 = 0x80000
    static let fn: UInt64 = 0x800000
    /// Shift, Control, Option and Command, whichever side.
    static let chord: UInt64 = 0x1E0000
}

public struct MacKeyEvent: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        /// `hardwareAgrees` is false when the physical key state could not be read, which means
        /// a lost release cannot be detected for this press.
        case down(DictationKey, hardwareAgrees: Bool)
        /// `recovered` means the release was missed and worked out afterwards.
        case up(DictationKey, recovered: Bool)
        /// Some other key. Which one is deliberately not reported.
        case otherKeyDown
        case escape(swallowed: Bool)
        /// The tap started or stopped receiving events.
        case listening(Bool)
    }

    public let kind: Kind
    public let time: ContinuousClock.Instant

    public init(kind: Kind, time: ContinuousClock.Instant = .now) {
        self.kind = kind
        self.time = time
    }
}

/// Turns raw key codes into the few facts we need. Keeps only whether the dictation keys are held.
struct KeyStateTracker {
    struct Raw {
        enum Kind { case keyDown, flagsChanged }
        var kind: Kind
        var keyCode: Int64
        var flags: UInt64 = 0
        var isRepeat = false
    }

    typealias PhysicalState = (DictationKey) -> Bool

    static let escapeCode: Int64 = 53
    /// The Globe key's hidden second code, then volume up, volume down and mute.
    static let ignoredCodes: Set<Int64> = [179, 72, 73, 74]

    private static let otherModifiers: [Int64: UInt64] = [
        54: ModifierBits.rightCommand, 55: ModifierBits.leftCommand,
        56: ModifierBits.leftShift, 60: ModifierBits.rightShift,
        58: ModifierBits.leftOption, 61: ModifierBits.rightOption,
        59: ModifierBits.leftControl, 62: ModifierBits.rightControl,
    ]

    let keys: Set<DictationKey>
    /// While true, Esc is reported as Esc. Otherwise it is just another key.
    var reportsEscape = false
    private(set) var held: Set<DictationKey> = []
    /// Presses the hardware has confirmed. Only these may be ended by a hardware check, so that a
    /// Mac where the check does not work never cuts a dictation short.
    private var confirmed: Set<DictationKey> = []
    private var missedChecks: [DictationKey: Int] = [:]

    init(keys: Set<DictationKey>) {
        self.keys = keys
    }

    mutating func handle(_ raw: Raw, physicallyDown: PhysicalState) -> [MacKeyEvent.Kind] {
        switch raw.kind {
        case .keyDown:
            if raw.isRepeat || Self.ignoredCodes.contains(raw.keyCode) { return [] }
            if raw.keyCode == Self.escapeCode, reportsEscape { return [.escape(swallowed: false)] }
            return [.otherKeyDown]
        case .flagsChanged:
            if let key = keys.first(where: { $0.keyCode == raw.keyCode }) {
                return key.isDown(flags: raw.flags) ? press(key, physicallyDown) : release(key, recovered: false)
            }
            guard let bit = Self.otherModifiers[raw.keyCode], raw.flags & bit != 0 else { return [] }
            return [.otherKeyDown]
        }
    }

    /// Ends presses whose release never arrived. Needs two failed checks in a row.
    mutating func reconcile(physicallyDown: PhysicalState) -> [MacKeyEvent.Kind] {
        var events: [MacKeyEvent.Kind] = []
        for key in held {
            if physicallyDown(key) {
                confirmed.insert(key)
                missedChecks[key] = 0
            } else if confirmed.contains(key) {
                missedChecks[key, default: 0] += 1
                if missedChecks[key, default: 0] >= 2 { events += release(key, recovered: true) }
            }
        }
        return events
    }

    /// The tap is gone, so nothing will tell us about a release.
    mutating func releaseAll() -> [MacKeyEvent.Kind] {
        var events: [MacKeyEvent.Kind] = []
        for key in held { events += release(key, recovered: true) }
        return events
    }

    /// Best answer to "is it still held?", trusting the hardware only once it has proved itself.
    func isHeld(_ key: DictationKey, physicallyDown: PhysicalState) -> Bool {
        held.contains(key) && (physicallyDown(key) || !confirmed.contains(key))
    }

    private mutating func press(_ key: DictationKey, _ physicallyDown: PhysicalState) -> [MacKeyEvent.Kind] {
        // A second press with no release between them proves the release was lost.
        let lost = release(key, recovered: true)
        held.insert(key)
        let agrees = physicallyDown(key)
        if agrees { confirmed.insert(key) }
        return lost + [.down(key, hardwareAgrees: agrees)]
    }

    private mutating func release(_ key: DictationKey, recovered: Bool) -> [MacKeyEvent.Kind] {
        guard held.remove(key) != nil else { return [] }
        confirmed.remove(key)
        missedChecks[key] = nil
        return [.up(key, recovered: recovered)]
    }
}
