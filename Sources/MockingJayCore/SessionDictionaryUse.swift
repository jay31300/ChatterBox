import Foundation

/// Finds which dictionary terms ended up in a finished text.
enum DictionaryUse {
    /// Whole words with the dictionary's own capitals, so "Will" is not counted for "will". A capital
    /// at the start of a sentence is allowed for.
    static func terms(_ vocabulary: [String], in text: String) -> [String] {
        let words = Set(text.split { !isWordCharacter($0) })
        return vocabulary.filter { term in
            let capitalised = term.prefix(1).uppercased() + term.dropFirst()
            return [term, capitalised].contains { form in
                // The set lookup rules out nearly everything before the slower search.
                guard let first = form.split(whereSeparator: { !isWordCharacter($0) }).first,
                      words.contains(first) else { return false }
                return containsWhole(form, in: text)
            }
        }
    }

    private static func containsWhole(_ term: String, in text: String) -> Bool {
        var start = text.startIndex
        while let found = text.range(of: term, options: .literal, range: start..<text.endIndex) {
            let before = found.lowerBound > text.startIndex ? text[text.index(before: found.lowerBound)] : " "
            let after = found.upperBound < text.endIndex ? text[found.upperBound] : " "
            if !isWordCharacter(before), !isWordCharacter(after) { return true }
            start = text.index(after: found.lowerBound)
        }
        return false
    }

    private static func isWordCharacter(_ character: Character) -> Bool { character.isLetter || character.isNumber }
}
