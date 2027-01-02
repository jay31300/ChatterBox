import AppKit
import MockingJayCore
import MockingJayMac
import MockingJayStore
import Observation

/// The menu bar item. The menu is built when it opens, so it always tells the truth.
@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private let model: AppModel
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    init(model: AppModel) {
        self.model = model
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        follow()
    }

    /// Redraws the symbol now and after every change to anything it used.
    private func follow() {
        withObservationTracking {
            showSymbol()
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in self?.follow() }
        }
    }

    private func showSymbol() {
        // The bird while all is well, and a symbol when there is something to notice.
        let symbol: String? = switch model.condition {
        case .listening: "waveform.circle.fill"
        case .working: "ellipsis.circle"
        case .paused: "pause.circle"
        case .starting, .ready, .preparingSpeech: nil
        case .needs, .limitedControl, .notHearingKeys, .historyUnavailable, .speechFailed: "exclamationmark.circle"
        }
        let words = "MockingJay: \(model.statusSentence)"
        item.button?.image = symbol.map { NSImage(systemSymbolName: $0, accessibilityDescription: words) }
            ?? BirdMark.image(describedAs: words)
        item.button?.toolTip = words
        item.button?.setAccessibilityLabel(words)
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        model.refreshFacts()
        menu.removeAllItems()
        addStatus(to: menu)
        addDictationActions(to: menu)
        menu.addItem(.separator())
        addHistory(to: menu)
        menu.addItem(.separator())
        menu.addItem(ActionItem("Settings…", key: ",") { [model] in model.openWindow(.settings) })
        addUpdate(to: menu)
        menu.addItem(ActionItem("Quit MockingJay", key: "q") { NSApp.terminate(nil) })
    }

    private func addStatus(to menu: NSMenu) {
        menu.addItem(line(model.statusSentence, isHeading: true))
        if model.condition == .historyUnavailable {
            menu.addItem(ActionItem("Fix This…") { [model] in
                Task {
                    if model.storeProblem == nil { await model.openHistory() }
                    await Alerts.offerStoreRepair(model)
                }
            })
        } else if model.condition.needsAttention {
            menu.addItem(ActionItem("Fix This…") { [model] in model.openWindow(.setUp) })
        } else if !model.flow.isComplete {
            menu.addItem(ActionItem("Finish Setting Up…") { [model] in model.openWindow(.setUp) })
        }
        if !model.unfinished.isEmpty {
            menu.addItem(ActionItem("Recover Unfinished Dictation…") { [model] in model.openWindow(.recovery) })
        }
        menu.addItem(.separator())
        menu.addItem(line(StatusText.speech(model.plan)))
        menu.addItem(line(StatusText.cleanup(model.plan, level: model.settings.cleanupLevel)))
        menu.addItem(line(StatusText.privacy(model.settings, plan: model.plan)))
        if model.speechLoading.readiness == .failed {
            menu.addItem(line("The speech model could not be loaded"))
            menu.addItem(ActionItem("Try Loading It Again") { [model] in model.loadLocalModels() })
        }
        if let words = StatusText.spending(model.spend, settings: model.settings) { menu.addItem(line(words)) }
        menu.addItem(.separator())
    }

    private func addDictationActions(to menu: NSMenu) {
        if model.isAsking, let word = model.suggestions.first {
            menu.addItem(ActionItem("Add “\(word.term)” to Dictionary") { [model] in model.answerSuggestion(true) })
            menu.addItem(ActionItem("Don’t Add “\(word.term)”") { [model] in model.answerSuggestion(false) })
        }
        for (title, intent) in pillActions {
            menu.addItem(ActionItem(title) { [model] in model.perform(intent) })
        }
        menu.addItem(ActionItem(model.isPaused ? "Resume Dictation" : "Pause Dictation") { [model] in
            model.setPaused(!model.isPaused)
        })
        let paste = ActionItem("Paste Last Again", key: "v", modifiers: [.command, .control]) { [model] in
            model.pasteLast()
        }
        paste.isEnabled = !model.recent.isEmpty || model.sessionHasResult
        menu.addItem(paste)
        if model.canSwap {
            menu.addItem(ActionItem("Swap Original and Tidied Words", key: "z", modifiers: [.option]) { [model] in
                model.swapOriginal()
            })
        }
    }

    /// Everything the pill offers right now, for people who cannot click it.
    private var pillActions: [(String, PillIntent)] {
        switch model.pill {
        case .starting, .listening, .handsFree, .noSound: [("Stop and Insert", .stop), ("Cancel Recording", .cancel)]
        case .cancelled: [("Undo Cancel", .undo)]
        case .notInserted(let text): [("Copy Text That Was Not Inserted", .copy(text)), ("Close Message", .dismiss)]
        case .error(let message): [("Close Message: \(message)", .dismiss)]
        case .resting, .working, .inserted, .originalUsed: []
        }
    }

    private func addHistory(to menu: NSMenu) {
        let recent = NSMenu()
        recent.autoenablesItems = false
        for record in model.recent.prefix(8) {
            guard let text = record.bestText else { continue }
            let title = Self.short(text)
            let copy = ActionItem(title) { [model] in model.services.inserter.copyToClipboard(text) }
            copy.setAccessibilityLabel("Copy \(title)")
            recent.addItem(copy)
        }
        let holder = NSMenuItem(title: "Copy a Recent Dictation", action: nil, keyEquivalent: "")
        holder.submenu = recent
        holder.isEnabled = recent.numberOfItems > 0
        menu.addItem(holder)
        menu.addItem(ActionItem("History…", key: "y") { [model] in model.openWindow(.history) })
    }

    private func addUpdate(to menu: NSMenu) {
        guard let updater = model.updater else { return }
        if let progress = updater.progress {
            menu.addItem(line(progress))
        } else {
            menu.addItem(ActionItem("Update MockingJay") { updater.start() })
        }
        if let built = Updater.builtAt { menu.addItem(line("This version was built \(built)")) }
    }

    private func line(_ text: String, isHeading: Bool = false) -> NSMenuItem {
        let item = NSMenuItem(title: text, action: nil, keyEquivalent: "")
        item.isEnabled = false
        if isHeading {
            item.attributedTitle = NSAttributedString(string: text, attributes: [
                .font: NSFont.systemFont(ofSize: NSFont.systemFontSize, weight: .semibold),
                .foregroundColor: NSColor.labelColor,
            ])
        }
        return item
    }

    private static func short(_ text: String) -> String {
        let line = text.split(whereSeparator: \.isNewline).joined(separator: " ")
        return line.count <= 48 ? line : line.prefix(47).trimmingCharacters(in: .whitespaces) + "…"
    }
}

/// A menu item that runs a closure.
final class ActionItem: NSMenuItem {
    private let run: @MainActor () -> Void

    init(_ title: String, key: String = "", modifiers: NSEvent.ModifierFlags = .command,
         run: @escaping @MainActor () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(ActionItem.pressed), keyEquivalent: key)
        keyEquivalentModifierMask = modifiers
        target = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("Not made from a file") }

    @objc @MainActor private func pressed() { run() }
}
