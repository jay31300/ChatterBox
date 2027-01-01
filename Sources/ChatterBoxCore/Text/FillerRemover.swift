import Foundation

/// Removes only what is safe to remove without understanding the sentence.
/// "like", "actually" and "I mean" are left for the model, which can read context.
public struct FillerRemover: Sendable {
    public init() {}

    public func clean(_ text: String) -> String {
        var s = Segmented(text)
        clean(&s)
        return s.words.isEmpty && s.lead.allSatisfy({ $0.isWhitespace || ",.?!…-".contains($0) }) ? "" : s.text
    }

    func clean(_ s: inout Segmented) {
        removeFillers(&s)
        removeFalseStarts(&s)
        removeRepeats(&s)
        removeRepeatedNegations(&s)
    }

    private static let negations = CommonWords.set(
        "not don't doesn't didn't won't can't cannot shouldn't wouldn't couldn't isn't aren't wasn't never")

    /// "do not, do not" is one instruction stumbled over. "not not" stays, as it can be meant.
    private func removeRepeatedNegations(_ s: inout Segmented) {
        var i = 0
        while i < s.words.count {
            var removed = false
            for length in [3, 2] where i + 2 * length <= s.words.count
                && s.words[i].lower == s.words[i + length].lower {
                let first = s.words[i..<(i + length)].map(\.lower)
                guard first == s.words[(i + length)..<(i + 2 * length)].map(\.lower),
                      first.contains(where: Self.negations.contains), Set(first).count > 1,
                      s.words[i..<(i + 2 * length - 1)].allSatisfy({ Self.softGap($0.after) && !$0.isProtected })
                else { continue }
                s.words[i + length - 1].after = s.words[i + 2 * length - 1].after
                s.words.removeSubrange((i + length)..<(i + 2 * length))
                removed = true
                break
            }
            if !removed { i += 1 }
        }
    }

    static func isFiller(_ word: Word) -> Bool {
        guard !word.isProtected else { return false }
        // "ER", "UM" and "UH" in capitals are initialisms.
        if word.text.count > 1 && word.text.allSatisfy({ $0.isUppercase }) { return false }
        let w = word.lower
        // "err" is a verb.
        if w == "err" { return false }
        guard let first = w.first, first == "u" || first == "e", w.count >= 2 else { return false }
        var runs: [Character] = []
        for c in w where runs.last != c { runs.append(c) }
        return ["um", "uh", "uhm", "er", "erm"].contains(String(runs))
    }

    private func removeFillers(_ s: inout Segmented) {
        var i = 0
        while i < s.words.count {
            if Self.isFiller(s.words[i]) {
                Self.remove(&s, at: i, count: 1)
            } else {
                i += 1
            }
        }
    }

    /// Takes words out and repairs the punctuation and capital around the hole.
    static func remove(_ s: inout Segmented, at index: Int, count: Int) {
        let wasStart = s.startsSentence(index)
        let removed = s.words[index]
        let tail = s.words[index + count - 1].after
        s.words.removeSubrange(index..<(index + count))
        if index == 0 {
            // Punctuation that belonged to the removed word goes with it.
            s.lead += String(tail.drop { $0.isWhitespace || ",.;:!?…-\u{2014}\u{2013}".contains($0) })
        } else {
            s.words[index - 1].after = merge(s.words[index - 1].after, tail, atEnd: index == s.words.count)
        }
        if wasStart, removed.text.first?.isUppercase == true, index < s.words.count,
           !s.words[index].isProtected, s.words[index].text.isPlainLowercase {
            s.words[index].text = s.words[index].text.capitalisedFirst
        }
    }

    private static func merge(_ before: String, _ after: String, atEnd: Bool) -> String {
        let punctuation = ",.;:!?…-\u{2014}\u{2013}"
        let terminal = ".!?…"
        var result: String
        if after.contains(where: { terminal.contains($0) }) && !before.contains(where: { terminal.contains($0) }) {
            // "I think, uh." ends the sentence where the filler did.
            result = after
        } else if before.contains(where: { punctuation.contains($0) }) {
            result = before
        } else {
            let extra = before.filter { !$0.isWhitespace }
            let rest = after.filter { !punctuation.contains($0) }
            result = extra.isEmpty ? rest : before + rest.drop { $0.isWhitespace }
            if result.isEmpty && !atEnd { result = " " }
        }
        if (before + after).contains("\n") && !result.contains("\n") { result += "\n" }
        if atEnd { while result.last == " " { result.removeLast() } }
        return result
    }

