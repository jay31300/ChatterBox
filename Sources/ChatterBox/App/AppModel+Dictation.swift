import AppKit
import ChatterBoxCore
import ChatterBoxMac
import ChatterBoxStore

// Everything between a key press and the pill.
extension AppModel {
    func followSession() {
        let controller = services.controller
        Task { for await state in await controller.pillStates() { pillChanged(to: state) } }
        Task { for await event in await controller.events() { handle(event) } }
        Task { for await signal in services.signals { handle(signal) } }
        Task { for await saved in services.store.saved { dictationSaved(saved) } }
        services.panel.onAction = { [weak self] action in self?.pillPressed(action) }
    }

    // MARK: Pill

    private func pillChanged(to state: PillState) {
        let old = pill
        let new = state.steady
        guard new != old else {
            // Secure Input can begin or end while somebody is speaking.
            if new.isRecording { refreshPill() }
            return
        }
        pill = new
        standIn = nil
        standInText = nil
        playSound(from: old, to: new)
        refreshPill(on: new == .starting ? services.context.activeScreen() : nil)
        if new.isIdle { relieveMemory() }
    }

    func refreshPill(on screen: NSScreen? = nil) {
        let context = PillMapping.Context(
            showsRestingPill: preferences.showsRestingPill,
            secureInputIsOn: pill.isRecording && SecureInput.isOn)
        let display = standIn ?? PillMapping.display(for: pill, context: context)
        guard display != shown || screen != nil else { return }
        shown = display
        services.panel.show(display, on: screen)
    }

    private func playSound(from old: PillState, to new: PillState) {
        guard preferences.playsSounds else { return }
        switch new {
        // "Starting" ends when the first real sound arrives, so this never promises too early.
        case .listening, .handsFree: if old == .starting { sounds.start() }
        case .inserted, .originalUsed: sounds.finish()
        default: break
        }
    }

    private func pillPressed(_ action: PillAction) {
        if let standIn { return standInPressed(action, standIn) }
        guard let intent = PillMapping.intent(for: action, in: pill) else { return }
        perform(intent)
    }

    private func standInPressed(_ action: PillAction, _ display: PillDisplay) {
        if action == .copy, let text = standInText { services.inserter.copyToClipboard(text) }
        standIn = nil
        standInText = nil
        refreshPill()
        if action == .messageAction, display == PillMapping.setUpNeeded { perform(.openSetUp) }
    }

    /// The menu offers the same actions, for anyone who cannot click the pill.
    func perform(_ intent: PillIntent) {
        let driver = services.driver, controller = services.controller
        switch intent {
        case .stop: Task { await driver.handle(.stopPressed) }
        case .cancel: Task { await driver.handle(.cancelPressed) }
        case .undo: controller.send(.undoCancel)
        case .dismiss:
            controller.send(.dismissCard)
            // Some messages are not the session's to dismiss, so they are hidden here as well.
            standIn = PillMapping.display(
                for: .resting, context: .init(showsRestingPill: preferences.showsRestingPill))
            refreshPill()
        case .copy(let text):
            services.inserter.copyToClipboard(text)
            controller.send(.dismissCard)
        case .openMicrophoneSettings:
            controller.send(.dismissCard)
            Permissions.open(.microphone)
        case .openHistory:
            controller.send(.dismissCard)
            openWindow(.history)
        case .openSetUp: openWindow(.setUp)
        }
    }

    // MARK: Events

    private func handle(_ event: DictationEvent) {
        switch event {
        case .recordingEndedEarly:
            Task { await services.driver.handle(.recordingEnded) }
        case .swapAvailable(let isAvailable):
            if isAvailable { offerSwap() } else { withdrawSwap() }
        case .storeFailed:
            historyFailed = true
        }
    }

    private func handle(_ signal: AppServices.Signal) {
        switch signal {
        case .hearsKeys(let hears): flow.facts.isHearingKeys = hears
        case .pressed(let key): heardKeys.insert(key)
        case .otherKey:
            services.inserter.noteKeyPress()
            if swap.keyPressed() { endSwap() }
        case .refused:
            standIn = PillMapping.setUpNeeded
            refreshPill(on: services.context.activeScreen())
        case .spent(let amount, let provider):
            Task { await recordSpend(amount, provider: provider) }
        }
    }

    private func dictationSaved(_ saved: LiveStore.Saved) {
        switch saved.outcome {
        case .inserted, .insertedUnconfirmed, .notInserted: sessionHasResult = true
        default: break
        }
        historyFailed = !saved.wasWritten
        if saved.outcome == .inserted, let app = saved.bundleID {
            var new = preferences
            new.hasPractised = true
            // Set-up ends only when text has landed in an app that is not this one.
            if app != Bundle.main.bundleIdentifier { new.hasTypedInRealApp = true }
            preferences = new
        }
        Task { await refreshHistory() }
    }

    // MARK: Swap

    func setUpHotKeys() {
        let hotKeys = HotKeys { [weak self] shortcut in
            switch shortcut {
            case .pasteLastAgain: self?.pasteLast()
            case .swapOriginal: self?.swapOriginal()
            }
        }
        self.hotKeys = hotKeys
        if !hotKeys.register(.pasteLastAgain) {
            notice = "Another app already uses Cmd+Ctrl+V. Paste last is still in the ChatterBox menu."
        }
    }

    func swapOriginal() {
        guard canSwap else { return }
        swap.swapped()
        services.controller.send(.swapOriginal)
    }

    private func offerSwap() {
        swap.offer()
        canSwap = true
        hotKeys?.register(.swapOriginal)
    }

    /// A click or a change of app. The cursor is probably somewhere else now.
    func movedAway() {
        services.inserter.forgetLastInsertion()
        if swap.movedAway() { withdrawSwap() }
    }

    /// The user has carried on typing, so the inserter must not touch what they are doing now.
    private func endSwap() {
        services.inserter.forgetLastInsertion()
        withdrawSwap()
    }

    private func withdrawSwap() {
        swap.withdraw()
        canSwap = false
        hotKeys?.unregister(.swapOriginal)
    }

    // MARK: Paste again

    func pasteLast() {
        if sessionHasResult { return services.controller.send(.pasteLast) }
        guard pill.isIdle else { return }
        Task {
            guard let text = try? await services.store.current().lastResult()?.bestText else { return }
            let inserter = services.inserter
            // With nowhere to type, the inserter would refuse and leave the text on the clipboard.
            guard let target = await inserter.currentTarget() else {
                inserter.copyToClipboard(text)
                return showCard(text)
            }
            if await inserter.insert(text, expecting: target) != .confirmed { showCard(text) }
        }
    }

    private func showCard(_ text: String) {
        standIn = .notInserted(text: text)
        standInText = text
        refreshPill(on: services.context.activeScreen())
    }
}
