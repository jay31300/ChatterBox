@testable import MockingJay
import AppKit
import MockingJayCore
import MockingJayMac
@testable import MockingJayStore
import Foundation
import Synchronization
import Testing

/// From a noticed correction to the saved dictionary, with the real app model, pill and encrypted store.
@Suite(.serialized) @MainActor struct SuggestionTests {
    private final class MemorySecrets: SecretStore {
        private let values = Mutex<[SecretName: Data]>([:])
        func read(_ name: SecretName) throws -> Data? { values.withLock { $0[name] } }
        func write(_ secret: Data, for name: SecretName) throws { values.withLock { $0[name] = secret } }
        func delete(_ name: SecretName) throws { values.withLock { $0[name] = nil } }
    }

    private let word = LearnedWord(term: "MockingJay", heardAs: "monking j")
    private let other = LearnedWord(term: "Siobhan", heardAs: "shivon")

    private func makeModel() throws -> AppModel {
        _ = NSApplication.shared
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let services = try AppServices(folder: folder)
        services.store.replace(with: try HistoryStore(
            directory: folder.appending(path: "History"), secrets: MemorySecrets()))
        let model = AppModel(services: services)
        model.followCorrections()
        return model
    }

    private func settle(_ model: AppModel) async {
        await model.writing?.value
        await model.refreshTerms()
    }

    @Test func yesSavesTheWordAndFixesTheNextDictation() async throws {
        let model = try makeModel()
        model.services.corrections.onWords?([word])
        #expect(model.services.panel.display == WordQuestion.display(for: word))
        await settle(model)
        #expect(model.terms.isEmpty)

        model.answerSuggestion(true)
        await settle(model)
        #expect(model.terms.map(\.term) == ["MockingJay"])
        #expect(model.terms.first?.soundsLike == "monking j")
        #expect(!model.isAsking)
        #expect(model.services.panel.display != WordQuestion.display(for: word))
        #expect(model.services.pipeline.applyRules("I like Monking J.", context: TextContext()).contains("MockingJay"))

        model.services.corrections.onWords?([])
        model.services.corrections.onWords?([word])
        #expect(!model.isAsking)
    }

    @Test func noIsRememberedAndSavesNothing() async throws {
        let model = try makeModel()
        model.services.corrections.onWords?([word])
        model.answerSuggestion(false)
        await settle(model)
        #expect(model.terms.isEmpty)
        #expect(try await model.services.store.current().settings().declinedWords == ["mockingjay"])
        // Even for a different mishearing of the same word.
        model.services.corrections.onWords?([LearnedWord(term: "MockingJay", heardAs: "mocking jane")])
        #expect(!model.isAsking)
    }

    @Test func asksOneAtATime() throws {
        let model = try makeModel()
        model.services.corrections.onWords?([word, other])
        #expect(model.services.panel.display == WordQuestion.display(for: word))
        model.answerSuggestion(false)
        #expect(model.services.panel.display == WordQuestion.display(for: other))
    }

    @Test func waitsWhileDictating() throws {
        let model = try makeModel()
        model.pill = .working
        model.services.corrections.onWords?([word])
        #expect(!model.isAsking)
        model.pill = .resting
        model.prepareSuggestion()
        model.refreshPill()
        #expect(model.services.panel.display == WordQuestion.display(for: word))
    }

    @Test func undoingTheCorrectionTakesTheQuestionAway() throws {
        let model = try makeModel()
        model.services.corrections.onWords?([word])
        model.services.corrections.onWords?([])
        #expect(!model.isAsking)
        #expect(model.services.panel.display != WordQuestion.display(for: word))
    }

    /// The pill gives the sentence two lines, beside its two buttons.
    @Test(arguments: [
        LearnedWord(term: "MockingJay", heardAs: "monking j"), LearnedWord(term: "Wispr Flow", heardAs: "whisper flow"),
        LearnedWord(term: "Siobhan O’Shaughnessy", heardAs: "shivon o shawnessy"),
        LearnedWord(term: "Wollongong MMMMM Warrawong"),
    ])
    func theQuestionFitsThePill(word: LearnedWord) throws {
        guard case .message(let text, _) = WordQuestion.display(for: word) else { return }
        let size = (text as NSString).boundingRect(
            with: CGSize(width: 220, height: 1_000), options: [.usesLineFragmentOrigin],
            attributes: [.font: NSFont.systemFont(ofSize: 12)])
        #expect(size.height <= 34, "\(text) needs \(size.height)")
    }
}
