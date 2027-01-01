import Foundation

/// Applies a spoken correction without a model, but only in the one shape that needs no
/// understanding: two items of the same kind with nothing but a cue between them, as in
/// "at 2, actually 3". Anything doubtful is left as spoken.
public struct SpokenCorrection: Sendable {
    public init() {}

    public func apply(to text: String) -> String {
        var s = Segmented(text)
        apply(&s)
        return s.text
    }

    func apply(_ s: inout Segmented) {
        // A correction needs a cue with words either side in the same sentence, or a restatement.
        // Check that before reading numbers and dates.
        guard s.words.indices.dropFirst().dropLast().contains(where: { i in
            Self.cueStarts.contains(s.words[i].lower) && !s.words[i].after.contains { ".?!\n".contains($0) }
        }) else { return }
        // Repeats so that "2, actually 3, no wait 4" ends at 4.
        while let change = Self.firstCorrection(in: s) { Self.remove(change, from: &s) }
    }

    private enum Kind { case number, date, weekday, relativeDay, month }

    private struct Item {
        var words: Range<Int>
        var kind: Kind
        var unit = ""
        /// Figures in the number, so that "0412 345 678, sorry, 679" is not cut down to its ending.
        var size = 0
        var hasMonth = false
    }

    private static let cues: [[String]] = [
        "scratch that", "strike that", "no wait", "wait no", "or rather", "or actually", "i mean", "i meant",
        "make it", "make that", "never mind", "correction", "actually", "sorry", "wait", "no",
    ].map { $0.split(separator: " ").map(String.init) }
    private static let cueStarts = Set(cues.map { $0[0] })

    private static let weekdays = CommonWords.set("monday tuesday wednesday thursday friday saturday sunday")
    private static let relativeDays = CommonWords.set("today tomorrow tonight")
    private static let months = CommonWords.set("""
    january february march april may june july august september october november december
    """)
    private static let ordinals = CommonWords.set("""
    first second third fourth fifth sixth seventh eighth ninth tenth eleventh twelfth thirteenth fourteenth
    fifteenth sixteenth seventeenth eighteenth nineteenth twentieth thirtieth
    """)
    /// Nouns that may follow both figures: "5 minutes, sorry, 10 minutes".
    private static let measures = CommonWords.set("""
    second seconds minute minutes hour hours day days week weeks month months year years metre metres kilometre
    kilometres km cm mm kg kilo kilos grams litre litres people chairs tickets copies pages times degrees
    o'clock
    """)
    /// Words that may be said again with the correction: "on Monday, no, on Tuesday".
    private static let prefixes = CommonWords.set("on at in by the next this last to for")
    /// Before the first item these make it a contrast, a range or a part of something.
    private static let blockedBefore = CommonWords.set("not isn't wasn't than between from of no")
    /// After the second item these suggest it starts a new remark rather than replacing the first.
    private static let blockedAfter = CommonWords.set("""
    is are was were be being will would can could should might may must has have had does do did isn't aren't
    wasn't weren't won't wouldn't can't works work looks seems sounds suits i i'm i'd i'll we you he she they it
    it's that's more less better worse too also either instead extra other others of
    """)

    /// Nouns that a number names rather than counts.
    private static let labels = CommonWords.set("""
    gate chapter page room number version level flight platform question unit row seat step item table part section
    episode season bus route line lot bay floor suite apartment stage phase week day task ticket option plan figure
    """)

    private struct Change {
        var first: Int
        var second: Int
    }

