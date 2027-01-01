import CoreGraphics
import Foundation

/// A thread with its own run loop, so slow work elsewhere can never hold up a key press.
final class RunLoopThread: @unchecked Sendable {
    // Written once by the new thread before `init` returns, then only read.
    private var loop: CFRunLoop?

    init(name: String) {
        let ready = DispatchSemaphore(value: 0)
        let thread = Thread { [self] in
            loop = CFRunLoopGetCurrent()
            // A run loop with nothing attached returns at once. This port keeps it waiting.
            RunLoop.current.add(NSMachPort(), forMode: .common)
            ready.signal()
            CFRunLoopRun()
        }
        thread.name = name
        thread.qualityOfService = .userInteractive
        thread.start()
        ready.wait()
    }

    func perform(_ work: @escaping @Sendable () -> Void) {
        guard let loop else { return }
        CFRunLoopPerformBlock(loop, CFRunLoopMode.commonModes.rawValue, work)
        CFRunLoopWakeUp(loop)
    }

    /// Must not be called from the thread itself.
    func performAndWait(_ work: @escaping @Sendable () -> Void) {
        let done = DispatchSemaphore(value: 0)
        perform {
            work()
            done.signal()
        }
        // Bounded, so that quitting can never hang on this thread.
        _ = done.wait(timeout: .now() + 1)
    }

    /// Ends the thread after any work already queued.
    func finish() {
        perform { CFRunLoopStop(CFRunLoopGetCurrent()) }
    }
}

/// One Core Graphics event tap. Create and use it on a `RunLoopThread`.
final class EventTap: @unchecked Sendable {
    /// Returns true to swallow the event. Only an active tap can do so.
    typealias Handler = (CGEventType, CGEvent) -> Bool

    fileprivate final class Box {
        let handler: Handler
        init(_ handler: @escaping Handler) { self.handler = handler }
    }

    private let port: CFMachPort
    private let source: CFRunLoopSource
    private let box: Box

    /// Fails when macOS refuses the tap. Success does not prove that events will arrive.
    init?(options: CGEventTapOptions, types: [CGEventType], handler: @escaping Handler) {
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << CGEventMask($1.rawValue)) }
        let box = Box(handler)
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            // An active tap goes first, so that a swallowed Esc never reaches the listener.
            place: options == .defaultTap ? .headInsertEventTap : .tailAppendEventTap,
            options: options,
            eventsOfInterest: mask,
            callback: eventTapCallback,
            userInfo: Unmanaged.passUnretained(box).toOpaque()
        ) else { return nil }
        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0) else {
            CFMachPortInvalidate(port)
            return nil
        }
        self.port = port
        self.source = source
        self.box = box
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
    }

    var isEnabled: Bool { CGEvent.tapIsEnabled(tap: port) }

    func enable() { CGEvent.tapEnable(tap: port, enable: true) }

    /// Call on the owning thread. Afterwards the callback can no longer run.
    func remove() {
        CGEvent.tapEnable(tap: port, enable: false)
        CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        CFMachPortInvalidate(port)
    }
}

private func eventTapCallback(
    proxy: CGEventTapProxy, type: CGEventType, event: CGEvent, info: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let info else { return Unmanaged.passUnretained(event) }
    let box = Unmanaged<EventTap.Box>.fromOpaque(info).takeUnretainedValue()
    return box.handler(type, event) ? nil : Unmanaged.passUnretained(event)
}
