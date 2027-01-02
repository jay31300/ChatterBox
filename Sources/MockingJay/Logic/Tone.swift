import Foundation

/// Makes a short sound file in memory.
enum Tone {
    private static let rate = 44_100

    static func wav(_ notes: [(frequency: Double, seconds: Double)]) -> Data {
        var samples: [Int16] = []
        for note in notes {
            let count = Int(Double(rate) * note.seconds)
            for index in 0..<count {
                // Each note rises and falls smoothly, because a sudden edge sounds like a click.
                let shape = sin(.pi * Double(index) / Double(count))
                let wave = sin(2 * .pi * note.frequency * Double(index) / Double(rate))
                samples.append(Int16(wave * shape * 20_000))
            }
        }
        let size = UInt32(samples.count * 2)
        var data = Data("RIFF".utf8)
        func add(_ value: some FixedWidthInteger) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        add(size + 36)
        data.append(Data("WAVEfmt ".utf8))
        add(UInt32(16))
        add(UInt16(1))
        add(UInt16(1))
        add(UInt32(rate))
        add(UInt32(rate * 2))
        add(UInt16(2))
        add(UInt16(16))
        data.append(Data("data".utf8))
        add(size)
        for sample in samples { add(sample) }
        return data
    }
}