    private static func firstCorrection(in s: Segmented) -> Change? {
        let items = items(in: s)
        guard items.count > 1 else { return nil }
        let w = s.words.map(\.lower)
        for first in items {
            let cueStart = first.words.upperBound
            guard cueStart < w.count else { continue }
            var end = cueStart
            var used: [[String]] = []
            // A measure noun said after both figures belongs to the first item.
            var noun: String?
            if first.kind == .number && measures.contains(w[end]) && softGap(s.words[end - 1].after) {
                noun = w[end]
                end += 1
            }
            let cueFrom = end
            while end < w.count, let cue = cues.first(where: {
                end + $0.count <= w.count && w[end..<(end + $0.count)].elementsEqual($0)
            }) {
                used.append(cue)
                end += cue.count
            }
            guard !used.isEmpty, end < w.count else { continue }

            var repeated = 0
            for k in [2, 1] where first.words.lowerBound >= k && end + k < w.count {
                let before = w[(first.words.lowerBound - k)..<first.words.lowerBound]
                if before.allSatisfy(prefixes.contains) && w[end..<(end + k)].elementsEqual(before) {
                    repeated = k
                    break
                }
            }
            var start = end + repeated
            // "on 5th, actually the 6th": the article belongs to the second date.
            let article = w[start] == "the" && start + 1 < w.count
                && items.contains { $0.words.lowerBound == start + 1 && $0.kind == .date }
            if article { start += 1 }
            guard let second = items.first(where: { $0.words.lowerBound == start }) else { continue }

            // Only spaces and soft punctuation may separate the parts; a full stop ends the thought.
            let joints = (first.words.upperBound - 1)..<start
            // "Monday. Actually, make it Wednesday." is clear although a sentence ended.
            let restated = used.count > 1 && (used.last == ["make", "it"] || used.last == ["make", "that"])
                && (second.words.upperBound == w.count
                    || s.words[second.words.upperBound - 1].after.contains { ".!".contains($0) })
            // "%" closes the first figure and "$" opens the second; neither separates them.
            guard joints.allSatisfy({ i in
                var gap = s.words[i].after
                if i == joints.lowerBound && gap.first == "%" { gap.removeFirst() }
                if restated && i == cueFrom - 1 && gap.first == "." { gap.removeFirst() }
                return softGap(gap, allowingSymbol: i == start - 1)
            }),
                  s.words[first.words.lowerBound..<second.words.upperBound].allSatisfy({ !$0.isProtected }),
                  compatible(first, second),
                  noun == nil || (second.words.upperBound < w.count && w[second.words.upperBound] == noun
                                    || w[second.words.upperBound - 1] == noun),
                  clearCue(used, s, from: cueFrom, to: end, second: second),
                  !doubtfulBefore(first, second, s, items),
                  !doubtfulAfter(second, first, s, items)
            else { continue }
            return Change(first: first.words.lowerBound, second: end + repeated)
        }
        return nil
    }

    private static func clearCue(_ used: [[String]], _ s: Segmented, from: Int, to: Int, second: Item) -> Bool {
        let before = s.words[from - 1].after.contains { ",-\u{2014}\u{2013}…".contains($0) }
        let after = s.words[to - 1].after.contains { ",-\u{2014}\u{2013}…".contains($0) }
        switch used.map({ $0.joined(separator: " ") }) {
        // A bare "no" is often a quantity ("no three-legged ones"), so it must be set off.
        case ["no"]:
            let closes = second.words.upperBound == s.words.count
                || s.words[second.words.upperBound - 1].after.contains { ".,;!?".contains($0) }
            return before && (after || closes)
        // "Wait 10 minutes" is an instruction.
        case ["wait"]: return before && after
        case ["sorry"]: return before || after
        case ["make it"], ["make that"]: return before
        default: return true
        }
    }

    private static func compatible(_ a: Item, _ b: Item) -> Bool {
        guard a.kind == b.kind else { return false }
        // Keeping the second must not lose a month or a unit that only the first one had.
        if a.hasMonth && !b.hasMonth { return false }
        return a.unit == b.unit || a.unit.isEmpty && (b.unit == "am" || b.unit == "pm")
    }

    /// "I can't meet on Monday, sorry, Tuesday?" is an apology, not a correction.
    private static func negated(before first: Item, _ s: Segmented) -> Bool {
        var i = first.words.lowerBound - 1
        while i >= 0 {
            if s.words[i].after.contains(where: { ".,;:!?\n".contains($0) }) { return false }
            let word = s.words[i].lower
            if word.hasSuffix("n't") || ["not", "never", "cannot", "no", "without"].contains(word) { return true }
            i -= 1
        }
        return false
    }

