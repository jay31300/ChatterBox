import Foundation
import Testing
@testable import MockingJayCore

@Suite struct WritingStyleTests {
    private func formal(_ text: String, isEmail: Bool = true, startsMessage: Bool = true) -> String {
        FormalStyle.apply(text, isEmail: isEmail, startsMessage: startsMessage)
    }

    @Test func startsFormalInEmailAndCasualInChats() {
        let styles = AppStyles()
        #expect(styles[.email] == .formal)
        #expect(styles[.workChat] == .casual)
        #expect(styles[.personalChat] == .casual)
        for category in [AppCategory.aiChat, .document, .other, .code, .terminal] { #expect(styles[category] == .standard) }
    }

    @Test func remembersChoicesButNeverForCode() throws {
        var styles = AppStyles()
        styles[.email] = .casual
        styles[.code] = .formal
        styles[.terminal] = .casual
        let read = try JSONDecoder().decode(AppStyles.self, from: JSONEncoder().encode(styles))
        #expect(read == styles)
        #expect(read[.email] == .casual)
        #expect(read[.code] == .standard)
        #expect(read[.terminal] == .standard)
    }

    @Test func laysOutAnEmail() {
        #expect(formal("Hi Sam, thanks for the draft. I will read it today. Kind regards, Jay.")
            == "Hi Sam,\n\nThanks for the draft. I will read it today.\n\nKind regards,\nJay")
    }

    @Test(arguments: [
        ("Good morning team. The build is ready.", "Good morning team,\n\nThe build is ready."),
        ("Hi Sam and Priya, see below.", "Hi Sam and Priya,\n\nSee below."),
        ("Hi Sam, John and Priya, see below.", "Hi Sam, John and Priya,\n\nSee below."),
        ("Hi Sam, John and I think so.", "Hi Sam,\n\nJohn and I think so."),
        ("Hi, Sam, see below.", "Hi Sam,\n\nSee below."),
        ("Hi, John said it works.", "Hi,\n\nJohn said it works."),
        ("Good morning, Sam, see below.", "Good morning Sam,\n\nSee below."),
        ("Dear Dr. Smith, see below.", "Dear Dr. Smith,\n\nSee below."),
        ("Hi O'Brien, it's done.", "Hi O'Brien,\n\nIt's done."),
        ("Hi, It's done.", "Hi,\n\nIt's done."),
        ("It is done. Talk soon, Jay.", "It is done.\n\nTalk soon,\nJay"),
        ("Hello! It works.", "Hello!\n\nIt works."),
        ("It is done. Thanks, Jay", "It is done.\n\nThanks,\nJay"),
        ("See you at 5. Kind regards, Jay.", "See you at 5.\n\nKind regards,\nJay"),
        ("It is done. Regards.", "It is done.\n\nRegards,"),
    ])
    func separatesGreetingsAndSignOffs(said: String, expected: String) {
        #expect(formal(said) == expected)
    }

    @Test(arguments: [
        "Hi Sam", "Hi Sam,", "Hi is what I said.", "I said hi, Sam.", "It is done. Thanks Sam.",
        "It is done. Thanks.", "Give him my regards, Jay.", "Project update for Monday", "Good idea, Sam.",
        "Hi Sam,\n\nIt is done.\n\nKind regards,\nJay", "Buy these. All of them.\n- milk\n- eggs",
    ])
    func leavesOtherTextAlone(said: String) {
        #expect(formal(said) == said)
    }

    @Test func greetsOnlyAtTheStartOfAnEmail() {
        #expect(formal("Hi Sam, thanks.", startsMessage: false) == "Hi Sam, thanks.")
        #expect(formal("Hi Sam, thanks. Kind regards, Jay.", isEmail: false) == "Hi Sam, thanks. Kind regards, Jay.")
    }

    @Test func finishesSentences() {
        #expect(formal("It works. we can ship it") == "It works. We can ship it.")
        #expect(formal("It works. See https://example.com/a") == "It works. See https://example.com/a")
        #expect(formal("Bring cups, plates, etc. and water.") == "Bring cups, plates, etc. and water.")
        #expect(formal("It works. iPhone next?") == "It works. iPhone next?")
    }

    /// The promise of every style: the same words, in the same order.
    @Test(arguments: [
        "Hi Sam, thanks for the 3 drafts. i will not be there at 9:45 am, e.g. Monday. Kind regards, Jay.",
        "Good evening all. it costs $4,250.50, not $5,000. Cheers, Jay Patel", "🙂 Hello, Zoë. ok then. Best wishes",
    ])
    func neverChangesAWord(said: String) {
        func words(_ text: String) -> [String] { Segmented(text).words.map(\.lower) }
        #expect(words(formal(said)) == words(said))
    }

    /// The same promise over every clean-up case. Doing it twice must also change nothing more.
    @Test func keepsTheWordsOfEveryCleanupCase() throws {
        struct Case: Decodable { var raw: String, accepted: [String] }
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("eval/cases/public/cleanup.jsonl")
        let lines = try String(contentsOf: file, encoding: .utf8).split(separator: "\n")
        #expect(lines.count > 100)
        for line in lines {
            let item = try JSONDecoder().decode(Case.self, from: Data(line.utf8))
            for text in [item.raw] + item.accepted {
                let styled = formal(text)
                #expect(Segmented(styled).words.map(\.lower) == Segmented(text).words.map(\.lower))
                #expect(formal(styled) == styled)
            }
        }
    }

    @Test func dropsOnlyAPlainFullStop() {
        #expect(CursorFit.withoutLastStop("See you at 5.") == "See you at 5")
        for text in ["Really?", "Yes!", "Well...", "At 5 p.m.", "Cups, etc.", "No stop", ""] {
            #expect(CursorFit.withoutLastStop(text) == nil)
        }
    }
}
