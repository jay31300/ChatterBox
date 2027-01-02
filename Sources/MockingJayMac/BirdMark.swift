import AppKit

/// The plain MockingJay bird, for the menu bar and other small places. The app icon has the detailed one.
public enum BirdMark {
    /// Written by `design/make-icon.py`, in a 100 point square measured from the top left.
    static let outline = """
        M 11.8 97.2 C 11.8 97 12.4 96 14.3 93.6 C 21.2 84.9 25.3 77.7 25.4 74.1 C 25.4 73.1 25.3 73.1 23.8 73.5 C 18.7
        74.9 13.6 78.3 7.1 84.6 C 5.6 86.1 4.3 87.2 4.2 87.2 C 3.2 87.2 5.5 84.4 9.7 80.1 C 13.7 76.1 17.3 73.1 25.9
        66.1 C 32 61.3 33.3 59.7 31.5 59.8 C 30.6 59.8 30.1 59.6 29.6 59.2 C 29.4 59 29.1 58.9 28.5 58.8 C 26.9 58.7
        26.6 58.5 25.6 57.3 C 25.5 57.2 25.4 57.1 25.2 57.1 C 24.1 57.1 22.5 56.1 22.5 55.4 C 22.5 54.9 22.5 54.9 21.6
        54.7 C 19.6 54.4 17.7 52.7 18.3 51.9 C 18.6 51.5 18.5 51.4 17.8 51.1 C 15.3 50.2 13.5 48.1 14.4 47.4 C 14.9 47.1
        14.8 46.9 13.9 46.6 C 11.1 45.3 7.9 40.9 9.9 40.9 C 10.2 40.9 9.9 40.3 9.3 39.8 C 7.9 38.7 6.5 36.7 5.9 34.9 C
        5.4 33.6 5.6 33.2 6.6 33.3 C 7.2 33.3 7.2 33.2 6.4 32.2 C 5.1 30.7 3.9 27.9 3.8 26 C 3.7 24.7 3.8 24.6 5 24.9 C
        5.4 25.1 5.3 24.8 4.8 23.6 C 4.2 22.1 3.9 20.8 3.8 19.2 C 3.7 17.1 4 16.7 5.2 17.9 C 6.2 18.9 6.3 18.7 5.8 16.7
        C 4.8 13.1 5.5 8.5 6.7 10.2 C 6.9 10.4 7.2 10.9 7.5 11.2 C 8.1 12 8.4 12.1 8.3 11.4 C 7.6 6.8 9.3 -0 10.4 3.1 C
        14.2 13.5 21.6 23.4 33.2 33.9 C 37.5 37.8 37.8 38.2 39.4 41.2 C 41.3 45.2 43.9 47.5 46.3 47.7 C 47.3 47.8 47.7
        47.6 49.6 46.1 C 53.6 42.8 57.1 41.9 60.8 43.1 C 60.8 43.1 61.9 43.4 61.9 43.4 C 61.9 43.4 63.2 43.1 63.2 43.1 C
        65.9 42.4 66.2 42.3 66.5 42.5 C 66.8 42.8 66.5 43 64.9 44.1 C 63 45.2 62.4 45.8 61.5 47.1 C 61.1 47.8 60.4 48.9
        60 49.6 C 59.5 50.2 58.6 51.6 57.8 52.5 C 55.7 55.2 55.3 56.2 56 57.7 C 56.9 59.6 58.5 61 61.9 63 C 64.2 64.4
        64.6 64.7 68.6 69.5 C 77.6 80 88 89.1 94.4 91.8 C 96.8 92.8 96.7 93.3 94.1 93.9 C 90.4 94.6 86 94.3 82.9 93.1 C
        81 92.3 80.8 92.5 82.1 93.9 C 83.4 95.3 83.3 95.8 81.9 95.8 C 79.2 95.8 76.5 94.8 74.2 93 C 73.1 92.2 72.9 92.5
        73.7 93.8 C 75.3 96.4 70.3 95 67.4 92.1 C 66.4 91.1 66.1 91.1 66.4 92.1 C 67.3 94.7 62.9 92.7 60.5 89.5 C 59.7
        88.4 59.6 88.4 59.7 89.5 C 59.8 90.8 59.5 91 58.3 90.4 C 56.6 89.5 55.3 88.3 54.4 86.6 C 53.9 85.6 53.7 85.5
        53.5 86.3 C 53.2 88.4 50.3 86.2 49.2 83.2 C 48.9 82.3 48.8 82.2 48.4 82.8 C 47.6 84.2 45.2 81.6 45.2 79.4 C 45.2
        78.8 45 78.7 44.5 79.1 C 43.7 79.8 42.7 78.9 42.4 77.1 C 42.3 76 42.3 76 41.9 76 C 41.2 76 40.5 74.9 40.5 73.7 C
        40.5 73.4 40.4 73.3 40.1 73.1 C 39.5 72.8 39.3 72.3 39.1 71.2 C 39 70.4 39 70.1 38.8 70 C 38.2 69.6 38.1 68.7
        38.3 67.2 C 38.4 66.5 38.4 66.5 38.1 66.5 C 36.7 66.5 33.5 70.4 25.1 82 C 18.1 91.6 11.8 98.9 11.8 97.2 Z
        """

    public static func path(in rect: CGRect) -> CGPath {
        let scale = min(rect.width, rect.height) / 100
        let origin = CGPoint(x: rect.midX - 50 * scale, y: rect.midY - 50 * scale)
        let path = CGMutablePath()
        var numbers: [CGFloat] = []
        var isStart = false
        func point(_ index: Int) -> CGPoint {
            CGPoint(x: origin.x + numbers[index] * scale, y: origin.y + numbers[index + 1] * scale)
        }
        for word in outline.split(whereSeparator: \.isWhitespace) {
            if let number = Double(word) {
                numbers.append(CGFloat(number))
            } else if word == "Z" {
                path.closeSubpath()
            }
            // A letter only says what follows. Two numbers after M are a start, six after C a curve.
            if word == "M" || word == "C" {
                numbers = []
                isStart = word == "M"
            } else if isStart, numbers.count == 2 {
                path.move(to: point(0))
                numbers = []
            } else if !isStart, numbers.count == 6 {
                path.addCurve(to: point(4), control1: point(0), control2: point(2))
                numbers = []
            }
        }
        return path
    }

    /// A template, so macOS colours it to suit the menu bar or wherever else it is.
    public static func image(size: CGFloat = 20, describedAs words: String) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.addPath(path(in: rect))
            context.fillPath()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = words
        return image
    }
}
