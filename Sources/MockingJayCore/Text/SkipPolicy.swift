import Foundation

/// Decides whether the rules' text is already good enough to insert.
public struct SkipPolicy: Sendable {
    public var maxWords: Int

    public init(maxWords: Int = 20) { self.maxWords = maxWords }

    private static let spoken = PhraseList([
        "comma", "full stop", "period", "question mark", "exclamation mark", "exclamation point", "colon",
        "semicolon", "new line", "next line", "newline", "new paragraph", "line break", "bullet", "bullet point",
        "open bracket", "close bracket", "open quote", "close quote", "quote unquote", "hyphen", "dash", "slash",
        "at sign", "dot com", "dot au", "smiley face", "emoji", "press enter",
        "percent", "dollars", "like you know",
    ])
    private static let listWords = CommonWords.set("first firstly second secondly third thirdly next finally lastly")

    public func shouldSkip(_ text: String, category: AppCategory) -> Bool {
        let s = Segmented(text)
        if s.words.isEmpty { return true }
        if s.words.count > maxWords { return false }
        if !CorrectionCue.detect(s).isEmpty { return false }
        if FillerRemover().clean(text) != text { return false }

        let lower = s.words.map(\.lower)
        if !Self.spoken.words(in: lower).isEmpty { return false }
        if lower.filter({ Self.listWords.contains($0) }).count >= 2 { return false }
        // Spoken numbers need formatting; a lone "one" usually does not.
        if lower.contains(where: { NumberParser.isNumberWord($0) && $0 != "one" }) { return false }
        if s.words.contains(where: { $0.text == "i" || $0.text.hasPrefix("i'") }) { return false }
        // Word pairs the repeat rules kept on purpose may still be stumbles.
        for i in lower.indices.dropFirst() where lower[i] == lower[i - 1] { return false }

        if category == .code || category == .terminal { return true }
        if let first = s.words.first, !first.isProtected, first.text.first?.isLowercase == true,
           first.text.isPlainLowercase { return false }
        if category == .personalChat || category == .workChat { return true }
        guard let last = text.last(where: { !$0.isWhitespace }) else { return true }
        // An emoji or closing bracket also counts as finished.
        return !(last.isLetter || last.isNumber || ",;:-".contains(last))
    }
}
