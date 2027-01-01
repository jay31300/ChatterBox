import ChatterBoxCore
import Foundation

extension PromptFormat {
    /// Spokenly Cleanup 1 is a completion model with its own two-line format, from its model card.
    /// It takes no instructions, so the level and vocabulary cannot be passed; the output check covers names.
    public static let cleanup1 = PromptFormat(stops: ["\ntext:"]) { request in
        let oneLine = request.transcript.split(whereSeparator: \.isNewline).joined(separator: " ")
        return "text: \(withoutMarkers(oneLine))\nout:"
    }

    /// Breaks up anything that looks like a control marker, so dictated text cannot end its own turn.
    static func withoutMarkers(_ text: String) -> String {
        text.replacingOccurrences(of: "<|", with: "< |").replacingOccurrences(of: "|>", with: "| >")
    }
}
