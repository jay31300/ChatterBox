import MockingJayCloud
import MockingJayStore
import SwiftUI

struct CloudSettings: View {
    @Bindable var model: AppModel

    private var isPrivate: Bool { model.settings.nothingLeavesThisMac }

    var body: some View {
        Form {
            Section {
                Toggle("Nothing leaves this Mac", isOn: $model.settings.nothingLeavesThisMac)
                Hint(isPrivate ? "All cloud models are off, whatever is set below."
                    : "The cloud models you switch on below may be used.")
            }
            Section("Speech") {
                Toggle("Use Deepgram for speech", isOn: $model.settings.cloudSpeechEnabled)
                    .disabled(isPrivate || !model.savedKeys.contains(.deepgram))
                Hint("Sends your voice to Deepgram in Sydney, with up to 100 of your dictionary words every time, and asks it not to keep them. "
                    + "This Mac takes over if it is slow.")
                KeyField(model: model, service: .deepgram, name: "Deepgram")
            }
            Section("Tidying up") {
                Toggle("Use a cloud model for tidying", isOn: $model.settings.cloudCleanupEnabled)
                    .disabled(isPrivate || !hasCleanupKey)
                Hint("Sends the words, never your voice, to a company in the United States. Only dictionary words that sound like something you said go with them, and never more than 100.")
                Picker("Try first", selection: $model.preferences.cloudCleanupHost) {
                    ForEach(CloudCleanupHost.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .disabled(isPrivate || !hasCleanupKey)
                KeyField(model: model, service: .cerebras, name: "Cerebras")
                Hint("How long Cerebras keeps text has not been confirmed. Check before sending anything sensitive.")
                KeyField(model: model, service: .groq, name: "Groq")
                Hint("Switch on Zero Data Retention in your Groq account, or it may keep text for up to 30 days.")
            }
            Section("Spending this month") {
                LabeledContent("Estimate", value: model.spend?.totalAUD.formatted(.currency(code: "AUD")) ?? "Not known")
                if let words = StatusText.spending(model.spend, settings: model.settings) { Text(words) }
                Hint("MockingJay warns you at A$\(Int(SpendStatus.warnAtAUD)) and goes back to this Mac at "
                    + "A$\(Int(SpendStatus.stopAtAUD)). This is an estimate, so set a limit with each company too.")
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }

    private var hasCleanupKey: Bool { model.savedKeys.contains(.cerebras) || model.savedKeys.contains(.groq) }
}

/// A saved key is never shown again, only replaced or removed.
private struct KeyField: View {
    let model: AppModel
    let service: KeyService
    let name: String
    @State private var key = ""

    var body: some View {
        if model.savedKeys.contains(service) {
            LabeledContent("\(name) key") {
                HStack {
                    Label("Saved in Keychain", systemImage: "checkmark.circle")
                    Button("Remove") { model.saveKey("", for: service) }.accessibilityLabel("Remove \(name) key")
                }
            }
        } else {
            HStack {
                SecureField("\(name) key", text: $key).onSubmit(save)
                Button("Save", action: save).disabled(key.isEmpty).accessibilityLabel("Save \(name) key")
            }
        }
    }

    private func save() {
        model.saveKey(key, for: service)
        key = ""
    }
}
