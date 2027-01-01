import ChatterBoxCore

/// Rules simple enough to predict by eye: drops "um", and rejects any candidate containing "WRONG".
public struct FakeTextPipeline: TextPipeline {
    public var skipsCleanup: Bool
    public init(skipsCleanup: Bool = false) { self.skipsCleanup = skipsCleanup }

    public func applyRules(_ raw: String, context: TextContext) -> String {
        raw.split(separator: " ").filter { $0 != "um" }.joined(separator: " ")
    }
    public func shouldSkipCleanup(_ text: String, context: TextContext) -> Bool { skipsCleanup }
    public func accept(candidate: String, for source: String, context: TextContext) -> GuardVerdict {
        candidate.contains("WRONG") ? .rejected(reason: "test") : .accepted
    }
}
