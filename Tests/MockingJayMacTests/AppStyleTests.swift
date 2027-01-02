import MockingJayCore
import Foundation
import Testing
@testable import MockingJayMac

@Suite struct AppStyleTests {
    private let field = InsertionTarget(bundleID: "app", appName: "App", processID: 7, elementID: "x")
    private let empty = CursorText(before: "", after: "")

    private func previous(_ text: String, droppedStop: Bool = true) -> CursorFitPlan.Previous? {
        CursorFitPlan.Previous(text: text, from: field, to: field, age: .seconds(5),
                               charactersAfterwards: text.count, droppedStop: droppedStop)
    }

    private func casual(_ text: String, _ around: CursorText?, _ previous: CursorFitPlan.Previous? = nil,
                        category: AppCategory = .personalChat, fitting: CursorFitting = .full) -> FittedText {
        CursorFitPlan.fit(text, style: .casual, category: category, around: around, previous: previous, fitting: fitting)
    }

    @Test func casualLeavesOffTheLastStop() {
        #expect(casual("Running late. See you at 5.", empty)
            == FittedText(text: "Running late. See you at 5", droppedStop: true))
        #expect(casual("Running late?", nil) == FittedText(text: "Running late?"))
        // Another sentence follows, so the stop is needed.
        #expect(casual("Running late.", CursorText(before: "", after: " See you.")).text == "Running late.")
    }

    @Test func givesTheStopBackWhenMoreIsSaid() {
        let expected = FittedText(text: ". The bus broke down", droppedStop: true, paidStop: true)
        #expect(casual("The bus broke down.", CursorText(before: "Running late", after: ""), previous("Running late")) == expected)
        #expect(casual("The bus broke down.", nil, previous("Running late")) == expected)
        // The message was sent, or the cursor is somewhere else.
        #expect(casual("The bus.", empty, previous("Running late")).text == "The bus")
        #expect(casual("The bus.", CursorText(before: "I saw", after: ""), previous("Running late")).text == " the bus")
        // The one before had no stop to begin with.
        #expect(casual("The bus.", nil, previous("Running late", droppedStop: false)).text == " the bus")
    }

    @Test func swapKeepsTheStopThatWasGivenBack() {
        func swap(_ around: CursorText?) -> String {
            CursorFitPlan.fitSwap("The um bus.", style: .casual, category: .personalChat, around: around,
                                  hadSpaceAdded: false, paidStop: true).text
        }
        #expect(swap(CursorText(before: "Running late", after: "")) == ". The um bus")
        #expect(swap(nil) == ". The um bus")
    }

    @Test func appliesNoStyleWithTidyingOffOrInCode() {
        #expect(casual("Hello.", empty, fitting: .spacingOnly).text == "Hello.")
        #expect(casual("Hello.", nil, previous("Hi"), category: .terminal).text == " Hello.")
        #expect(casual("Hello.", nil, previous("Hi"), category: .code).text == " Hello.")
    }

    @Test func formalEmailIsLaidOutOnlyAtItsStart() {
        func formal(_ around: CursorText?, _ previous: CursorFitPlan.Previous? = nil) -> String {
            CursorFitPlan.fit("Hi Sam, it is done.", style: .formal, category: .email, around: around, previous: previous).text
        }
        #expect(formal(empty) == "Hi Sam,\n\nIt is done.")
        #expect(formal(nil) == "Hi Sam,\n\nIt is done.")
        #expect(formal(CursorText(before: "Yes.", after: "")) == " Hi Sam, it is done.")
        #expect(formal(nil, previous("Yes.", droppedStop: false)) == " Hi Sam, it is done.")
    }

    @Test(arguments: [
        ("https://mail.google.com/mail/u/0/#inbox", AppCategory.email),
        ("https://mail.google.com/mail/u/0/#chat/space/A", .workChat),
        ("https://mail.google.com/chat/u/0/", .workChat),
        ("https://app.slack.com/client/T1", .workChat), ("https://web.whatsapp.com/", .personalChat),
        ("https://CLAUDE.ai/new", .aiChat),
    ])
    func recognisesSites(address: String, category: AppCategory) throws {
        #expect(AppCategories.category(forSite: try #require(URL(string: address))) == category)
    }

    @Test(arguments: ["https://example.com", "https://mail.google.com.example.com", "http://mail.google.com", "about:blank"])
    func ignoresOtherSites(address: String) throws {
        #expect(AppCategories.category(forSite: try #require(URL(string: address))) == nil)
    }
}
