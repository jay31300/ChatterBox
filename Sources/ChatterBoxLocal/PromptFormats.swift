import ChatterBoxCore
import Foundation

extension PromptFormat {
    /// Spokenly Cleanup 1 is a completion model with its own two-line format, from its model card.
    /// It takes the app's name but no instructions, so the level and vocabulary cannot be passed; the output
    /// check covers names.
    public static let cleanup1 = PromptFormat(stops: ["\ntext:"]) { request in
        // Example apps from its card, one for each kind of app. The real app's name is not needed.
        let app: String? = switch request.appCategory {
        case .email: "Mail"
        case .workChat: "Slack"
        case .personalChat: "Messages"
        case .aiChat: "ChatGPT"
        case .code: "Xcode"
        case .terminal: "Terminal"
        case .document: "Pages"
        case .other: nil
        }
        let oneLine = request.transcript.split(whereSeparator: \.isNewline).joined(separator: " ")
        return (app.map { "app: \($0)\n" } ?? "") + "text: \(withoutMarkers(oneLine))\nout:"
    }

    /// Breaks up anything that looks like a control marker, so dictated text cannot end its own turn.
    static func withoutMarkers(_ text: String) -> String {
        text.replacingOccurrences(of: "<|", with: "< |").replacingOccurrences(of: "|>", with: "| >")
    }
}
