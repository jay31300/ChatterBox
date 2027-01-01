import AppKit
import QuartzCore

/// The small floating status pill. One window is made at launch and kept, faded out when hidden,
/// because showing and hiding windows is far slower than drawing in them.
@MainActor
public final class PillPanel: NSObject {
    public var onAction: (@MainActor (PillAction) -> Void)?
    public var dock: PillDock { didSet { if dock != oldValue { layOut() } } }
    public private(set) var display = PillDisplay.hidden

    private let panel: PillWindow
    private let content: PillContentView
    private var screen: NSScreen?

    /// `accent` colours the bars. Give the development build a different one.
    public init(meter: LevelMeter, dock: PillDock = .bottom, accent: NSColor = PillPanel.defaultAccent) {
        self.dock = dock
        let size = PillLayout.size(for: .hidden)
        panel = PillWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        content = PillContentView(meter: meter, accent: accent)
        super.init()

        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.canHide = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.animationBehavior = .none
        panel.alphaValue = 0
        panel.ignoresMouseEvents = true
        panel.contentView = content
        content.onAction = { [weak self] action in self?.onAction?(action) }

        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    public static let defaultAccent = NSColor(srgbRed: 0.36, green: 0.84, blue: 0.74, alpha: 1)

    /// Pass the screen the user is working on when a dictation starts. Nil keeps the current one.
    public func show(_ display: PillDisplay, on screen: NSScreen? = nil) {
        if let screen { self.screen = screen }
        let previous = self.display
        self.display = display
        layOut()
        panel.alphaValue = display == .hidden ? 0 : 1
        if display != .hidden, !panel.isVisible { panel.orderFrontRegardless() }
        if display != previous, let words = PillLayout.announcement(for: display) { announce(words) }
    }

    /// Stops all drawing and removes the window. Call when the app quits.
    public func close() {
        show(.hidden)
        panel.orderOut(nil)
    }

    private func layOut() {
        let size = PillLayout.size(for: display)
        if let visible = (screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame {
            let frame = PillLayout.frame(size: size, dock: dock, visible: visible)
            if panel.frame != frame { panel.setFrame(frame, display: false) }
        }
        let ignoresClicks = !PillLayout.takesClicks(display)
        if panel.ignoresMouseEvents != ignoresClicks { panel.ignoresMouseEvents = ignoresClicks }
        content.show(display, dock: dock)
    }

    @objc private func screensChanged() {
        if let current = screen, !NSScreen.screens.contains(current) { screen = nil }
        layOut()
    }

    private func announce(_ words: String) {
        NSAccessibility.post(
            element: NSApplication.shared, notification: .announcementRequested,
            userInfo: [.announcement: words, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }
}

/// Never takes keyboard focus, so the text field in the app behind keeps it.
private final class PillWindow: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class PillContentView: NSView {
    var onAction: (@MainActor (PillAction) -> Void)?

    private let plate = NSView()
    private let bars: PillBarsView
    private let label = NSTextField(wrappingLabelWithString: "")
    private let heading = NSTextField(labelWithString: "")
    private var buttons: [PillButton] = []

    init(meter: LevelMeter, accent: NSColor) {
        bars = PillBarsView(meter: meter, colour: accent)
        super.init(frame: NSRect(origin: .zero, size: PillLayout.size(for: .hidden)))
        wantsLayer = true
        plate.wantsLayer = true
        plate.layer?.borderWidth = 1
        plate.layer?.cornerCurve = .continuous
        label.textColor = .white
        label.font = .systemFont(ofSize: 12)
        label.maximumNumberOfLines = 4
        label.lineBreakMode = .byTruncatingTail
        label.cell?.truncatesLastVisibleLine = true
        label.isSelectable = false
        heading.textColor = .white
        heading.font = .systemFont(ofSize: 12, weight: .semibold)
        addSubview(plate)
        addSubview(bars)
        addSubview(heading)
        addSubview(label)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Not made from a file") }

    func show(_ display: PillDisplay, dock: PillDock) {
        let size = PillLayout.size(for: display)
        let bounds = CGRect(origin: .zero, size: size)
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        buttons.forEach { $0.removeFromSuperview() }
        buttons = []
        heading.isHidden = true
        label.isHidden = true
        bars.isHidden = true
        bars.motion = .still
        drawPlate(in: bounds, radius: 11)

        let barsFrame = CGRect(
            x: ((size.width - bars.naturalWidth) / 2).rounded(), y: 9, width: bars.naturalWidth, height: size.height - 18)

        switch display {
        case .hidden:
            break
        case .resting:
            let handle = PillLayout.restingFrame(in: size, dock: dock)
            drawPlate(in: handle, radius: min(handle.width, handle.height) / 2)
        case .starting:
            showBars(in: barsFrame, .still)
        case .listening:
            if reduceMotion { showLine("Listening", in: bounds) } else { showBars(in: barsFrame, .voice) }
        case .listeningWithCancel:
            addButton("Cancel recording", symbol: "xmark", .cancel, in: CGRect(x: 8, y: 7, width: 24, height: 24))
            if reduceMotion { showLine("Listening", in: bounds) } else { showBars(in: barsFrame, .voice) }
        case .handsFree(let nearlyOutOfTime):
            addButton("Cancel recording", symbol: "xmark", .cancel, in: CGRect(x: 8, y: 7, width: 24, height: 24))
            addButton("Stop and insert", symbol: "stop.fill", .stop,
                      in: CGRect(x: size.width - 32, y: 7, width: 24, height: 24))
            if nearlyOutOfTime || reduceMotion {
                showLine(nearlyOutOfTime ? "1 min left" : "Listening", in: bounds)
            } else {
                showBars(in: barsFrame, .voice)
            }
        case .working:
            if reduceMotion { showLine("Working", in: bounds) } else { showBars(in: barsFrame, .working) }
        case .originalUsed:
            showLine("Original", in: bounds)
        case .notInserted(let text):
            heading.stringValue = "Not inserted. Press Cmd+V to paste it."
            heading.frame = CGRect(x: 14, y: size.height - 30, width: size.width - 28, height: 18)
            heading.alignment = .left
            heading.isHidden = false
            label.stringValue = text
            label.frame = CGRect(x: 14, y: 42, width: size.width - 28, height: size.height - 76)
            label.isHidden = false
            addButton("Copy", symbol: nil, .copy, in: CGRect(x: size.width - 146, y: 8, width: 62, height: 26))
            addButton("Close", symbol: nil, .dismiss, in: CGRect(x: size.width - 76, y: 8, width: 62, height: 26))
        case .noSound(let microphone):
            // No Close button: the microphone is on, so the pill must stay until it is off.
            showSentence(
                "I can’t hear you. Using \(microphone).",
                buttons: [(title: "Stop", action: .stop), (title: "Cancel", action: .cancel)], in: bounds)
        case .passwordField:
            showSentence(
                "Password field. ChatterBox can’t dictate here.",
                buttons: [(title: "Cancel", action: .cancel)], in: bounds)
        case .message(let text, let action):
            var buttons: [(title: String, action: PillAction)] = []
            if let action { buttons.append((title: action, action: .messageAction)) }
            showSentence(text, buttons: buttons, canClose: true, in: bounds)
        }
    }

    private func drawPlate(in frame: CGRect, radius: CGFloat) {
        // A solid plate stays readable over anything and needs no change for Reduce Transparency.
        plate.frame = frame
        plate.layer?.cornerRadius = radius
        plate.layer?.backgroundColor = NSColor(srgbRed: 0.09, green: 0.12, blue: 0.17, alpha: 0.97).cgColor
        plate.layer?.borderColor = NSColor(white: 1, alpha: 0.22).cgColor
    }

    private func showBars(in frame: CGRect, _ motion: PillBarsView.Motion) {
        bars.frame = frame
        bars.isHidden = false
        bars.motion = motion
    }

    private func showLine(_ text: String, in bounds: CGRect) {
        heading.stringValue = text
        heading.alignment = .center
        heading.frame = CGRect(x: 32, y: (bounds.height - 18) / 2, width: bounds.width - 64, height: 18)
        heading.isHidden = false
    }

    private func showSentence(
        _ text: String, buttons: [(title: String, action: PillAction)], canClose: Bool = false, in bounds: CGRect
    ) {
        var right = bounds.width - 10
        if canClose {
            addButton("Close", symbol: "xmark", .dismiss, in: CGRect(x: right - 24, y: 11, width: 24, height: 24))
            right -= 30
        }
        for button in buttons.reversed() {
            let width: CGFloat = buttons.count > 1 ? 64 : 92
            addButton(button.title, symbol: nil, button.action,
                      in: CGRect(x: right - width, y: 10, width: width, height: 26))
            right -= width + 6
        }
        label.stringValue = text
        label.frame = CGRect(x: 14, y: 6, width: right - 18, height: bounds.height - 12)
        label.isHidden = false
    }

    private func addButton(_ title: String, symbol: String?, _ action: PillAction, in frame: CGRect) {
        let button = PillButton(title: title, symbol: symbol) { [weak self] in self?.onAction?(action) }
        button.frame = frame
        addSubview(button)
        buttons.append(button)
    }
}

private final class PillButton: NSButton {
    private let onPress: @MainActor () -> Void

    init(title: String, symbol: String?, onPress: @escaping @MainActor () -> Void) {
        self.onPress = onPress
        super.init(frame: .zero)
        isBordered = false
        wantsLayer = true
        layer?.cornerRadius = 7
        layer?.backgroundColor = NSColor(white: 1, alpha: 0.14).cgColor
        contentTintColor = .white
        font = .systemFont(ofSize: 12, weight: .medium)
        if let symbol, let picture = NSImage(systemSymbolName: symbol, accessibilityDescription: title) {
            image = picture
            imagePosition = .imageOnly
        } else {
            attributedTitle = NSAttributedString(string: title, attributes: [
                .foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            ])
        }
        toolTip = title
        setAccessibilityLabel(title)
        target = self
        self.action = #selector(pressed)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Not made from a file") }

    // The pill's app is never in front, so the first click has to count.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    @objc private func pressed() { onPress() }
}

/// Draws the bars as plain layers, updated by the display and stopped completely when idle.
private final class PillBarsView: NSView {
    enum Motion { case still, voice, working }

    var motion = Motion.still { didSet { if motion != oldValue { motionChanged() } } }
    let naturalWidth = CGFloat(PillLayout.barCount) * (PillLayout.barWidth + PillLayout.barGap) - PillLayout.barGap

    private let meter: LevelMeter
    private var barLayers: [CALayer] = []
    private var link: CADisplayLink?
    private var startedAt: CFTimeInterval = 0
    private var shownLevel: Float = 0

    init(meter: LevelMeter, colour: NSColor) {
        self.meter = meter
        super.init(frame: .zero)
        wantsLayer = true
        for _ in 0..<PillLayout.barCount {
            let bar = CALayer()
            bar.backgroundColor = colour.cgColor
            bar.cornerRadius = PillLayout.barWidth / 2
            layer?.addSublayer(bar)
            barLayers.append(bar)
        }
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Not made from a file") }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        draw(heights: [CGFloat](repeating: PillLayout.barWidth, count: PillLayout.barCount))
    }

    private func motionChanged() {
        link?.invalidate()
        link = nil
        shownLevel = 0
        draw(heights: [CGFloat](repeating: PillLayout.barWidth, count: PillLayout.barCount))
        guard motion != .still else { return }
        startedAt = CACurrentMediaTime()
        // The link keeps this view alive until it is invalidated above.
        let link = displayLink(target: self, selector: #selector(step))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func step(_ link: CADisplayLink) {
        let time = CACurrentMediaTime() - startedAt
        switch motion {
        case .still:
            break
        case .voice:
            shownLevel = PillLayout.smooth(shownLevel, towards: meter.level)
            draw(heights: PillLayout.barHeights(level: shownLevel, time: time, maximum: bounds.height))
        case .working:
            draw(heights: PillLayout.workingHeights(time: time, maximum: bounds.height))
        }
    }

    private func draw(heights: [CGFloat]) {
        CATransaction.begin()
        // Without this every change would start its own short animation.
        CATransaction.setDisableActions(true)
        for (index, bar) in barLayers.enumerated() where index < heights.count {
            bar.frame = CGRect(
                x: CGFloat(index) * (PillLayout.barWidth + PillLayout.barGap), y: 0,
                width: PillLayout.barWidth, height: heights[index])
        }
        CATransaction.commit()
    }
}
