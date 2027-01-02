import Foundation

/// How finished text is dressed for the app it goes into. A style changes capitals, punctuation
/// and line breaks, and never a word.
public enum WritingStyle: String, Sendable, Codable, CaseIterable {
    /// Every sentence is finished properly. In email, the greeting and sign-off get their own lines.
    case formal
    /// As it came from tidying up.
    case standard
    /// No full stop at the very end, as most people type in a chat.
    case casual
}

/// The style for each kind of app.
public struct AppStyles: Sendable, Codable, Equatable {
    /// The kinds with a choice. Code and commands are never restyled.
    public static let choices: [AppCategory] = [.email, .workChat, .personalChat, .aiChat, .document, .other]

    private var chosen: [String: String] = [:]

    public init() {}

    public subscript(category: AppCategory) -> WritingStyle {
        get {
            guard Self.choices.contains(category) else { return .standard }
            return chosen[category.rawValue].flatMap(WritingStyle.init(rawValue:)) ?? Self.usual(category)
        }
        set {
            guard Self.choices.contains(category) else { return }
            chosen[category.rawValue] = newValue.rawValue
        }
    }

    private static func usual(_ category: AppCategory) -> WritingStyle {
        switch category {
        case .email: .formal
        case .workChat, .personalChat: .casual
        case .aiChat, .code, .terminal, .document, .other: .standard
        }
    }
}

/// The formal style. Casual is only a missing full stop, which `CursorFit` handles.
public enum FormalStyle {
    private static let greetings = CommonWords.set("hi hello hey dear")
    private static let dayParts = CommonWords.set("morning afternoon evening")
    private static let addressees = CommonWords.set("all team everyone everybody both there folks guys mate again sir madam colleagues friends and")
    /// Closings that can only be a sign-off.
    private static let closings = [
        "kind regards", "best regards", "warm regards", "warmest regards", "regards", "best wishes",
        "all the best", "yours sincerely", "yours faithfully", "yours truly", "sincerely",
    ]
    /// Also said in the middle of a message, so these need a name after them.
    private static let thanks = ["many thanks", "thanks", "thank you", "cheers", "best", "talk soon", "speak soon"]
    private static let titles = CommonWords.set("mr mrs ms dr prof")
    private static let abbreviations = CommonWords.set("etc vs approx mr mrs ms dr prof eg ie inc ltd co dept min max fig ext tel jan feb aug sept oct nov dec")

    /// `isEmail` allows the line breaks. `startsMessage` is false when text comes before this,
    /// where a greeting would not be one.
    public static func apply(_ text: String, isEmail: Bool, startsMessage: Bool) -> String {
        var s = Segmented(text)
        guard !s.words.isEmpty else { return text }
        capitaliseSentences(&s)
        finish(&s)
        if isEmail {
            separateSignOff(&s)
            if startsMessage { separateGreeting(&s) }
        }
        return s.text
    }

    private static func capitaliseSentences(_ s: inout Segmented) {
        for i in s.words.indices.dropFirst() {
            let word = s.words[i]
            guard endsSentence(s.words[i - 1]), !word.isProtected, word.text.isPlainLowercase else { continue }
            s.words[i].text = word.text.capitalisedFirst
        }
    }

    private static func endsSentence(_ word: Word) -> Bool {
        let gap = word.after
        guard let mark = gap.first, ".?!".contains(mark), gap.count > 1,
              gap.dropFirst().allSatisfy(\.isWhitespace) else { return false }
        // "e.g. this" and "etc. and" carry on.
        return mark != "." || !word.text.contains(".") && !abbreviations.contains(word.lower)
            && (word.text.count > 1 || word.text.first?.isNumber == true)
    }

    /// A lone phrase may be a subject line or a name, so only text that already holds
    /// a whole sentence gets its missing full stop. Lists and text already laid out are left alone.
    private static func finish(_ s: inout Segmented) {
        let last = s.words.count - 1
        guard last > 0, !s.words.contains(where: { $0.after.contains("\n") }), s.words[last].after.allSatisfy(\.isWhitespace), !s.words[last].isProtected,
              s.words[..<last].contains(where: endsSentence) else { return }
        s.words[last].after = "." + s.words[last].after
    }

    // MARK: Email

