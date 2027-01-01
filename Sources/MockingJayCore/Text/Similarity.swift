import Foundation

/// Cheap spelling and sound comparison, used to rank dictionary terms and to tell a
/// respelling from a different word.
enum Similarity {
    static func distance(_ a: [Character], _ b: [Character]) -> Int {
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var row = Array(0...b.count)
        for i in 1...a.count {
            var diagonal = row[0]
            row[0] = i
            for j in 1...b.count {
                let above = row[j]
                let cost = a[i - 1] == b[j - 1] ? diagonal : diagonal + 1
                row[j] = min(cost, above + 1, row[j - 1] + 1)
                diagonal = above
            }
        }
        return row[b.count]
    }

    static func ratio(_ a: [Character], _ b: [Character]) -> Double {
        let longest = max(a.count, b.count)
        return longest == 0 ? 1 : 1 - Double(distance(a, b)) / Double(longest)
    }

    /// A rough English sound key: consonant skeleton after folding common spellings.
    static func soundKey(_ word: String) -> [Character] {
        var s = word.lowercased().filter { $0.isLetter || $0.isNumber }
        for (from, to) in [("ough", "o"), ("ph", "f"), ("gh", "g"), ("ck", "k"), ("sch", "sk"), ("ce", "se"),
                           ("ci", "si"), ("cy", "sy"), ("c", "k"), ("q", "k"), ("x", "ks"), ("z", "s"),
                           ("dg", "j"), ("wr", "r"), ("kn", "n"), ("wh", "w"), ("bh", "v"), ("mh", "v")] {
            s = s.replacingOccurrences(of: from, with: to)
        }
        var key: [Character] = []
        for (i, c) in s.enumerated() {
            if i > 0 && "aeiouyhw".contains(c) { continue }
            if key.last != c { key.append(c) }
        }
        return key
    }

    /// 0...1, the better of spelling and sound.
    static func score(_ a: String, _ b: String) -> Double {
        let x = a.lowercased(), y = b.lowercased()
        let spelling = ratio(Array(x), Array(y))
        let sound = ratio(soundKey(x), soundKey(y))
        return max(spelling, sound * 0.9)
    }
}
