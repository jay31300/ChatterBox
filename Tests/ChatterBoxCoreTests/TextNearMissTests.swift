import Testing
@testable import ChatterBoxCore

@Test(arguments: [
    ("we should hire her next week", "We should fire her next week."),
    ("please send the letter to the client", "Please send the latter to the client."),
])
func lookalikeWordsAreRejectedAtEveryLevel(source: String, candidate: String) {
    for level in [CleanupLevel.light, .medium] {
        let context = TextContext(vocabulary: [], appCategory: .other, level: level)
        #expect(OutputGuard().check(candidate: candidate, source: source, context: context) != .accepted)
    }
}
