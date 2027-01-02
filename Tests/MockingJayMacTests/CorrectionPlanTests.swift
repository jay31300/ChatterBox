import MockingJayCore
import Foundation
import Testing
@testable import MockingJayMac

@Suite struct CorrectionPlanTests {
    /// A pretend field, read the way Accessibility would.
    private func reader(_ field: String) -> CorrectionPlan.Reader {
        { range in
            let text = field as NSString
            return range.upperBound <= text.length ? text.substring(with: NSRange(range)) : nil
        }
    }

    private func position(_ field: String, caret: Int? = nil) -> TextPosition {
        TextPosition(characters: field.utf16.count, caret: caret ?? field.utf16.count, selected: 0)
    }

    private func locate(
        _ text: String, in field: String, caret: Int? = nil, before: TextPosition? = nil,
        earlier: CorrectionPlan.Place? = nil
    ) -> CorrectionPlan.Place? {
        CorrectionPlan.place(
            text, before: before, earlier: earlier, now: position(field, caret: caret), read: reader(field))
    }

    private func words(_ place: CorrectionPlan.Place, now field: String) -> CorrectionFinder.Result? {
        CorrectionPlan.current(place, now: position(field), read: reader(field)).map {
            CorrectionFinder(window: place.window, dictated: place.dictated, spoken: place.spoken)
                .compare(with: $0, isKnown: { !["monking", "mockingjay"].contains($0) })
        }
    }

    private let found = CorrectionFinder.Result.words([LearnedWord(term: "MockingJay", heardAs: "monking j")])

    @Test func findsTheDictationAtTheCaret() throws {
        let place = try #require(locate("I like Monking J.", in: "Hi 👋 I like Monking J."))
        #expect(place.start == 6)
        #expect(words(place, now: "Hi 👋 I like MockingJay.") == found)
    }

    @Test func findsItAfterTheCaretHasMoved() {
        let before = TextPosition(characters: 3, caret: 3, selected: 0)
        #expect(locate("I like it.", in: "Hi I like it. Yes", before: before)?.start == 3)
        #expect(locate("I like it.", in: "Hi I like it. Yes") == nil)
    }

    @Test func givesUpWhenTheFieldHoldsSomethingElse() {
        #expect(locate("I like it.", in: "I like it!") == nil)
        #expect(locate("I like it.", in: "") == nil)
    }

    @Test func survivesNumbersThatMakeNoSense() {
        for odd in [Int.max, Int.min, -1] {
            let before = TextPosition(characters: odd, caret: odd, selected: 0)
            #expect(locate("I like it.", in: "I like it!", before: before) == nil)
        }
        #expect(locate("I like it.", in: "I like it.", caret: Int.max) == nil)
    }

    @Test func followsTheDictationWhenTextBeforeItChanges() throws {
        let opening = String(repeating: "word ", count: 60)
        let place = try #require(locate("I like Monking J.", in: opening + "I like Monking J."))
        #expect(words(place, now: opening + opening + "I like MockingJay.") == found)
        #expect(words(place, now: String(opening.dropLast(50)) + "I like MockingJay.") == found)
    }

    @Test func anEmptiedFieldMeansItWasSent() throws {
        let place = try #require(locate("I like Monking J.", in: "I like Monking J."))
        #expect(words(place, now: "") == .gone)
    }

    @Test func coversTheDictationBeforeAsWell() throws {
        let first = try #require(locate("I like Monking J.", in: "I like Monking J."))
        let field = "I like Monking J. It works."
        let both = try #require(locate(" It works.", in: field, earlier: first))
        #expect(both.start == 0)
        #expect(words(both, now: "I like MockingJay. It works.") == found)
    }

    @Test @MainActor func theMacKnowsOrdinaryWords() {
        #expect(Spelling.isKnown("colour"))
        #expect(!Spelling.isKnown("monking"))
    }
}
