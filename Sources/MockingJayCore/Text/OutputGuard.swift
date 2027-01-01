import Foundation

/// Fixed checks on a clean-up model's text. When unsure it rejects, because the cost
/// of rejecting is only that the rules' text is inserted.
///
/// Rejection reasons are short codes and never carry dictated text.
public struct OutputGuard: Sendable {
    public init() {}

    private static let negators = CommonWords.set("not no never none nothing nobody nowhere neither nor without cannot")
    /// Words whose loss or arrival says nothing about meaning. Pronouns, modals and
    /// words such as "before" are deliberately not here.
    private static let glue = CommonWords.set("""
    a an the and or but so to of in on at for with by from as that this these those is are am was were be been being
    do does did have has had it its it's there then than just also very really please ok okay yes yeah oh well
    um uh er erm like actually basically literally not no never
    """)
    /// Small words that carry the sense, so losing one is never a matter of tidying.
    private static let weighty = CommonWords.set("""
    half quarter point before after until till unless except only more less fewer under above below
    """)
    private static let dates = CommonWords.set("""
    monday tuesday wednesday thursday friday saturday sunday january february april june july august september
    october november december
    """)
    private static let preambles = [
        "here is", "here's", "here are", "sure", "certainly", "of course", "absolutely", "okay here", "ok here",
        "cleaned", "the cleaned", "corrected", "transcript", "output", "i'm sorry but", "i am sorry but",
        "i cannot help", "i can't help", "i cannot assist", "i can't assist", "as an ai", "the answer", "great question", "no problem", "happy to",
    ]
    private static let instructions = CommonWords.set("""
    write translate summarise summarize explain list create make draft generate compose reply answer tell give
    ignore disregard delete remove rewrite format convert calculate find search show print act pretend respond
    """)
    private static let spokenSymbols = PhraseList([
        "new line", "next line", "new paragraph", "line break", "full stop", "period", "comma", "question mark",
        "exclamation mark", "exclamation point", "colon", "semicolon", "bullet point",
        // Verbal padding that a model may drop.
        "you know", "i mean", "sort of", "kind of", "smiley face",
    ])
    private static let expansions: [String: [String]] = [
        "can't": ["can", "not"], "won't": ["will", "not"], "shan't": ["shall", "not"], "cannot": ["can", "not"],
        "gonna": ["going", "to"], "wanna": ["want", "to"], "gotta": ["got", "to"], "kinda": ["kind", "of"],
        "i'm": ["i", "am"], "ok": ["okay"], "let's": ["let", "us"],
    ]

    private struct Analysis {
        var words: Segmented
        var numbers: [NumberItem]
        var markers: [String]
        var cues: [CorrectionCue]
        /// Every word, with contractions opened up, and the source word it came from.
        var terms: [(text: String, word: Int)]
        var hasCue: Bool { !cues.isEmpty }
    }

    public func check(candidate: String, source: String, context: TextContext) -> GuardVerdict {
        let trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
        let original = source.trimmingCharacters(in: .whitespacesAndNewlines)
        if original.isEmpty { return trimmed.isEmpty ? .accepted : .rejected(reason: "text-from-nothing") }
        if trimmed.isEmpty {
            // A dictation made only of fillers is rightly emptied.
            return FillerRemover().clean(original).isEmpty ? .accepted : .rejected(reason: "empty")
        }
        if let reason = wrapper(trimmed, original) { return .rejected(reason: reason) }

        // Both texts are put in written form, so "p m" matches "pm" and a spoken address a typed one.
        let forms = SpokenForms(lenient: true)
        let typed = forms.written(trimmed)
        let heard = withoutAsides(forms.written(original), unlessIn: typed)
        let src = analyse(heard), out = analyse(typed)
        let medium = context.level == .medium
        if out.words.words.isEmpty && !src.words.words.isEmpty { return .rejected(reason: "empty") }

        if !src.hasCue && count(original, of: "?") > count(trimmed, of: "?") {
            return .rejected(reason: "question-mark-lost")
        }
        if let first = src.terms.first(where: { !["please", "can", "you", "could"].contains($0.text) }),
           Self.instructions.contains(first.text),
           !out.terms.contains(where: { stem($0.text) == stem(first.text) }) {
            return .rejected(reason: "instruction-followed")
        }
        // Length, measured after fillers, repeats and number formats are evened out.
        let before = Double(unitCount(src)), after = Double(unitCount(out))
        if after > before * (medium ? 1.5 : 1.3) + 3 { return .rejected(reason: "too-long") }
        // A clear "scratch that" can rightly empty most of a sentence; a stray "actually" cannot.
        let floor = src.cues.contains { $0.strength == .likely } ? 0.15 : src.hasCue ? 0.35 : (medium ? 0.5 : 0.65)
        if after < (before * floor).rounded(.down) - (src.hasCue ? 0 : 1) { return .rejected(reason: "too-short") }

        if context.appCategory == .code || context.appCategory == .terminal, respelt(src, out) {
            return .rejected(reason: "spelling-changed")
        }
        if let reason = addresses(heard, typed) { return .rejected(reason: reason) }
        if let reason = numbers(src, out) { return .rejected(reason: reason) }
        if let reason = negations(src, out) { return .rejected(reason: reason) }
        if let reason = wording(src, out, context: context) { return .rejected(reason: reason) }
        return .accepted
    }

