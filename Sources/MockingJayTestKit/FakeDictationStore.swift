import MockingJayCore
import Foundation

public actor FakeDictationStore: DictationStore {
    public enum Call: String, Sendable, CaseIterable {
        case begin, audio, raw, final, outcome, timings, discard
    }
    public struct Failure: Error {}

    public struct Record: Sendable {
        public var target: InsertionTarget?
        public var samples = 0
        public var raw: String?
        public var rawSavedAt: Int?
        public var final: String?
        public var source: FinalTextSource?
        public var cleanupProvider: String?
        public var outcome: DictationOutcome?
        public var timings: DictationTimings?
    }

    private let simulation: Simulation
    private var failing: Set<Call> = []
    private var delay = 0
    private var hangs = false
    public private(set) var discarded: [UUID] = []
    /// In the order they were begun, including any since discarded.
    public private(set) var order: [UUID] = []
    public private(set) var records: [UUID: Record] = [:]

    public init(_ simulation: Simulation) { self.simulation = simulation }

    public func fail(_ calls: Set<Call>) { failing = calls }
    public func setDelay(_ milliseconds: Int) { delay = milliseconds }
    public func setHangs(_ value: Bool) { hangs = value }
    public func record(_ index: Int) -> Record? { order.indices.contains(index) ? records[order[index]] : nil }

    public func begin(id: UUID, startedAt: Date, target: InsertionTarget?) async throws {
        try await pass(.begin)
        order.append(id)
        records[id] = Record(target: target)
    }

    public func appendAudio(id: UUID, _ chunk: AudioChunk) async throws {
        try await change(.audio, id) { $0.samples += chunk.samples.count }
    }

    public func saveRaw(id: UUID, text: String, speechProvider: String) async throws {
        try await change(.raw, id) { [elapsed = simulation.elapsed + delay] in
            $0.raw = text
            $0.rawSavedAt = elapsed
        }
    }

    public func saveFinal(id: UUID, text: String, source: FinalTextSource, cleanupProvider: String?) async throws {
        try await change(.final, id) {
            $0.final = text
            $0.source = source
            $0.cleanupProvider = cleanupProvider
        }
    }

    public func saveOutcome(id: UUID, _ outcome: DictationOutcome) async throws {
        try await change(.outcome, id) { $0.outcome = outcome }
    }

    public func saveTimings(id: UUID, _ timings: DictationTimings) async throws {
        try await change(.timings, id) { $0.timings = timings }
    }

    public func discard(id: UUID) async throws {
        try await pass(.discard)
        records[id] = nil
        discarded.append(id)
    }

    private func pass(_ call: Call) async throws {
        if hangs { await simulation.hang() }
        if delay > 0 { await simulation.wait(delay) }
        if failing.contains(call) { throw Failure() }
    }

    private func change(_ call: Call, _ id: UUID, _ edit: @Sendable (inout Record) -> Void) async throws {
        try await pass(call)
        guard var record = records[id] else { throw Failure() }
        edit(&record)
        records[id] = record
    }
}
