import MockingJayCore
import Foundation
import Testing
@testable import MockingJayMac

@Suite struct CursorFitPlanTests {
    private let field = InsertionTarget(bundleID: "app", appName: "App", processID: 7, elementID: "x")

    private func previous(
        _ text: String = "First one.", to target: InsertionTarget? = nil, age: Duration = .seconds(5),
        characters: Int? = nil
    ) -> CursorFitPlan.Previous? {
        CursorFitPlan.Previous(text: text, from: field, to: target ?? field, age: age, charactersAfterwards: characters)
    }

    @Test func fitsToReadableText() {
        let around = CursorText(before: "I saw", after: " today")
        #expect(CursorFitPlan.fit("The dog.", category: .document, around: around, previous: nil) == " the dog")
    }

    @Test func changesNothingWhenNothingIsKnown() {
        for around in [nil, CursorText()] {
            #expect(CursorFitPlan.fit("The dog.", category: .other, around: around, previous: nil) == "The dog.")
        }
    }

    @Test func spacesConsecutiveDictationsInUnreadableApps() {
        #expect(CursorFitPlan.fit("Second one.", category: .aiChat, around: nil, previous: previous()) == " Second one.")
        // What can be read wins over what we remember.
        let empty = CursorText(before: "", after: "")
        #expect(CursorFitPlan.fit("Second.", category: .other, around: empty, previous: previous(characters: 10)) == "Second.")
    }

    @Test func distrustsAFieldThatIsAlwaysEmpty() {
        let empty = CursorText(before: "", after: "")
        #expect(CursorFitPlan.fit("Second.", category: .other, around: empty, previous: previous(characters: 0)) == " Second.")
        #expect(CursorFitPlan.fit("Second.", category: .other, around: empty, previous: nil) == "Second.")
    }

    @Test func remembersOnlyTheSameFieldAndOnlyBriefly() {
        var other = field
        other.elementID = "y"
        #expect(previous(to: other) == nil)
        other = field
        other.processID = 8
        #expect(previous(to: other) == nil)
        #expect(previous(age: .seconds(61)) == nil)
        #expect(previous(String(repeating: "a", count: 500))?.tail.count == CursorFitPlan.reach)
    }

    @Test(arguments: [AppCategory.terminal, .code])
    func onlyAddsASpaceInTerminalsAndEditors(category: AppCategory) {
        let around = CursorText(before: "git commit ", after: "x")
        #expect(CursorFitPlan.fit("The dog.", category: category, around: around, previous: nil) == "The dog.")
        #expect(CursorFitPlan.fit("The dog.", category: category, around: nil, previous: previous("I saw")) == " The dog.")
        #expect(CursorFitPlan.fit("the dog", category: category, around: nil, previous: previous("Done. ")) == "the dog")
    }

    @Test func swapIsFittedLikeTheFirstVersion() {
        let around = CursorText(before: "I saw", after: "")
        #expect(CursorFitPlan.fitSwap("The um dog.", category: .email, around: around, hadSpaceAdded: true) == " the um dog.")
        #expect(CursorFitPlan.fitSwap("The um dog.", category: .email, around: nil, hadSpaceAdded: true) == " The um dog.")
        #expect(CursorFitPlan.fitSwap("The um dog.", category: .code, around: around, hadSpaceAdded: false) == "The um dog.")
    }

    @Test func asksForTextOnBothSidesOfTheSelection() throws {
        let middle = try #require(CursorFitPlan.ranges(selectionStart: 100, selectionLength: 10, characters: 500))
        #expect(middle.before == 40..<100)
        #expect(middle.after == 110..<170)
        let small = try #require(CursorFitPlan.ranges(selectionStart: 2, selectionLength: 0, characters: 3))
        #expect(small.before == 0..<2)
        #expect(small.after == 2..<3)
        let swap = try #require(CursorFitPlan.ranges(selectionStart: 30, selectionLength: 0, characters: 30, skipping: 20))
        #expect(swap.before == 0..<10)
        #expect(swap.after == 30..<30)
        #expect(CursorFitPlan.ranges(selectionStart: 5, selectionLength: 0, characters: nil)?.after == nil)
    }

    @Test func rejectsImpossiblePositions() {
        #expect(CursorFitPlan.ranges(selectionStart: -1, selectionLength: 0, characters: 5) == nil)
        #expect(CursorFitPlan.ranges(selectionStart: Int.max, selectionLength: 0, characters: nil) == nil)
        #expect(CursorFitPlan.ranges(selectionStart: 9, selectionLength: 0, characters: 5) == nil)
        #expect(CursorFitPlan.ranges(selectionStart: 3, selectionLength: 0, characters: 5, skipping: 4) == nil)
    }
}
