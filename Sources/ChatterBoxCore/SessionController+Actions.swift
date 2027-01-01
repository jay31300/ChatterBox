import Foundation

// Undo, swap and paste again.
extension DictationController {
    // MARK: Undo

    func undoCancel() {
        guard let offer = undo, recording == nil, runtime.now <= offer.expires else { return }
        undo = nil
        let session = offer.session
        session.timers.forEach { $0.cancel() }
        session.timers = []
        // Limits run from now, as if the key had just been released.
        session.releasedAt = runtime.now
        session.phase = .processing
        foreground = session
        if session.target?.isSecureField == true { return refuseSecureField(session) }
        session.predecessor = lastProcess
        if session.raw == nil {
            openLanes(session)
            session.audio.forEach { session.localLane?.append($0) }
        }
        show(.working, for: session)
        startProcessing(session)
    }

    func undoTimedOut(_ id: UUID) {
        guard undo?.session.id == id else { return }
        expireUndo()
        settle()
    }

    func expireUndo() {
        guard let session = undo?.session else { return }
        undo = nil
        finish(session)
    }

    // MARK: Swap

    /// Records what was inserted, and offers the swap only if it is known to be in the field.
    func remember(_ text: String, original: String?, outcome: InsertionOutcome) {
        let hadSwap = lastResult?.swap != nil
        lastResult = LastResult(text: text)
        if outcome == .confirmed, let original, original != text {
            let expires = runtime.now + timing.swapWindow
            lastResult?.swap = (original, expires)
            emit(.swapAvailable(true))
            runtime.spawn(at: expires) { await self.swapTimedOut(expires) }
        } else if hadSwap {
            emit(.swapAvailable(false))
        }
    }

    private func swapTimedOut(_ expires: ContinuousClock.Instant) {
        if lastResult?.swap?.expires == expires { endSwap() }
    }

    private func endSwap() {
        lastResult?.swap = nil
        emit(.swapAvailable(false))
    }

    func swapOriginal() async {
        guard recording == nil, let last = lastResult, let swap = last.swap, runtime.now < swap.expires else { return }
        let inserter = dependencies.inserter
        let replaced = await runtime.result(by: runtime.now + timing.insertionLimit) {
            await inserter.replaceLastInsertion(with: swap.other)
        } ?? false
        // Forgotten while the swap was on its way.
        guard lastResult != nil else { return }
        if replaced {
            // Pressing again swaps back, within the same 30 s.
            lastResult = LastResult(text: swap.other, swap: (last.text, swap.expires))
            if runtime.now >= swap.expires { endSwap() }
        } else {
            lastResult = LastResult(text: swap.other)
            emit(.swapAvailable(false))
            showFromAction(.notInserted(text: swap.other))
        }
    }

    // MARK: Paste again

    /// Asked for by the user, so this is not an automatic second paste.
    func pasteLast() async {
        guard recording == nil, let last = lastResult else { return }
        let target = await dependencies.inserter.currentTarget()
        guard recording == nil else { return }
        if target?.isSecureField == true {
            return showFromAction(.error(message: "ChatterBox does not type into password fields."))
        }
        let outcome = await insertOnce(last.text, expecting: target ?? .unknown)
        guard lastResult != nil else { return }
        switch outcome {
        case .confirmed:
            remember(last.text, original: last.swap?.other, outcome: .confirmed)
            showFromAction(.inserted)
        case .unconfirmed, .refused:
            remember(last.text, original: nil, outcome: .unconfirmed)
            showFromAction(.notInserted(text: last.text))
        }
    }

    /// Actions belong to no dictation, so they give way to one that is using the pill.
    private func showFromAction(_ state: PillState) {
        guard foreground == nil, undo == nil else { return }
        setPill(state)
        if !state.isCard { rest(after: timing.insertedDisplay) }
    }
}