    private static func doubtfulBefore(_ first: Item, _ second: Item, _ s: Segmented, _ items: [Item]) -> Bool {
        if negated(before: first, s) { return true }
        // A shorter number after a long one may be correcting only its last figures. A time may not:
        // "at three thirty, or rather four".
        let isTime = first.size <= 4 && first.words.lowerBound > 0
            && ["at", "by"].contains(s.words[first.words.lowerBound - 1].lower)
        if first.kind == .number, first.unit.isEmpty, second.unit.isEmpty, first.size >= 3,
           second.size < first.size, !isTime { return true }
        var i = first.words.lowerBound - 1
        while i >= 0 && (s.words[i].lower == "the" || s.words[i].lower == "a") { i -= 1 }
        guard i >= 0 else { return false }
        let word = s.words[i].lower
        if blockedBefore.contains(word) { return true }
        // "2 to 3", "Monday and Tuesday" and "1, 2" are ranges and lists.
        let joined = ["to", "and", "or", "through", "until"].contains(word)
        let end = joined ? i : i + 1
        guard joined || s.words[i].after.contains(",") || first.kind == .number else { return false }
        return items.contains { $0.words.upperBound == end && $0.kind == first.kind }
    }

    private static func doubtfulAfter(_ second: Item, _ first: Item, _ s: Segmented, _ items: [Item]) -> Bool {
        let next = second.words.upperBound
        // "a table for 4, make it 7 pm" adds a time and does not replace the 4.
        let preposition = first.words.lowerBound > 0 ? s.words[first.words.lowerBound - 1].lower : ""
        if first.kind == .number, first.unit.isEmpty, second.unit == "am" || second.unit == "pm",
           !["at", "by", "from", "until", "till", "around", "about", "before", "after"].contains(preposition) {
            return true
        }
        guard next < s.words.count else { return false }
        let gap = s.words[next - 1].after
        if gap.contains(where: { ".!?;\n".contains($0) }) { return false }
        let word = s.words[next].lower
        if ["too", "also", "as"].contains(word) { return true }
        // A list or range carrying on past the second item.
        if items.contains(where: { $0.words.lowerBound == next && $0.kind == second.kind }) { return true }
        if ["and", "or", "to", "through", "until"].contains(word) && items.contains(where: {
            $0.words.lowerBound == next + 1 && $0.kind == second.kind
        }) { return true }
        if gap.contains(",") { return false }
        if blockedAfter.contains(word) { return true }
        // "10 people are coming" is a new clause.
        if next + 1 < s.words.count && ["is", "are", "was", "were", "will"].contains(s.words[next + 1].lower) {
            return true
        }
        // "gate 12, sorry 5 minutes late" and "chapter 3, actually 5 chapters" are two different numbers.
        // "grab 2, actually 3 chairs" is one.
        let counted = first.words.upperBound < s.words.count && s.words[first.words.upperBound].lower == word
        let isLabel = ["at", "by", "in"].contains(preposition) || labels.contains(preposition)
            || s.words[second.words.lowerBound - 1].lower == "sorry"
        return !counted && isLabel && first.unit.isEmpty && first.kind == .number
            && (measures.contains(word) || word.count > 3 && word.hasSuffix("s"))
    }

    private static func softGap(_ gap: String, allowingSymbol: Bool = false) -> Bool {
        var rest = gap.replacingOccurrences(of: "...", with: "…")
        if allowingSymbol, let last = rest.last, "$£€¥".contains(last) { rest.removeLast() }
        return rest.allSatisfy { " ,-\u{2014}\u{2013}…".contains($0) }
    }

