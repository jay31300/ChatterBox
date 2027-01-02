import Testing
@testable import MockingJayCore

@Test(arguments: [
    ("Due on March 5.", "due on the fifth of march", "Due on 5 March."),
    ("Due on March 5, 2027, please.", "due on the fifth of march twenty twenty seven please", "Due on 5 March 2027, please."),
    ("From March 5th to April 12.", "from the 5th of march to 12 april", "From 5 March to 12 April."),
    ("Due on March 5.", "due on march five", "Due on March 5."),
    ("You may 5 times.", "you may five times", "You may 5 times."),
    ("No dates here.", "no dates here", "No dates here."),
])
func dayComesFirstWhenSpokenThatWay(text: String, spoken: String, expected: String) {
    #expect(DateOrder.restore(text, spoken: spoken) == expected)
}
