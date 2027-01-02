import Foundation

/// Adjusts a finished dictation to the text around the cursor. Kept apart from the
/// other rules because that text is only known at the moment of insertion.
public enum CursorFit {
    /// Words safe to lower-case mid-sentence. Anything else might be a name.
    private static let lowerable = CommonWords.set("""
    a about after all also an and any are as at be because been before but by can could do does for from had has have
    he her here his how if in into is it it's its just maybe more my no not now of on only or our over please she so
    some than that that's the their them then there there's these they this those to too under until very was we
    were what when where whether which while who why with without would you your yes
    """)

    public static func fit(_ text: String, before: String?, after: String?) -> String {
        var s = Segmented(text)
        guard !s.words.isEmpty || !s.lead.isEmpty else { return text }

        if let before, !s.words.isEmpty, s.lead.isEmpty, !s.words[0].isProtected {
            let prior = before.reversed().first { !$0.isWhitespace || $0.isNewline }
            let startsSentence = prior == nil || prior.map { ".?!…".contains($0) || $0.isNewline } == true
            let word = s.words[0].text
            if startsSentence {
                if word.isPlainLowercase { s.words[0].text = word.capitalisedFirst }
            } else if word.isPlainCapitalised && lowerable.contains(s.words[0].lower) {
                s.words[0].text = word.lowercasedFirst
            }
        }

        var out = s.text
        if let after, let next = after.first(where: { $0 != " " && $0 != "\t" }) {
            if next.isLowercase || next.isNumber || ".,;:?!)".contains(next) {
                if endsWithSingleStop(s) { out.removeLast() }
            }
            if let touching = after.first, touching.isLetter || touching.isNumber, out.last?.isWhitespace == false {
                out += " "
            }
        }
        if let before, needsSpace(after: before, before: out) { out = " " + out }
        return out
    }

    /// The text without its last full stop, or nil if it does not end in a plain one.
    public static func withoutLastStop(_ text: String) -> String? {
        endsWithSingleStop(Segmented(text)) ? String(text.dropLast()) : nil
    }

    private static func endsWithSingleStop(_ s: Segmented) -> Bool {
        guard let last = s.words.last, last.after == "." else { return false }
        // "p.m." and "etc." keep theirs.
        return !last.text.contains(".") && !["etc", "vs", "approx"].contains(last.lower)
    }

    private static func needsSpace(after before: String, before text: String) -> Bool {
        guard let last = before.last, let first = text.first else { return false }
        if last.isWhitespace || first.isWhitespace || ".,;:?!)]}%".contains(first) { return false }
        if "([{“‘-/@#$_`".contains(last) { return false }
        // A straight quote is opening when it is the odd one out.
        if last == "\"" { return before.filter { $0 == "\"" }.count % 2 == 0 }
        return true
    }
}
