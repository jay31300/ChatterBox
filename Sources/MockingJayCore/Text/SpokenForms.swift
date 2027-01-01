import Foundation

/// Writes the things that are said one way and typed another: times ("p m"), spelled-out
/// initials ("A P I") and addresses ("sam at example dot com").
///
/// The rules use the strict form, which only changes what is clearly one of these. The
/// output check uses the lenient form on both texts, so that either way of writing matches.
struct SpokenForms: Sendable {
    var lenient = false

    func written(_ text: String) -> String {
        // Splitting into words costs far more than this glance.
        guard Self.mightApply(text) else { return text }
        var s = Segmented(text)
        apply(&s)
        return s.text
    }

    /// True when there is a one-letter word or "dot".
    private static func mightApply(_ text: String) -> Bool {
        var length = 0
        var word: (UInt8, UInt8, UInt8) = (0, 0, 0)
        // Initials start with a capital; the other forms need "m", "w" or "dot".
        func triggers() -> Bool {
            if length == 3 { return word == (100, 111, 116) }
            return length == 1 && (single >= 65 && single <= 90 || single == 109 || single == 119)
        }
        var single: UInt8 = 0
        for byte in text.utf8 {
            if (byte | 32) >= 97 && (byte | 32) <= 122 || byte >= 48 && byte <= 57 || byte >= 128 || byte == 39 {
                if length == 0 { single = byte }
                if length < 3 { word = (word.1, word.2, byte | 32) }
                length += 1
                continue
            }
            if triggers() { return true }
            length = 0
        }
        return triggers()
    }

    func apply(_ s: inout Segmented) {
        // Nearly every dictation has none of these, so look before doing any work.
        guard s.words.contains(where: { $0.lower == "dot" || $0.lower == "m" || $0.text.utf8.count == 1 }) else { return }
        meridiems(&s)
        initials(&s)
        addresses(&s)
    }

    private func merge(_ s: inout Segmented, _ range: Range<Int>, as text: String, isProtected: Bool = false) {
        let word = Word(text: text, after: s.words[range.upperBound - 1].after, isProtected: isProtected)
        s.words.replaceSubrange(range, with: [word])
    }

    // MARK: Times

    private func meridiems(_ s: inout Segmented) {
        var i = 1
        while i + 1 < s.words.count {
            let half = s.words[i].lower
            let previous = s.words[i - 1].lower
            if half == "a" || half == "p", s.words[i + 1].lower == "m", s.words[i].after == " ",
               previous.first?.isNumber == true || NumberParser.isNumberWord(previous) || previous == "o'clock" {
                merge(&s, i..<(i + 2), as: half + "m")
            }
            i += 1
        }
    }

    // MARK: Initials

    private static let pairs = CommonWords.set("id tv pc hr it ai uk us eu pr qa ui ux ip cv gp")
    private static let afterPronoun = CommonWords.set(
        "think am was will have had need want got guess mean know just would can should could did do")
    /// "option A I don't like" is a label and then the pronoun.
    private static let labelled = CommonWords.set("""
    option plan grade type section part group team class block unit level gate room row seat form appendix figure
    table question answer zone tier version model choice vitamin building platform exhibit schedule
    """)
    private static let digitWords = [
        "zero": "0", "oh": "0", "one": "1", "two": "2", "three": "3", "four": "4", "five": "5", "six": "6",
        "seven": "7", "eight": "8", "nine": "9",
    ]

    private func initials(_ s: inout Segmented) {
        func letter(_ i: Int) -> String? {
            let t = s.words[i].text
            return t.utf8.count == 1 && t.first?.isUppercase == true ? t : nil
        }
        func digit(_ i: Int) -> String? {
            let t = s.words[i].text
            if t.utf8.count == 1 && t.first?.isNumber == true { return t }
            return Self.digitWords[s.words[i].lower]
        }
        var i = 0
        while i < s.words.count {
            guard letter(i) != nil else { i += 1; continue }
            var j = i + 1
            var joined = s.words[i].text
            var digits = 0
            while j < s.words.count && s.words[j - 1].after == " " {
                if let next = letter(j) { joined += next }
                else if let next = digit(j) { joined += next; digits += 1 }
                else { break }
                j += 1
            }
            let count = j - i
            var isOne: Bool
            if digits > 0 {
                // "A 5 star hotel" is not a code, so ask for three characters.
                isOne = count >= 3 && digits >= 2
            } else {
                isOne = count >= 3 || count == 2 && Self.pairs.contains(joined.lowercased())
                // "An A I think" ends in the pronoun.
                if joined.hasSuffix("I") && j < s.words.count && Self.afterPronoun.contains(s.words[j].lower) {
                    isOne = false
                }
                if joined == "AI" && i > 0 && Self.labelled.contains(s.words[i - 1].lower) { isOne = false }
            }
            if isOne { merge(&s, i..<j, as: joined) }
            i = isOne ? i + 1 : j
        }
    }

    // MARK: Addresses

