import Foundation

/// What the text rules and the output check need to know about one dictation.
public struct TextContext: Sendable, Equatable {
    public var vocabulary: [String]
    public var appCategory: AppCategory
    public var level: CleanupLevel

    public init(vocabulary: [String] = [], appCategory: AppCategory = .other, level: CleanupLevel = .light) {
        self.vocabulary = vocabulary
        self.appCategory = appCategory
        self.level = level
    }
}

/// The output check's answer on a clean-up model's text.
public enum GuardVerdict: Sendable, Equatable {
    case accepted
    /// `reason` is a short code for the performance log. It must never contain dictated text.
    case rejected(reason: String)
}

/// Deterministic text work around the clean-up model. Every call must be fast and must not block.
public protocol TextPipeline: Sendable {
    /// Plain rules only. The result must be good enough to insert as it is.
    func applyRules(_ raw: String, context: TextContext) -> String
    /// True when the rules' text needs no model.
    func shouldSkipCleanup(_ text: String, context: TextContext) -> Bool
    /// Checks a model's text against the text it was given.
    func accept(candidate: String, for source: String, context: TextContext) -> GuardVerdict
    /// House style for a model's text that passed the check, such as Australian spelling and dates.
    func polish(_ accepted: String, from source: String, context: TextContext) -> String
    /// Dictionary terms worth giving the clean-up model for this transcript, closest first, 100 at most.
    func relevantTerms(for transcript: String, context: TextContext) -> [String]
}

extension TextPipeline {
    public func polish(_ accepted: String, from source: String, context: TextContext) -> String { accepted }

    /// Knows only the spellings in `context`. Pipelines with a dictionary can also use its
    /// "sounds like" phrases, and wrappers must pass the call on to benefit.
    public func relevantTerms(for transcript: String, context: TextContext) -> [String] {
        PersonalDictionary(context.vocabulary.map { DictionaryEntry(term: $0) }).relevantTerms(for: transcript)
    }
}

extension StandardTextPipeline {
    public func relevantTerms(for transcript: String, context: TextContext) -> [String] {
        // Its own entries come first, because a repeated term keeps the first one's details.
        PersonalDictionary(dictionary.entries + context.vocabulary.map { DictionaryEntry(term: $0) })
            .relevantTerms(for: transcript)
    }
}
