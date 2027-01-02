import Testing
@testable import MockingJayCore

@Suite struct SecondReviewTests {
    private func verdict(_ source: String, _ candidate: String, _ category: AppCategory = .email) -> GuardVerdict {
        OutputGuard().check(candidate: candidate, source: source, context: TextContext(appCategory: category))
    }
    private func isRejected(_ source: String, _ candidate: String, _ category: AppCategory = .email) -> Bool {
        if case .rejected = verdict(source, candidate, category) { return true }
        return false
    }

    @Test(arguments: [
        "my number is 0412 345 678, sorry, 679", "The code is 4471, sorry, 72.",
        "Meet me at gate 12, sorry 5 minutes late.", "Book a table for 4, make it 7 pm.",
        "I finished chapter 3, actually 5 chapters now.", "I can't meet on Monday, sorry, Tuesday?",
        "I'm not free Monday, sorry, Tuesday after 3?",
    ])
    func doubtfulCorrectionsAreLeftAsSpoken(text: String) {
        #expect(SpokenCorrection().apply(to: text) == text)
    }

    @Test func clearCorrectionsStillWork() {
        #expect(SpokenCorrection().apply(to: "Meet at 2, actually 3.") == "Meet at 3.")
        #expect(SpokenCorrection().apply(to: "Meet at 2, actually 3 pm.") == "Meet at 3 pm.")
        #expect(SpokenCorrection().apply(to: "No, meet on Monday, sorry, Tuesday.") == "No, meet on Tuesday.")
    }

    @Test(arguments: [
        ("It costs nine ninety nine a month", "It costs 999 a month."),
        ("It costs nine ninety nine a month", "It costs $999 a month."),
        ("The licence is nine ninety nine a month per seat", "The licence is 999 a month per seat."),
        ("i paid nineteen ninety five", "I paid $1,995."), ("the price is four fifty", "The price is $450."),
        ("Actually can you send the report to Sam and also call the plumber about the leak in the kitchen and book the car in for a service",
         "Can you send the report to Sam."),
        ("please wait for me outside the station because my phone is nearly flat and bring the blue umbrella",
         "Please wait for me outside the station."),
        ("our revenue in the northern region this year compared with last year grew by point five percent overall thanks to Sam",
         "Our revenue in the northern region this year compared with last year grew by 5% overall thanks to Sam."),
        ("the new bench in the kitchen needs to be about two and a half metres long so it fits beside the big fridge",
         "The new bench in the kitchen needs to be about 2 metres long so it fits beside the big fridge."),
        ("we should all leave before lunch", "We should all leave after lunch."),
    ])
    func changedMeaningIsRejected(source: String, candidate: String) {
        #expect(isRejected(source, candidate))
    }

    @Test func goodEditsStillPass() {
        #expect(verdict("It costs nine ninety nine a month", "It costs $9.99 a month.") == .accepted)
        #expect(verdict("It costs nine ninety nine a month", "It costs nine ninety nine a month.") == .accepted)
        #expect(verdict("call me at four thirty", "Call me at 4:30.") == .accepted)
        #expect(verdict("let's meet at the cafe actually the library", "Let's meet at the library.") == .accepted)
    }

    @Test func codeKeepsItsSpelling() {
        let said = "git checkout the color branch and run analyze"
        #expect(isRejected(said, "git checkout the colour branch and run analyse", .terminal))
        #expect(verdict(said, "git checkout the color branch and run analyze", .terminal) == .accepted)
        #expect(verdict(said, "git checkout the colour branch and run analyse", .email) == .accepted)
        let prompt = CleanupPrompt.build(transcript: "x", appCategory: .code, level: .light)
        #expect(prompt?.system.contains("Australian") == false)
    }

    @Test(arguments: [
        "I prefer option A I don't like the other one", "Go with plan A I really like it",
        "I spoke to Sam at example dot com yesterday", "I flew to Rome at booking dot com prices",
    ])
    func ordinarySpeechIsNotJoined(text: String) {
        #expect(SpokenForms().written(text) == text)
    }

    @Test func addressesAndInitialsStillJoin() {
        #expect(SpokenForms().written("Go to example dot com dash it's cheaper") == "Go to example.com dash it's cheaper")
        #expect(SpokenForms().written("send it to sam at example dot com") == "send it to sam@example.com")
        #expect(SpokenForms().written("go to example dot com slash my dash page") == "go to example.com/my-page")
        #expect(SpokenForms().written("we use A I daily") == "we use AI daily")
    }

    @Test func strictDictionaryMatchingKeepsUnrelatedNamesBack() {
        let terms = ["Ketamine", "Lithium", "Bankwest", "Project Falcon", "Zhang Wei", "Parramatta"]
        let dictionary = PersonalDictionary(terms.map { DictionaryEntry(term: $0) })
        let said = "can we move the meeting with the team in paramatta from two until later this week"
        #expect(dictionary.relevantTerms(for: said, closeness: 0.75) == ["Parramatta"])
    }
}
