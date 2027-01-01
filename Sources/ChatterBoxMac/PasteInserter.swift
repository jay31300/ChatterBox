import AppKit
import ChatterBoxCore
import Foundation

/// Everything known about one attempt. Contains no text, so it is safe to show or export.
public struct InsertionReport: Sendable, Equatable {
    public enum Problem: String, Sendable, Codable {
        case noAppInFront, secureField, focusChanged, noMenuItem, notSupportedHere, clipboardBusy, cannotPost
        case accessibilityError
    }

    public var method: InsertionMethod
    /// False means nothing was sent, so nothing can have been inserted.
    public var wasSent = false
    public var problem: Problem?
    /// How long the app took to read the clipboard. Nil means it never did.
    public var readAfterMilliseconds: Int?
    /// Whether the field's length or caret moved. Nil when the field could not be read.
    public var fieldChanged: Bool?
    public var clipboardRestored: Bool?
}

/// Puts text into the app in front, once. An attempt that cannot be confirmed is reported, never
/// repeated, because a repeat could insert the text twice.
@MainActor
public final class PasteInserter: TextInserter {
    public struct Timing: Sendable {
        /// Some apps look at the clipboard first and read it a moment later.
        public var settleAfterRead = Duration.milliseconds(200)
        public var longestWaitForRead = Duration.seconds(8)
        public var swapWindow = Duration.seconds(30)
        /// In seconds. A slow app costs this much at most before text goes in unfitted.
        public var longestLookAroundCursor = 0.03
        public init() {}
    }

    private struct LastInsertion {
        var text: String
        var target: InsertionTarget
        var method: InsertionMethod
        var at: ContinuousClock.Instant
        var before: TextPosition?
        var after: TextPosition?
        /// Whether we put a space in front, so that a swap can do the same.
        var hadSpaceAdded = false
        /// False once any key is pressed. Return, for one, may have sent the message and emptied the field.
        var isBesideCursor = true
    }

    public var overrides: InsertionOverrides
    public var timing = Timing()

    private let context: AppContext
    private let pasteboard: NSPasteboard
    private var last: LastInsertion?
    /// Restores the clipboard after a paste. The next insertion waits for it.
    private var finishing: Task<Bool, Never>?

    public init(context: AppContext, overrides: InsertionOverrides = InsertionOverrides(),
                pasteboard: NSPasteboard = .general) {
        self.context = context
        self.overrides = overrides
        self.pasteboard = pasteboard
    }

    // MARK: TextInserter

    public func currentTarget() async -> InsertionTarget? { await context.currentTarget() }

    public func insert(_ text: String, expecting expected: InsertionTarget) async -> InsertionOutcome {
        guard !text.isEmpty else { return .confirmed }
        await finish()
        let control = Permissions.systemControl()
        guard control != .none, Permissions.canControl(bundleID: expected.bundleID) else {
            last = nil
            return refuse(.permissionMissing, text)
        }
        await SyntheticKeys.waitForModifiersToLift(upTo: .milliseconds(400))
        let current = await context.currentTarget()
        if let refusal = InsertionGuard.refusal(expected: expected, current: current) {
            last = nil
            return refuse(refusal, text)
        }
        let target = current ?? expected
        let fitted = await fit(text, in: target)
        last = nil

        var method = overrides.method(for: target.bundleID, control: control)
        var report = await attempt(method, fitted, in: target)
        if method == .accessibility, !report.wasSent, report.problem == .notSupportedHere {
            // Nothing was sent, so trying the menu instead cannot insert the text twice.
            method = .pasteMenuItem
            report = await attempt(method, fitted, in: target)
        }
        last?.hadSpaceAdded = CursorFitPlan.addsSpace(fitted, to: text)
        guard report.wasSent else {
            return refuse(Self.refusal(for: report.problem), text)
        }
        if report.readAfterMilliseconds != nil || report.fieldChanged == true { return .confirmed }
        // A paste leaves its text on the clipboard by itself when nothing read it.
        if !method.usesClipboard { copyToClipboard(fitted) }
        return .unconfirmed
    }

    public func replaceLastInsertion(with text: String) async -> Bool {
        await finish()
        guard let last, last.method.usesClipboard, await isUntouched(last) else { return giveUpSwap(text) }
        // Read before Undo, while our text marks the exact place. Nothing about it is kept.
        let fitted = CursorFitPlan.fitSwap(
            text, category: last.target.category,
            around: await textAround(last.target, skipping: last.text.utf16.count, limit: 0.1),
            hadSpaceAdded: last.hadSpaceAdded)
        guard await undo(last) else { return giveUpSwap(text) }
        self.last = nil
        let report = await attempt(last.method, fitted, in: last.target)
        self.last?.hadSpaceAdded = CursorFitPlan.addsSpace(fitted, to: text)
        if !report.wasSent { copyToClipboard(text) }
        return report.wasSent && report.readAfterMilliseconds != nil
    }

    // MARK: For the app

