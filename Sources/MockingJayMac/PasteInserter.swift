import AppKit
import MockingJayCore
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
    /// The text was read and, where the field can be seen, it changed.
    public var isConfirmed = false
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
        /// For apps that will not say whether the text arrived. A clipboard manager may have read it
        /// first, so the app itself is given longer.
        public var settleWhenUnsure = Duration.milliseconds(1500)
        public var longestWaitForRead = Duration.seconds(8)
        /// After a read, how long a field we can see has to show the text.
        public var longestWaitForChange = Duration.seconds(2)
        public var swapWindow = Duration.seconds(30)
        /// In seconds. A slow app costs this much at most before text goes in unfitted.
        public var longestLookAroundCursor = 0.03
        /// In seconds. Only for browsers, and spent at most once per insertion.
        public var longestLookForSite = 0.05
        public init() {}
    }

    private struct LastInsertion {
        var text: String
        var target: InsertionTarget
        /// What the text was styled for, which for a website differs from the browser's own category.
        var category: AppCategory
        var method: InsertionMethod
        var at: ContinuousClock.Instant
        var before: TextPosition?
        var after: TextPosition?
        /// Whether we put a space in front, so that a swap can do the same.
        var hadSpaceAdded = false
        var droppedStop = false
        var paidStop = false
        /// False once any key is pressed. Return, for one, may have sent the message and emptied the field.
        var isBesideCursor = true
    }

    /// A paste whose text is still on the clipboard.
    private struct LivePaste {
        var transaction: ClipboardTransaction
        var snapshot: ClipboardSnapshot?
        var isConfirmed = false
    }

    public var overrides: InsertionOverrides
    /// Set to `.spacingOnly` when clean-up is off, so that no word is changed.
    public var fitting = CursorFitting.full
    /// The writing style for each kind of app.
    public var styles = AppStyles()
    /// Whether a browser may be asked which website is open, so that webmail counts as email.
    public var recognisesSites = true
    public var timing = Timing()
    /// Told about every change we make to a field, so that it is not taken for the user's own.
    public var onFieldChange: (@MainActor (FieldChange) -> Void)?

    private let context: AppContext
    private let pasteboard: NSPasteboard
    private var last: LastInsertion?
    /// Restores the clipboard after a paste. The next insertion waits for it.
    private var finishing: Task<Bool, Never>?
    private var live: LivePaste?
    private var isClosing = false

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
        let category = await styleCategory(target)
        let fitted = await fit(text, in: target, as: category)
        last = nil
        onFieldChange?(.starting)

        var method = overrides.method(for: target.bundleID, control: control)
        var report = await attempt(method, fitted.text, in: target)
        if method == .accessibility, !report.wasSent, report.problem == .notSupportedHere {
            // Nothing was sent, so trying the menu instead cannot insert the text twice.
            method = .pasteMenuItem
            report = await attempt(method, fitted.text, in: target)
        }
        noteFit(fitted, of: text)
        last?.category = category
        guard report.wasSent else {
            return refuse(Self.refusal(for: report.problem), text)
        }
        if report.isConfirmed {
            reportInsertion()
            return .confirmed
        }
        // A paste leaves its text on the clipboard by itself when nothing read it.
        if !method.usesClipboard { copyToClipboard(fitted.text) }
        return .unconfirmed
    }

    public func replaceLastInsertion(with text: String) async -> Bool {
        await finish()
        guard let last, last.method.usesClipboard, await isUntouched(last) else { return giveUpSwap(text) }
        // Read before Undo, while our text marks the exact place. Nothing about it is kept.
        let fitted = CursorFitPlan.fitSwap(
            text, style: styles[last.category], category: last.category,
            around: await textAround(last.target, skipping: last.text.utf16.count, limit: 0.1),
            hadSpaceAdded: last.hadSpaceAdded, paidStop: last.paidStop, fitting: fitting)
        onFieldChange?(.starting)
        guard await undo(last) else { return giveUpSwap(text) }
        self.last = nil
        let report = await attempt(last.method, fitted.text, in: last.target)
        noteFit(fitted, of: text)
        self.last?.category = last.category
        if !report.wasSent { copyToClipboard(text) }
        if report.isConfirmed { reportInsertion() }
        return report.isConfirmed
    }

    // MARK: For the app

    /// Call when the user types, clicks or changes app. A later swap then cannot touch their work, and
    /// the next dictation is not spaced as if it followed the last one.
    public func forgetLastInsertion() { last = nil }

    /// Call on every `otherKeyDown`. Stops the next dictation being spaced to follow the last one,
    /// but still allows a swap, whose own shortcut is a key press too.
    public func noteKeyPress() { last?.isBesideCursor = false }

    public func copyToClipboard(_ text: String) { ClipboardTransaction.copy(text, to: pasteboard) }

    /// Waits for the clipboard to be put back.
    public func finish() async { _ = await finishing?.value }

    /// Ends any paste at once, for use only when the app is quitting. A finished one gives the old
    /// clipboard back. One still in doubt leaves the dictation there as ordinary text, because
    /// a promise would vanish with the app. Later pastes are refused, which also leaves their text there.
    public func settleNow() {
        isClosing = true
        guard let paste = live else { return }
        if paste.isConfirmed {
            _ = endLivePaste(paste.transaction)
        } else {
            live = nil
            paste.transaction.leaveText()
        }
    }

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
        if report.isConfirmed, method.usesClipboard { report.clipboardRestored = await finishing?.value }
        if report.wasSent, method.usesClipboard {
            report.fieldChanged = Self.changed(before, await position(in: target))
        }
        return report
    }

    private func reportInsertion() {
        guard let last else { return }
        onFieldChange?(.inserted(InsertedText(text: last.text, target: last.target, before: last.before)))
    }

    // MARK: Fitting to the cursor

    private func noteFit(_ fitted: FittedText, of text: String) {
        last?.hadSpaceAdded = CursorFitPlan.addsSpace(fitted.text, to: text)
        last?.droppedStop = fitted.droppedStop
        last?.paidStop = fitted.paidStop
    }

    /// Only the kind of site is learnt. Its address is dropped at once.
    private func styleCategory(_ target: InsertionTarget) async -> AppCategory {
        guard recognisesSites, fitting == .full, target.category == .other,
              Permissions.canControl(bundleID: target.bundleID) else { return target.category }
        return await AXBridge.siteCategory(processID: target.processID, limit: timing.longestLookForSite) ?? .other
    }

    private func fit(_ text: String, in target: InsertionTarget, as category: AppCategory) async -> FittedText {
        let around = await textAround(target, limit: timing.longestLookAroundCursor)
        // Looked up after the wait, in case a key press has just cleared it.
        let previous = last.flatMap { last -> CursorFitPlan.Previous? in
            guard last.isBesideCursor else { return nil }
            return CursorFitPlan.Previous(
                text: last.text, from: last.target, to: target, age: ContinuousClock.now - last.at,
                charactersAfterwards: last.after?.characters, droppedStop: last.droppedStop)
        }
        return CursorFitPlan.fit(
            text, style: styles[category], category: category, around: around, previous: previous, fitting: fitting)
    }

    private func textAround(_ target: InsertionTarget, skipping: Int = 0, limit: Double) async -> CursorText? {
        guard CursorFitPlan.readsSurroundings(target.category),
              Permissions.canControl(bundleID: target.bundleID) else { return nil }
        return await AXBridge.textAroundSelection(
            processID: target.processID, elementID: target.elementID, skipping: skipping, limit: limit)
    }

    // MARK: One attempt

    private func attempt(_ method: InsertionMethod, _ text: String, in target: InsertionTarget) async -> InsertionReport {
        switch method {
        case .paste, .pasteMenuItem: await pasteFromClipboard(method, text, in: target)
        case .typedUnicode: await typeOut(text, in: target)
        case .accessibility: await setText(text, in: target)
        }
    }

    private func pasteFromClipboard(
        _ method: InsertionMethod, _ text: String, in target: InsertionTarget
    ) async -> InsertionReport {
        // Copied first, because it can take a moment and nothing slow may follow the last check.
        var copied: Int
        var snapshot: ClipboardSnapshot?
        var field: FocusReading?
        repeat {
            copied = pasteboard.changeCount
            snapshot = ClipboardSnapshot.capture(from: pasteboard)
            field = await focus(in: target)
            // Again if something was copied during the check, or that would be lost.
        } while copied != pasteboard.changeCount
        if let reason = refusal(target, field) { return problem(reason, method) }
        // Nothing may pause between here and the key press.
        let transaction = ClipboardTransaction(pasteboard: pasteboard, text: text)
        guard !isClosing, transaction.publish() else { return problem(.clipboardBusy, method) }
        live = LivePaste(transaction: transaction, snapshot: snapshot)
        let sentAt = ContinuousClock.now

        if method == .paste {
            guard SyntheticKeys.postCommand("v") else { return abandon(.cannotPost, method) }
        } else {
            switch await pressMenuItem("V", in: target) {
            case .pressed: break
            case .noSuchItem: return abandon(.noMenuItem, method)
            case .stoppedByCheck: return abandon(.focusChanged, method)
            case .failed: return abandon(.accessibilityError, method)
            }
        }

        let before = field.flatMap { position($0, in: target) }
        let verdict = await watch(transaction, in: target, before: before, sentAt: sentAt)
        var report = InsertionReport(method: method)
        report.wasSent = true
        report.readAfterMilliseconds = transaction.readAt.map { Self.milliseconds($0 - sentAt) }
        guard verdict != .unproven else {
            // A slow app may still paste, so the text stays there for it, or for the user to paste by hand.
            transaction.leaveText()
            live = nil
            report.clipboardRestored = false
            return report
        }
        report.isConfirmed = true
        live?.isConfirmed = true
        last = LastInsertion(
            text: text, target: target, category: target.category, method: method, at: sentAt, before: before)

        // The result goes back at once. Tidying up carries on behind it.
        let settle = verdict == .landed ? timing.settleAfterRead : timing.settleWhenUnsure
        finishing = Task {
            while transaction.ownsClipboard, let readAt = transaction.readAt, ContinuousClock.now < readAt + settle {
                await pause(.milliseconds(20))
            }
            let restored = endLivePaste(transaction)
            let after = await position(in: target)
            last?.after = after
            return restored
        }
        return report
    }

    private func watch(
        _ transaction: ClipboardTransaction, in target: InsertionTarget, before: TextPosition?,
        sentAt: ContinuousClock.Instant
    ) async -> PasteWatch.Verdict {
        var watch = PasteWatch(before: before)
        watch.longestWaitForRead = timing.longestWaitForRead
        watch.longestWaitForChange = timing.longestWaitForChange
        while true {
            let isRead = transaction.readAt != nil
            let current = isRead && before != nil ? await position(in: target) : nil
            let now = ContinuousClock.now
            let verdict = watch.judge(
                current: current, sinceSent: now - sentAt, sinceRead: transaction.readAt.map { now - $0 })
            if verdict != .wait { return verdict }
            // Something newer was copied, so the text can no longer be read from the clipboard.
            guard transaction.ownsClipboard else { return .unproven }
            await pause(.milliseconds(isRead ? 15 : 8))
        }
    }

    /// Puts the old clipboard back if it was kept. Returns whether it was.
    private func endLivePaste(_ transaction: ClipboardTransaction) -> Bool {
        guard let paste = live, paste.transaction === transaction else { return false }
        live = nil
        if let snapshot = paste.snapshot { return transaction.restore(snapshot) }
        transaction.leaveText()
        return false
    }

    private func typeOut(_ text: String, in target: InsertionTarget) async -> InsertionReport {
        let before = await position(in: target)
        var report = InsertionReport(method: .typedUnicode)
        let startedAt = ContinuousClock.now
        let pieces = TypedText.pieces(of: text)
        for piece in pieces {
            let field = await focus(in: target)
            if let reason = refusal(target, field) {
                report.problem = reason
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
        report.isConfirmed = report.fieldChanged == true
        last = LastInsertion(
            text: pieces.joined(), target: target, category: target.category, method: .typedUnicode, at: startedAt,
            before: before, after: after)
        return report
    }

    private func setText(_ text: String, in target: InsertionTarget) async -> InsertionReport {
        let field = await focus(in: target)
        if let reason = refusal(target, field) { return problem(reason, .accessibility) }
        let before = field.flatMap { position($0, in: target) }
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
        report.isConfirmed = report.fieldChanged == true
        if report.fieldChanged != false {
            last = LastInsertion(
                text: text, target: target, category: target.category, method: .accessibility, at: .now,
                before: before, after: after)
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
              last.target.elementID != nil, current.elementID != nil,
              InsertionGuard.refusal(expected: last.target, current: current) == nil,
              await position(in: last.target) == after else { return false }
        return await AXBridge.textBeforeCaret(processID: last.target.processID, matches: last.text) == true
    }

    /// Undoes the paste and checks that the field is back to its old length.
    private func undo(_ last: LastInsertion) async -> Bool {
        let field = await focus(in: last.target)
        guard refusal(last.target, field) == nil else { return false }
        if Permissions.systemControl() == .full {
            guard SyntheticKeys.postCommand("z") else { return false }
        } else {
            guard await pressMenuItem("Z", in: last.target) == .pressed else { return false }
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

    private func focus(in target: InsertionTarget) async -> FocusReading? {
        guard Permissions.canControl(bundleID: target.bundleID) else { return nil }
        return await AXBridge.readFocus(processID: target.processID)
    }

    private func position(in target: InsertionTarget) async -> TextPosition? {
        await focus(in: target).flatMap { position($0, in: target) }
    }

    /// Nil when another field has the focus, whose numbers would mean nothing here.
    private func position(_ focus: FocusReading, in target: InsertionTarget) -> TextPosition? {
        FieldIdentity.isKnownToDiffer(target.elementID, focus.elementID) ? nil : focus.position
    }

    /// The check made as late as possible. Nil means it is safe to go ahead.
    private func refusal(_ target: InsertionTarget, _ focus: FocusReading?) -> InsertionReport.Problem? {
        guard isInFront(target) else { return .focusChanged }
        switch InsertionGuard.refusal(target: target, focus: focus, secureInputOn: SecureInput.isOn) {
        case nil: return nil
        case .secureField: return .secureField
        default: return .focusChanged
        }
    }

    private func pressMenuItem(_ character: String, in target: InsertionTarget) async -> AXBridge.PressResult {
        await AXBridge.pressMenuItem(command: character, processID: target.processID) { focus in
            InsertionGuard.refusal(target: target, focus: focus, secureInputOn: SecureInput.isOn) == nil
        }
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
        _ reason: InsertionReport.Problem, _ method: InsertionMethod
    ) -> InsertionReport {
        if let live { _ = endLivePaste(live.transaction) }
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
