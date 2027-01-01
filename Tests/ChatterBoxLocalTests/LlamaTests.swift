import ChatterBoxCore
import Foundation
import Testing
@testable import ChatterBoxLocal

@Suite struct GuessTests {
    @Test func copiesWhatFollowedTheSameWordsBefore() {
        #expect(LlamaEngine.guess([1, 2, 3, 4, 5, 9, 1, 2, 3], count: 2) == [4, 5])
    }
    @Test func guessesNothingWithoutARepeat() {
        #expect(LlamaEngine.guess([1, 2, 3], count: 4).isEmpty)
        #expect(LlamaEngine.guess([1, 1], count: 0).isEmpty)
    }
}

/// Runs only where a model file is supplied, for example in the nightly Mac job.
private let modelPath = ProcessInfo.processInfo.environment["CB_CLEANUP_MODEL"]

@Suite(.enabled(if: modelPath != nil), .serialized) struct LlamaModelTests {
    private func prompt(_ text: String) -> String {
        """
        <|im_start|>system
        Clean up the dictated text. Remove filler words and fix punctuation. Output only the text.<|im_end|>
        <|im_start|>user
        \(text)<|im_end|>
        <|im_start|>assistant
        <think>

        </think>


        """
    }

    @Test func guessingAheadDoesNotChangeTheAnswer() async throws {
        let engine = try LlamaEngine(path: try #require(modelPath))
        let text = prompt("um so the meeting is on friday at ten and uh we need to bring the signed contract with us")
        let deadline = ContinuousClock.now + .seconds(120)
        let plain = try await engine.generate(text, stops: [], maxTokens: 80, deadline: deadline, draftTokens: 0) { false }
        let fast = try await engine.generate(text, stops: [], maxTokens: 80, deadline: deadline) { false }
        #expect(plain.text == fast.text)
        #expect(plain.finishedNaturally && fast.finishedNaturally)
        #expect(fast.reusedPrompt > 0)
        print("CB-LOCAL tokens \(fast.generated), guessed right \(fast.acceptedDrafts), text: \(fast.text)")
    }

    @Test func stopsAtTheDeadline() async throws {
        let engine = try LlamaEngine(path: try #require(modelPath))
        await #expect(throws: ProviderError.timedOut) {
            try await engine.generate(prompt("hello there"), stops: [], maxTokens: 50, deadline: .now) { false }
        }
    }
}
