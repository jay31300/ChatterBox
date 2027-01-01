import Foundation

public struct StandardTextPipeline: TextPipeline, Sendable {
    public var dictionary: PersonalDictionary
    public var skipPolicy: SkipPolicy

    public init(dictionary: [DictionaryEntry] = [], skipPolicy: SkipPolicy = SkipPolicy()) {
        self.dictionary = PersonalDictionary(dictionary)
        self.skipPolicy = skipPolicy
    }

    public func applyRules(_ raw: String, context: TextContext) -> String {
        // Context terms only fix casing; entries with aliases win because they come first.
        let merged = context.vocabulary.isEmpty ? dictionary
            : PersonalDictionary(dictionary.entries + context.vocabulary.map { DictionaryEntry(term: $0) })
        if context.level == .none { return merged.apply(to: raw) }
        var text = raw
        text = FillerRemover().clean(text)
        // Before the dictionary and corrections, which should see "3 pm" rather than "3 p m".
        text = SpokenForms().written(text)
        text = merged.apply(to: text)
        // After fillers, so that "2, um, actually 3" is still seen.
        text = SpokenCorrection().apply(to: text)
        return australian(text, context: context)
    }

    public func polish(_ accepted: String, from source: String, context: TextContext) -> String {
        DateOrder.restore(australian(accepted, context: context), spoken: source)
    }

    private func australian(_ text: String, context: TextContext) -> String {
        AustralianSpelling.convert(text, category: context.appCategory,
                                   keeping: context.vocabulary + dictionary.entries.map(\.term))
    }

    public func shouldSkipCleanup(_ text: String, context: TextContext) -> Bool {
        context.level == .none || skipPolicy.shouldSkip(text, category: context.appCategory)
    }

    public func accept(candidate: String, for source: String, context: TextContext) -> GuardVerdict {
        OutputGuard().check(candidate: candidate, source: source, context: context)
    }
}
