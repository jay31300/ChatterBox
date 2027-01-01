import Foundation

/// A word and the punctuation or space that follows it. Keeping the gaps means
/// untouched text comes back byte for byte, emoji included.
struct Word: Sendable, Equatable {
    var text: String { didSet { lower = Word.fold(text) } }
    var after: String
    /// True inside URLs, emails, paths and backticks, which rules must not rewrite.
    var isProtected: Bool
    /// Cached, because every rule compares words without case.
    private(set) var lower: String

    init(text: String, after: String, isProtected: Bool) {
        self.text = text
        self.after = after
        self.isProtected = isProtected
        lower = Word.fold(text)
    }

    private static func fold(_ text: String) -> String {
        if text.utf8.allSatisfy({ $0 > 96 && $0 < 128 }) { return text }
        let lower = text.lowercased()
        return lower.contains("’") ? String(lower.map { $0 == "’" ? "'" : $0 }) : lower
    }
}

struct Segmented: Sendable, Equatable {
    var lead: String
    var words: [Word]

    init(_ string: String) {
        let chars = Array(string)
        let guarded = Segmented.protectedMask(chars)
        var lead = ""
        var words: [Word] = []
        var i = 0
        // The ASCII test first: Unicode property lookups dominate the run time otherwise.
        func isCore(_ c: Character) -> Bool {
            if let a = c.asciiValue { return (a | 32) >= 97 && (a | 32) <= 122 || a >= 48 && a <= 57 }
            return c.isLetter || c.isNumber
        }
        while i < chars.count {
            if isCore(chars[i]) {
                var j = i + 1
                while j < chars.count {
                    if isCore(chars[j]) { j += 1; continue }
                    // A joiner only belongs to the word when a letter or digit follows it.
                    if j + 1 < chars.count, isCore(chars[j + 1]) {
                        let c = chars[j]
                        if "'’-_.@/".contains(c) || (":,".contains(c) && chars[j - 1].isNumber && chars[j + 1].isNumber) {
                            j += 2
                            continue
                        }
                    }
                    break
                }
                words.append(Word(text: String(chars[i..<j]), after: "", isProtected: guarded[i]))
                i = j
            } else {
                if words.isEmpty { lead.append(chars[i]) } else { words[words.count - 1].after.append(chars[i]) }
                i += 1
            }
        }
        self.lead = lead
        self.words = words
    }

    var text: String {
        var out = lead
        for word in words {
            out += word.text
            out += word.after
        }
        return out
    }

    func startsSentence(_ index: Int) -> Bool {
        let gap = index == 0 ? lead : words[index - 1].after
        if index == 0 { return true }
        return gap.contains { ".?!…\n".contains($0) }
    }

    private static func protectedMask(_ chars: [Character]) -> [Bool] {
        var mask = [Bool](repeating: false, count: chars.count)
        var start = 0
        var inBackticks = false
        for i in 0...chars.count {
            if i < chars.count, chars[i] == "`" { inBackticks.toggle() }
            if i < chars.count, inBackticks { mask[i] = true }
            if i == chars.count || chars[i].isWhitespace {
                if i > start && chars[start..<i].contains(where: { "./@_:".contains($0) }) {
                    let chunk = String(chars[start..<i])
                    if looksLikeAddress(chunk) { for k in start..<i { mask[k] = true } }
                }
                start = i + 1
            }
        }
        return mask
    }

    private static func looksLikeAddress(_ chunk: String) -> Bool {
        if chunk.contains("://") || chunk.contains("@") || chunk.lowercased().contains("www.") { return true }
        let c = Array(chunk)
        guard c.count > 2 else { return false }
        for i in 1..<(c.count - 1) where c[i] == "." || c[i] == "/" || c[i] == "_" {
            // "index.ts" and "src/main" count; "p.m." and "and/or" do not.
            if c[i] == "_" { return true }
            let before = c[..<i].reversed().prefix { $0.isLetter }.count
            let after = c[(i + 1)...].prefix { $0.isLetter }.count
            if before >= 2 && after >= 2 {
                if c[i] == "." || chunk.filter({ $0 == "/" }).count > 1 { return true }
            }
        }
        return chunk.hasPrefix("/") || chunk.hasPrefix("~/")
    }
}

/// Finds spoken phrases in a word list without repeated substring searches.
struct PhraseList: Sendable {
    private let byFirstWord: [String: [[String]]]

    init(_ phrases: [String]) {
        byFirstWord = Dictionary(grouping: phrases.map { $0.split(separator: " ").map(String.init) }) { $0[0] }
    }

    /// Every word belonging to a phrase that occurs.
    func words(in list: [String]) -> Set<String> {
        var found = Set<String>()
        for i in list.indices {
            for phrase in byFirstWord[list[i]] ?? []
            where i + phrase.count <= list.count && list[i..<(i + phrase.count)].elementsEqual(phrase) {
                found.formUnion(phrase)
            }
        }
        return found
    }
}

extension String {
    var capitalisedFirst: String {
        guard let first = first else { return self }
        return first.uppercased() + dropFirst()
    }

    var lowercasedFirst: String {
        guard let first = first else { return self }
        return first.lowercased() + dropFirst()
    }

    /// Lower case, but nothing like "iPhone" or "macOS" that carries its own capitals.
    var isPlainLowercase: Bool { !contains { $0.isUppercase } }

    var isPlainCapitalised: Bool {
        guard let first = first, first.isUppercase else { return false }
        return !dropFirst().contains { $0.isUppercase }
    }

    var withoutPossessive: String {
        guard utf8.contains(39) || utf8.contains(0xE2) else { return self }
        for suffix in ["'s", "’s"] where hasSuffix(suffix) && count > 2 { return String(dropLast(2)) }
        return self
    }
}
