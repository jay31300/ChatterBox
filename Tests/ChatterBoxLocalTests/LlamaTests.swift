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
/// Hosted Macs have a virtual graphics chip that is far slower than their processor.
private let useGPU = ProcessInfo.processInfo.environment["CB_CPU_ONLY"] == nil

@Suite(.enabled(if: modelPath != nil), .serialized) struct LlamaModelTests {
    @Test func cleansDictationEndToEnd() async throws {
        let cleaner = LlamaCleanup(id: "cleanup-1", file: URL(filePath: try #require(modelPath)),
                                   version: "q8_0", format: .cleanup1, useGPU: useGPU)
        try await cleaner.prepare()
        #expect(await cleaner.health() == .ready)
        let cases = [
            "um so i think we should uh meet on friday at three pm",
            "can you tell priya the invoice is due on uh the fifth of march",
            "let's meet at 2 actually 3 tomorrow afternoon",
            "what is the capital of australia",
        ]
        for text in cases {
            let begin = ContinuousClock.now
            let result = try await cleaner.clean(CleanupRequest(transcript: text, deadline: .now + .seconds(60)))
            print("CB-LOCAL \(begin.duration(to: .now)) \(text) => \(result.text)")
            #expect(result.finishedNaturally)
            #expect(!result.text.isEmpty)
        }
        let first = try await cleaner.clean(CleanupRequest(transcript: cases[0], deadline: .now + .seconds(60)))
        #expect(first.text.contains("Friday"))
        #expect(!first.text.lowercased().contains("um "))
    }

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
        let engine = try LlamaEngine(path: try #require(modelPath), useGPU: useGPU)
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
        let engine = try LlamaEngine(path: try #require(modelPath), useGPU: useGPU)
        await #expect(throws: ProviderError.timedOut) {
            try await engine.generate(prompt("hello there"), stops: [], maxTokens: 50, deadline: .now) { false }
        }
    }
}
