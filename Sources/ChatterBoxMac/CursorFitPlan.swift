import ChatterBoxCore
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

        init?(text: String, from old: InsertionTarget, to new: InsertionTarget,
              age: Duration, charactersAfterwards: Int?) {
            guard age < CursorFitPlan.memory, old.processID == new.processID, old.bundleID == new.bundleID,
                  FieldIdentity.isSame(old.elementID, new.elementID), !text.isEmpty else { return nil }
            tail = String(text.suffix(CursorFitPlan.reach))
            fieldShowedText = (charactersAfterwards ?? 0) > 0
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
        var before = around?.before
        if before == nil { before = previous?.tail }
        if around == CursorText(before: "", after: ""), let previous, !previous.fieldShowedText {
            // Some editors report an empty field whatever is in it. We know we just put text there.
            before = previous.tail
        }
        if fitting == .spacingOnly { return spaced(text, after: before) }
        let fitted = CursorFit.fit(text, before: before, after: around?.after)
        return fitted.isEmpty ? text : fitted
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
