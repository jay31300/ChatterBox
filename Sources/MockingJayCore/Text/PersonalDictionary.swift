import Foundation

public struct DictionaryEntry: Sendable, Equatable, Codable {
    /// The spelling to write.
    public var term: String
    /// Phrases the recogniser tends to produce instead.
    public var soundsLike: [String]
    public var lastUsed: Date?

    public init(term: String, soundsLike: [String] = [], lastUsed: Date? = nil) {
        self.term = term
        self.soundsLike = soundsLike
        self.lastUsed = lastUsed
    }
}

public struct PersonalDictionary: Sendable {
    public static let modelTermLimit = 100

    public let entries: [DictionaryEntry]
    private let patterns: [String: [Pattern]]

    private struct Pattern: Sendable {
        let words: [String]
        let term: String
        let isAlias: Bool
        var length: Int { words.reduce(0) { $0 + $1.count } }
    }

    public init(_ entries: [DictionaryEntry]) {
        self.entries = entries
        var patterns: [String: [Pattern]] = [:]
        for entry in entries {
            for (index, phrase) in ([entry.term] + entry.soundsLike).enumerated() {
                let parsed = Segmented(phrase)
                let words = parsed.words.map(\.lower)
                // "C++" or ".NET" would otherwise match every bare "c" or "net".
                if index == 0 && (!parsed.lead.isEmpty || parsed.words.last?.after.isEmpty == false) { continue }
                guard let first = words.first, !entry.term.isEmpty else { continue }
                patterns[first, default: []].append(Pattern(words: words, term: entry.term, isAlias: index > 0))
            }
        }
        // Longest match first.
        self.patterns = patterns.mapValues { list in
            list.sorted { ($0.words.count, $0.length) > ($1.words.count, $1.length) }
        }
    }

    /// Whole words only. "Don" never touches "don't", because that is one word.
    public func apply(to text: String) -> String {
        guard !patterns.isEmpty else { return text }
        var s = Segmented(text)
        apply(&s)
        return s.text
    }

    func apply(_ s: inout Segmented) {
        guard !patterns.isEmpty else { return }
        var i = 0
        while i < s.words.count {
            guard !s.words[i].isProtected, let match = match(s, at: i) else { i += 1; continue }
            let (pattern, possessive) = match
            let count = pattern.words.count
            let original = s.words[i].text
            var term = pattern.term
            if term.isPlainLowercase && original.first?.isUppercase == true && s.startsSentence(i) {
                term = term.capitalisedFirst
            }
            let last = s.words[i + count - 1]
            let suffix = possessive ? String(last.text.suffix(2)) : ""
            s.words.replaceSubrange(i..<(i + count),
                                    with: [Word(text: term + suffix, after: last.after, isProtected: false)])
            i += 1
        }
    }

    private func match(_ s: Segmented, at i: Int) -> (Pattern, Bool)? {
        let head = s.words[i].lower
        let candidates = patterns[head] ?? patterns[head.withoutPossessive]
        for pattern in candidates ?? [] {
            let count = pattern.words.count
            guard i + count <= s.words.count else { continue }
            var possessive = false
            var ok = true
            for k in 0..<count {
                let word = s.words[i + k]
                if k < count - 1 && !word.after.allSatisfy({ $0 == " " || $0 == "-" }) { ok = false; break }
                if word.lower == pattern.words[k] { continue }
                if k == count - 1 && word.lower.withoutPossessive == pattern.words[k] { possessive = true; continue }
                ok = false
                break
            }
            // A term that is also an everyday word (Will, Mark) must not recase that word.
            if ok && !pattern.isAlias && count == 1 && CommonWords.ordinary.contains(pattern.words[0]) { continue }
            if ok { return (pattern, possessive) }
        }
        return nil
    }

    /// The terms worth sending to a model for this dictation: closest first, then most recent.
    public func relevantTerms(for transcript: String, limit: Int = PersonalDictionary.modelTermLimit,
                              now: Date = Date(), closeness: Double = 0.5) -> [String] {
        let words = Segmented(transcript).words.map(\.lower)
        var grams: [Int: [(chars: [Character], key: [Character])]] = [:]
        func windows(_ size: Int) -> [(chars: [Character], key: [Character])] {
            if let cached = grams[size] { return cached }
            var seen = Set<String>()
            var out: [(chars: [Character], key: [Character])] = []
            if size > 0 && words.count >= size {
                for i in 0...(words.count - size) {
                    let joined = words[i..<(i + size)].joined()
                    if seen.insert(joined).inserted { out.append((Array(joined), Similarity.soundKey(joined))) }
                }
            }
            grams[size] = out
            return out
        }

        var scored: [(term: String, score: Double, order: Int)] = []
        var seenTerms = Set<String>()
        for (order, entry) in entries.enumerated() where seenTerms.insert(entry.term.lowercased()).inserted {
            var best = 0.0
            for phrase in [entry.term] + entry.soundsLike {
                let parts = Segmented(phrase).words.map(\.lower)
                let joined = parts.joined()
                let chars = Array(joined), key = Similarity.soundKey(joined)
                for size in max(1, parts.count - 1)...(parts.count + 1) where best < 1 {
                    for window in windows(size) {
                        // Very different lengths cannot score well, so skip the work.
                        if abs(window.chars.count - chars.count) > max(2, chars.count / 2) { continue }
                        let spelling = Similarity.ratio(window.chars, chars)
                        let sound = Similarity.ratio(window.key, key) * 0.9
                        best = max(best, spelling, sound)
                    }
                }
            }
            // A dictionary can hold private names, so one that sounds like nothing said is not sent at all.
            // Short names resemble many ordinary words, so a strict caller asks still more of them.
            let isShort = closeness > 0.5 && entry.term.filter(\.isLetter).count < 5
            guard best >= (isShort ? max(closeness, 0.85) : closeness) else { continue }
            // Recency only breaks near ties.
            let days = entry.lastUsed.map { max(0, now.timeIntervalSince($0) / 86_400) }
            let recency = days.map { 0.15 / (1 + $0 / 7) } ?? 0
            scored.append((entry.term, best + recency, order))
        }
        scored.sort { $0.score != $1.score ? $0.score > $1.score : $0.order < $1.order }
        return scored.prefix(max(0, limit)).map(\.term)
    }
}
