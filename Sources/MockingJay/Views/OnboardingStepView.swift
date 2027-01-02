import MockingJayCloud
import MockingJayMac
import MockingJayStore
import SwiftUI

/// The page for one step: why it is needed, what is true now, and the button that moves it along.
struct OnboardingStepView: View {
    let model: AppModel
    let step: OnboardingStep

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(heading).font(.title2).fontWeight(.semibold).accessibilityAddTraits(.isHeader)
            switch step {
            case .microphone: microphone
            case .systemControl: systemControl
            case .inputMonitoring: inputMonitoring
            case .globeKey: GlobeKeyStep(model: model)
            case .speechModel: speechModel
            case .cleanupModel: cleanupModel
            case .practice: PracticeStep(model: model)
            case .realApp: realApp
            }
            if model.flow.offersRelaunch(at: step) { NotHearingHelp(flow: model.flow) }
        }
    }

    private var heading: String {
        switch step {
        case .microphone: "Let MockingJay hear you"
        case .systemControl: "Let MockingJay type for you"
        case .inputMonitoring: "Let MockingJay hear its key"
        case .globeKey: "Give MockingJay the Fn key"
        case .speechModel: "Download the speech model"
        case .cleanupModel: "Add smarter tidying"
        case .practice: "Say something"
        case .realApp: "Now try it for real"
        }
    }

    @ViewBuilder private var microphone: some View {
        Text("The microphone is on only while you hold the key. Your recordings are encrypted and stay on this Mac.")
        StateLabel(isDone: model.flow.facts.microphone == .granted, done: "Microphone allowed",
                   waiting: "Not allowed yet")
        if model.flow.facts.microphone == .denied {
            Text("It was turned down before, so macOS will not ask again. Turn it on in System Settings.")
            Button("Open System Settings") { Permissions.open(.microphone) }
        } else if model.flow.facts.microphone == .notAsked {
            Button("Allow Microphone…") {
                Task {
                    _ = await Permissions.requestMicrophone()
                    model.refreshFacts()
                }
            }
            .keyboardShortcut(.defaultAction)
        }
    }

    @ViewBuilder private var systemControl: some View {
        let name = Permissions.systemControlName()
        Text("MockingJay needs this to notice its key while you work in other apps, and to paste your words into them. "
            + "It is a powerful permission and macOS will warn you about it. MockingJay never records what you type.")
        StateLabel(isDone: model.flow.isDone(.systemControl), done: "Allowed",
                   waiting: model.flow.facts.systemControl == .chosenAppsOnly ? "Allowed for chosen apps only" : "Not allowed yet")
        if !model.flow.isDone(.systemControl) {
            PermissionPicture(name: name)
            if model.flow.facts.systemControl == .chosenAppsOnly {
                Text("macOS is set to “Choose Apps”. That looks right but stops the key and the paste from working. "
                    + "In System Settings, remove MockingJay with the minus button, add it again, and choose full control.")
            } else if Permissions.hasChooseApps() {
                Text("In “\(name)”, press the plus button, add MockingJay, and allow full control, not “Choose Apps”.")
            } else {
                Text("In “\(name)”, turn on the switch beside MockingJay.")
            }
            Button("Open System Settings") {
                Permissions.requestSystemControl()
                Permissions.open(.systemControl)
            }
            .keyboardShortcut(.defaultAction)
            Hint("This page updates by itself once macOS has allowed it.")
        }
    }

    @ViewBuilder private var inputMonitoring: some View {
        Text("macOS can list listening for a key separately, as Input Monitoring. "
            + "Full control from the step before already covers it.")
        StateLabel(isDone: model.flow.isDone(.inputMonitoring), done: "Allowed", waiting: "Not allowed yet")
        if !model.flow.isDone(.inputMonitoring) {
            Button("Allow Input Monitoring…") {
                Permissions.requestInputMonitoring()
                Permissions.open(.inputMonitoring)
            }
        }
    }

    @ViewBuilder private var speechModel: some View {
        Text("This is what turns your voice into text. It runs on this Mac, so dictation works without the internet.")
        ForEach(model.services.list.items(for: .speech)) { ModelRow(model: model, item: $0) }
        switch model.speechReadiness {
        case .missing:
            EmptyView()
        case .preparing:
            ProgressView { Text("Preparing it for this Mac") }.controlSize(.small)
            Hint("This happens once after a download and can take a few minutes. The next step opens when it is done.")
        case .ready:
            StateLabel(isDone: true, done: "Ready to listen", waiting: "")
        case .failed:
            Text("The speech model could not be loaded. Try again. If that does not help, choose Check Files "
                + "under Installed, and download it again if they are damaged.")
            Button("Try Again") { model.loadLocalModels() }.keyboardShortcut(.defaultAction)
        }
    }

    @ViewBuilder private var cleanupModel: some View {
        Text("This is optional. It tidies false starts, repeated words and changes of mind, and adds punctuation. "
            + "It also runs on this Mac.")
        ForEach(model.services.list.items(for: .cleanup)) { ModelRow(model: model, item: $0) }
        if !model.flow.isDone(.cleanupModel) {
            Button(isDownloadingCleanup ? "Carry On While It Downloads" : "Skip, Use Simple Rules") {
                model.preferences.skipsCleanupModel = true
            }
            Hint("Without it, simple rules still remove “um” and correct a changed number or day. "
                + "You can add it later in Settings, under Models.")
        } else {
            StateLabel(isDone: true, done: StatusText.cleanup(model.plan, level: model.settings.cleanupLevel), waiting: "")
        }
    }

    private var isDownloadingCleanup: Bool {
        model.services.list.items(for: .cleanup).contains {
            switch model.modelStates[$0.id] {
            case .downloading?, .verifying?: true
            default: false
            }
        }
    }

    @ViewBuilder private var realApp: some View {
        Text("Open Notes, Mail or any app you write in. Click where you would type, then \(pressWords) and say a sentence.")
        StateLabel(isDone: model.flow.isDone(.realApp), done: "Your words arrived", waiting: "Waiting for your first dictation")
        Hint("This window can stay open. It will notice when your words arrive.")
    }

    private var pressWords: String {
        model.settings.hotkeyMode == .hold ? "hold \(model.hotkey.name)" : "press \(model.hotkey.name)"
    }
}