    private static func separateGreeting(_ s: inout Segmented) {
        // "Hi, Sam, ..." is heard as often as "Hi Sam, ...". The pause is not part of the greeting.
        if let opening = openingEnd(s), opening + 2 < s.words.count, s.words[opening].after == ", ",
           isName(s.words[opening + 1]), isMark(s.words[opening + 1].after, ",.!") { s.words[opening].after = " " }
        guard s.lead.isEmpty, let end = greetingEnd(s), end + 1 < s.words.count else { return }
        let mark = s.words[end].after.first == "!" ? "!" : ","
        s.words[end].after = mark + "\n\n"
        let next = s.words[end + 1]
        if !next.isProtected, next.text.isPlainLowercase { s.words[end + 1].text = next.text.capitalisedFirst }
    }

    /// The last word of "Hi Sam," or "Good morning Sam and Priya,".
    private static func greetingEnd(_ s: Segmented) -> Int? {
        guard var end = openingEnd(s) else { return nil }
        let limit = min(s.words.count, end + 6)
        while joinsNext(s.words[end]), end + 1 < limit, isAddressee(s.words[end + 1]) { end += 1 }
        guard isMark(s.words[end].after, ",.!") else { return nil }

        // "Hi Sam, John and Priya, ..." goes on past the first comma.
        var i = end + 1
        var hasAnd = false
        while s.words[end].after == ", ", i < limit, isAddressee(s.words[i]) {
            if s.words[i].lower == "and" { hasAnd = true }
            if hasAnd, s.words[i].lower != "and", isMark(s.words[i].after, ",.!") { return i }
            guard s.words[i].after == " " || s.words[i].after == ", " else { break }
            i += 1
        }
        return end
    }

    /// The last word of "Hi" or "Good morning".
    private static func openingEnd(_ s: Segmented) -> Int? {
        if greetings.contains(s.words[0].lower) { return 0 }
        guard s.words.count > 1, s.words[0].lower == "good", s.words[0].after == " ",
              dayParts.contains(s.words[1].lower) else { return nil }
        return 1
    }

    /// "Dr. Smith" is one name.
    private static func joinsNext(_ word: Word) -> Bool {
        word.after == " " || word.after == ". " && titles.contains(word.lower)
    }

    private static func separateSignOff(_ s: inout Segmented) {
        let count = s.words.count
        for start in max(1, count - 6)..<max(1, count) where endsSentence(s.words[start - 1]) {
            guard let (length, needsName) = closing(s, at: start) else { continue }
            let end = start + length - 1
            let names = s.words[(end + 1)...]
            let gap = s.words[end].after
            if names.isEmpty {
                guard !needsName, gap.isEmpty || isMark(gap + " ", ",.") else { continue }
            } else {
                guard names.count <= 3, names.allSatisfy({ isName($0) }),
                      names.dropLast().allSatisfy({ $0.after == " " }),
                      names.last.map({ $0.after.isEmpty || $0.after == "." }) == true,
                      // "Thanks Sam" is said to Sam. "Thanks, Sam" is signed by Sam.
                      isMark(gap, ",.") || !needsName && gap == " " else { continue }
                s.words[count - 1].after = ""
            }
            s.words[start - 1].after = s.words[start - 1].after.trimmingCharacters(in: .whitespaces) + "\n\n"
            s.words[end].after = names.isEmpty ? "," : ",\n"
            return
        }
    }

    private static func closing(_ s: Segmented, at start: Int) -> (length: Int, needsName: Bool)? {
        for (phrases, needsName) in [(closings, false), (thanks, true)] {
            for phrase in phrases {
                let words = phrase.split(separator: " ")
                guard start + words.count <= s.words.count else { continue }
                let found = s.words[start..<start + words.count]
                if zip(found, words).allSatisfy({ $0.lower == $1 }), found.dropLast().allSatisfy({ $0.after == " " }) {
                    return (words.count, needsName)
                }
            }
        }
        return nil
    }

    private static func isAddressee(_ word: Word) -> Bool { addressees.contains(word.lower) || isName(word) }

    private static func isName(_ word: Word) -> Bool {
        !word.isProtected && word.text.first?.isUppercase == true && word.text != "I"
            && !["'s", "'m", "'d", "'ll", "'re", "'ve", "'t"].contains(where: word.lower.hasSuffix)
    }

    /// One of `marks`, then a space.
    private static func isMark(_ gap: String, _ marks: String) -> Bool {
        gap.count == 2 && gap.last == " " && gap.first.map { marks.contains($0) } == true
    }
}
