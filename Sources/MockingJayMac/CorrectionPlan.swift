import MockingJayCore
import Foundation

/// Works out which part of a field to read when looking for corrections. Kept apart from
/// Accessibility so that it can be tested.
enum CorrectionPlan {
    /// A longer dictation is not watched, and neither is a field that grows by more than this.
    static let longest = 4_000
    /// Just enough either side to recognise the place again.
    static let reach = 60

    /// Where a dictation is, and how the field looked around it. Held in memory for at most two minutes.
    struct Place: Sendable, Equatable {
        var start: Int
        var length: Int
        var characters: Int
        var window: String
        /// The dictation's position within `window`.
        var dictated: Range<Int>
        var spoken: Set<String>
    }

    typealias Reader = (Range<Int>) -> String?

    /// Nil unless exactly `text` is where it should be. `earlier` is the dictation before this one in the
    /// same field, so that a word can still be corrected after a second dictation.
    static func place(
        _ text: String, before: TextPosition?, earlier: Place?, now: TextPosition, read: Reader
    ) -> Place? {
        let length = text.utf16.count
        guard length > 0, length <= longest, let characters = now.characters, characters >= length else { return nil }
        // The caret may have moved on already, so the place where it was beforehand is tried as well.
        let starts = [now.caret.map { $0 &- length }, before?.caret.map { $0 &- (before?.selected ?? 0) }]
        guard let found = starts.compactMap({ $0 }).first(where: {
            // Written this way round because some apps report an enormous number for "no caret".
            $0 >= 0 && $0 <= characters - length && read($0..<($0 + length)) == text
        }) else { return nil }
        var start = found
        var spoken = CorrectionFinder.words(in: text)
        if let earlier, earlier.start < found, found + length - earlier.start <= longest {
            start = earlier.start
            spoken.formUnion(earlier.spoken)
        }
        let end = found + length
        let range = max(0, start - reach)..<min(characters, end + reach)
        guard let window = read(range), window.utf16.count == range.count else { return nil }
        return Place(
            start: start, length: end - start, characters: characters, window: window,
            dictated: (start - range.lowerBound)..<(end - range.lowerBound), spoken: spoken)
    }

    /// The same place as it is now. Empty when the text has clearly gone, and nil when it cannot be read.
    static func current(_ place: Place, now: TextPosition, read: Reader) -> String? {
        guard let characters = now.characters else { return nil }
        let change = characters - place.characters
        guard change <= longest else { return nil }
        guard characters > 0, -change < place.length + reach else { return "" }
        // Something added or removed earlier in the field moves the dictation by that much.
        let lower = max(0, place.start - reach + min(0, change))
        let upper = min(characters, place.start + place.length + reach + max(0, change))
        return lower < upper ? read(lower..<upper) : ""
    }
}
