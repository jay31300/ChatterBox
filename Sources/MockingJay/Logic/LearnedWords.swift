import MockingJayCore
import MockingJayMac
import MockingJayStore
import Foundation

/// What saying yes to a suggestion does to the dictionary.
enum WordChange: Equatable, Sendable {
    case add(term: String, soundsLike: String?)
    case edit(UUID, term: String, soundsLike: String?)

    /// Nil when the dictionary already covers it.
    static func adding(_ word: LearnedWord, to terms: [DictionaryTerm]) -> WordChange? {
        var heardAs = word.heardAs
        // What was heard is itself a word the user added, so rewriting it would undo their choice.
        if terms.contains(where: { $0.term.lowercased() == heardAs?.lowercased() }) { heardAs = nil }
        guard let old = terms.first(where: { $0.term.lowercased() == word.term.lowercased() }) else {
            return .add(term: word.term, soundsLike: heardAs)
        }
        var phrases = DictionaryEntry(old).soundsLike
        let isNew = heardAs.map { heard in !phrases.contains { $0.lowercased() == heard.lowercased() } } ?? false
        guard isNew || old.term != word.term else { return nil }
        if isNew, let heardAs { phrases.append(heardAs) }
        return .edit(old.id, term: word.term, soundsLike: phrases.isEmpty ? nil : phrases.joined(separator: ", "))
    }
}

enum WordQuestion {
    static let mostDeclined = 300
    /// About two lines of the pill.
    private static let longest = 68

    static func display(for word: LearnedWord) -> PillDisplay {
        let question = "Add “\(word.term)” to your dictionary?"
        let full = word.heardAs.map { "\(question) Heard as “\($0)”." } ?? question
        return .message(full.count > longest ? question : full, action: "Add")
    }

    /// Oldest first, so the oldest are forgotten first.
    static func declining(_ word: LearnedWord, in declined: [String]) -> [String] {
        let term = word.term.lowercased()
        return Array((declined.filter { $0 != term } + [term]).suffix(mostDeclined))
    }
}
