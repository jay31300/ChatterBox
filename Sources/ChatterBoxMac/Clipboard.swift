import AppKit
import Foundation
import Synchronization

/// Limits how much of the old clipboard is copied, because copying holds up the paste.
struct SnapshotBudget {
    var bytesLeft: Int
    let deadline: ContinuousClock.Instant

    /// A single slow or huge type is dropped and the rest are still kept.
    mutating func accepts(_ size: Int) -> Bool {
        guard size <= bytesLeft else { return false }
        bytesLeft -= size
        return true
    }

    func hasTime(at now: ContinuousClock.Instant) -> Bool { now < deadline }
}

/// A copy of what was on the clipboard, so that it can be put back.
struct ClipboardSnapshot: Sendable, Equatable {
    struct Entry: Sendable, Equatable {
        var type: String
        var data: Data
    }

    var items: [[Entry]] = []

    /// Nil when it should not or cannot be kept: macOS would ask the user first, or a whole item was too
    /// big or slow. Formats over the limits are left out, so a picture may come back in one format only.
    @MainActor
    static func capture(
        from pasteboard: NSPasteboard, limit: Int = 20_000_000, time: Duration = .milliseconds(200)
    ) -> ClipboardSnapshot? {
        if #available(macOS 15.4, *) {
            // A permission question in the middle of a paste would steal focus from the text field.
            switch pasteboard.accessBehavior {
            case .ask, .alwaysDeny: return nil
            default: break
            }
        }
        var snapshot = ClipboardSnapshot()
        var budget = SnapshotBudget(bytesLeft: limit, deadline: .now + time)
        var leftSomethingOut = false
        for item in pasteboard.pasteboardItems ?? [] {
            var entries: [Entry] = []
            // Promised files cannot be copied without creating them.
            for type in item.types where !type.rawValue.contains("promised-file") {
                // Checked before each type. One that is slow to arrive cannot be interrupted.
                guard budget.hasTime(at: .now) else {
                    leftSomethingOut = true
                    break
                }
                guard let data = item.data(forType: type) else { continue }
                guard budget.accepts(data.count) else {
                    leftSomethingOut = true
                    continue
                }
                entries.append(Entry(type: type.rawValue, data: data))
            }
            if !entries.isEmpty {
                snapshot.items.append(entries)
            } else if leftSomethingOut {
                // Putting back three of five copied files would be worse than putting back none.
                return nil
            }
        }
        return snapshot
    }

    @MainActor
    func write(to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        let restored = items.map { entries in
            let item = NSPasteboardItem()
            for entry in entries { item.setData(entry.data, forType: NSPasteboard.PasteboardType(entry.type)) }
            return item
        }
        if !restored.isEmpty { pasteboard.writeObjects(restored) }
    }
}

/// Puts dictated text on the clipboard as a promise, which tells us when an app actually reads it.
/// The old contents go back only if nothing else has been copied since.
@MainActor
final class ClipboardTransaction {
    // Agreed between clipboard managers: do not record this entry.
    static let transientType = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")
    static let sourceType = NSPasteboard.PasteboardType("org.nspasteboard.source")

    private let pasteboard: NSPasteboard
    private let text: String
    private let promise: TextPromise
    private var ownedChange: Int?

    init(pasteboard: NSPasteboard, text: String) {
        self.pasteboard = pasteboard
        self.text = text
        promise = TextPromise(text: text)
    }

    /// Nil until something reads the text. Never read it back ourselves, as that would count.
    var readAt: ContinuousClock.Instant? { promise.readAt }

    /// False as soon as the user or another app copies something.
    var ownsClipboard: Bool { ownedChange == pasteboard.changeCount }

    func publish() -> Bool {
        let item = NSPasteboardItem()
        guard item.setDataProvider(promise, forTypes: [.string]) else { return false }
        return write(item)
    }

    /// Returns false, changing nothing, if something newer is on the clipboard.
    @discardableResult
    func restore(_ snapshot: ClipboardSnapshot) -> Bool {
        guard ownsClipboard else { return false }
        snapshot.write(to: pasteboard)
        ownedChange = nil
        return true
    }

    /// Swaps the promise for real text, so that it can still be pasted by hand, even after we quit.
    func leaveText() {
        guard ownsClipboard else { return }
        Self.copy(text, to: pasteboard)
        ownedChange = nil
    }

    static func copy(_ text: String, to pasteboard: NSPasteboard) {
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        mark(item)
        // Keeps dictated text off the user's other devices.
        pasteboard.prepareForNewContents(with: .currentHostOnly)
        pasteboard.writeObjects([item])
    }

    private func write(_ item: NSPasteboardItem) -> Bool {
        Self.mark(item)
        pasteboard.prepareForNewContents(with: .currentHostOnly)
        guard pasteboard.writeObjects([item]) else { return false }
        ownedChange = pasteboard.changeCount
        return true
    }

    private static func mark(_ item: NSPasteboardItem) {
        item.setData(Data(), forType: transientType)
        item.setString(Bundle.main.bundleIdentifier ?? "chatterbox", forType: sourceType)
    }
}

/// Supplies the text when an app asks for it and remembers when that happened.
private final class TextPromise: NSObject, NSPasteboardItemDataProvider {
    private let text: String
    private let lastRead = Mutex<ContinuousClock.Instant?>(nil)

    init(text: String) {
        self.text = text
        super.init()
    }

    nonisolated var readAt: ContinuousClock.Instant? { lastRead.withLock { $0 } }

    nonisolated func pasteboard(
        _ pasteboard: NSPasteboard?, item: NSPasteboardItem,
        provideDataForType type: NSPasteboard.PasteboardType
    ) {
        item.setString(text, forType: type)
        lastRead.withLock { $0 = .now }
    }
}
