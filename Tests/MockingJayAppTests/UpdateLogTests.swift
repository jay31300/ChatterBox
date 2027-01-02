import Foundation
import Testing
@testable import MockingJay

struct UpdateLogTests {
    private let log = "== Getting the newest version\n[1/9] Compiling == x\n== Building it\nerror: y\n!! It broke\n"

    @Test func findsTheLatestStepAndFailure() {
        #expect(UpdateLog.step(in: log) == "Building it")
        #expect(UpdateLog.failure(in: log) == "It broke")
        #expect(UpdateLog.failure(in: "== Updated\n") == nil)
    }

    @Test func readsTheBuildMinute() throws {
        let date = try #require(UpdateLog.date(build: "202701021157"))
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day, .hour, .minute], from: date)
        #expect(parts == DateComponents(year: 2027, month: 1, day: 2, hour: 11, minute: 57))
        #expect(UpdateLog.date(build: "1.0") == nil)
    }
}
