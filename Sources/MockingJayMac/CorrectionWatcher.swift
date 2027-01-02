import AppKit
import MockingJayCore
import Foundation

/// Text that has just landed in another app.
public struct InsertedText: Sendable {
    var text: String
    var target: InsertionTarget
    var before: TextPosition?
}

public enum FieldChange: Sendable {
    /// We are about to change the field ourselves, which is not a correction.
    case starting
    case inserted(InsertedText)
}

/// Looks at a dictation again after the user edits it, to notice corrected names.
///
/// It reads the dictated text, a few words either side and about as much as was typed since, only after a key press or click, and
/// only for two minutes. Nothing read is stored, logged or sent.
@MainActor
public final class CorrectionWatcher {
    public struct Timing: Sendable {
        /// When to look for the dictation. A browser can be too busy to answer just after a paste.
        public var settle = [Duration.milliseconds(300), .milliseconds(700), .milliseconds(1_500)]
        public var pause = Duration.milliseconds(700)
        public var finished = Duration.seconds(2)
        public var longest = Duration.seconds(120)
        public init() {}
    }

    private struct Watched {
        var target: InsertionTarget
        var place: CorrectionPlan.Place
        var watch: CorrectionWatch
        var until: ContinuousClock.Instant
    }

    public var isOn = true { didSet { if !isOn { stop() } } }
    /// Called with the corrections so far, each time they change.
    public var onWords: (@MainActor ([LearnedWord]) -> Void)?
    public var timing = Timing()

    private var watched: Watched?
    private var following: Task<Void, Never>?
    private var looking: Task<Void, Never>?
    private var forgetting: Task<Void, Never>?
    private var isSuspended = false

    public init() {}

    public func fieldWillChange(_ change: FieldChange) {
        looking?.cancel()
        following?.cancel()
        switch change {
        case .starting: isSuspended = true
        case .inserted(let inserted): follow(inserted)
        }
    }

    public func noteKeyPress() {
        watched?.watch.keyPressed()
        lookSoon()
    }

    /// A click may choose a spelling from a menu, or move to another field.
    public func noteClick() { lookSoon() }

    /// Call when the user changes app or starts another dictation, which ends the edit.
    public func noteEditEnded() {
        looking?.cancel()
        guard canLook else { return }
        looking = Task { await look(.finished) }
    }

    public func stop() {
        following?.cancel()
        looking?.cancel()
        forgetting?.cancel()
        watched = nil
    }

    private var canLook: Bool { isOn && !isSuspended && watched != nil }

    private func follow(_ inserted: InsertedText) {
        let earlier = watched
        watched = nil
        isSuspended = false
        forgetting?.cancel()
        let target = inserted.target
        guard isOn, CursorFitPlan.readsSurroundings(target.category), !target.isSecureField,
              !OwnWindow.isOurs(target.processID) else { return }
        let joined = earlier.flatMap { earlier in
            earlier.target.processID == target.processID
                && FieldIdentity.isSame(earlier.target.elementID, target.elementID) ? earlier.place : nil
        }
        following = Task {
            var found: CorrectionPlan.Place?
            for wait in timing.settle where found == nil {
                try? await Task.sleep(for: wait)
                guard !Task.isCancelled, mayRead(target) else { return }
                found = await AXBridge.readText(processID: target.processID, elementID: target.elementID) {
                    CorrectionPlan.place(inserted.text, before: inserted.before, earlier: joined, now: $0, read: $1)
                }
            }
            guard !Task.isCancelled, let place = found else { return }
            let finder = CorrectionFinder(window: place.window, dictated: place.dictated, spoken: place.spoken)
            let now = ContinuousClock.now
            watched = Watched(
                target: target, place: place, watch: CorrectionWatch(finder: finder), until: now + timing.longest)
            forgetSoon()
        }
    }

    /// By the clock, so the text is dropped even if no key is pressed or a later insertion fails.
    private func forgetSoon() {
        forgetting = Task {
            try? await Task.sleep(for: timing.longest)
            if !Task.isCancelled { stop() }
        }
    }

    private func lookSoon() {
        looking?.cancel()
        guard canLook else { return }
        looking = Task {
            try? await Task.sleep(for: timing.pause)
            guard !Task.isCancelled else { return }
            await look(.pause)
            try? await Task.sleep(for: timing.finished - timing.pause)
            guard !Task.isCancelled else { return }
            await look(.finished)
        }
    }

    private func look(_ moment: CorrectionWatch.Moment) async {
        guard canLook, let current = watched, ContinuousClock.now < current.until, mayRead(current.target) else { return }
        let place = current.place
        let text = await AXBridge.readText(
            processID: current.target.processID, elementID: current.target.elementID
        ) { CorrectionPlan.current(place, now: $0, read: $1) }
        // Another key press means the text read is already out of date.
        guard !Task.isCancelled, canLook, mayRead(current.target) else { return }
        let words = watched?.watch.look(text, at: moment, isKnown: { Spelling.isKnown($0) })
        if watched?.watch.isOver == true { watched = nil }
        if let words { onWords?(words) }
    }

    /// Nearby text is never read while a password may be being typed.
    private func mayRead(_ target: InsertionTarget) -> Bool {
        !SecureInput.isOn && Permissions.canControl(bundleID: target.bundleID)
    }
}

/// The Mac's own spelling checker, which works without the internet.
@MainActor
enum Spelling {
    static func isKnown(_ word: String) -> Bool {
        NSSpellChecker.shared.checkSpelling(
            of: word, startingAt: 0, language: "en_AU", wrap: false, inSpellDocumentWithTag: 0, wordCount: nil
        ).location == NSNotFound
    }
}
