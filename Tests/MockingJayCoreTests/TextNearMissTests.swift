import Testing
@testable import MockingJayCore

@Test(arguments: [
    ("we should hire her next week", "We should fire her next week."),
    ("we walked past the old house today", "We walked past the old horse today."),
])
func lookalikeWordsAreRejectedAtEveryLevel(source: String, candidate: String) {
    for level in [CleanupLevel.light, .medium] {
        let context = TextContext(vocabulary: [], appCategory: .other, level: level)
        #expect(OutputGuard().check(candidate: candidate, source: source, context: context) != .accepted)
    }
}
