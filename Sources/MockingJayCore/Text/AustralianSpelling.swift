import Foundation

/// US to Australian spelling from an explicit word list. A list is slower to grow than
/// suffix rules, but cannot turn "size" into "sise". Words whose right spelling depends
/// on meaning (program, license, practice, meter, check, tire) are left alone.
public enum AustralianSpelling {
    static func table() -> [String: String] {
        var map: [String: String] = [:]
        func add(_ us: String, _ au: String, _ suffixes: [String]) {
            for suffix in suffixes { map[us + suffix] = au + suffix }
        }
        // -ize verbs, given without the final "ze".
        for stem in """
        organi reali recogni apologi customi prioriti summari finali authori categori emphasi minimi maximi optimi
        speciali utili memori critici normali visuali standardi synchroni initiali personali generali centrali
        modernisi modernii legali civili colonii harmonii jeopardi mobili stabili sterili symboli sympathi
        agoni fertili hospitali immuni monopoli penali publici revolutioni scrutini vandali
        """.split(whereSeparator: { $0.isWhitespace }).map(String.init) {
            for end in ["ze", "zes", "zed", "zing", "zer", "zers", "zation", "zations", "zable"] {
                map[stem + end] = stem + "s" + end.dropFirst()
            }
        }
        for stem in ["analy", "paraly", "cataly"] {
            for end in ["ze", "zed", "zing", "zer", "zers"] { map[stem + end] = stem + "s" + end.dropFirst() }
        }
        for stem in """
        col fav hon lab neighb behavi flav hum rum harb vap od tum endeav sav vig splend rig val arm cand clam
        """.split(whereSeparator: { $0.isWhitespace }).map(String.init) {
            add(stem + "or", stem + "our", ["", "s", "ed", "ing", "able", "ably", "ful", "ite", "ites", "er", "ers",
                                           "hood", "al", "ally", "less"])
        }
        // Australian English drops the "u" again before these endings.
        for (us, au) in [("humorous", "humorous"), ("vigorous", "vigorous")] { map[us] = au }
        for stem in ["cent", "theat", "lit", "fib", "calib", "somb", "meag", "spect", "kilomet", "centimet",
                     "millimet", "kilolit", "millilit"] {
            add(stem + "er", stem + "re", ["", "s"])
        }
        map["centered"] = "centred"
        map["centering"] = "centring"
        for stem in ["travel", "cancel", "label", "model", "fuel", "signal", "counsel", "marvel", "jewel", "level"] {
            for end in ["ed", "ing", "er", "ers"] { map[stem + end] = stem + "l" + end }
        }
        // "modeler" and friends follow the rule; "parallel" style exceptions are not listed.
        for (us, au) in [
            ("catalog", "catalogue"), ("catalogs", "catalogues"), ("defense", "defence"), ("offense", "offence"),
            ("pretense", "pretence"), ("gray", "grey"), ("jewelry", "jewellery"), ("marvelous", "marvellous"),
            ("aluminum", "aluminium"), ("mom", "mum"), ("moms", "mums"), ("plow", "plough"), ("cozy", "cosy"),
            ("pajamas", "pyjamas"), ("enrollment", "enrolment"), ("fulfill", "fulfil"), ("fulfills", "fulfils"),
            ("skillful", "skilful"), ("enroll", "enrol"), ("installment", "instalment"),
        ] { map[us] = au }
        return map
    }

    private static let words = table()

    static func word(_ lower: String) -> String { words[lower] ?? lower }

    public static func convert(_ text: String, category: AppCategory, keeping vocabulary: [String] = []) -> String {
        if category == .code || category == .terminal { return text }
        var s = Segmented(text)
        convert(&s, keeping: vocabulary)
        return s.text
    }

    static func convert(_ s: inout Segmented, keeping vocabulary: [String]) {
        let keep = Set(vocabulary.flatMap { Segmented($0).words.map(\.lower) })
        for i in s.words.indices where !s.words[i].isProtected {
            // Nearly every word has nothing to change, so rule that out cheaply.
            let folded = s.words[i].lower
            if !folded.utf8.contains(45) && words[folded.withoutPossessive] == nil { continue }
            let original = s.words[i].text
            let parts = original.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
            let converted = parts.map { part -> String in
                let lower = part.lowercased()
                let bare = lower.withoutPossessive
                guard let replacement = words[bare], !keep.contains(bare) else { return part }
                let suffix = String(part.dropFirst(bare.count))
                if part.isPlainLowercase { return replacement + suffix }
                // A capital mid-sentence, or before another capital, marks a name such as "Lincoln Center".
                let nameLike = !s.startsSentence(i) ||
                    (i + 1 < s.words.count && s.words[i + 1].text.first?.isUppercase == true
                        && s.words[i + 1].lower != "i" && !s.words[i].after.contains { ".?!".contains($0) })
                guard part.isPlainCapitalised, !nameLike else { return part }
                return replacement.capitalisedFirst + suffix
            }
            let joined = converted.joined(separator: "-")
            if joined != original { s.words[i].text = joined }
        }
    }
}
