import Testing
@testable import ChatterBoxCore

@Suite("Text rules: spoken corrections")
struct TextCorrectionTests {
    static let corrected: [(String, String)] = [
        ("let's meet at two, actually three", "let's meet at three"),
        ("at 2, actually 3 tomorrow", "at 3 tomorrow"),
        ("let's grab 2 actually 3 chairs from the storeroom", "let's grab 3 chairs from the storeroom"),
        ("on Monday no sorry Tuesday", "on Tuesday"),
        ("fifty dollars, sorry, sixty dollars", "sixty dollars"),
        ("It costs $50, sorry, $60.", "It costs $60."),
        ("two actually make it three", "three"),
        ("I'll have two, no, three.", "I'll have three."),
        ("I'll have two, no three", "I'll have three"),
        ("Two actually three.", "Three."),
        ("meet Friday, no wait, Saturday.", "meet Saturday."),
        ("see you on Monday, actually on Tuesday", "see you on Tuesday"),
        ("next Monday, I mean Tuesday", "next Tuesday"),
        ("today, sorry, tomorrow", "tomorrow"),
        ("in June, actually July", "in July"),
        ("due March 5, actually March 6", "due March 6"),
        ("on the 5th of May, no wait, the 6th of May", "on the 6th of May"),
        ("on the fifth, actually the sixth", "on the sixth"),
        ("on the fifth, actually sixth", "on the sixth"),
        ("at 3:30 scratch that 4:15", "at 4:15"),
        ("at three thirty, or rather four", "at four"),
        ("at 2, actually 3pm", "at 3pm"),
        ("at 3 pm, no wait, 4 pm", "at 4 pm"),
        ("wait 5 minutes, sorry, 10 minutes", "wait 10 minutes"),
        ("about 20% actually 30%", "about 30%"),
        ("about twenty percent, sorry, thirty percent", "about thirty percent"),
        ("make it 4, make that 5", "make it 5"),
        ("2, actually 3, no wait 4", "4"),
        ("at 2, um, actually 3", "at 3"),
        ("😀 at 2 actually 3 🎉", "😀 at 3 🎉"),
    ]

    @Test(arguments: corrected)
    func corrects(input: String, expected: String) {
        let context = TextContext()
        let out = StandardTextPipeline().applyRules(input, context: context)
        #expect(out == expected)
        // The guard sees the corrected text as its source, so it must accept it back.
        #expect(StandardTextPipeline().accept(candidate: out, for: out, context: context) == .accepted)
    }

    static let untouched = [
        "I actually have two.",
        "I actually enjoyed it.",
        "not two, actually three were sold",
        "It wasn't Monday, actually Tuesday.",
        "Monday, actually Tuesday is worse too",
        "Monday, actually Tuesday works better",
        "Monday, actually Tuesday too",
        "I wanted two, actually three would be better",
        "We have two, no three-legged ones here",
        "There were 2 no 3 about it",
        "Buy 1, 2, actually 3",
        "Monday, Tuesday, actually Wednesday",
        "from 2 actually 3 to 5",
        "between 5 actually 6 and 10",
        "2 to 3, actually 4",
        "5 or 6, actually 7",
        "at 2 actually 3 or 4",
        "Of the 10 actually 3 passed",
        "the meeting is at 3, actually 10 people are coming",
        "I was there at 3, actually 10 chairs got broken",
        "I need 2, actually 3 more",
        "fifty dollars, sorry, sixty",
        "3 pm, actually 4",
        "5 kg, actually 6 km",
        "$5, actually 6%",
        "the 5th of June, actually the 6th",
        "June 5, actually July",
        "Monday, actually June",
        "Monday morning, actually Tuesday",
        "at 2. Actually 3 people left.",
        "at 2, wait 10 minutes",
        "in room 2 no 3",
        "Call 2 sorry 3",
        "you may actually march tomorrow",
        "version 3/4, actually 5",
        "this one, actually two of them",
        "I was first, actually second thoughts",
        "ask Tom, sorry, Priya",
        "the red one, no, the blue one",
        "see example.com/2 actually 3",
        "",
    ]

    @Test(arguments: untouched)
    func leaves(input: String) {
        #expect(SpokenCorrection().apply(to: input) == input)
    }

    @Test func levelNoneKeepsTheCorrection() {
        let pipeline = StandardTextPipeline()
        #expect(pipeline.applyRules("at 2, actually 3", context: TextContext(level: .none)) == "at 2, actually 3")
        #expect(pipeline.applyRules("at 2, actually 3", context: TextContext(level: .medium)) == "at 3")
    }
}
