@testable import MockingJay
import MockingJayCore
import MockingJayMac
@testable import MockingJayStore
import Foundation
import Testing

@Suite struct LearnedWordsTests {
    private let word = LearnedWord(term: "MockingJay", heardAs: "monking j")

    @Test func addsANewWord() {
        #expect(WordChange.adding(word, to: []) == .add(term: "MockingJay", soundsLike: "monking j"))
    }

    @Test func addsToAWordThatIsAlreadyThere() {
        let old = DictionaryTerm(id: UUID(), term: "MockingJay", soundsLike: "mockingj", lastUsedAt: nil)
        #expect(WordChange.adding(word, to: [old]) == .edit(old.id, term: "MockingJay", soundsLike: "mockingj, monking j"))
        #expect(WordChange.adding(LearnedWord(term: "MockingJay", heardAs: "Mockingj"), to: [old]) == nil)
        #expect(WordChange.adding(LearnedWord(term: "MockingJay"), to: [old]) == nil)
        #expect(WordChange.adding(LearnedWord(term: "Mockingjay"), to: [old])
            == .edit(old.id, term: "Mockingjay", soundsLike: "mockingj"))
    }

    @Test func neverRewritesAWordTheUserAdded() {
        let other = DictionaryTerm(id: UUID(), term: "Monking J", soundsLike: nil, lastUsedAt: nil)
        #expect(WordChange.adding(word, to: [other]) == .add(term: "MockingJay", soundsLike: nil))
    }

    @Test func asksInPlainWords() {
        #expect(WordQuestion.display(for: word)
            == .message("Add “MockingJay” to your dictionary? Heard as “monking j”.", action: "Add"))
    }

    @Test func aLongQuestionStaysReadable() {
        let long = LearnedWord(term: "Kirribilli Consulting Group", heardAs: "kirra billy consulting group")
        #expect(WordQuestion.display(for: long)
            == .message("Add “Kirribilli Consulting Group” to your dictionary?", action: "Add"))
    }

    @Test func remembersANo() {
        #expect(WordQuestion.declining(word, in: ["mockingjay", "other"]) == ["other", "mockingjay"])
        let many = (0..<WordQuestion.mostDeclined).map(String.init)
        #expect(WordQuestion.declining(word, in: many).count == WordQuestion.mostDeclined)
    }
}
