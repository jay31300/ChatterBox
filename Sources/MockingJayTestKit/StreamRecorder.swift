import Synchronization

/// Collects everything a stream publishes, with the virtual time it arrived.
public final class StreamRecorder<Element: Sendable>: Sendable {
    private let items = Mutex<[(at: Int, value: Element)]>([])

    public init(_ stream: AsyncStream<Element>, in simulation: Simulation) {
        simulation.spawn { [weak self] in
            for await value in stream {
                self?.items.withLock { $0.append((simulation.elapsed, value)) }
            }
        }
    }

    public var all: [(at: Int, value: Element)] { items.withLock { $0 } }
    public var values: [Element] { all.map(\.value) }
}