    /// Call when the user types, clicks or changes app. A later swap then cannot touch their work, and
    /// the next dictation is not spaced as if it followed the last one.
    public func forgetLastInsertion() { last = nil }

    /// Call on every `otherKeyDown`. Stops the next dictation being spaced to follow the last one,
    /// but still allows a swap, whose own shortcut is a key press too.
    public func noteKeyPress() { last?.isBesideCursor = false }

    public func copyToClipboard(_ text: String) { ClipboardTransaction.copy(text, to: pasteboard) }

    /// Waits for the clipboard to be put back. Call before quitting.
    public func finish() async { _ = await finishing?.value }

    /// Tries one method in the app in front, whatever the permissions say. For the probe.
    public func diagnose(_ method: InsertionMethod, text: String) async -> InsertionReport {
        await finish()
        last = nil
        guard let target = await context.currentTarget() else {
            return InsertionReport(method: method, problem: .noAppInFront)
        }
        guard !target.isSecureField else { return InsertionReport(method: method, problem: .secureField) }
        let before = await position(in: target)
        var report = await attempt(method, text, in: target)
        if report.readAfterMilliseconds != nil { report.clipboardRestored = await finishing?.value }
        if report.wasSent, method.usesClipboard {
            report.fieldChanged = Self.changed(before, await position(in: target))
        }
        return report
    }

    // MARK: Fitting to the cursor

    private func fit(_ text: String, in target: InsertionTarget) async -> String {
        let around = await textAround(target, limit: timing.longestLookAroundCursor)
        // Looked up after the wait, in case a key press has just cleared it.
        let previous = last.flatMap { last -> CursorFitPlan.Previous? in
            guard last.isBesideCursor else { return nil }
            return CursorFitPlan.Previous(
                text: last.text, from: last.target, to: target, age: ContinuousClock.now - last.at,
                charactersAfterwards: last.after?.characters)
        }
        return CursorFitPlan.fit(text, category: target.category, around: around, previous: previous)
    }

    private func textAround(_ target: InsertionTarget, skipping: Int = 0, limit: Double) async -> CursorText? {
        guard CursorFitPlan.readsSurroundings(target.category),
              Permissions.canControl(bundleID: target.bundleID) else { return nil }
        return await AXBridge.textAroundSelection(
            processID: target.processID, elementID: target.elementID, skipping: skipping, limit: limit)
    }

    // MARK: One attempt

    private func attempt(_ method: InsertionMethod, _ text: String, in target: InsertionTarget) async -> InsertionReport {
        let before = await position(in: target)
        switch method {
        case .paste, .pasteMenuItem:
            return await pasteFromClipboard(method, text, in: target, before: before)
        case .typedUnicode:
            return await typeOut(text, in: target, before: before)
        case .accessibility:
            return await setText(text, in: target, before: before)
        }
    }

    private func pasteFromClipboard(
        _ method: InsertionMethod, _ text: String, in target: InsertionTarget, before: TextPosition?
    ) async -> InsertionReport {
        var report = InsertionReport(method: method)
        let snapshot = ClipboardSnapshot.capture(from: pasteboard)
        // Nothing may pause between this check and the key press.
        guard isInFront(target) else { return problem(.focusChanged, method) }
        let transaction = ClipboardTransaction(pasteboard: pasteboard, text: text)
        guard transaction.publish() else { return problem(.clipboardBusy, method) }
        let sentAt = ContinuousClock.now

        if method == .paste {
            guard SyntheticKeys.postCommand("v") else { return abandon(transaction, snapshot, .cannotPost, method) }
        } else {
            switch await AXBridge.pressMenuItem(command: "V", processID: target.processID) {
            case .pressed: break
            case .noSuchItem: return abandon(transaction, snapshot, .noMenuItem, method)
            case .failed: return abandon(transaction, snapshot, .accessibilityError, method)
            }
        }
        report.wasSent = true

        let deadline = sentAt + timing.longestWaitForRead
        while transaction.readAt == nil, transaction.ownsClipboard, ContinuousClock.now < deadline {
            await pause(.milliseconds(8))
        }
        guard let readAt = transaction.readAt else {
            // Still unread, so leave the text there for the user to paste by hand.
            transaction.leaveText()
            report.clipboardRestored = false
            return report
        }
        report.readAfterMilliseconds = Self.milliseconds(readAt - sentAt)
        last = LastInsertion(text: text, target: target, method: method, at: sentAt, before: before)

        // The result goes back at once. Tidying up carries on behind it.
        let settle = timing.settleAfterRead
        finishing = Task {
            while let readAt = transaction.readAt, ContinuousClock.now < readAt + settle {
                await pause(.milliseconds(20))
            }
            let restored = snapshot.map { transaction.restore($0) } ?? false
            let after = await position(in: target)
            last?.after = after
            return restored
        }
        return report
    }

