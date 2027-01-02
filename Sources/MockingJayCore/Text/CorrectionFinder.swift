import Foundation

/// A word the user put right after dictating it. The only thing ever kept from an edit.
public struct LearnedWord: Sendable, Equatable, Hashable {
    /// The spelling the user wants.
    public var term: String
    /// What was heard, when it is safe to rewrite it every time. Nil for "zero" corrected to "Xero",
    /// because rewriting every "zero" would do more harm than good.
    public var heardAs: String?

    public init(term: String, heardAs: String? = nil) {
        self.term = term
        self.heardAs = heardAs
    }
}

/// Compares a dictation with the same place in the field later, and picks out corrected names and
/// unusual words. Rewording, grammar and slips are ignored: a wrong suggestion costs more than a missed one.
public struct CorrectionFinder: Sendable {
    public enum Result: Sendable, Equatable {
        case words([LearnedWord])
        /// Most of the dictation is no longer there. It was probably sent, deleted or rewritten.
        case gone
    }

    private static let longestPhrase = 3
    private static let longestTerm = 30
    private static let closeEnough = 0.6
    /// A longer run of changed words is a rewrite, not a correction.
    private static let longestChange = 12

    private let old: Segmented
    private let region: Range<Int>
    private let spoken: Set<String>

    /// `dictated` is the part of `window` that was spoken, in UTF-16 units. `spoken` limits suggestions to
    /// words MockingJay itself put there, in lower case.
    public init(window: String, dictated: Range<Int>, spoken: Set<String>) {
        old = Segmented(window)
        self.spoken = spoken
        var inside: [Int] = []
        var offset = old.lead.utf16.count
        for (index, word) in old.words.enumerated() {
            let end = offset + word.text.utf16.count
            if offset >= dictated.lowerBound, end <= dictated.upperBound { inside.append(index) }
            offset = end + word.after.utf16.count
        }
        region = inside.first.flatMap { first in inside.last.map { first..<($0 + 1) } } ?? 0..<0
    }

    public static func words(in text: String) -> Set<String> { Set(Segmented(text).words.map(\.lower)) }

    /// `isKnown` says whether a lower-case word is ordinary English.
    public func compare(with current: String, isKnown: (String) -> Bool) -> Result {
        guard !region.isEmpty else { return .gone }
        let new = Segmented(current)
        var found: [LearnedWord] = []
        var unexplained = 0
        for change in Self.changes(from: old.words.map(\.text), to: new.words.map(\.text)) {
            let mine = change.old.clamped(to: region)
            guard !mine.isEmpty else { continue }
            guard mine.count <= Self.longestChange, change.new.count <= Self.longestChange else {
                unexplained += mine.count
                continue
            }
            for pair in pairs(mine, change.new, in: new) {
                guard let match = pair.new else {
                    unexplained += pair.old.count
                    continue
                }
                let word = learned(pair.old, match, in: new, isKnown: isKnown)
                if let word, !found.contains(where: { $0.term == word.term }) { found.append(word) }
            }
        }
        return unexplained * 2 > region.count ? .gone : .words(found)
    }

    // MARK: Matching

    private struct Pair { var old: Range<Int>; var new: Range<Int>? }

    /// Splits one change into phrases that resemble each other. People often correct the last word and
    /// carry on typing, so a correction may have unrelated words beside it.
    private func pairs(_ a: Range<Int>, _ b: Range<Int>, in new: Segmented) -> [Pair] {
        guard !a.isEmpty else { return [] }
        var best: (weight: Double, old: Range<Int>, new: Range<Int>)?
        for from in Self.phrases(a) {
            let heard = Self.joined(old, from)
            for to in Self.phrases(b) {
                let score = Similarity.score(heard, Self.joined(new, to))
                // Weighted by length, so "whisper flow" goes with "Wispr Flow" and not just "flow" with "Flow".
                let weight = score * Double(heard.count)
                if score >= Self.closeEnough, weight > best?.weight ?? 0 { best = (weight, from, to) }
            }
        }
        guard let best else { return [Pair(old: a, new: nil)] }
        return pairs(a.lowerBound..<best.old.lowerBound, b.lowerBound..<best.new.lowerBound, in: new)
            + [Pair(old: best.old, new: best.new)]
            + pairs(best.old.upperBound..<a.upperBound, best.new.upperBound..<b.upperBound, in: new)
    }

    private static func phrases(_ range: Range<Int>) -> [Range<Int>] {
        range.flatMap { start in
            (1...longestPhrase).map { start..<(start + $0) }.filter { $0.upperBound <= range.upperBound }
        }
    }

    private static func joined(_ text: Segmented, _ range: Range<Int>) -> String {
        text.words[range].map(\.lower).joined()
    }

