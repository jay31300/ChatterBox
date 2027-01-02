import MockingJayCore
import Foundation

/// Text either side of the cursor. Held only while one insertion is being fitted: never logged,
/// stored or sent. Nil means it could not be read, and "" means there is nothing there.
struct CursorText: Sendable, Equatable {
    var before: String?
    var after: String?
}

/// How far a dictation may be changed to suit the text around the cursor.
public enum CursorFitting: Sendable, Equatable {
    /// Spacing, the first capital and the last full stop.
    case full
    /// Only a space in front. The words go in exactly as they are.
    case spacingOnly
}

/// A dictation as it will go in.
struct FittedText: Sendable, Equatable {
    var text: String
    /// The casual style left off the last full stop. If more is dictated after it, the stop is owed.
    var droppedStop = false
    /// Begins with the full stop that the dictation before it was owed.
    var paidStop = false
}

/// Decides how a dictation is fitted to what surrounds it.
enum CursorFitPlan {
    /// Enough to see the end of the last sentence and any open quotation mark.
    static let reach = 60
    /// Long enough to cover speaking the next dictation.
    static let memory = Duration.seconds(60)

    /// The end of our own last insertion, for apps that will not say what is beside the cursor.
    struct Previous: Equatable {
        var tail: String
        /// Whether the field admitted to holding text after that insertion.
        var fieldShowedText: Bool
        /// See `FittedText.droppedStop`.
        var droppedStop: Bool

        init?(text: String, from old: InsertionTarget, to new: InsertionTarget,
              age: Duration, charactersAfterwards: Int?, droppedStop: Bool = false) {
            guard age < CursorFitPlan.memory, old.processID == new.processID, old.bundleID == new.bundleID,
                  FieldIdentity.isSame(old.elementID, new.elementID), !text.isEmpty else { return nil }
            tail = String(text.suffix(CursorFitPlan.reach))
            fieldShowedText = (charactersAfterwards ?? 0) > 0
            self.droppedStop = droppedStop
        }
    }

    /// Not in terminals or code editors. The text there is prompts, output and code, so "start of a
    /// sentence" means nothing, and a changed capital or a dropped full stop could alter a command.
    static func readsSurroundings(_ category: AppCategory) -> Bool {
        category != .terminal && category != .code
    }

    static func fit(
        _ text: String, category: AppCategory, around: CursorText?, previous: Previous?,
        fitting: CursorFitting = .full
    ) -> String {
        guard readsSurroundings(category) else {
            // Two dictations in a row must still not run together, and a space is all that needs.
            return spaced(text, after: previous?.tail)
        }
        let before = textBefore(around, previous)
        if fitting == .spacingOnly { return spaced(text, after: before) }
        let fitted = CursorFit.fit(text, before: before, after: around?.after)
        return fitted.isEmpty ? text : fitted
    }

    private static func textBefore(_ around: CursorText?, _ previous: Previous?) -> String? {
        guard let before = around?.before else { return previous?.tail }
        if around == CursorText(before: "", after: ""), let previous, !previous.fieldShowedText {
            // Some editors report an empty field whatever is in it. We know we just put text there.
            return previous.tail
        }
        return before
    }

    /// Fits a dictation and gives it the style of the app. With clean-up off, or in code, no style applies.
    static func fit(
        _ text: String, style: WritingStyle, category: AppCategory, around: CursorText?, previous: Previous?,
        fitting: CursorFitting = .full
    ) -> FittedText {
        let before = textBefore(around, previous)
        // Only when our own text is certainly what the cursor is touching.
        let owesStop = previous.map { $0.droppedStop && before?.hasSuffix($0.tail) == true } ?? false
        return fit(text, style: style, category: category, around: around, before: before, owesStop: owesStop,
                   fitting: fitting) { fit($0, category: category, around: around, previous: previous, fitting: fitting) }
    }

    private static func fit(
        _ text: String, style: WritingStyle, category: AppCategory, around: CursorText?, before: String?,
        owesStop: Bool, fitting: CursorFitting, plainly: (String) -> String
    ) -> FittedText {
        guard fitting == .full, readsSurroundings(category) else { return FittedText(text: plainly(text)) }
        var styled = text
        if style == .formal {
            styled = FormalStyle.apply(
                text, isEmail: category == .email, startsMessage: before?.allSatisfy(\.isWhitespace) ?? true)
        }
        var result = FittedText(text: "")
        if owesStop, let before, styled.first.map({ $0.isLetter || $0.isNumber }) == true {
            result.text = "." + CursorFit.fit(styled, before: before + ".", after: around?.after)
            result.paidStop = true
        } else {
            result.text = plainly(styled)
        }
        // With text after the cursor, a missing full stop would run two sentences together.
        if style == .casual, around?.after?.allSatisfy(\.isWhitespace) ?? true,
           let shorter = CursorFit.withoutLastStop(result.text) {
            result.text = shorter
            result.droppedStop = true
        }
        return result
    }

    /// Fits the other version of a dictation into the place the first one was in.
    static func fitSwap(
        _ text: String, category: AppCategory, around: CursorText?, hadSpaceAdded: Bool,
        fitting: CursorFitting = .full
    ) -> String {
        if readsSurroundings(category), let around, around.before != nil {
            return fit(text, category: category, around: around, previous: nil, fitting: fitting)
        }
        return hadSpaceAdded && text.first?.isWhitespace == false ? " " + text : text
    }

    /// The same, in the style of the app. `paidStop` says whether the first version began with a full stop.
    static func fitSwap(
        _ text: String, style: WritingStyle, category: AppCategory, around: CursorText?, hadSpaceAdded: Bool,
        paidStop: Bool, fitting: CursorFitting = .full
    ) -> FittedText {
        // Unreadable, so assume the message started with the first version unless that was joined on.
        let before = around?.before ?? (hadSpaceAdded || paidStop ? " -" : nil)
        return fit(text, style: style, category: category, around: around, before: before, owesStop: paidStop,
                   fitting: fitting) {
            fitSwap($0, category: category, around: around, hadSpaceAdded: hadSpaceAdded, fitting: fitting)
        }
    }

    /// Borrows the full rules to decide on the space, then leaves everything else alone.
    private static func spaced(_ text: String, after before: String?) -> String {
        guard let before else { return text }
        return addsSpace(CursorFit.fit(text, before: before, after: nil), to: text) ? " " + text : text
    }

    static func addsSpace(_ fitted: String, to text: String) -> Bool {
        fitted.first == " " && text.first?.isWhitespace == false
    }

    /// Which characters to ask for. `skipping` leaves out our own text when it sits before the caret.
    /// Nil when the numbers make no sense, which some web editors manage.
    static func ranges(
        selectionStart: Int, selectionLength: Int, characters: Int?, skipping: Int = 0
    ) -> (before: Range<Int>, after: Range<Int>?)? {
        guard selectionStart >= 0, selectionLength >= 0, skipping >= 0, skipping <= selectionStart,
              selectionStart <= Int(Int32.max), selectionLength <= Int(Int32.max) else { return nil }
        let start = selectionStart - skipping
        let before = max(0, start - reach)..<start
        guard let characters else { return (before, nil) }
        let end = selectionStart + selectionLength
        guard end <= characters else { return nil }
        return (before, end..<min(characters, end + reach))
    }
}
