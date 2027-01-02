import AppKit

/// The colours of the app: white light with a blue halo, like the light under a Mac's keys.
public enum Glow {
    /// Behind white words on buttons, so it stays dark enough in both appearances.
    public static let button = NSColor(srgbRed: 0.12, green: 0.42, blue: 0.9, alpha: 1)
    /// Symbols, switches and the words on lesser buttons. Paler in dark windows, where the button blue is hard to read.
    public static let accent = dynamic(light: (0.12, 0.42, 0.9), dark: (0.47, 0.74, 1))
    public static let top = dynamic(light: (0.988, 0.996, 1), dark: (0.05, 0.08, 0.14))
    public static let bottom = dynamic(light: (0.89, 0.945, 1), dark: (0.06, 0.115, 0.22))
    public static let halo = NSColor(srgbRed: 0.3, green: 0.64, blue: 1, alpha: 1)
    public static let card = dynamic(light: (1, 1, 1), dark: (0.09, 0.145, 0.25))
    public static let edge = dynamic(light: (0.76, 0.875, 1), dark: (0.17, 0.27, 0.43))

    // The pill floats over other apps, so it looks the same whatever their colours are.
    static let plate = NSColor(srgbRed: 0.965, green: 0.985, blue: 1, alpha: 0.98)
    static let plateEdge = NSColor(srgbRed: 0.55, green: 0.78, blue: 1, alpha: 1)
    static let handle = NSColor(srgbRed: 0.47, green: 0.74, blue: 1, alpha: 1)
    static let ink = NSColor(srgbRed: 0.05, green: 0.16, blue: 0.4, alpha: 1)

    private static func dynamic(light: (CGFloat, CGFloat, CGFloat), dark: (CGFloat, CGFloat, CGFloat)) -> NSColor {
        NSColor(name: nil) { appearance in
            let (red, green, blue) = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: red, green: green, blue: blue, alpha: 1)
        }
    }
}
