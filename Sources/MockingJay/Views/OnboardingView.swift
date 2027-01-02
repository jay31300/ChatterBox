import MockingJayMac
import SwiftUI

/// First-run set-up. Every step shows what the Mac says right now, so leaving and coming back, or
/// being relaunched by macOS, carries on from the right place.
struct OnboardingView: View {
    let model: AppModel
    let close: @MainActor () -> Void
    /// A step the user went back to. Nil follows the first unfinished one.
    @State private var chosen: OnboardingStep?

    private var step: OnboardingStep? { chosen ?? model.flow.current }

    var body: some View {
        HStack(spacing: 0) {
            stepList.frame(width: 210)
            Rectangle().fill(Color(nsColor: Glow.edge)).frame(width: 1)
            ScrollView {
                Group {
                    if let step {
                        OnboardingStepView(model: model, step: step)
                    } else {
                        finished
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(28)
            }
        }
        .frame(width: 640, height: 560)
        .glowWindow()
        .task {
            // macOS sends no notice when a permission changes.
            while !Task.isCancelled {
                model.refreshFacts()
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .onChange(of: model.flow.current) { chosen = nil }
    }

    private var stepList: some View {
        VStack(alignment: .leading, spacing: 4) {
            Masthead().padding(.bottom, 12)
            ForEach(model.flow.steps) { item in
                Button { chosen = item } label: {
                    Label {
                        Text(item.title)
                    } icon: {
                        Image(systemName: model.flow.isDone(item) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(model.flow.isDone(item) ? Color(nsColor: Glow.accent) : .secondary)
                    }
                        .fontWeight(item == step ? .semibold : .regular)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.vertical, 6)
                .padding(.horizontal, 8)
                .background(Color(nsColor: Glow.halo).opacity(item == step ? 0.2 : 0), in: RoundedRectangle(cornerRadius: 8))
                .disabled(!canOpen(item))
                .accessibilityValue(model.flow.isDone(item) ? "Done" : "Not done")
                .accessibilityAddTraits(item == step ? .isSelected : [])
            }
            Spacer()
            Button("Finish Later") { close() }
        }
        .padding(14)
    }

    /// Practising before the model is ready would only look broken.
    private func canOpen(_ item: OnboardingStep) -> Bool {
        (item != .practice && item != .realApp) || model.speechReadiness == .ready
    }

    private var finished: some View {
        VStack(alignment: .leading, spacing: 14) {
            if model.flow.offersRelaunch(at: nil) { NotHearingHelp(flow: model.flow) }
            Logo(size: 96)
            Text("You are ready").font(.title2).fontWeight(.semibold).accessibilityAddTraits(.isHeader)
            Text(model.settings.hotkeyMode == .hold
                ? "Hold \(model.hotkey.name), speak, and let go. Your words appear where you are typing."
                : "Press \(model.hotkey.name), speak, and press it again. Your words appear where you are typing.")
            Hint("Press Esc while speaking to cancel. Press Cmd+Ctrl+V to paste the last dictation again. "
                + "Everything else is in the menu at the top of the screen.")
            FileVaultNote()
            Button("Done") { close() }.mainAction()
        }
    }
}

extension OnboardingStep {
    var title: String {
        switch self {
        case .microphone: "Microphone"
        case .systemControl: "Typing for you"
        case .inputMonitoring: "Hearing the key"
        case .globeKey: "Globe key"
        case .speechModel: "Speech model"
        case .cleanupModel: "Smarter tidying"
        case .practice: "Practise"
        case .realApp: "Try a real app"
        }
    }
}

/// History is encrypted, but FileVault is what protects a lost or stolen Mac as a whole.
struct FileVaultNote: View {
    @State private var isOn: Bool?

    var body: some View {
        Group {
            if isOn == false {
                Label("FileVault is off. Turn it on in System Settings, Privacy & Security, to protect this Mac if it is lost.",
                      systemImage: "lock.open")
            } else if isOn == true {
                Label("FileVault is on, so this Mac is protected if it is lost.", systemImage: "lock")
            }
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .task { isOn = await FileVault.isOn() }
    }
}
