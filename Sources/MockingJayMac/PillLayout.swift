import Foundation

/// What the pill shows. The app maps the session controller's state to one of these.
public enum PillDisplay: Sendable, Equatable {
    case hidden
    case resting
    /// Key pressed, no sound received yet. The bars stay flat.
    case starting
    case listening
    /// With cancel and stop buttons. `nearlyOutOfTime` is the 19 minute warning.
    case handsFree(nearlyOutOfTime: Bool)
    case working
    /// Clean-up was not used, so this is the original wording.
    case originalUsed
    case notInserted(text: String)
    case noSound(microphone: String)
    /// Recording as usual, with a Cancel button because Esc cannot be seen while Secure Input is on.
    case listeningWithCancel
    /// A password field has the focus, so nothing can be dictated into it.
    case passwordField
    /// One plain sentence and at most one button. For use only when nothing is being recorded, as it
    /// can be closed.
    case message(String, action: String?)
}

public enum PillAction: Sendable, Equatable {
    case cancel, stop, copy, dismiss, messageAction
}

public enum PillDock: String, Sendable, Codable, CaseIterable {
    case bottom, left, right
}

/// The sums behind the pill, kept apart from drawing so that they can be tested.
enum PillLayout {
    static let margin: CGFloat = 12
    static let barCount = 7
    static let barWidth: CGFloat = 4
    static let barGap: CGFloat = 4
    /// The bird stands beside the bars, so that the pill is plainly MockingJay's.
    static let birdSize: CGFloat = 26
    static let birdGap: CGFloat = 8
    static let restingHandle = CGSize(width: 32, height: 5)

    /// Fixed for each kind of display, so the window hardly ever has to move. Moving it is slow.
    static func size(for display: PillDisplay) -> CGSize {
        switch display {
        case .hidden, .resting, .starting, .listening, .listeningWithCancel, .handsFree, .working,
             .originalUsed:
            CGSize(width: 168, height: 38)
        case .noSound, .passwordField, .message:
            CGSize(width: 380, height: 46)
        case .notInserted:
            CGSize(width: 380, height: 132)
        }
    }

    /// Clicks must fall through to the app behind unless there is something to click.
    static func takesClicks(_ display: PillDisplay) -> Bool {
        switch display {
        case .listeningWithCancel, .handsFree, .notInserted, .noSound, .passwordField, .message: true
        case .hidden, .resting, .starting, .listening, .working, .originalUsed: false
        }
    }

    /// `visible` is the part of the screen not covered by the menu bar or Dock.
    static func frame(size: CGSize, dock: PillDock, visible: CGRect) -> CGRect {
        let x = switch dock {
        case .bottom: visible.midX - size.width / 2
        case .left: visible.minX + margin
        case .right: visible.maxX - size.width - margin
        }
        let y = dock == .bottom ? visible.minY + margin : visible.midY - size.height / 2
        return CGRect(origin: CGPoint(x: x.rounded(), y: y.rounded()), size: size)
    }

    /// The thin resting mark sits against the edge the pill is docked to.
    static func restingFrame(in size: CGSize, dock: PillDock) -> CGRect {
        let handle = restingHandle
        switch dock {
        case .bottom:
            return CGRect(x: (size.width - handle.width) / 2, y: 0, width: handle.width, height: handle.height)
        case .left:
            return CGRect(x: 0, y: (size.height - handle.width) / 2, width: handle.height, height: handle.width)
        case .right:
            return CGRect(x: size.width - handle.height, y: (size.height - handle.width) / 2,
                          width: handle.height, height: handle.width)
        }
    }

    /// Bars stand on a shared floor and lean to the left, like a voice trailing off. `time` adds a
    /// little life while there is sound and nothing in silence.
    static func barHeights(level: Float, time: Double, maximum: CGFloat) -> [CGFloat] {
        let weights: [Double] = [0.7, 1, 0.85, 0.95, 0.6, 0.45, 0.3]
        let loudness = Double(min(max(level, 0), 1))
        return weights.enumerated().map { index, weight in
            let sway = 0.8 + 0.2 * sin(time * 9 + Double(index) * 1.9)
            return barWidth + (maximum - barWidth) * CGFloat(loudness * weight * sway)
        }
    }

    /// One low bump travelling across the bars, for "working".
    static func workingHeights(time: Double, maximum: CGFloat) -> [CGFloat] {
        (0..<barCount).map { index in
            let position = (time * 5).truncatingRemainder(dividingBy: Double(barCount) + 3) - 1.5
            let nearness = max(0, 1 - abs(Double(index) - position) / 1.5)
            return barWidth + (maximum - barWidth) * 0.4 * CGFloat(nearness)
        }
    }

    /// Rises quickly and falls slowly, which looks steadier than the raw level.
    static func smooth(_ shown: Float, towards level: Float) -> Float {
        shown + (level - shown) * (level > shown ? 0.5 : 0.14)
    }

    /// How bright the light around the pill starts. Without bars, as under Reduce Motion, it stays there.
    static func brightness(for display: PillDisplay) -> CGFloat {
        switch display {
        case .hidden: 0
        case .resting: 0.35
        case .starting, .working, .originalUsed: 0.5
        case .listening, .listeningWithCancel, .handsFree: 0.75
        case .notInserted, .noSound, .passwordField, .message: 0.65
        }
    }

    /// The light swells with the voice, and never goes out while the microphone is on.
    static func brightness(level: Float) -> CGFloat {
        0.45 + 0.55 * CGFloat(min(max(level, 0), 1))
    }

    /// What VoiceOver says. Nil for states that need no comment.
    static func announcement(for display: PillDisplay) -> String? {
        switch display {
        case .hidden, .resting, .starting, .working: nil
        case .listening: "Listening"
        case .listeningWithCancel: "Listening. Cancel is in the MockingJay menu"
        case .passwordField: "This is a password field, so MockingJay can’t dictate here"
        case .handsFree(let nearlyOutOfTime):
            nearlyOutOfTime ? "Recording stops in one minute" : "Hands-free recording. Press the key again to stop"
        case .originalUsed: "Inserted with the original wording"
        case .notInserted: "Not inserted. The text is on the clipboard"
        case .noSound(let microphone): "I can’t hear you. Still recording with \(microphone)"
        case .message(let text, let action): action.map { "\(text). \($0) is available" } ?? text
        }
    }
}
