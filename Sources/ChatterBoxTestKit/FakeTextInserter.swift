import ChatterBoxCore

/// A pretend Mac with one focused field. Refuses for the same reasons as the real inserter.
public actor FakeTextInserter: TextInserter {
    public struct Insertion: Sendable, Equatable {
        public let text: String
        /// Milliseconds since the simulation began, when the text landed.
        public let at: Int
    }

    public static let mail = InsertionTarget(bundleID: "com.example.mail", appName: "Mail", processID: 1,
                                             elementID: "body", category: .email)
    public static let chat = InsertionTarget(bundleID: "com.example.chat", appName: "Chat", processID: 2,
                                             elementID: "message", category: .workChat)
    public static let password = InsertionTarget(bundleID: "com.example.mail", appName: "Mail", processID: 1,
                                                 elementID: "password", isSecureField: true)

    private let simulation: Simulation
    private var focus: InsertionTarget?
    private var targetDelay = 0
    private var insertDelay = 10
    private var unconfirmed = false
    private var hangs = false
    private var canReplace = true

    public private(set) var insertions: [Insertion] = []
    public private(set) var calls = 0
    public private(set) var overlappingCalls = 0
    public private(set) var replacements: [String] = []
    public private(set) var clipboard: String?
    private var busy = false

    public init(_ simulation: Simulation, focus: InsertionTarget? = FakeTextInserter.mail) {
        self.simulation = simulation
        self.focus = focus
    }

    public func setFocus(_ target: InsertionTarget?) { focus = target }
    public func setTargetDelay(_ milliseconds: Int) { targetDelay = milliseconds }
    public func setInsertDelay(_ milliseconds: Int) { insertDelay = milliseconds }
    /// The text is sent, but the app never proves it was read.
    public func setUnconfirmed(_ value: Bool) { unconfirmed = value }
    public func setHangs(_ value: Bool) { hangs = value }
    public func setCanReplace(_ value: Bool) { canReplace = value }

    public func currentTarget() async -> InsertionTarget? {
        if targetDelay > 0 { await simulation.wait(targetDelay) }
        return focus
    }

    public func insert(_ text: String, expecting expected: InsertionTarget) async -> InsertionOutcome {
        calls += 1
        if busy { overlappingCalls += 1 }
        if let refusal = refusal(expected) {
            clipboard = text
            return .refused(refusal)
        }
        busy = true
        defer { busy = false }
        insertions.append(Insertion(text: text, at: simulation.elapsed + insertDelay))
        if hangs { await simulation.hang() }
        await simulation.wait(insertDelay)
        return unconfirmed ? .unconfirmed : .confirmed
    }

    public func replaceLastInsertion(with text: String) async -> Bool {
        guard canReplace else { return false }
        replacements.append(text)
        return true
    }

    private func refusal(_ expected: InsertionTarget) -> InsertionRefusal? {
        guard expected.hasTextField, let focus, focus.hasTextField else { return .noTextField }
        if focus.isSecureField { return .secureField }
        return focus == expected ? nil : .focusChanged
    }
}