    private static func items(in s: Segmented) -> [Item] {
        let w = s.words.map(\.lower)
        var items: [Item] = []
        var taken = Set<Int>()

        func isMonth(_ i: Int) -> Bool {
            guard i < w.count, months.contains(w[i]) else { return false }
            // "may" and "march" are usually verbs unless written as names.
            return !(w[i] == "may" || w[i] == "march") || s.words[i].text.first?.isUppercase == true
        }
        func ordinal(at i: Int) -> Int {
            guard i < w.count else { return 0 }
            // Every ordinal ends in one of these, which spares most words the work below.
            guard let last = w[i].utf8.last, "dhty".utf8.contains(last) else { return 0 }
            let parts = w[i].split(separator: "-")
            if parts.count <= 2, let last = parts.last, ordinals.contains(String(last)) { return 1 }
            let digits = w[i].prefix { $0.isNumber }
            if !digits.isEmpty && digits.count <= 2 && ["st", "nd", "rd", "th"].contains(String(w[i].dropFirst(digits.count))) {
                return 1
            }
            if (w[i] == "twenty" || w[i] == "thirty") && i + 1 < w.count && ordinals.contains(w[i + 1]) { return 2 }
            return 0
        }
        func dayNumber(_ i: Int) -> Bool {
            i < w.count && w[i].count <= 2 && w[i].allSatisfy(\.isNumber)
        }
        func add(_ item: Item) {
            guard item.words.allSatisfy({ !taken.contains($0) }) else { return }
            item.words.forEach { taken.insert($0) }
            items.append(item)
        }

        for i in w.indices where !taken.contains(i) {
            let day = ordinal(at: i)
            if day > 0 {
                var end = i + day
                var month = false
                if end + 1 < w.count && w[end] == "of" && isMonth(end + 1) { end += 2; month = true }
                else if isMonth(end) && softGap(s.words[end - 1].after) { end += 1; month = true }
                // "the first" and "a second" are rarely dates without a month or an article.
                // A bare ordinal counts straight after a cue: "the fifth, actually sixth".
                if month || i > 0 && (w[i - 1] == "the" || cueStarts.contains(w[i - 1])) || w[i].first?.isNumber == true {
                    add(Item(words: i..<end, kind: .date, hasMonth: month))
                } else {
                    (i..<end).forEach { taken.insert($0) }
                }
            } else if isMonth(i) {
                let next = i + 1
                let length = ordinal(at: next) > 0 ? ordinal(at: next) : (dayNumber(next) ? 1 : 0)
                if length > 0 && s.words[i].after == " " {
                    add(Item(words: i..<(next + length), kind: .date, hasMonth: true))
                } else if dayNumber(i - 1) && !taken.contains(i - 1) {
                    add(Item(words: (i - 1)..<next, kind: .date, hasMonth: true))
                } else {
                    add(Item(words: i..<next, kind: .month, hasMonth: true))
                }
            } else if weekdays.contains(w[i].withoutPossessive) {
                add(Item(words: i..<(i + 1), kind: .weekday))
            } else if relativeDays.contains(w[i]) {
                add(Item(words: i..<(i + 1), kind: .relativeDay))
            }
        }

        for number in NumberParser.parse(s) {
            let range = number.words
            // Only plain figures: "3/4", "5-6" and "5'11" are left to the model.
            let plain = range.allSatisfy { i in
                guard w[i].first?.isNumber == true else { return true }
                let tail = w[i].drop { $0.isNumber || ".,:".contains($0) }
                return ["", "am", "pm", "a.m", "p.m"].contains(String(tail))
            }
            // "this one" and "no one" are not quantities.
            let pronoun = range.count == 1 && w[range.lowerBound] == "one" && range.lowerBound > 0
                && ["no", "this", "that", "the", "which", "each", "every", "another", "any", "some"]
                    .contains(w[range.lowerBound - 1])
            guard plain && !pronoun else { continue }
            add(Item(words: range, kind: .number, unit: number.unit,
                     size: number.value.filter(\.isNumber).count))
        }
        return items.sorted { $0.words.lowerBound < $1.words.lowerBound }
    }

    private static func remove(_ change: Change, from s: inout Segmented) {
        let wasStart = s.startsSentence(change.first)
        // A currency sign sits in the gap before its figure, so the kept one brings its own.
        let symbols = "$£€¥"
        let kept = s.words[change.second - 1].after.last.flatMap { symbols.contains($0) ? String($0) : nil } ?? ""
        var lead = change.first == 0 ? s.lead : s.words[change.first - 1].after
        while let last = lead.last, symbols.contains(last) { lead.removeLast() }
        lead += kept
        if change.first == 0 { s.lead = lead } else { s.words[change.first - 1].after = lead }
        let removed = s.words[change.first].text
        s.words.removeSubrange(change.first..<change.second)
        if wasStart && removed.first?.isUppercase == true && s.words[change.first].text.isPlainLowercase {
            s.words[change.first].text = s.words[change.first].text.capitalisedFirst
        }
    }
}