    private static let falseStartSubjects = CommonWords.set(
        "i we you they he she it i'm we're you're they're it's there's i'll we'll can could should")
    private static let falseStartSeconds = CommonWords.set(
        "was were am is are have had will would think want need just can could should might don't didn't going i we you they it")
    private static let falseStartThirds = CommonWords.set("to the a going gonna be not just")

    private static func softGap(_ gap: String) -> Bool {
        !gap.contains("\n") && gap.allSatisfy { $0.isWhitespace || ",-\u{2014}\u{2013}…".contains($0) || $0 == "." } &&
            (!gap.contains(".") || gap.contains("..."))
    }

    /// "I was I was going" becomes "I was going". Needs a following word, so a
    /// sentence said twice on purpose survives.
    private func removeFalseStarts(_ s: inout Segmented) {
        var i = 0
        while i < s.words.count {
            var removed = false
            for length in [3, 2] where i + 2 * length < s.words.count
                && s.words[i].lower == s.words[i + length].lower && Self.falseStartSubjects.contains(s.words[i].lower) {
                let first = s.words[i..<(i + length)].map(\.lower)
                let second = s.words[(i + length)..<(i + 2 * length)].map(\.lower)
                guard first == second,
                      Self.falseStartSeconds.contains(first[1]),
                      length == 2 || Self.falseStartThirds.contains(first[2]),
                      !["i know", "i do"].contains(first.joined(separator: " ")),
                      s.words[i..<(i + 2 * length)].allSatisfy({ !$0.isProtected }),
                      s.words[i..<(i + 2 * length - 1)].allSatisfy({ Self.softGap($0.after) }),
                      Self.softGap(s.words[i + 2 * length - 1].after)
                else { continue }
                // Keep the first copy's casing and the second copy's following gap.
                for k in 0..<length {
                    s.words[i + length + k].text = s.words[i + k].text
                }
                s.words.removeSubrange(i..<(i + length))
                removed = true
                break
            }
            if !removed { i += 1 }
        }
    }

    // "that that", "had had", "you you", "is is", "in in" and emphasis words can all be meant.
    private static let stutterWords = CommonWords.set(
        "the a an i we they he she and but to of for with my your our their this i'm it's we're they're i'll")
    private static let stutterExceptions: [String: Set<String>] = [
        "to": CommonWords.set("talk talking spoke speak speaking listen refer referred lead point get got went come came"),
        "for": CommonWords.set("ask asked wait waiting look looking pay paid"),
        "with": CommonWords.set("go come work deal"),
        "of": CommonWords.set("think thinking thought speak speaking"),
    ]

    private func removeRepeats(_ s: inout Segmented) {
        var i = 0
        while i + 1 < s.words.count {
            let a = s.words[i], b = s.words[i + 1]
            let previous = i > 0 ? s.words[i - 1].lower : ""
            // "A" after "a" is a grade or a label; "The Who" after "the" is a name.
            // A capital mid-sentence marks a label, as in "grade A a week ago".
            let label = a.lower != "i" && !a.lower.hasPrefix("i'") && a.text.first?.isUppercase == true
                && !s.startsSentence(i)
            let sameCase = b.text == a.text || b.text.isPlainLowercase || a.lower == "i" || a.lower.hasPrefix("i'")
            if a.lower == b.lower, Self.stutterWords.contains(a.lower), sameCase, !label, !a.isProtected, !b.isProtected,
               Self.softGap(a.after), !(Self.stutterExceptions[a.lower]?.contains(previous) ?? false) {
                s.words[i].after = b.after
                s.words.remove(at: i + 1)
            } else {
                i += 1
            }
        }
    }
}