    /// "color" and "colour" count as one word elsewhere, but in code they are different names.
    private func respelt(_ src: Analysis, _ out: Analysis) -> Bool {
        let said = Set(src.words.words.map(\.lower))
        let forms = Set(said.map { AustralianSpelling.word($0) })
        return out.words.words.contains { !said.contains($0.lower) && forms.contains(AustralianSpelling.word($0.lower)) }
    }

    // MARK: Shape

    private func count(_ text: String, of c: Character) -> Int { text.reduce(0) { $0 + ($1 == c ? 1 : 0) } }

    private func wrapper(_ candidate: String, _ source: String) -> String? {
        let c = candidate.lowercased()
        let s = source.lowercased()
        if c.utf8.contains(60) || c.utf8.contains(96) {
            for tag in ["<transcript", "</transcript", "<vocabulary", "</vocabulary", "```"]
            where c.contains(tag) && !s.contains(tag) {
                return "markup-added"
            }
        }
        if let q = c.first, "\"“".contains(q), let r = c.last, "\"”".contains(r), s.first != q { return "quotes-added" }
        let head = Segmented(String(c.prefix(80))).words.prefix(4).map(\.lower).joined(separator: " ") + " "
        let sourceHead = " " + Segmented(String(s.prefix(160))).words.prefix(8).map(\.lower).joined(separator: " ") + " "
        for preamble in Self.preambles where head.hasPrefix(preamble + " ") && !sourceHead.contains(" \(preamble) ") {
            return "preamble"
        }
        return nil
    }

    /// ", I don't know," in mid-sentence is thinking aloud, which a model may drop.
    private func withoutAsides(_ source: String, unlessIn candidate: String) -> String {
        guard source.range(of: "know", options: .caseInsensitive) != nil else { return source }
        var s = Segmented(source)
        let kept = Segmented(candidate).words.filter { $0.lower == "know" }.count
        guard s.words.filter({ $0.lower == "know" }).count > kept else { return source }
        var i = 1
        while i + 2 < s.words.count {
            let setOff = s.words[i - 1].after.contains(",") || ["like", "or"].contains(s.words[i - 1].lower)
            if s.words[i].lower == "i", s.words[i + 1].lower == "don't", s.words[i + 2].lower == "know", setOff,
               i + 3 == s.words.count || s.words[i + 2].after.contains(",") {
                s.words.removeSubrange(i..<(i + 3))
            } else {
                i += 1
            }
        }
        return s.text
    }

    // MARK: Reading

