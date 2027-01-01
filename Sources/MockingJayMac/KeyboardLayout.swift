@preconcurrency import Carbon.HIToolbox
import Foundation

/// Finds which physical key types a letter, because Cmd+V is posted by key code and the V key
/// moves on layouts such as Dvorak. macOS only allows these calls on the main thread.
@MainActor
enum KeyboardLayout {
    private static let ansiCodes: [Character: CGKeyCode] = ["v": 9, "z": 6]

    static func keyCode(for character: Character) -> CGKeyCode? {
        // With Command held first: some layouts switch to QWERTY for shortcuts.
        layoutKeyCode(for: character, modifiers: UInt32(cmdKey >> 8) & 0xFF)
            ?? layoutKeyCode(for: character, modifiers: 0)
            ?? ansiCodes[character]
    }

    private static func layoutKeyCode(for character: Character, modifiers: UInt32) -> CGKeyCode? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        let wanted = String(character)
        return data.withUnsafeBytes { bytes -> CGKeyCode? in
            guard let layout = bytes.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return nil }
            for code in UInt16(0)..<128 {
                var deadKeys: UInt32 = 0
                var length = 0
                var characters = [UniChar](repeating: 0, count: 4)
                let status = UCKeyTranslate(
                    layout, code, UInt16(kUCKeyActionDown), modifiers, UInt32(LMGetKbdType()),
                    OptionBits(1), // No dead keys.
                    &deadKeys, characters.count, &length, &characters)
                guard status == noErr, length > 0 else { continue }
                if String(decoding: characters.prefix(length), as: UTF16.self).lowercased() == wanted {
                    return CGKeyCode(code)
                }
            }
            return nil
        }
    }
}
