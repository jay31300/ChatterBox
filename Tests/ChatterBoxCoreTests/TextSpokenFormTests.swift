import Testing
@testable import ChatterBoxCore

@Suite("Text rules: spoken forms")
struct TextSpokenFormTests {
    @Test(arguments: [
        ("see you at 3 p m", "see you at 3 pm"),
        ("the bus leaves at nine forty five a m sharp", "the bus leaves at nine forty five am sharp"),
        ("your I D please", "your ID please"),
        ("call the A P I", "call the API"),
        ("the code is A 4 4 7 1 9", "the code is A44719"),
        ("check out w w w dot example dot com dot a u", "check out www.example.com.au"),
        ("the docs are at docs dot example dot org slash getting hyphen started",
         "the docs are at docs.example.org/getting-started"),
        ("the endpoint is https colon slash slash api dot example dot com slash v two slash users",
         "the endpoint is https://api.example.com/v2/users"),
        ("email sam at example dot com today", "email sam@example.com today"),
        ("my email is jo at example dot com", "my email is jo@example.com"),
        ("it's sam dot lee at example dot com", "it's sam.lee@example.com"),
        ("look at example dot com", "look at example.com"),
        ("I work at example dot com", "I work at example.com"),
        ("do not uh do not open it", "do not open it"),
        ("you should not should not go", "you should not go"),
        ("Please book the room for Monday. Actually, make it Wednesday.", "Please book the room for Wednesday."),
    ])
    func rulesWrite(input: String, expected: String) {
        let context = TextContext()
        let pipeline = StandardTextPipeline()
        let out = pipeline.applyRules(input, context: context)
        #expect(out == expected)
        #expect(pipeline.accept(candidate: out, for: out, context: context) == .accepted)
    }

    @Test(arguments: [
        "we use dot net here",
        "the dot com boom",
        "ask Sam at example dot com about it",
        "reach me on kim at example dot org",
        "join the dot to the line",
        "plan A I think",
        "vitamin B I need it",
        "give me a 5 star hotel",
        "I am a morning person",
        "it is not not true",
        "no no no",
    ])
    func rulesLeave(input: String) {
        #expect(SpokenForms().written(FillerRemover().clean(input)) == input)
    }

    /// Source, an answer that only writes it differently, and one that changes it.
    static let equivalences: [(String, String, String)] = [
        ("see you at 3 p m", "See you at 3 PM.", "See you at 3 AM."),
        ("we start at nine forty five a m", "We start at 9:45 am.", "We start at 9:54 am."),
        ("the code is A 4 4 7 1 9", "The code is A44719.", "The code is A44791."),
        ("send me your I D", "Send me your ID.", "Send me your IP."),
        ("the A P I is down", "The API is down.", "The APP is down."),
        ("the house is six hundred k", "The house is 600k.", "The house is 60k."),
        ("the asking price is six hundred k", "The asking price is $600,000.", "The asking price is $600."),
        ("upgrade to two point four point one", "Upgrade to 2.4.1.", "Upgrade to 2.41."),
        ("the rent is eighteen hundred a month", "The rent is $1,800 a month.", "The rent is $1,900 a month."),
        ("we're away from the fourth to the eighteenth of January", "We're away 4-18 January.",
         "We're away 4-19 January."),
        ("it's due on the fifth of February twenty twenty seven", "It's due on 5 February 2027.",
         "It's due on 5 February 2026."),
        ("do not uh do not touch it", "Do not touch it.", "Do touch it."),
        ("you should not should not sign that", "You should not sign that.", "You should sign that."),
        ("we could, I don't know, meet on Friday", "We could meet on Friday.", "We couldn't meet on Friday."),
        ("go to docs dot example dot org slash getting hyphen started",
         "Go to docs.example.org/getting-started.", "Go to docs.exampleorg/getting-started."),
        ("open w w w dot example dot com dot a u", "Open www.example.com.au.", "Open www.example.com."),
        ("it's https colon slash slash api dot example dot com slash v two slash users",
         "It's https://api.example.com/v2/users", "It's https://api.example.com/v3/users"),
        ("write to sam underscore lee at example dot com", "Write to sam_lee@example.com.",
         "Write to samlee@example.com."),
        ("the file is at example dot com slash a underscore b", "The file is at example.com/a_b.",
         "The file is at example.com/a-b."),
    ]

    @Test(arguments: equivalences)
    func guardMatches(source: String, same: String, changed: String) {
        let pipeline = StandardTextPipeline()
        let context = TextContext()
        let rules = pipeline.applyRules(source, context: context)
        #expect(pipeline.accept(candidate: same, for: rules, context: context) == .accepted, "\(rules) -> \(same)")
        #expect(pipeline.accept(candidate: changed, for: rules, context: context) != .accepted, "\(rules) -> \(changed)")
    }

    @Test(arguments: [
        ("I don't know the answer", "The answer."),
        ("I don't know, ask Sam", "Ask Sam."),
        ("the total is eighteen hundred steps", "The total is $1,800 steps."),
    ])
    func guardStillRejects(source: String, candidate: String) {
        #expect(StandardTextPipeline().accept(candidate: candidate, for: source, context: TextContext()) != .accepted)
    }
}