    private static let endings = CommonWords.set("com au org net io co nz uk edu gov dev app")
    /// "use dot net" and "the dot com boom" are not addresses.
    private static let notLabels = CommonWords.set(
        "a an the this that these those use using used with in on of to and or is are was be my your our their dot")
    /// Words before "at" that make it the ordinary preposition, as in "look at".
    private static let notMailboxes = CommonWords.set("""
    look looking meet me us him her them it is are am was work works working available find found visit here
    there back up out over more online live staying stay sign register apply shop read see check go going based
    and or be him at page site website details
    """)
    private static let sending = CommonWords.set(
        "send sends sent sending email emails emailed mail mailed forward forwarded reply replied write cc copy")
    private static let joiners = ["dot": ".", "hyphen": "-", "dash": "-", "underscore": "_", "slash": "/"]

    private func addresses(_ s: inout Segmented) {
        // "w w w" in any case.
        var i = 0
        while i + 2 < s.words.count {
            if s.words[i..<(i + 3)].allSatisfy({ $0.lower == "w" }) { merge(&s, i..<(i + 3), as: "www") }
            i += 1
        }
        guard s.words.contains(where: { $0.lower == "dot" || $0.lower == "slash" }) else { return }
        i = 0
        while i < s.words.count {
            guard let domain = domain(s, at: i) else { i += 1; continue }
            var start = i
            var text = domain.text
            var end = domain.end
            var spoke = domain.spoke

            if start >= 4, ["http", "https"].contains(s.words[start - 4].lower),
               s.words[(start - 3)..<start].map(\.lower) == ["colon", "slash", "slash"] {
                text = s.words[start - 4].lower + "://" + text
                start -= 4
                spoke = true
            }
            var hasPath = false
            while end + 1 < s.words.count, s.words[end - 1].after == " ", s.words[end].after == " ",
                  let symbol = Self.joiners[s.words[end].lower] {
                // "example dot com dash it's cheaper": only a path carries on past the ending.
                if symbol == "/" { hasPath = true }
                guard hasPath else { break }
                var segment = s.words[end + 1].text
                var next = end + 2
                if let number = Self.digitWords[segment.lowercased()] {
                    segment = number
                } else if segment.lowercased() == "v", next < s.words.count, s.words[next - 1].after == " ",
                          let number = Self.digitWords[s.words[next].lower] {
                    segment += number
                    next += 1
                }
                text += symbol + segment
                end = next
                spoke = true
            }
            if start == i, let mailbox = mailbox(s, before: i) {
                text = mailbox.text + "@" + text
                start = mailbox.start
                spoke = true
            }
            // "kim at example.org" may or may not be a mailbox, and half an address is worse than none.
            let unsure = start == i && i >= 2 && s.words[i - 1].lower == "at"
                && !Self.notMailboxes.contains(s.words[i - 2].lower)
            if spoke && !unsure { merge(&s, start..<end, as: text, isProtected: true) }
            i = start + 1
        }
    }

    private func domain(_ s: Segmented, at i: Int) -> (text: String, end: Int, spoke: Bool)? {
        let first = s.words[i]
        guard !Self.notLabels.contains(first.lower), !first.text.contains("@"), Self.joiners[first.lower] == nil else {
            return nil
        }
        var text = first.text
        var end = i + 1
        var best: (text: String, end: Int, spoke: Bool)?
        func ending(_ t: String) -> Bool {
            guard let dot = t.lastIndex(of: ".") else { return false }
            return Self.endings.contains(t[t.index(after: dot)...].lowercased())
        }
        if ending(text) { best = (text, end, false) }
        while end + 1 < s.words.count, s.words[end - 1].after == " ", s.words[end].after == " " {
            let word = s.words[end].lower
            guard word == "dot" || word == "hyphen" else { break }
            var label = s.words[end + 1].text
            var next = end + 2
            // "dot a u"
            if label.utf8.count == 1 {
                while next < s.words.count, s.words[next - 1].after == " ", s.words[next].text.utf8.count == 1 {
                    label += s.words[next].text
                    next += 1
                }
            }
            text += (word == "dot" ? "." : "-") + label
            end = next
            if word == "dot" && ending(text) { best = (text, end, true) }
        }
        return best
    }

    private func mailbox(_ s: Segmented, before domain: Int) -> (text: String, start: Int)? {
        guard domain >= 2, s.words[domain - 1].lower == "at", s.words[domain - 1].after == " ",
              s.words[domain - 2].after == " " else { return nil }
        var start = domain - 2
        var text = s.words[start].text
        var compound = text.contains { $0.isNumber || $0 == "." || $0 == "_" }
        while start >= 2, s.words[start - 1].after == " ", s.words[start - 2].after == " ",
              let symbol = Self.joiners[s.words[start - 1].lower], symbol != "/" {
            text = s.words[start - 2].text + symbol + text
            start -= 2
            compound = true
        }
        guard !Self.notMailboxes.contains(s.words[start].lower) else { return nil }
        if lenient || compound { return (text, start) }
        // A single plain word needs something before it that says an address is coming.
        let lead = s.words[max(0, start - 4)..<start].map(\.lower)
        let announced = lead.last.map { ["email", "mail", "cc", "bcc", "contact"].contains($0) } == true
            || lead.last == "to" && lead.contains(where: Self.sending.contains)
            || lead.last == "is" && lead.contains { $0 == "email" || $0 == "address" }
        return announced ? (text, start) : nil
    }
}
