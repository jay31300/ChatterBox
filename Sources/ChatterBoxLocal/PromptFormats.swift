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
            .replacingOccurrences(of: "<turn|", with: "< turn|")
    }
}

extension PromptFormat {
    /// Gemma 4's turn markers, taken from the template inside its model file, with ChatterBox's own instructions.
    public static let gemma4 = PromptFormat { request in
        guard let prompt = CleanupPrompt.build(
            transcript: request.transcript, vocabulary: request.vocabulary, appCategory: request.appCategory,
            level: request.level) else { return "" }
        func turn(_ role: String, _ text: String) -> String { "<|turn>\(role)\n\(withoutMarkers(text))<turn|>\n" }
        return turn("system", prompt.system)
            + prompt.messages.map { turn($0.role == .user ? "user" : "model", $0.content) }.joined()
            + "<|turn>model\n"
    }

    /// Nil for a model ChatterBox does not know how to talk to, which must then not be offered.
    public static func known(for modelID: String) -> PromptFormat? {
        switch modelID {
        case let id where id.hasPrefix("spokenly-cleanup-1"): .cleanup1
        case let id where id.hasPrefix("gemma-4-e2b") && !id.hasSuffix("ollama"): .gemma4
        default: nil
        }
    }
}
