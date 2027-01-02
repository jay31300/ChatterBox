import MockingJayMac
import MockingJayStore
import SwiftUI

struct PrivacySettings: View {
    @Bindable var model: AppModel
    @State private var isConfirmingDelete = false

    var body: some View {
        Form {
            Section {
                Toggle("Nothing leaves this Mac", isOn: $model.settings.nothingLeavesThisMac)
                Text(StatusText.privacy(model.settings, plan: model.plan))
                Hint("While this is on, every cloud model is off and MockingJay contacts nothing by itself. "
                    + "The only exception is a model download that you start with its button.")
            }
            Section("Keeping things") {
                Picker("Keep recordings", selection: $model.settings.audioDays) {
                    Text("Never").tag(0)
                    Text("For 1 day").tag(1)
                    Text("For 7 days").tag(7)
                    Text("For 14 days").tag(14)
                    Text("For 30 days").tag(30)
                    Text("For 90 days").tag(90)
                }
                Picker("Keep text", selection: $model.settings.textRetentionDays) {
                    Text("Until I delete it").tag(Int?.none)
                    Text("For 7 days").tag(Int?.some(7))
                    Text("For 30 days").tag(Int?.some(30))
                    Text("For 90 days").tag(Int?.some(90))
                    Text("For a year").tag(Int?.some(365))
                }
                Hint("Recordings and text are encrypted on this Mac. Older ones are removed within a few hours of their limit.")
            }
            Section("Permissions") {
                permission("Microphone", isOn: model.flow.isDone(.microphone), .microphone)
                permission(Permissions.systemControlName(), isOn: model.flow.isDone(.systemControl), .systemControl)
                permission("Hearing the key", isOn: model.flow.facts.isHearingKeys, .inputMonitoring)
            }
            Section("Protecting this Mac") { FileVaultNote() }
            Section("Delete") {
                Hint(DeleteEverythingButton.explanation)
                Button("Delete Everything…", role: .destructive) { isConfirmingDelete = true }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .confirmationDialog("Delete everything you have dictated?", isPresented: $isConfirmingDelete) {
            DeleteEverythingButton(model: model)
        } message: {
            Text(DeleteEverythingButton.explanation)
        }
    }

    private func permission(_ name: String, isOn: Bool, _ pane: SettingsPane) -> some View {
        LabeledContent(name) {
            HStack {
                StateLabel(isDone: isOn, done: "On", waiting: "Off")
                Button("Open") { Permissions.open(pane) }.accessibilityLabel("Open System Settings for \(name)")
            }
        }
    }
}
