import Foundation

/// Finds wording that often means "I am correcting myself". It only flags; the model decides.
public struct CorrectionCue: Sendable, Equatable {
    public enum Strength: Int, Sendable, Comparable {
        /// Often ordinary speech, such as "I actually enjoyed it".
        case possible
        case likely
        public static func < (a: Strength, b: Strength) -> Bool { a.rawValue < b.rawValue }
    }

    public var strength: Strength
    /// Word positions of the cue itself.
    public var words: Range<Int>

    public static func detect(in text: String) -> [CorrectionCue] { detect(Segmented(text)) }

    public static func strongest(in text: String) -> Strength? { detect(in: text).map(\.strength).max() }

    private static let strong = [
        "scratch that", "strike that", "cancel that", "forget that", "delete that", "never mind", "nevermind",
        "no wait", "wait no", "sorry i meant", "i meant to say", "or rather", "make that", "correction",
        "no sorry", "sorry no", "or actually", "no actually", "actually no", "what i meant",
    ].map { $0.split(separator: " ").map(String.init) }

    private static let weak = ["actually", "i mean", "i meant", "sorry", "rather", "instead", "wait", "no"]
        .map { $0.split(separator: " ").map(String.init) }

    private static let dayWords = CommonWords.set("""
    monday tuesday wednesday thursday friday saturday sunday january february april june july august september
    october november december today tomorrow tonight
    """)

    static func detect(_ s: Segmented) -> [CorrectionCue] {
        let w = s.words.map(\.lower)
        var cues: [CorrectionCue] = []
        var i = 0
        while i < w.count {
            func matches(_ phrase: [String]) -> Bool {
                w[i] == phrase[0] && i + phrase.count <= w.count && w[i..<(i + phrase.count)].elementsEqual(phrase)
            }
            if let phrase = strong.first(where: matches) {
                cues.append(CorrectionCue(strength: .likely, words: i..<(i + phrase.count)))
                i += phrase.count
            } else if let phrase = weak.first(where: matches) {
                let end = i + phrase.count
                // A bare "no" only counts when set off by punctuation, as in "Tuesday, no, Wednesday".
                let isolated = i > 0 && s.words[i - 1].after.contains(",") && s.words[end - 1].after.contains(",")
                if phrase != ["no"] || isolated {
                    let between = i > 0 && end < w.count && sameKind(s.words[i - 1], s.words[end])
                    cues.append(CorrectionCue(strength: between ? .likely : .possible, words: i..<end))
                }
                i = end
            } else {
                i += 1
            }
        }
        return cues
    }

    private static func sameKind(_ a: Word, _ b: Word) -> Bool {
        func number(_ w: Word) -> Bool { w.text.first?.isNumber == true || NumberParser.isNumberWord(w.lower) }
        if number(a) && number(b) { return true }
        return dayWords.contains(a.lower) && dayWords.contains(b.lower)
    }
}
