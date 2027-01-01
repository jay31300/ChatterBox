import MockingJayCore
import Foundation
import Testing
@testable import MockingJayMac

@Suite struct FieldIdentityTests {
    private func identity(
        _ hash: UInt, web: Bool = true, role: String = "AXTextArea", id: String? = "box",
        frame: CGRect? = CGRect(x: 1, y: 2, width: 300, height: 40)
    ) -> String {
        FieldIdentity.make(
            processID: 7, elementHash: hash, isWebContent: web, role: role, domIdentifier: id, frame: frame)
    }

    @Test func recognisesARebuiltWebField() {
        #expect(FieldIdentity.isSame(identity(1), identity(2)))
        // The same element is the same field, even after it has grown.
        #expect(FieldIdentity.isSame(identity(1), identity(1, frame: .zero)))
    }

    @Test func tellsDifferentFieldsApart() {
        #expect(!FieldIdentity.isSame(identity(1), identity(2, id: "other")))
        #expect(!FieldIdentity.isSame(identity(1), identity(2, role: "AXTextField")))
        #expect(!FieldIdentity.isSame(identity(1), identity(2, frame: CGRect(x: 1, y: 90, width: 300, height: 40))))
        #expect(!FieldIdentity.isSame(identity(1, frame: nil), identity(2, frame: nil)))
        #expect(!FieldIdentity.isSame(identity(1, web: false), identity(2, web: false)))
    }

    @Test func unknownIsNotAChange() {
        #expect(!FieldIdentity.isKnownToDiffer(nil, identity(1)))
        #expect(!FieldIdentity.isKnownToDiffer(identity(1), nil))
        #expect(FieldIdentity.isKnownToDiffer(identity(1), identity(2, id: "other")))
    }

    @Test func doesNotRevealThePage() {
        #expect(!identity(1, id: "message-to-sam").contains("sam"))
    }
}

@Suite struct LastCheckTests {
    private let target = InsertionTarget(bundleID: "app", appName: "App", processID: 7, elementID: "7-1")

    private func refusal(_ focus: FocusReading?, secureInput: Bool = false) -> InsertionRefusal? {
        InsertionGuard.refusal(target: target, focus: focus, secureInputOn: secureInput)
    }

    @Test func refusesPasswordFieldsAndOtherFields() {
        #expect(refusal(FocusReading(elementID: "7-1")) == nil)
        #expect(refusal(FocusReading(elementID: "7-1", subrole: "AXSecureTextField")) == .secureField)
        #expect(refusal(FocusReading(elementID: "7-2")) == .focusChanged)
    }

    @Test func allowsAnUnreadableFieldUnlessSecureInputIsOn() {
        #expect(refusal(nil) == nil)
        #expect(refusal(nil, secureInput: true) == .secureField)
    }
}

@Suite struct PasteWatchTests {
    private let filled = TextPosition(characters: 10, caret: 10, selected: 0)
    private let grown = TextPosition(characters: 15, caret: 15, selected: 0)
    private let blank = TextPosition(characters: 0, caret: 0, selected: 0)

    private func judge(
        _ before: TextPosition?, _ current: TextPosition?, sent: Int, read: Int?
    ) -> PasteWatch.Verdict {
        PasteWatch(before: before).judge(
            current: current, sinceSent: .milliseconds(sent), sinceRead: read.map { .milliseconds($0) })
    }

    @Test func aReadAloneDoesNotProveAnythingInAReadableField() {
        #expect(judge(filled, filled, sent: 500, read: 490) == .wait)
        #expect(judge(filled, grown, sent: 510, read: 500) == .landed)
        #expect(judge(filled, filled, sent: 2_100, read: 2_000) == .unproven)
    }

    @Test func aChangeWithoutAReadIsSomeoneTyping() {
        #expect(judge(filled, grown, sent: 500, read: nil) == .wait)
        #expect(judge(filled, grown, sent: 8_000, read: nil) == .unproven)
    }

    @Test func unreadableFieldsRelyOnTheRead() {
        #expect(judge(nil, nil, sent: 50, read: nil) == .wait)
        #expect(judge(nil, nil, sent: 50, read: 5) == .likely)
    }

    @Test func aFieldThatAlwaysLooksEmptyIsNotBelievedForLong() {
        #expect(judge(blank, blank, sent: 100, read: 90) == .wait)
        #expect(judge(blank, grown, sent: 100, read: 90) == .landed)
        #expect(judge(blank, blank, sent: 500, read: 400) == .likely)
        #expect(judge(filled, nil, sent: 500, read: 400) == .likely)
    }
}

@Suite struct StopLedgerTests {
    private let start = ContinuousClock.now

    private func stop(_ ledger: inout StopLedger, _ time: ContinuousClock.Instant) -> Bool {
        ledger.stopArrived(at: time)
    }

    @Test func eachStopEndsItsOwnRecording() {
        var ledger = StopLedger()
        for _ in 0..<3 {
            ledger.started(at: start)
            #expect(({ stop(&ledger, start) })() == true)
        }
    }

    @Test func aLateStopDoesNotEndTheNextRecording() {
        var ledger = StopLedger()
        ledger.started(at: start)
        ledger.started(at: start + .seconds(1))
        #expect(({ stop(&ledger, start + .milliseconds(1_010)) })() == false)
        #expect(({ stop(&ledger, start + .milliseconds(1_500)) })() == true)
    }

    @Test func anAbandonedStartThatStopsLeavesTheNextStopAlone() {
        var ledger = StopLedger()
        ledger.started(at: start)
        ledger.started(at: start + .seconds(11))
        #expect(({ stop(&ledger, start + .seconds(11)) })() == false)
        #expect(({ stop(&ledger, start + .seconds(12)) })() == true)
    }

    @Test func aStopThatNeverCameIsForgotten() {
        var ledger = StopLedger()
        ledger.started(at: start)
        ledger.started(at: start)
        #expect(({ stop(&ledger, start + .seconds(4)) })() == true)
    }
}

@Suite struct SpacingOnlyTests {
    @Test func addsTheSpaceAndChangesNoWords() {
        let around = CursorText(before: "I saw", after: " today")
        #expect(CursorFitPlan.fit(
            "The dog.", category: .email, around: around, previous: nil, fitting: .spacingOnly) == " The dog.")
        #expect(CursorFitPlan.fit(
            "hello.", category: .email, around: CursorText(before: "", after: ""), previous: nil,
            fitting: .spacingOnly) == "hello.")
        #expect(CursorFitPlan.fitSwap(
            "The dog.", category: .email, around: around, hadSpaceAdded: true, fitting: .spacingOnly) == " The dog.")
    }
}