/// The way out when macOS looks as if it allows MockingJay but no keys arrive. macOS ties a
/// permission to one exact build, so a new build can need to be added again.
struct NotHearingHelp: View {
    let flow: OnboardingFlow

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if flow.mayNeedRelaunch {
                Text("macOS has allowed this, but the key is not reaching MockingJay yet. "
                    + "Starting MockingJay again usually fixes it.")
            }
            Text("Already on but not working?").fontWeight(.medium)
            Text("In System Settings, remove MockingJay with the minus button, add it again, then relaunch.")
            HStack {
                Button("Relaunch MockingJay") { SingleInstance.relaunch() }
                Button("Open System Settings") { Permissions.open(.systemControl) }
            }
        }
        .padding(12)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
    }
}

/// A plain drawing of the row to look for. Our own, because Apple's screens change with each version.
private struct PermissionPicture: View {
    let name: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("System Settings  ›  Privacy & Security  ›  \(name)").font(.callout).foregroundStyle(.secondary)
            HStack {
                Image(systemName: "waveform").accessibilityHidden(true)
                Text("MockingJay")
                Spacer()
                Capsule().fill(Color.accentColor).frame(width: 34, height: 20)
                    .overlay(alignment: .trailing) { Circle().fill(.white).padding(2) }
            }
            .padding(10)
            .background(.background, in: RoundedRectangle(cornerRadius: 6))
        }
        .padding(12)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("In System Settings, open Privacy and Security, then \(name), and turn on MockingJay")
    }
}

struct GlobeKeyStep: View {
    let model: AppModel
    @State private var canRestore = GlobeKeySetting().canRestore
    @State private var problem = false

    var body: some View {
        Text("On most Macs, tapping Fn also opens emoji, changes the language or starts Apple’s dictation. "
            + "MockingJay can set it to do nothing, and can put your own setting back at any time.")
        StateLabel(isDone: model.flow.facts.globeKey == .action(.doNothing), done: "Fn is free for MockingJay",
                   waiting: model.preferences.keepsGlobeKey ? "Left as it was" : "macOS still uses this key")
        if model.flow.facts.globeKey != .action(.doNothing) {
            HStack {
                Button("Set Fn to Do Nothing") {
                    problem = !GlobeKeySetting().setToDoNothing()
                    update()
                }
                .keyboardShortcut(.defaultAction)
                if !model.preferences.keepsGlobeKey {
                    Button("Leave It as It Is") { model.preferences.keepsGlobeKey = true }
                }
            }
        }
        if canRestore {
            Button("Put My Fn Setting Back") {
                problem = !GlobeKeySetting().restore()
                // Otherwise set-up would ask for the change again straight away.
                model.preferences.keepsGlobeKey = true
                update()
            }
        }
        if problem {
            Text("macOS did not accept that. You can change it under “Press Globe key to” in Keyboard settings.")
            Button("Open Keyboard Settings") { Permissions.open(.keyboard) }
        }
        Hint("If the change does not seem to work, log out of your Mac and back in.")
    }

    private func update() {
        canRestore = GlobeKeySetting().canRestore
        model.refreshFacts()
    }
}

private struct PracticeStep: View {
    @Bindable var model: AppModel
    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        if model.speechReadiness == .preparing { ProgressView("Getting the speech model ready").controlSize(.small) }
        StateLabel(isDone: model.heardKeys.contains(model.hotkey), done: "\(model.hotkey.name) key heard",
                   waiting: "Press the \(model.hotkey.name) key to check that it works")
        if !model.heardKeys.contains(model.hotkey), model.hotkey == .fn {
            Hint("Many keyboards made by other companies do not send Fn at all. If nothing happens, use Right Option.")
            Button("Use Right Option Instead") { model.settings.hotkey = .rightOption }
        }
        Picker("How to use the key", selection: $model.settings.hotkeyMode) {
            Text("Hold while speaking").tag(HotkeyMode.hold)
            Text("Press to start and stop").tag(HotkeyMode.toggle)
        }
        .pickerStyle(.radioGroup)
        Text("Click in the box, then \(model.settings.hotkeyMode == .hold ? "hold" : "press") \(model.hotkey.name) and say: "
            + "“\(PracticeSentence.words(hasModel: model.plan.cleanup != nil))”")
        TextEditor(text: $text)
            .font(.body)
            .frame(height: 90)
            .focused($isFocused)
            .overlay { RoundedRectangle(cornerRadius: 6).stroke(.separator) }
            .accessibilityLabel("Practice box")
            .onAppear { isFocused = true }
        StateLabel(isDone: model.flow.isDone(.practice), done: "It works", waiting: "Waiting for your words")
    }
}
