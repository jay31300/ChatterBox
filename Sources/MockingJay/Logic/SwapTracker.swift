/// Decides how long Option+Z should stay ours after an insertion.
///
/// The key listener only says "another key", and pressing Option+Z is itself two of those. So two
/// key presses may be the shortcut, and a third means the user has carried on typing. The inserter
/// makes its own check of the field as well, so this only has to release the shortcut promptly.
struct SwapTracker: Sendable, Equatable {
    private static let shortcutKeys = 2

    private(set) var isOffered = false
    private var keys = 0

    mutating func offer() {
        isOffered = true
        keys = 0
    }

    mutating func withdraw() { isOffered = false }

    /// Returns true when the offer has just ended.
    mutating func keyPressed() -> Bool {
        guard isOffered else { return false }
        keys += 1
        guard keys > Self.shortcutKeys else { return false }
        isOffered = false
        return true
    }

    /// A click or a change of app means the insertion point has probably moved.
    mutating func movedAway() -> Bool {
        defer { isOffered = false }
        return isOffered
    }

    /// Pressing the shortcut again swaps back, so its own keys must not count towards the limit.
    mutating func swapped() { keys = 0 }
}
