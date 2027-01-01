import Foundation
import Testing
@testable import ChatterBoxCore

@Suite struct DeadlineTests {
    @Test func returnsAValueThatArrivesInTime() async throws {
        let task = Task<Int, any Error> { 7 }
        #expect(try await task.value(by: .now + .seconds(5)) == 7)
    }

    @Test func doesNotWaitForWorkThatIgnoresCancellation() async {
        let task = Task<Int, any Error> {
            await withCheckedContinuation { done in
                DispatchQueue.global().asyncAfter(deadline: .now() + 3) { done.resume() }
            }
            return 1
        }
        let start = ContinuousClock.now
        await #expect(throws: ProviderError.timedOut) { try await task.value(by: .now + .milliseconds(50)) }
        #expect(start.duration(to: .now) < .seconds(1.5))
    }

    @Test func passesOnFailures() async {
        let task = Task<Int, any Error> { throw ProviderError.rateLimited }
        await #expect(throws: ProviderError.rateLimited) { try await task.value(by: .now + .seconds(5)) }
    }
}
