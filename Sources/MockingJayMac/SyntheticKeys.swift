import CoreGraphics
import Foundation

/// Posts key presses. macOS drops them without an error unless we have full system control.
@MainActor
enum SyntheticKeys {
    /// Marks our own events, so that our key listener ignores them.
    nonisolated static let tag: Int64 = 0x4342_4F58

    /// Returns false only when the events could not be built.
    static func postCommand(_ character: Character, shift: Bool = false) -> Bool {
        guard let code = KeyboardLayout.keyCode(for: character),
              let down = makeEvent(code, isDown: true),
              let up = makeEvent(code, isDown: false) else { return false }
        // Some toolkits need the bit for the left Command key as well as the general one.
        var flags = CGEventFlags.maskCommand.rawValue | ModifierBits.leftCommand
        if shift { flags |= CGEventFlags.maskShift.rawValue | ModifierBits.leftShift }
        for event in [down, up] {
            event.flags = CGEventFlags(rawValue: flags)
            // At this level rather than the hardware level, which can leave Command stuck down.
            event.post(tap: .cgSessionEventTap)
        }
        return true
    }

    /// Types one short piece of text, at most `TypedText.maximumUnits` long.
    static func type(_ piece: String) -> Bool {
        let units = Array(piece.utf16)
        guard let down = makeEvent(0, isDown: true), let up = makeEvent(0, isDown: false) else { return false }
        for event in [down, up] {
            event.flags = []
            event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            event.post(tap: .cgSessionEventTap)
        }
        return true
    }

    /// Waits for the user to let go of Shift, Control, Option and Command, but not for long.
    static func waitForModifiersToLift(upTo limit: Duration) async {
        let deadline = ContinuousClock.now + limit
        while CGEventSource.flagsState(.hidSystemState).rawValue & ModifierBits.chord != 0,
              ContinuousClock.now < deadline {
            await pause(.milliseconds(15))
        }
    }

    private static func makeEvent(_ code: CGKeyCode, isDown: Bool) -> CGEvent? {
        let source = CGEventSource(stateID: .combinedSessionState)
        // The default would ignore the user's real key presses for a moment after ours.
        source?.localEventsSuppressionInterval = 0
        let event = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: isDown)
        event?.setIntegerValueField(.eventSourceUserData, value: tag)
        return event
    }
}

/// Sleeps even when the surrounding task is cancelled. A paste that has been sent must still be
/// followed through, or the user's clipboard would not be restored.
func pause(_ duration: Duration) async {
    let parts = duration.components
    let seconds = Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
        DispatchQueue.global(qos: .userInteractive).asyncAfter(deadline: .now() + seconds) {
            continuation.resume()
        }
    }
}
