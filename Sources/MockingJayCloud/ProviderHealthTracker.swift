import MockingJayCore

/// Remembers how each provider has behaved, so routing never has to ask the network.
public actor ProviderHealthTracker {
    public static let failureLimit = 3
    public static let failureWindow = Duration.seconds(5 * 60)
    public static let pause = Duration.seconds(2 * 60)
    /// Recent successes used for the percentiles.
    public static let sampleLimit = 50

    private struct Record {
        var health = ProviderHealth.cold
        var failures: [ContinuousClock.Instant] = []
        var pausedUntil: ContinuousClock.Instant?
        var latencies: [Duration] = []
    }

    private var records: [String: Record] = [:]
    private let now: @Sendable () -> ContinuousClock.Instant

    public init(now: @escaping @Sendable () -> ContinuousClock.Instant = { .now }) {
        self.now = now
    }

    public func store(_ health: ProviderHealth, for id: String) {
        records[id, default: Record()].health = health
    }

    public func health(for id: String) -> ProviderHealth {
        if isPaused(id) { return .unavailable(reason: "paused after repeated failures") }
        return records[id]?.health ?? .cold
    }

    public func isPaused(_ id: String) -> Bool {
        guard let until = records[id]?.pausedUntil else { return false }
        return now() < until
    }

    public func recordSuccess(for id: String, latency: Duration) {
        var record = records[id, default: Record()]
        record.health = .ready
        record.latencies.append(latency)
        if record.latencies.count > Self.sampleLimit { record.latencies.removeFirst() }
        records[id] = record
    }

    public func recordFailure(for id: String, error: ProviderError) {
        // Cancelling is the user's or router's choice and says nothing about the provider.
        guard error != .cancelled else { return }
        let time = now()
        var record = records[id, default: Record()]
        record.failures = record.failures.filter { time - $0 <= Self.failureWindow } + [time]
        if record.failures.count >= Self.failureLimit {
            record.pausedUntil = time + Self.pause
            record.failures = []
        }
        records[id] = record
    }

    public func p50(for id: String) -> Duration? { percentile(50, for: id) }
    public func p95(for id: String) -> Duration? { percentile(95, for: id) }

    /// Nearest-rank, so the answer is always a time that was really observed.
    private func percentile(_ percent: Int, for id: String) -> Duration? {
        guard let sorted = records[id]?.latencies.sorted(), !sorted.isEmpty else { return nil }
        let rank = (percent * sorted.count + 99) / 100
        return sorted[max(rank, 1) - 1]
    }
}
