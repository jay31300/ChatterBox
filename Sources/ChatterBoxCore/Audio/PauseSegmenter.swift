/// Cuts a growing recording into pieces that can be transcribed while the user is still talking,
/// so only the last few seconds are left when the key is released.
public struct PauseSegmenter: Sendable {
    public struct Settings: Sendable {
        /// Shorter pieces lose sentence context, so wait for this much speech before cutting.
        public var minimumSeconds = 8.0
        /// Must stay below the recogniser's 15 s window.
        public var maximumSeconds = 14.0
        public var pauseSeconds = 0.45
        /// A frame is quiet below this share of the loudest recent frame, or below `absoluteFloor`.
        public var relativeFloor: Float = 0.08
        public var absoluteFloor: Float = 0.002
        public init() {}
    }

    public private(set) var pending: [Float] = []
    private let settings: Settings
    private let rate: Int
    private let frame: Int
    private var levels: [Float] = []

    public init(settings: Settings = Settings(), sampleRate: Int = AudioChunk.sampleRate) {
        self.settings = settings
        rate = sampleRate
        frame = sampleRate / 100
    }

    /// Adds audio and returns any pieces that are now complete, in order.
    public mutating func append(_ samples: [Float]) -> [[Float]] {
        pending += samples
        while (levels.count + 1) * frame <= pending.count {
            let start = levels.count * frame
            levels.append(Self.rms(pending[start..<(start + frame)]))
        }
        var finished: [[Float]] = []
        while let cut = nextCut() {
            finished.append(Array(pending[..<(cut * frame)]))
            pending.removeFirst(cut * frame)
            levels.removeFirst(cut)
        }
        return finished
    }

    private func nextCut() -> Int? {
        let minimum = Int(settings.minimumSeconds * Double(rate)) / frame
        let maximum = Int(settings.maximumSeconds * Double(rate)) / frame
        let pause = Int(settings.pauseSeconds * Double(rate)) / frame
        guard levels.count >= minimum else { return nil }

        let window = levels.prefix(maximum)
        let floor = max(settings.absoluteFloor, (window.max() ?? 0) * settings.relativeFloor)
        var run = 0
        for (index, level) in window.enumerated() {
            run = level < floor ? run + 1 : 0
            // Cut in the middle of the pause so neither side loses the edge of a word.
            if run >= pause, index + 1 - run / 2 >= minimum { return index + 1 - run / 2 }
        }
        guard levels.count >= maximum else { return nil }
        // No pause at all: cut at the quietest moment in the last three seconds.
        let tailStart = max(minimum, maximum - 3 * rate / frame)
        return (tailStart..<maximum).min { smoothed($0) < smoothed($1) }
    }

    private func smoothed(_ index: Int) -> Float {
        let range = max(0, index - 3)...min(levels.count - 1, index + 3)
        return levels[range].reduce(0, +) / Float(range.count)
    }

    private static func rms(_ samples: ArraySlice<Float>) -> Float {
        guard !samples.isEmpty else { return 0 }
        return (samples.reduce(0) { $0 + $1 * $1 } / Float(samples.count)).squareRoot()
    }
}
