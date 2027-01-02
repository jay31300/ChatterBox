import MockingJayCore

/// A microphone that delivers 20 ms chunks in virtual time.
public actor FakeAudioCapture: AudioCapture {
    public struct Take: Sendable {
        /// Loudness and length in milliseconds of each part. Silence follows the last one.
        public var parts: [(level: Float, milliseconds: Int)]
        public var startDelay = 20
        public var failsToStart = false
        /// The stream throws after this long, as when a microphone is unplugged.
        public var breaksAfter: Int?
        /// Starts, but never delivers anything.
        public var isDead = false
        public var hangsOnStop = false

        public init(_ parts: [(level: Float, milliseconds: Int)]) { self.parts = parts }

        /// Speech for the given time, then silence.
        public static func speech(_ milliseconds: Int) -> Take { Take([(0.2, milliseconds)]) }
        public static var silence: Take { Take([]) }
    }

    public struct Failure: Error {}

    private let simulation: Simulation
    private var takes: [Take]
    private var stream: AsyncThrowingStream<AudioChunk, any Error>.Continuation?
    private var pump: Task<Void, Never>?
    private var hangsOnStop = false
    /// Starts that succeeded and have not been stopped. As in the real microphone, a stop that belongs
    /// to an earlier start does not end the newer one.
    private var owedStops = 0
    public private(set) var starts = 0
    public private(set) var stops = 0
    public private(set) var overlappingStarts = 0
    public private(set) var stoppedAt: [Int] = []

    /// Each start uses the next take. The last one repeats.
    public init(_ simulation: Simulation, takes: [Take]) {
        self.simulation = simulation
        self.takes = takes
    }

    public func start() async throws -> AsyncThrowingStream<AudioChunk, any Error> {
        starts += 1
        if stream != nil { overlappingStarts += 1 }
        let take = takes.count > 1 ? takes.removeFirst() : takes.first ?? .silence
        await simulation.wait(take.startDelay)
        if take.failsToStart { throw Failure() }
        hangsOnStop = take.hangsOnStop
        owedStops += 1
        let (stream, continuation) = AsyncThrowingStream<AudioChunk, any Error>.makeStream()
        self.stream = continuation
        if !take.isDead { pump = simulation.spawn { await self.deliver(take, to: continuation) } }
        return stream
    }

    public func stop() async {
        stops += 1
        stoppedAt.append(simulation.elapsed)
        owedStops -= 1
        if owedStops > 0 { return }
        if hangsOnStop { await simulation.hang() }
        pump?.cancel()
        stream?.finish()
        stream = nil
    }

    public func deviceName() async -> String { "Test microphone" }

    private func deliver(_ take: Take, to stream: AsyncThrowingStream<AudioChunk, any Error>.Continuation) async {
        let step = 20
        var position = 0
        while !Task.isCancelled {
            await simulation.wait(step)
            if Task.isCancelled { return }
            if let limit = take.breaksAfter, position >= limit {
                stream.finish(throwing: Failure())
                self.stream = nil
                return
            }
            var level: Float = 0
            var end = 0
            for part in take.parts {
                end += part.milliseconds
                if position < end {
                    level = part.level
                    break
                }
            }
            stream.yield(AudioChunk(Array(repeating: level, count: AudioChunk.sampleRate * step / 1000)))
            position += step
        }
    }
}
