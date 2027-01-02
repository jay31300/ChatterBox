import MockingJayCore
import MockingJayMac
import MockingJayStore

// Offering to remember a word the user has just corrected. Nothing is saved without a yes.
extension AppModel {
    /// Long enough to read and reach. An ignored question is not a no, so it may come back another day.
    private static let patience = Duration.seconds(15)
    private static let mostSuggestions = 3

    func followCorrections() {
        services.inserter.onFieldChange = { [corrections = services.corrections] in corrections.fieldWillChange($0) }
        services.corrections.onWords = { [weak self] in self?.corrected($0) }
    }

    func setSuggesting(_ isOn: Bool) {
        services.corrections.isOn = isOn
        if !isOn { corrected([]) }
    }

    /// Replaces anything already waiting, because the user may have gone on to finish the word.
    private func corrected(_ words: [LearnedWord]) {
        let new = storeProblem != nil ? [] : words.filter {
            !asked.contains($0) && !settings.declinedWords.contains($0.term.lowercased())
                && WordChange.adding($0, to: terms) != nil
        }
        if isAsking, suggestions.first == new.first {
            suggestions = Array(new.prefix(Self.mostSuggestions))
            return
        }
        if isAsking { standIn = nil }
        suggestions = Array(new.prefix(Self.mostSuggestions))
        prepareSuggestion()
        refreshPill()
    }

    /// Puts the next question on the pill when nothing else needs it. The caller redraws.
    func prepareSuggestion() {
        stopAsking()
        guard pill == .resting, standIn == nil, let word = suggestions.first else { return }
        standIn = WordQuestion.display(for: word)
        isAsking = true
        asking = Task {
            try? await Task.sleep(for: Self.patience)
            if !Task.isCancelled { finishAsking(word) }
        }
    }

    func stopAsking() {
        asking?.cancel()
        isAsking = false
    }

    func answerSuggestion(_ isYes: Bool) {
        guard isAsking, let word = suggestions.first else { return }
        if !isYes {
            settings.declinedWords = WordQuestion.declining(word, in: settings.declinedWords)
        } else {
            switch WordChange.adding(word, to: terms) {
            case .add(let term, let heard): changeTerms { _ = try await $0.addTerm(term, soundsLike: heard) }
            case .edit(let id, let term, let heard):
                changeTerms { try await $0.editTerm(id: id, term: term, soundsLike: heard) }
            case nil: break
            }
        }
        finishAsking(word)
    }

    private func finishAsking(_ word: LearnedWord) {
        asked.insert(word)
        suggestions.removeAll { $0 == word }
        standIn = nil
        prepareSuggestion()
        refreshPill()
    }
}