    private func typeOut(
        _ text: String, in target: InsertionTarget, before: TextPosition?
    ) async -> InsertionReport {
        var report = InsertionReport(method: .typedUnicode)
        let startedAt = ContinuousClock.now
        let pieces = TypedText.pieces(of: text)
        for piece in pieces {
            guard isInFront(target) else {
                report.problem = .focusChanged
                break
            }
            guard SyntheticKeys.type(piece) else {
                report.problem = .cannotPost
                break
            }
            report.wasSent = true
            await pause(.milliseconds(8))
        }
        guard report.wasSent else { return report }
        await pause(.milliseconds(80))
        // A part of the text is not the text, so an interrupted attempt must not look confirmed.
        guard report.problem == nil else { return report }
        let after = await position(in: target)
        report.fieldChanged = Self.changed(before, after)
        last = LastInsertion(
            text: pieces.joined(), target: target, method: .typedUnicode, at: startedAt, before: before, after: after)
        return report
    }

    private func setText(
        _ text: String, in target: InsertionTarget, before: TextPosition?
    ) async -> InsertionReport {
        guard isInFront(target) else { return problem(.focusChanged, .accessibility) }
        var report = InsertionReport(method: .accessibility)
        switch await AXBridge.insert(text, processID: target.processID) {
        case .accepted: report.wasSent = true
        case .notSupported: report.problem = .notSupportedHere
        case .failed: report.problem = .accessibilityError
        }
        guard report.wasSent else { return report }
        await pause(.milliseconds(40))
        let after = await position(in: target)
        report.fieldChanged = Self.changed(before, after)
        if report.fieldChanged != false {
            last = LastInsertion(
                text: text, target: target, method: .accessibility, at: .now, before: before, after: after)
        }
        return report
    }

    // MARK: Swapping

    private func giveUpSwap(_ text: String) -> Bool {
        last = nil
        copyToClipboard(text)
        return false
    }

    /// True only when every sign says the text is exactly as we left it.
    private func isUntouched(_ last: LastInsertion) async -> Bool {
        guard ContinuousClock.now - last.at < timing.swapWindow,
              let after = last.after, last.before?.characters != nil,
              let current = await context.currentTarget(),
              let field = last.target.elementID, field == current.elementID,
              InsertionGuard.refusal(expected: last.target, current: current) == nil,
              await position(in: last.target) == after else { return false }
        return await AXBridge.textBeforeCaret(processID: last.target.processID, matches: last.text) == true
    }

    /// Undoes the paste and checks that the field is back to its old length.
    private func undo(_ last: LastInsertion) async -> Bool {
        guard isInFront(last.target) else { return false }
        if Permissions.systemControl() == .full {
            guard SyntheticKeys.postCommand("z") else { return false }
        } else {
            let result = await AXBridge.pressMenuItem(command: "Z", processID: last.target.processID)
            guard result == .pressed else { return false }
        }
        let deadline = ContinuousClock.now + .milliseconds(600)
        var latest: TextPosition?
        while ContinuousClock.now < deadline {
            await pause(.milliseconds(20))
            latest = await position(in: last.target)
            if let count = latest?.characters, count == last.before?.characters { return true }
        }
        if latest != nil, latest?.characters != last.after?.characters, isInFront(last.target) {
            // Undo removed something else. Put it back.
            if Permissions.systemControl() == .full {
                _ = SyntheticKeys.postCommand("z", shift: true)
            }
        }
        return false
    }

    // MARK: Helpers

    private func isInFront(_ target: InsertionTarget) -> Bool {
        NSWorkspace.shared.frontmostApplication?.processIdentifier == target.processID
    }

    private func position(in target: InsertionTarget) async -> TextPosition? {
        guard Permissions.canControl(bundleID: target.bundleID) else { return nil }
        return await AXBridge.readFocus(processID: target.processID)?.position
    }

    private func refuse(_ reason: InsertionRefusal, _ text: String) -> InsertionOutcome {
        copyToClipboard(text)
        return .refused(reason)
    }

    private func problem(_ problem: InsertionReport.Problem, _ method: InsertionMethod) -> InsertionReport {
        InsertionReport(method: method, problem: problem)
    }

    /// Nothing was sent, so put the clipboard back straight away.
    private func abandon(
        _ transaction: ClipboardTransaction, _ snapshot: ClipboardSnapshot?,
        _ reason: InsertionReport.Problem, _ method: InsertionMethod
    ) -> InsertionReport {
        if let snapshot { transaction.restore(snapshot) } else { transaction.leaveText() }
        return problem(reason, method)
    }

    private static func changed(_ before: TextPosition?, _ after: TextPosition?) -> Bool? {
        guard let before, let after else { return nil }
        return before != after
    }

    private static func refusal(for problem: InsertionReport.Problem?) -> InsertionRefusal {
        switch problem {
        case .secureField: .secureField
        case .noMenuItem, .notSupportedHere: .noTextField
        case .noAppInFront, .focusChanged: .focusChanged
        case .cannotPost, .accessibilityError, .clipboardBusy, nil: .permissionMissing
        }
    }

    private static func milliseconds(_ duration: Duration) -> Int {
        Int(duration / .milliseconds(1))
    }
}
