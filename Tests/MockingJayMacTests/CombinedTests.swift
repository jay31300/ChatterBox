import AppKit
import ApplicationServices
import MockingJayCore
import Foundation
import Testing
@testable import MockingJayMac

/// PR 3 and PR 5 together: a styled dictation must still be found, and a correction in it noticed.
@Suite struct CombinedPlanTests {
    private func learned(_ said: String, _ style: WritingStyle, _ category: AppCategory, fix: (String, String),
                         before: String = "") throws -> CorrectionFinder.Result {
        let fitted = CursorFitPlan.fit(said, style: style, category: category,
                                       around: CursorText(before: before, after: ""), previous: nil).text
        func reader(_ field: String) -> CorrectionPlan.Reader {
            { range in
                let text = field as NSString
                return range.upperBound <= text.length ? text.substring(with: NSRange(range)) : nil
            }
        }
        let field = before + fitted
        let old = TextPosition(characters: before.utf16.count, caret: before.utf16.count, selected: 0)
        let now = TextPosition(characters: field.utf16.count, caret: field.utf16.count, selected: 0)
        let place = try #require(CorrectionPlan.place(fitted, before: old, earlier: nil, now: now, read: reader(field)))
        let edited = field.replacingOccurrences(of: fix.0, with: fix.1)
        #expect(edited != field)
        let later = TextPosition(characters: edited.utf16.count, caret: 0, selected: 0)
        let current = try #require(CorrectionPlan.current(place, now: later, read: reader(edited)))
        return CorrectionFinder(window: place.window, dictated: place.dictated, spoken: place.spoken)
            .compare(with: current) { !["siobhan", "shivon", "mockingjay", "monking"].contains($0) }
    }

    @Test func learnsFromAFormalEmail() throws {
        let said = "Hi Shivon, thanks for the draft of Monking J. I will read it today. Kind regards, Jay."
        #expect(try learned(said, .formal, .email, fix: ("Shivon", "Siobhan"))
            == .words([LearnedWord(term: "Siobhan", heardAs: "shivon")]))
        #expect(try learned(said, .formal, .email, fix: ("Monking J", "MockingJay"))
            == .words([LearnedWord(term: "MockingJay", heardAs: "monking j")]))
        #expect(try learned(said, .formal, .email, fix: ("today.\n\nKind", "today. Kind")) == .words([]))
    }

    @Test func learnsFromACasualChat() throws {
        #expect(try learned("It is all in Monking J.", .casual, .personalChat, fix: ("Monking J", "MockingJay"), before: "Yes. ")
            == .words([LearnedWord(term: "MockingJay", heardAs: "monking j")]))
        #expect(try learned("See you at 5.", .casual, .personalChat, fix: ("at 5", "at 5.")) == .words([]))
    }
}