    /// The runs of words that differ, as positions in each list.
    static func changes(from a: [String], to b: [String]) -> [(old: Range<Int>, new: Range<Int>)] {
        var changes: [(old: Range<Int>, new: Range<Int>)] = []
        var oldStart = 0, newStart = 0
        func close(_ i: Int, _ j: Int) {
            if i > oldStart || j > newStart { changes.append((oldStart..<i, newStart..<j)) }
            (oldStart, newStart) = (i + 1, j + 1)
        }
        // Nearly everything is unchanged, so only the middle needs the slow comparison.
        var head = 0
        while head < min(a.count, b.count), a[head] == b[head] { head += 1 }
        var tail = 0
        while tail < min(a.count, b.count) - head, a[a.count - 1 - tail] == b[b.count - 1 - tail] { tail += 1 }
        (oldStart, newStart) = (head, head)
        let rows = a.count - tail - head, columns = b.count - tail - head
        var common = [[Int]](repeating: [Int](repeating: 0, count: columns + 1), count: rows + 1)
        if rows > 0, columns > 0 {
            for i in (0..<rows).reversed() {
                for j in (0..<columns).reversed() {
                    common[i][j] = a[head + i] == b[head + j]
                        ? common[i + 1][j + 1] + 1 : max(common[i + 1][j], common[i][j + 1])
                }
            }
        }
        var i = 0, j = 0
        while i < rows, j < columns {
            if a[head + i] == b[head + j] {
                close(head + i, head + j)
                i += 1
                j += 1
            } else if common[i + 1][j] >= common[i][j + 1] {
                i += 1
            } else {
                j += 1
            }
        }
        close(a.count - tail, b.count - tail)
        return changes
    }

    // MARK: Judging

    private func learned(
        _ from: Range<Int>, _ to: Range<Int>, in new: Segmented, isKnown: (String) -> Bool
    ) -> LearnedWord? {
        var from = from, to = to
        func known(_ word: String) -> Bool {
            CommonWords.ordinary.contains(word) || word.split(separator: "-").allSatisfy { isKnown(String($0)) }
        }
        // "Whisper Flow" to "Wispr Flow" changes one word, but the name is both. Needed only when the
        // word heard is an ordinary one, which could not be rewritten safely by itself.
        if from.count == 1, to.count == 1, known(old.words[from.lowerBound].lower),
           new.words[to.lowerBound].text.isPlainCapitalised, to.upperBound < new.words.count,
           from.upperBound < region.upperBound, new.words[to.lowerBound].after == " ",
           new.words[to.upperBound].text.isPlainCapitalised,
           new.words[to.upperBound].text == old.words[from.upperBound].text {
            from = from.lowerBound..<(from.upperBound + 1)
            to = to.lowerBound..<(to.upperBound + 1)
        }
        let before = old.words[from], after = new.words[to]
        guard before.allSatisfy({ !$0.isProtected && spoken.contains($0.lower) }),
              after.allSatisfy({ !$0.isProtected }),
              // Two words either side of a full stop or a line break are not one name.
              after.dropLast().allSatisfy({ $0.after == " " || $0.after == "-" }),
              before.first?.text.first?.isNumber == false, after.first?.text.first?.isNumber == false
        else { return nil }

        let heard = before.map(\.lower).joined(separator: " ").withoutPossessive
        let term = after.map(\.text).joined(separator: " ").withoutPossessive
        let letters = term.filter(\.isLetter)
        guard letters.count > 1, term.count <= Self.longestTerm else { return nil }

        let heardWords = heard.split(separator: " ").map(String.init)
        let termWords = term.split(separator: " ").map(String.init)
        let heardIsKnown = heardWords.allSatisfy(known)
        let termIsKnown = termWords.allSatisfy { known($0.lowercased()) }
        if heard.filter(\.isLetter) == letters.lowercased(), heardWords.count == termWords.count {
            // Only capitals or punctuation changed. The dictionary ignores capitals when it looks for a
            // word, so learning "Apple" this way would change every "apple".
            let capitals = before.map(\.text).joined(separator: " ").withoutPossessive.filter(\.isLetter)
            guard capitals != letters, !term.isPlainLowercase, !termIsKnown || Self.hasOddCapitals(termWords) else {
                return nil
            }
            return LearnedWord(term: term)
        }

        let isName = termWords.contains { $0.isPlainCapitalised && !CommonWords.ordinary.contains($0.lowercased()) }
            && !new.startsSentence(to.lowerBound)
        guard Self.hasOddCapitals(termWords) || !termIsKnown || isName else { return nil }
        if heardIsKnown, heardWords.count == 1, term.isPlainLowercase, Self.isSlip(heard, term) { return nil }

        // A rewrite is applied to every later dictation, so a phrase people really say must not become one.
        let isSafe = !heardIsKnown || heardWords.count > 1 && !heardWords.contains {
            $0.count < 2 || CommonWords.ordinary.contains($0)
        }
        return LearnedWord(term: term, heardAs: isSafe && !heard.contains(",") ? heard : nil)
    }

    /// "MockingJay", "iPhone" and "NASA", but not "Will".
    private static func hasOddCapitals(_ words: [String]) -> Bool {
        words.contains { !$0.isPlainLowercase && !$0.isPlainCapitalised }
    }

    /// "goign" typed over "going" is a typing slip, not a new word.
    private static func isSlip(_ heard: String, _ typed: String) -> Bool {
        heard.sorted() == typed.sorted() || Similarity.distance(Array(heard), Array(typed)) <= 1
    }
}
