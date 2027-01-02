@testable import MockingJayCore
import Testing

private let unusual: Set<String> = [
    "mockingjay", "monking", "mockingj", "wispr", "siobhan", "shivon", "xero", "kubectl", "goign", "asana", "jaynesh",
    "whisperflow", "devops", "claude", "mocki",
]
private func isKnown(_ word: String) -> Bool { !unusual.contains(word) }

@Suite struct CorrectionFinderTests {
    private func find(
        _ said: String, _ now: String, before: String = "", after: String = "", spoken: String? = nil
    ) -> CorrectionFinder.Result {
        let start = before.utf16.count
        return CorrectionFinder(
            window: before + said + after, dictated: start..<(start + said.utf16.count),
            spoken: CorrectionFinder.words(in: spoken ?? said)
        ).compare(with: now, isKnown: isKnown)
    }

    @Test(arguments: [
        ("Is there a feature in Monking J to learn?", "Is there a feature in MockingJay to learn?", "MockingJay", "monking j"),
        ("I like Mockingj a lot.", "I like MockingJay a lot.", "MockingJay", "mockingj"),
        ("similar to what Whisperflow does", "similar to what Wispr Flow does", "Wispr Flow", "whisperflow"),
        ("similar to what Whisper Flow does", "similar to what Wispr Flow does", "Wispr Flow", "whisper flow"),
        ("I asked shivon about it", "I asked Siobhan about it", "Siobhan", "shivon"),
        ("That is Shivon's desk", "That is Siobhan's desk", "Siobhan", "shivon"),
        ("run cube cuddle again", "run kubectl again", "kubectl", "cube cuddle"),
        ("Monking J", "MockingJay", "MockingJay", "monking j"),
    ])
    func learnsNames(said: String, now: String, term: String, heard: String) {
        #expect(find(said, now) == .words([LearnedWord(term: term, heardAs: heard)]))
    }

    /// Saved without a rewrite, because people really do say these.
    @Test(arguments: [
        ("I work at zero in Melbourne", "I work at Xero in Melbourne", "Xero"),
        ("put it in a sauna today", "put it in Asana today", "Asana"),
        ("I asked clawed about it", "I asked Claude about it", "Claude"),
        ("the mockingjay app", "the MockingJay app", "MockingJay"),
    ])
    func neverRewritesOrdinaryWords(said: String, now: String, term: String) {
        #expect(find(said, now) == .words([LearnedWord(term: term)]))
    }

    @Test(arguments: [
        ("they left there bags", "they left their bags"),
        ("the ship is open", "the shop is open"),
        ("we are going home", "we are goign home"),
        ("i ate an apple today", "i ate an Apple today"),
        ("it is on the way home", "It is on the way home"),
        ("see you at 3pm today", "see you at 4pm today"),
        ("that is well known here", "that is well-known here"),
        ("the jays desk is here", "the jay's desk is here"),
        ("look at the page now", "look at mockingjay.com/page now"),
        ("we met today, all of us", "we met today. all of us"),
        ("I like it", "I like it and MockingJay too"),
    ])
    func ignoresOrdinaryEdits(said: String, now: String) {
        #expect(find(said, now) == .words([]))
    }

    @Test func noticesWhenTheTextHasGone() {
        #expect(find("Ask shivon about the new desk", "") == .gone)
        #expect(find("Ask shivon about the new desk", "Message the team") == .gone)
        #expect(find("Ask shivon about the new desk", "Something else was written here instead") == .gone)
    }

    @Test func findsACorrectionWithMoreTypedAfterIt() {
        #expect(find("I built Monking J", "I built MockingJay over the holidays and it works")
            == .words([LearnedWord(term: "MockingJay", heardAs: "monking j")]))
    }

    @Test func looksOnlyAtTheDictatedPart() {
        #expect(find("It works.", "We asked Siobhan today. It works.", before: "We asked shivon today. ") == .words([]))
        // Typed between two dictations, so not something that was misheard.
        #expect(find("We asked shivon today.", "We asked Siobhan today.", spoken: "We asked today.") == .words([]))
    }

    @Test func findsSeveral() {
        #expect(find("Ask shivon if Monking J is ready", "Ask Siobhan if MockingJay is ready") == .words([
            LearnedWord(term: "Siobhan", heardAs: "shivon"), LearnedWord(term: "MockingJay", heardAs: "monking j"),
        ]))
    }

    /// What is learned must do its job in the next dictation.
    @Test func aLearnedWordFixesTheNextDictation() {
        let dictionary = PersonalDictionary([DictionaryEntry(term: "MockingJay", soundsLike: ["monking j"])])
        #expect(dictionary.apply(to: "I opened Monking J today.") == "I opened MockingJay today.")
    }
}

@Suite struct CorrectionWatchTests {
    private let said = "I like Monking J a lot"
    private let fixed = "I like MockingJay a lot"
    private let word = LearnedWord(term: "MockingJay", heardAs: "monking j")

    private func watch() -> CorrectionWatch {
        CorrectionWatch(finder: CorrectionFinder(
            window: said, dictated: 0..<said.utf16.count, spoken: CorrectionFinder.words(in: said)))
    }

    @Test func waitsUntilTheEditIsFinished() {
        var watch = watch()
        #expect(watch.look(said, at: .finished, isKnown: isKnown) == nil)
        #expect(watch.look(fixed, at: .pause, isKnown: isKnown) == nil)
        #expect(watch.look(fixed, at: .finished, isKnown: isKnown) == [word])
        #expect(watch.look(fixed, at: .finished, isKnown: isKnown) == nil)
    }

    @Test func takesBackAWordThatIsUndone() {
        var watch = watch()
        #expect(watch.look(fixed, at: .finished, isKnown: isKnown) == [word])
        #expect(watch.look(said, at: .finished, isKnown: isKnown) == [])
    }

    @Test func remembersACorrectionThatWasSentStraightAway() {
        var watch = watch()
        #expect(watch.look(fixed, at: .pause, isKnown: isKnown) == nil)
        watch.keyPressed()
        #expect(watch.look("", at: .pause, isKnown: isKnown) == [word])
        #expect(watch.isOver)
    }

    @Test func forgetsAHalfTypedWord() {
        var watch = watch()
        #expect(watch.look("I like Mocki a lot", at: .pause, isKnown: isKnown) == nil)
        for _ in 0..<6 { watch.keyPressed() }
        #expect(watch.look("", at: .pause, isKnown: isKnown) == nil)
    }
}
