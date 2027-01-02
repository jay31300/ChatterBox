/// Decides when an edit is finished, so that a half-typed word is not suggested.
public struct CorrectionWatch: Sendable {
    public enum Moment: Sendable {
        /// A short gap in the typing. Remembered, in case the message is sent next.
        case pause
        /// A long gap, or the user has gone elsewhere.
        case finished
    }

    /// Return, or Cmd+Return, empties a chat box. Any more keys than that and the last look is out of date.
    private static let keysToSend = 2

    private let finder: CorrectionFinder
    private var seen: [LearnedWord] = []
    private var told: [LearnedWord] = []
    private var keys = 0
    public private(set) var isOver = false

    public init(finder: CorrectionFinder) { self.finder = finder }

    public mutating func keyPressed() { keys += 1 }

    /// `current` is nil when the field cannot be read, for example because another one has the focus.
    /// Returns the corrections to suggest whenever they change, and nil when there is nothing new.
    public mutating func look(
        _ current: String?, at moment: Moment, isKnown: (String) -> Bool
    ) -> [LearnedWord]? {
        guard !isOver else { return nil }
        guard let current, case .words(let words) = finder.compare(with: current, isKnown: isKnown) else {
            isOver = current != nil
            return keys <= Self.keysToSend && !seen.isEmpty ? tell(seen) : nil
        }
        seen = words
        keys = 0
        return moment == .finished ? tell(words) : nil
    }

    private mutating func tell(_ words: [LearnedWord]) -> [LearnedWord]? {
        guard words != told else { return nil }
        told = words
        return words
    }
}
