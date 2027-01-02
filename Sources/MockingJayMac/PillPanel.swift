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
    private let halo = HaloPanel()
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
        content.onLevel = { [halo] in halo.shine(PillLayout.brightness(level: $0)) }
        content.onAction = { [weak self] action in self?.onAction?(action) }

        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    public static let defaultAccent = NSColor(srgbRed: 0.13, green: 0.45, blue: 0.95, alpha: 1)

    /// Pass the screen the user is working on when a dictation starts. Nil keeps the current one.
    public func show(_ display: PillDisplay, on screen: NSScreen? = nil) {
        if let screen { self.screen = screen }
        let previous = self.display
        self.display = display
        layOut()
        panel.alphaValue = display == .hidden ? 0 : 1
        if display != .hidden, !panel.isVisible { panel.orderFrontRegardless() }
        if display == .hidden { halo.hide() } else { halo.show(below: panel) }
        if display != previous, let words = PillLayout.announcement(for: display) { announce(words) }
    }

    /// For photographs, because GitHub's Macs have Reduce Motion switched on.
    func overrideReduceMotion(_ reduces: Bool?) { content.reducesMotion = reduces }

    /// Stops all drawing and removes the window. Call when the app quits.
    public func close() {
        show(.hidden)
        halo.remove()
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
        halo.follow(panel, plate: content.plateFrame, radius: content.plateRadius)
        halo.shine(PillLayout.brightness(for: display))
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
    /// How loud the voice is, each time the bars are drawn from it.
    var onLevel: (@MainActor (Float) -> Void)? {
        get { bars.onLevel }
        set { bars.onLevel = newValue }
    }
    /// Nil follows the Mac's own setting.
    var reducesMotion: Bool?
    var plateFrame: CGRect { plate.frame }
    var plateRadius: CGFloat { plate.layer?.cornerRadius ?? 0 }

    private let plate = NSView()
    private let bars: PillBarsView
    private let bird = NSImageView(image: BirdMark.image(size: PillLayout.birdSize, describedAs: "MockingJay"))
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
        label.textColor = Glow.ink
        label.font = .systemFont(ofSize: 12)
        label.maximumNumberOfLines = 4
        // Truncating here instead would keep it to one line, whatever room there is.
        label.lineBreakMode = .byWordWrapping
        label.cell?.truncatesLastVisibleLine = true
        label.isSelectable = false
        heading.textColor = Glow.ink
        heading.font = .systemFont(ofSize: 12, weight: .semibold)
        bird.contentTintColor = Glow.button
        bird.setAccessibilityElement(false)
        addSubview(plate)
        addSubview(bird)
        addSubview(bars)
        addSubview(heading)
        addSubview(label)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Not made from a file") }

    func show(_ display: PillDisplay, dock: PillDock) {
        let size = PillLayout.size(for: display)
        let bounds = CGRect(origin: .zero, size: size)
        let reduceMotion = reducesMotion ?? NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        buttons.forEach { $0.removeFromSuperview() }
        buttons = []
        heading.isHidden = true
        label.isHidden = true
        bars.isHidden = true
        bird.isHidden = true
        bars.motion = .still
        drawPlate(in: bounds, radius: min(size.height / 2, 19))

        let barsFrame = CGRect(
            x: ((size.width - bars.naturalWidth + PillLayout.birdSize + PillLayout.birdGap) / 2).rounded(), y: 9, width: bars.naturalWidth, height: size.height - 18)

        switch display {
        case .hidden:
            break
        case .resting:
            let handle = PillLayout.restingFrame(in: size, dock: dock)
            drawPlate(in: handle, radius: min(handle.width, handle.height) / 2, colour: Glow.handle)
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
                "Password field. MockingJay can’t dictate here.",
                buttons: [(title: "Cancel", action: .cancel)], in: bounds)
        case .message(let text, let action):
            var buttons: [(title: String, action: PillAction)] = []
            if let action { buttons.append((title: action, action: .messageAction)) }
            showSentence(text, buttons: buttons, canClose: true, in: bounds)
        }
    }

    private func drawPlate(in frame: CGRect, radius: CGFloat, colour: NSColor = Glow.plate) {
        // A solid plate stays readable over anything and needs no change for Reduce Transparency.
        plate.frame = frame
        plate.layer?.cornerRadius = radius
        plate.layer?.backgroundColor = colour.cgColor
        let needsContrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        plate.layer?.borderColor = (needsContrast ? Glow.ink : Glow.plateEdge).cgColor
    }

    private func showBars(in frame: CGRect, _ motion: PillBarsView.Motion) {
        bars.frame = frame
        bars.isHidden = false
        showBird(endingAt: frame.minX - PillLayout.birdGap)
        bars.motion = motion
    }

    private func showBird(endingAt x: CGFloat) {
        bird.frame = CGRect(x: x - PillLayout.birdSize, y: (bounds.height - PillLayout.birdSize) / 2,
                            width: PillLayout.birdSize, height: PillLayout.birdSize)
        bird.isHidden = false
    }

    private func showLine(_ text: String, in bounds: CGRect) {
        heading.stringValue = text
        heading.alignment = .center
        let width = min(heading.intrinsicContentSize.width.rounded(.up) + 4, bounds.width - 100)
        let left = ((bounds.width - width - PillLayout.birdSize - 4) / 2).rounded()
        showBird(endingAt: left + PillLayout.birdSize)
        heading.frame = CGRect(x: left + PillLayout.birdSize + 4, y: (bounds.height - 18) / 2, width: width, height: 18)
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
        let width = right - 18
        // Short sentences sit in the middle, in line with the buttons.
        let height = min(label.sizeThatFits(NSSize(width: width, height: .greatestFiniteMagnitude)).height, bounds.height - 12)
        label.frame = CGRect(x: 14, y: ((bounds.height - height) / 2).rounded(), width: width, height: height)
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
        layer?.cornerRadius = 12
        layer?.backgroundColor = Glow.halo.withAlphaComponent(0.2).cgColor
        contentTintColor = Glow.ink
        font = .systemFont(ofSize: 12, weight: .medium)
        if let symbol, let picture = NSImage(systemSymbolName: symbol, accessibilityDescription: title) {
            image = picture
            imagePosition = .imageOnly
        } else {
            attributedTitle = NSAttributedString(string: title, attributes: [
                .foregroundColor: Glow.ink, .font: NSFont.systemFont(ofSize: 12, weight: .medium),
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

    var onLevel: (@MainActor (Float) -> Void)?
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
            onLevel?(shownLevel)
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
