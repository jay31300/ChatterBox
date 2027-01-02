import MockingJayCore
import SwiftUI

struct TidyingSettings: View {
    @Bindable var model: AppModel
    @State private var ollamaModel = ""
    @State private var ollamaAnswer: String?
    @State private var isChecking = false

    var body: some View {
        Form {
            Section("How much to tidy") {
                Picker("Tidying", selection: $model.settings.cleanupLevel) {
                    Text("None: exactly what was heard").tag(CleanupLevel.none)
                    Text("Light: remove slips, keep your words").tag(CleanupLevel.light)
                    Text("Medium: also tighten clumsy phrases").tag(CleanupLevel.medium)
                }
                .pickerStyle(.radioGroup)
                Hint("Your dictionary words are corrected at every level. Numbers, names and meaning are checked before "
                    + "anything is inserted, and your original words are used if something looks wrong.")
                if model.settings.cleanupLevel == .medium, usesLevelBlindModel {
                    Hint("Spokenly Cleanup 1 always tidies lightly, so Medium makes no difference with it.")
                }
            }
            if model.settings.cleanupLevel != .none {
                StyleSettings(preferences: $model.preferences)
                Section("On this Mac") {
                    Picker("Use", selection: $model.preferences.localCleanup) {
                        Text("Recommended model").tag(LocalCleanupChoice.automatic)
                        ForEach(installed) { Text($0.name).tag(LocalCleanupChoice.installed($0.id)) }
                        Text("Ollama, if you already run it").tag(LocalCleanupChoice.ollama)
                        Text("Simple rules only").tag(LocalCleanupChoice.rulesOnly)
                    }
                    if installed.isEmpty, model.preferences.localCleanup == .automatic {
                        Hint("No model is installed, so simple rules are used. You can download one under Models.")
                    }
                    if model.preferences.localCleanup == .ollama { ollama }
                }
                Section("In use now") {
                    Text(StatusText.cleanup(model.plan, level: model.settings.cleanupLevel))
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .onAppear { ollamaModel = model.preferences.ollamaModel }
    }

    private var installed: [ModelList.Item] {
        model.services.list.items(for: .cleanup).filter { model.modelStates[$0.id] == .installed }
    }

    /// Spokenly's own format has no room for instructions.
    private var usesLevelBlindModel: Bool {
        if case .installed(let id) = model.plan.cleanup { return id.hasPrefix("spokenly-cleanup-1") }
        return false
    }

    @ViewBuilder private var ollama: some View {
        HStack {
            TextField("Ollama model", text: $ollamaModel).onSubmit(useOllamaModel)
            Button("Use and Check", action: useOllamaModel).disabled(isChecking || trimmed.isEmpty)
        }
        Hint("Only Ollama on this Mac is used. Its cloud models are refused.")
        if let ollamaAnswer { Text(ollamaAnswer) }
    }

    private var trimmed: String { ollamaModel.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func useOllamaModel() {
        let name = trimmed
        guard !name.isEmpty else { return }
        model.preferences.ollamaModel = name
        isChecking = true
        Task {
            ollamaAnswer = switch await model.checkOllama(model: name) {
            case .ready, .cold: "Ollama has this model."
            case .unavailable(let reason) where reason.contains("not installed"): "Ollama does not have this model yet."
            case .unavailable(let reason) where reason.contains("cloud"): "This is a cloud model, so MockingJay will not use it."
            case .unavailable: "Ollama did not answer. Check that it is running."
            }
            isChecking = false
        }
    }
}
