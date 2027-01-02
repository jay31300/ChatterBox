import AppKit
import QuartzCore

/// The blue light around the pill. It has its own window, which never takes a click, so that the
/// area that can be clicked stays exactly what the pill shows.
@MainActor
final class HaloPanel {
    /// Room for the light to fade to nothing.
    static let spread: CGFloat = 44

    private let window: NSPanel
    private let wide = CALayer()
    private let tight = CALayer()

    init() {
        window = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.hidesOnDeactivate = false
        window.canHide = false
        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.animationBehavior = .none
        window.ignoresMouseEvents = true
        window.alphaValue = 0
        let view = NSView()
        view.wantsLayer = true
        view.setAccessibilityElement(false)
        window.contentView = view
        for (layer, radius, strength) in [(wide, CGFloat(15), Float(0.9)), (tight, 4, 0.75)] {
            layer.shadowColor = Glow.halo.cgColor
            layer.shadowRadius = radius
            layer.shadowOpacity = strength
            // Slightly low, because the light comes from underneath.
            layer.shadowOffset = CGSize(width: 0, height: -2)
            view.layer?.addSublayer(layer)
        }
    }

    /// `plate` is the visible part of the pill, in the pill window's own coordinates.
    func follow(_ pill: NSWindow, plate: CGRect, radius: CGFloat) {
        let frame = pill.frame.insetBy(dx: -Self.spread, dy: -Self.spread)
        if window.frame != frame { window.setFrame(frame, display: false) }
        let shape = CGPath(
            roundedRect: plate.offsetBy(dx: Self.spread, dy: Self.spread), cornerWidth: radius, cornerHeight: radius,
            transform: nil)
        withoutAnimation {
            wide.shadowPath = shape
            tight.shadowPath = shape
        }
    }

    /// 0 is off and 1 is as bright as it goes.
    func shine(_ brightness: CGFloat) {
        withoutAnimation { window.contentView?.layer?.opacity = Float(min(max(brightness, 0), 1)) }
    }

    func show(below pill: NSWindow) {
        window.alphaValue = 1
        if !window.isVisible { window.order(.below, relativeTo: pill.windowNumber) }
    }

    func hide() { window.alphaValue = 0 }

    func remove() { window.orderOut(nil) }

    private func withoutAnimation(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }
}