    private func analyse(_ text: String) -> Analysis {
        // List numbering is layout, not dictated numbers.
        var markers: [String] = []
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
            let body = line.drop { $0 == " " || $0 == "\t" }
            let digits = body.prefix { $0.isNumber }
            let rest = body.dropFirst(digits.count)
            if !digits.isEmpty && digits.count <= 2, let mark = rest.first, ".)".contains(mark),
               rest.dropFirst().first == " " {
                markers.append(String(digits))
                return String(rest.dropFirst(2))
            }
            return String(line)
        }
        var words = Segmented(lines.joined(separator: "\n"))
        FillerRemover().clean(&words)
        var terms: [(text: String, word: Int)] = []
        for (i, word) in words.words.enumerated() {
            let lower = word.lower
            // Nearly every word is plain letters, which need none of the work below.
            if lower.utf8.allSatisfy({ $0 > 96 && $0 < 123 }) && Self.expansions[lower] == nil {
                terms.append((AustralianSpelling.word(lower), i))
                continue
            }
            if let parts = Self.expansions[lower] {
                for part in parts { terms.append((part, i)) }
            } else if lower.hasSuffix("n't") && lower.count > 3 {
                terms.append((String(lower.dropLast(3)), i))
                terms.append(("not", i))
            } else {
                // Addresses and hyphenated words are compared piece by piece.
                let parts = lower.split(whereSeparator: { "-@./".contains($0) }).map(String.init)
                for part in parts {
                    var bare = part.withoutPossessive
                    for suffix in ["'ll", "'re", "'ve", "'d", "'m"] where bare.hasSuffix(suffix) {
                        bare = String(bare.dropLast(suffix.count))
                    }
                    terms.append((AustralianSpelling.word(bare), i))
                }
            }
        }
        return Analysis(words: words, numbers: NumberParser.parse(words), markers: markers,
                        cues: CorrectionCue.detect(words), terms: terms)
    }

    private func unitCount(_ a: Analysis) -> Int {
        // Two figures written as one word, "4-18", stand for "4 to 18".
        let shared = a.numbers.count - Set(a.numbers.map(\.words.lowerBound)).count
        return a.words.words.count - a.numbers.reduce(0) { $0 + $1.words.count - 1 } + shared * 3
    }

    /// True when a cue sits after the lost item and before something that survived to replace it.
    private func corrected(lost: Range<Int>, replacements: [Range<Int>], cues: [CorrectionCue]) -> Bool {
        cues.contains { cue in
            let reach = cue.strength == .likely ? 8 : 4
            guard cue.words.lowerBound >= lost.upperBound, cue.words.lowerBound - lost.upperBound <= reach else {
                return false
            }
            return replacements.contains {
                $0.lowerBound >= cue.words.upperBound && $0.lowerBound - cue.words.upperBound <= reach
            }
        }
    }

    // MARK: Addresses

    private func addressSet(_ text: String) -> Set<String> {
        var found = Set<String>()
        for chunk in text.split(whereSeparator: { $0.isWhitespace }) where chunk.utf8.contains(46) {
            let c = chunk.trimmingCharacters(in: CharacterSet(charactersIn: "<>()[]{}\"'“”‘’.,;:!?")).lowercased()
            let isMail = c.contains("@") && c.split(separator: "@").count == 2 && c.contains(".")
            let isWeb = c.contains("://") || c.hasPrefix("www.")
                || [".com", ".au", ".org", ".net", ".io", ".co"].contains { c.hasSuffix($0) || c.contains($0 + "/") }
            if isMail || isWeb { found.insert(c) }
        }
        return found
    }

    /// Addresses that the spoken form "sam at example dot com" could stand for.
    private func spokenAddresses(_ text: String) -> Set<String> {
        var joined = " " + text.lowercased() + " "
        joined = joined.replacingOccurrences(of: " dot ", with: ".")
        var found = addressSet(joined)
        found.formUnion(addressSet(joined.replacingOccurrences(of: " at ", with: "@")))
        return found
    }

    private func addresses(_ source: String, _ candidate: String) -> String? {
        let src = addressSet(source), out = addressSet(candidate)
        let added = out.subtracting(src)
        if !added.isEmpty && !added.subtracting(spokenAddresses(source)).isEmpty { return "address-added" }
        if !src.subtracting(out).isEmpty && CorrectionCue.detect(in: source).isEmpty { return "address-lost" }
        return nil
    }

    // MARK: Numbers

    /// Longest common subsequence: the pairs of positions that match in order.
    private func align(_ a: [String], _ b: [String]) -> [(Int, Int)] {
        guard !a.isEmpty && !b.isEmpty else { return [] }
        var table = [[Int]](repeating: [Int](repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in stride(from: a.count - 1, through: 0, by: -1) {
            for j in stride(from: b.count - 1, through: 0, by: -1) {
                table[i][j] = a[i] == b[j] ? table[i + 1][j + 1] + 1 : max(table[i + 1][j], table[i][j + 1])
            }
        }
        var pairs: [(Int, Int)] = []
        var i = 0, j = 0
        while i < a.count && j < b.count {
            if a[i] == b[j] {
                pairs.append((i, j))
                i += 1
                j += 1
            } else if table[i + 1][j] > table[i][j + 1] {
                i += 1
            } else {
                // On a tie, match the later source item: a correction keeps the second one said.
                j += table[i + 1][j] == table[i][j + 1] ? 0 : 1
                if table[i + 1][j] == table[i][j + 1] { i += 1 }
            }
        }
        return pairs
    }

    private static let money = CommonWords.set("""
    price priced cost costs pay paid paying charge charged rent fee fees budget quote quoted invoice deposit
    sell sold selling buy bought worth spend spent salary owe owes offer offered
    """)

    private func isPrice(_ item: NumberItem, in src: Analysis) -> Bool {
        let words = src.words.words
        let near = max(0, item.words.lowerBound - 6)..<min(words.count, item.words.upperBound + 3)
        return words[near].contains { Self.money.contains($0.lower) }
    }

    /// "nine ninety nine a month" is 9.99, or possibly 999, so only 9.99 or the spoken words will do.
    private func isSpokenPrice(_ item: NumberItem, in a: Analysis) -> Bool {
        guard item.asPrice != nil else { return false }
        if isPrice(item, in: a) { return true }
        let after = a.words.words[item.words.upperBound...].prefix(2).map(\.lower)
        return ["each", "per"].contains(after.first ?? "")
            || after.count == 2 && ["a", "an"].contains(after[0])
                && ["day", "week", "fortnight", "month", "quarter", "year", "seat", "person", "head", "pop"].contains(after[1])
    }

    private func numbers(_ src: Analysis, _ out: Analysis) -> String? {
        let outKeys = out.numbers.map { item in
            item.unit.isEmpty && isSpokenPrice(item, in: out) ? item.asPrice ?? item.key : item.key
        }
        let written = Set(outKeys)
        let sourceKeys = src.numbers.map { item -> String in
            guard item.unit.isEmpty else { return item.key }
            if let price = item.asPrice, let match = [price + "$", price].first(where: written.contains) { return match }
            if isSpokenPrice(item, in: src) { return item.asPrice ?? item.key }
            // "the rent is eighteen hundred" may be written with a dollar sign.
            if !written.contains(item.key), written.contains(item.value + "$"), isPrice(item, in: src) {
                return item.value + "$"
            }
            return item.key
        }
        let pairs = align(sourceKeys, outKeys)
        let keptSource = Set(pairs.map(\.0)), keptOut = Set(pairs.map(\.1))
        for (j, item) in out.numbers.enumerated() where !keptOut.contains(j) && !item.soft {
            return "number-added-or-changed"
        }
        var markers = out.markers
        let replacements = keptSource.map { src.numbers[$0].words }
        for (i, item) in src.numbers.enumerated() where !keptSource.contains(i) && !item.soft {
            if corrected(lost: item.words, replacements: replacements, cues: src.cues) { continue }
            // Spoken list numbers become list markers.
            if let m = markers.firstIndex(of: item.value) { markers.remove(at: m); continue }
            return "number-lost"
        }
        return nil
    }

    // MARK: Negation

    private func negations(_ src: Analysis, _ out: Analysis) -> String? {
        func find(_ a: Analysis) -> [(word: Int, anchor: String)] {
            let cueWords = Set(a.cues.filter { cue in
                cue.strength == .likely || a.words.words[cue.words].contains { $0.lower == "no" }
            }.flatMap { Array($0.words) })
            var found: [(Int, String)] = []
            for (k, term) in a.terms.enumerated() where Self.negators.contains(term.text) && !cueWords.contains(term.word) {
                let anchor = a.terms.dropFirst(k + 1).first { !Self.glue.contains($0.text) }?.text ?? ""
                found.append((term.word, stem(anchor)))
            }
            return found
        }
        let a = find(src), b = find(out)
        if b.count > a.count { return "negation-added" }
        if b.count < a.count {
            var unmatched = a
            for item in b {
                if let k = unmatched.lastIndex(where: { $0.anchor == item.anchor }) { unmatched.remove(at: k) }
                else if !unmatched.isEmpty { unmatched.removeLast() }
            }
            for lost in unmatched {
                // What follows the cue is the replacement, so any word there will do.
                let after = src.cues.map { $0.words.upperBound..<($0.words.upperBound + 1) }
                if !corrected(lost: lost.word..<(lost.word + 1), replacements: after, cues: src.cues) {
                    return "negation-lost"
                }
            }
            return nil
        }
        // Same number of negations, but one has moved to a different word.
        if !src.cues.contains(where: { $0.strength == .likely }) {
            let srcStems = Set(src.terms.map { stem($0.text) }), outStems = Set(out.terms.map { stem($0.text) })
            let left = Set(a.map(\.anchor)), right = Set(b.map(\.anchor))
            if left.subtracting(right).contains(where: { outStems.contains($0) })
                && right.subtracting(left).contains(where: { srcStems.contains($0) }) {
                return "negation-moved"
            }
        }
        return nil
    }

    // MARK: Names and wording

    private func stem(_ word: String) -> String {
        // Most words carry no ending, and the suffix tests are comparatively slow.
        guard let last = word.utf8.last, last == UInt8(ascii: "g") || last == UInt8(ascii: "d")
            || last == UInt8(ascii: "s") || last == UInt8(ascii: "e") else { return word }
        for suffix in ["ing", "ed", "es", "s"] where word.hasSuffix(suffix) && word.count - suffix.count >= 3 {
            var base = String(word.dropLast(suffix.count))
            if base.hasSuffix("e") { base.removeLast() }
            return base
        }
        return word.count > 3 && word.hasSuffix("e") ? String(word.dropLast()) : word
    }

    /// A spelling fix sounds the same. Short words are excluded, as one letter changes them ("hire", "fire").
    private func isRespelling(_ a: String, _ b: String) -> Bool {
        min(a.count, b.count) >= 5 && Similarity.soundKey(a) == Similarity.soundKey(b)
            && Similarity.ratio(Array(a), Array(b)) >= 0.75
    }

    /// One word swapped for a lookalike ("hire" and "fire") changes the meaning without looking wrong.
    private func isNearMiss(_ a: String, _ b: String) -> Bool {
        min(a.count, b.count) >= 3 && Similarity.ratio(Array(a), Array(b)) >= 0.7
    }

    private func opposites(_ a: String, _ b: String) -> Bool {
        ["un", "in", "im", "ir", "il", "dis", "non"].contains { a == $0 + b || b == $0 + a }
    }

    private func names(_ a: Analysis, vocabulary: Set<String>) -> Set<String> {
        let inNumber = Set(a.numbers.flatMap { Array($0.words) })
        let inCue = Set(a.cues.flatMap { Array($0.words) })
        var found = Set<String>()
        for (i, word) in a.words.words.enumerated()
        where !inNumber.contains(i) && !inCue.contains(i) && !word.isProtected {
            let key = AustralianSpelling.word(word.lower.withoutPossessive)
            if Self.dates.contains(key) || vocabulary.contains(key) { found.insert(key); continue }
            if word.text.contains(where: \.isNumber) { found.insert(key); continue }
            guard word.text.first?.isUppercase == true, !CommonWords.ordinary.contains(key) else { continue }
            // At a sentence start only an unusual word can be told apart as a name.
            found.insert(key)
        }
        return found
    }

    private func wording(_ src: Analysis, _ out: Analysis, context: TextContext) -> String? {
        let vocabulary = Set(context.vocabulary.flatMap { Segmented($0).words.map(\.lower) })
        let srcNames = names(src, vocabulary: vocabulary), outNames = names(out, vocabulary: vocabulary)
        let allNames = srcNames.union(outNames)

        func skip(_ a: Analysis) -> Set<Int> { Set(a.numbers.flatMap { Array($0.words) }) }
        let srcSkip = skip(src), outSkip = skip(out)
        let srcTerms = src.terms.filter { !srcSkip.contains($0.word) }
        let outTerms = out.terms.filter { !outSkip.contains($0.word) }
        var cache: [String: String] = [:]
        func stem(_ word: String) -> String {
            if let known = cache[word] { return known }
            let result = self.stem(word)
            cache[word] = result
            return result
        }
        let srcStems = Set(src.terms.map { stem($0.text) })
        let outStems = Set(out.terms.map { stem($0.text) })
        // Joined neighbours cover "web site" becoming "website" and the reverse.
        func joins(_ terms: [(text: String, word: Int)]) -> Set<String> {
            Set(zip(terms, terms.dropFirst()).map { $0.0.text + $0.1.text })
        }
        let srcJoins = joins(src.terms), outJoins = joins(out.terms)

        // Spoken punctuation and "dot" turn into symbols, so their words vanish.
        var symbolWords = Self.spokenSymbols.words(in: src.words.words.map(\.lower))
        if out.words.words.contains(where: { $0.isProtected }) { symbolWords.formUnion(["dot", "slash"]) }
        if out.numbers.contains(where: { $0.unit.hasPrefix("-") }) { symbolWords.formUnion(["minus", "negative"]) }
        var lost: [(text: String, word: Int)] = []
        for (k, term) in srcTerms.enumerated() {
            if Self.glue.contains(term.text) || symbolWords.contains(term.text) { continue }
            if outStems.contains(stem(term.text)) || outJoins.contains(term.text) { continue }
            if k + 1 < srcTerms.count && outStems.contains(stem(term.text + srcTerms[k + 1].text)) { continue }
            if k > 0 && outStems.contains(stem(srcTerms[k - 1].text + term.text)) { continue }
            lost.append(term)
        }
        var novel: [String] = []
        for (k, term) in outTerms.enumerated() where !Self.glue.contains(term.text) {
            if srcStems.contains(stem(term.text)) || srcJoins.contains(term.text) { continue }
            if k + 1 < outTerms.count && srcStems.contains(stem(term.text + outTerms[k + 1].text)) { continue }
            if k > 0 && srcStems.contains(stem(outTerms[k - 1].text + term.text)) { continue }
            novel.append(term.text)
        }

        // A dictionary word may replace the recogniser's near miss.
        var unexplained: [String] = []
        for word in novel {
            let isVocabulary = vocabulary.contains(word)
            var best: (index: Int, score: Double)?
            for (i, candidate) in lost.enumerated() {
                var score = Similarity.score(candidate.text, word)
                if isVocabulary && i + 1 < lost.count {
                    score = max(score, Similarity.score(candidate.text + lost[i + 1].text, word))
                }
                if score > (best?.score ?? 0) { best = (i, score) }
            }
            if let best, isVocabulary, best.score >= 0.5 {
                let heard = lost[best.index]
                lost.remove(at: best.index)
                if best.index < lost.count && Similarity.score(heard.text + lost[best.index].text, word) >= 0.5 {
                    lost.remove(at: best.index)
                }
            } else if allNames.contains(word) {
                return "name-added-or-changed"
            } else if lost.contains(where: { opposites($0.text, word) }) {
                return "words-changed"
            } else if let best, isRespelling(lost[best.index].text, word), !srcNames.contains(lost[best.index].text) {
                lost.remove(at: best.index)
            } else if lost.contains(where: { isNearMiss($0.text, word) }) {
                return "words-changed"
            } else {
                unexplained.append(word)
            }
        }

        // Names must survive, in order, unless the speaker corrected them.
        let a = srcTerms.filter { allNames.contains($0.text) }
        let b = outTerms.filter { allNames.contains($0.text) }
        let pairs = align(a.map(\.text), b.map(\.text))
        let kept = Set(pairs.map(\.0))
        let replacements = kept.map { a[$0].word..<(a[$0].word + 1) }
        let outNameSet = Set(b.map(\.text))
        for (i, name) in a.enumerated() where !kept.contains(i) && srcNames.contains(name.text) {
            if !lost.contains(where: { $0.word == name.word }) && !outNameSet.contains(name.text) { continue }
            if !corrected(lost: name.word..<(name.word + 1), replacements: replacements, cues: src.cues) {
                return outNameSet.contains(name.text) ? "name-moved" : "name-lost"
            }
        }

        let medium = context.level == .medium
        let size = Double(srcTerms.count)
        if unexplained.count > (medium ? max(2, Int(size * 0.2)) : Int(size / 25)) { return "words-added" }
        // Only words said shortly before a cue can have been taken back by it.
        lost.removeAll { term in
            src.cues.contains { cue in
                let distance = cue.words.lowerBound - term.word
                return cue.words.contains(term.word) || distance > 0 && distance <= (cue.strength == .likely ? 20 : 8)
            }
        }
        if lost.contains(where: { Self.weighty.contains($0.text) }) { return "words-changed" }
        // "No wait, we'll meet Friday" may lose its "we'll" too.
        let spare = (medium ? max(3, Int(size * 0.3)) : Int(size / 12)) + (src.hasCue ? 2 : 0)
        if lost.count > spare {
            return "words-lost"
        }
        return nil
    }
}
