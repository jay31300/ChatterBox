import MockingJayMac
import MockingJayStore
import SwiftUI

struct GeneralSettings: View {
    private struct Microphone: Identifiable {
        var id: String
        var name: String
    }

    @Bindable var model: AppModel
    @State private var microphones: [Microphone] = []
    @State private var opensAtLogin = LaunchAtLogin.isOn
    @State private var canRestoreGlobe = GlobeKeySetting().canRestore

    var body: some View {
        Form {
            Section("Dictation key") {
                Picker("Key", selection: $model.settings.hotkey) {
                    Text("Fn (Globe)").tag(DictationHotkey.fn)
                    Text("Right Option").tag(DictationHotkey.rightOption)
                }
                Picker("How to use it", selection: $model.settings.hotkeyMode) {
                    Text("Hold while speaking").tag(HotkeyMode.hold)
                    Text("Press to start and stop").tag(HotkeyMode.toggle)
                }
                if model.settings.hotkeyMode == .hold {
                    Hint("Press the key twice quickly to keep listening with your hands free. Press it once to stop.")
                }
                globeKey
            }
            Section("Microphone") {
                Picker("Microphone", selection: $model.preferences.microphoneUID) {
                    Text("Choose automatically").tag(String?.none)
                    ForEach(choices) { Text($0.name).tag(Optional($0.id)) }
                }
                Hint("Automatic uses your Mac’s own microphone when you listen through Bluetooth headphones, which keeps their sound clear.")
            }
            Section("Pill") {
                Picker("Position", selection: $model.preferences.pillDock) {
                    Text("Bottom").tag(PillDock.bottom)
                    Text("Left").tag(PillDock.left)
                    Text("Right").tag(PillDock.right)
                }
                Toggle("Show when resting", isOn: $model.preferences.showsRestingPill)
                Toggle("Play sounds", isOn: $model.preferences.playsSounds)
            }
            Section("Starting up") {
                Toggle("Open MockingJay when you log in", isOn: $opensAtLogin)
                    .onChange(of: opensAtLogin) { _, isOn in
                        guard isOn != LaunchAtLogin.isOn else { return }
                        if !LaunchAtLogin.set(isOn) {
                            model.notice = "macOS did not accept that. Move MockingJay to Applications and try again."
                        }
                        opensAtLogin = LaunchAtLogin.isOn
                    }
                Button("Open Set-up…") { model.openWindow(.setUp) }
            }
            Section("Shortcuts") {
                LabeledContent("Paste the last dictation again", value: "Cmd+Ctrl+V")
                LabeledContent("Swap tidied and original words, just after inserting", value: "Option+Z")
                LabeledContent("Cancel while speaking", value: "Esc")
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .task {
            microphones = await model.services.microphone.availableDevices().map { Microphone(id: $0.uid, name: $0.name) }
        }
    }

    /// A chosen microphone that is unplugged stays in the list, so the picker never looks empty.
    private var choices: [Microphone] {
        guard let chosen = model.preferences.microphoneUID, !microphones.contains(where: { $0.id == chosen }) else {
            return microphones
        }
        return microphones + [Microphone(id: chosen, name: "Your chosen microphone (not connected)")]
    }

    @ViewBuilder private var globeKey: some View {
        if model.settings.hotkey == .fn, model.flow.facts.globeKey != .action(.doNothing) {
            Hint("macOS also does something when you tap Fn.")
            Button("Set Fn to Do Nothing") {
                if !GlobeKeySetting().setToDoNothing() { Permissions.open(.keyboard) }
                canRestoreGlobe = GlobeKeySetting().canRestore
                model.refreshFacts()
            }
        }
        if canRestoreGlobe {
            Button("Put My Fn Setting Back") {
                if !GlobeKeySetting().restore() { Permissions.open(.keyboard) }
                canRestoreGlobe = GlobeKeySetting().canRestore
                model.preferences.keepsGlobeKey = true
                model.refreshFacts()
            }
        }
    }
}
