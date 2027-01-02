import MockingJayCore
import MockingJayStore
import SwiftUI

struct DictionarySettings: View {
    @Bindable var model: AppModel
    @State private var term = ""
    @State private var soundsLike = ""
    @State private var editing: UUID?
    @FocusState private var isTermFocused: Bool

    var body: some View {
        Form {
            Section(editing == nil ? "Add a name or word" : "Change this word") {
                TextField("Write it as", text: $term, prompt: Text("Siobhan")).focused($isTermFocused).onSubmit(save)
                TextField("Often heard as", text: $soundsLike, prompt: Text("shivon, chivorn")).onSubmit(save)
                Hint("“Often heard as” is optional. Separate several with commas.")
                HStack {
                    Spacer()
                    if editing != nil { Button("Cancel", action: clear) }
                    Button(editing == nil ? "Add" : "Save", action: save).disabled(cleanTerm.isEmpty)
                }
            }
            Section("Learning") {
                Toggle("Suggest words I correct", isOn: $model.preferences.suggestsWords)
                Hint("When you fix a name just after dictating it, MockingJay asks whether to add it. To notice, it reads "
                    + "the dictated text and what is around it again on this Mac for up to two minutes. Nothing is added without your yes.")
            }
            Section("Your words") {
                if model.terms.isEmpty { Text("None yet.").foregroundStyle(.secondary) }
                ForEach(model.terms) { item in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(item.term)
                            if let heard = item.soundsLike { Text("Heard as \(heard)").font(.caption).foregroundStyle(.secondary) }
                        }
                        Spacer()
                        Button("Change") { edit(item) }.accessibilityLabel("Change \(item.term)")
                        Button("Remove") { remove(item.id) }.accessibilityLabel("Remove \(item.term)")
                    }
                }
                if model.terms.count > PersonalDictionary.modelTermLimit {
                    Hint("All of these are corrected. Only \(PersonalDictionary.modelTermLimit) are suggested to a model at a time.")
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }

    private var cleanTerm: String { term.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func save() {
        let term = cleanTerm
        let heard = soundsLike.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return }
        let phrases = heard.isEmpty ? nil : heard
        if let id = editing {
            model.changeTerms { try await $0.editTerm(id: id, term: term, soundsLike: phrases) }
        } else {
            model.changeTerms { _ = try await $0.addTerm(term, soundsLike: phrases) }
        }
        clear()
        isTermFocused = true
    }

    private func edit(_ item: DictionaryTerm) {
        editing = item.id
        term = item.term
        soundsLike = item.soundsLike ?? ""
        isTermFocused = true
    }

    private func remove(_ id: UUID) {
        if editing == id { clear() }
        model.changeTerms { try await $0.removeTerm(id: id) }
    }

    private func clear() {
        editing = nil
        term = ""
        soundsLike = ""
    }
}
