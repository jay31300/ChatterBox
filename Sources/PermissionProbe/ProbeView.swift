import ChatterBoxMac
import SwiftUI

struct ProbeView: View {
    @Bindable var model: ProbeModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                steps
                permissions
                keys
                insertion
                microphone
                results
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minWidth: 720, minHeight: 600)
        .safeAreaInset(edge: .bottom) { footer }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("ChatterBox permission probe").font(.title2.bold())
            Text("This checks which macOS permissions ChatterBox needs. Nothing leaves your Mac unless you paste the report somewhere.")
                .foregroundStyle(.secondary)
            Text(model.macDescription).font(.callout)
        }
    }

    // MARK: Steps

    private var steps: some View {
        GroupBox("What to do, in order") {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(instructions.enumerated()), id: \.offset) { index, text in
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(index + 1).").monospacedDigit().frame(width: 22, alignment: .trailing)
                        Text(text).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(6)
        }
    }

    private var instructions: [String] {
        let name = Permissions.systemControlName()
        let keyTest = "click in another app such as TextEdit, then press Fn, Right Option, Cmd+Ctrl+V and Option+Z once each"
        var list = [
            "Allow the microphone and run the microphone test.",
            "Before allowing anything else, do the key test: \(keyTest).",
            "Turn on Input Monitoring only. If macOS offers to quit and reopen this app, accept. Do the key test again.",
        ]
        if Permissions.hasChooseApps() {
            list += [
                "Open \(name), add this app with the plus button and pick Choose Apps. Choose TextEdit and one browser, and set each to At Any Time.",
                "Do the key test again. Then run the insertion test in TextEdit, in that browser, and in one app you did not choose.",
                "Remove this app from \(name) with the minus button, add it again and pick the option to override system protections.",
                "Do the key test again, then run the insertion test in each app you use for writing.",
            ]
        } else {
            list += [
                "Turn on \(name) for this app and do the key test again.",
                "Run the insertion test in each app you use for writing. This macOS has no Choose Apps option, so that part cannot be tested here.",
            ]
        }
        return list + ["After each insertion test, answer “Did the text appear?” below. Then press Copy report and paste it into the chat."]
    }

    // MARK: Permissions

    private var permissions: some View {
        GroupBox("Permissions") {
            VStack(alignment: .leading, spacing: 10) {
                row("Microphone", model.status.microphone.title, isGood: model.status.microphone == .granted,
                    "Lets the probe time how quickly recording starts.") {
                    Button("Allow") { model.askForMicrophone() }
                }
                Divider()
                row("Input Monitoring", model.status.inputMonitoring.title,
                    isGood: model.status.inputMonitoring == .granted,
                    "Lets an app notice the dictation key while you use other apps.") {
                    Button("Open settings") { model.askForInputMonitoring() }
                }
                Divider()
                row(Permissions.systemControlName(), model.status.control.title, isGood: model.status.control == .full,
                    "Lets an app press Cmd+V for you. macOS describes it in strong terms because it is powerful.") {
                    Button("Open settings") { model.askForControl() }
                }
                Divider()
                row("Secure Input", model.status.secureInput ? "On" : "Off", isGood: !model.status.secureInput,
                    "On while a password box is in use. Ordinary keys are then hidden from every app.") { EmptyView() }
                Divider()
                row("Globe key", model.status.globe, isGood: model.status.globe == "Do Nothing",
                    "Stops macOS running its own action when you tap Fn. Your earlier setting can be put back.") {
                    Button("Set to Do Nothing") { model.setGlobeToDoNothing() }
                    Button("Put back") { model.restoreGlobe() }.disabled(!model.status.canRestoreGlobe)
                    Button("Keyboard") { Permissions.open(.keyboard) }
                }
            }
            .padding(6)
        }
    }

    private func row<Buttons: View>(
        _ name: String, _ value: String, isGood: Bool, _ explanation: String, @ViewBuilder buttons: () -> Buttons
    ) -> some View {
        HStack(alignment: .top) {
            Image(systemName: isGood ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isGood ? Color.green : Color.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(name): \(value)").fontWeight(.medium)
                Text(explanation).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            HStack { buttons() }
        }
    }

    // MARK: Keys

    private var keys: some View {
        GroupBox("Keys seen live") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Press these in another app and watch this list. “Listening only” cannot block typing; the active tap is the more powerful kind most dictation apps use.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let problem = model.shortcutProblem { Text(problem).foregroundStyle(.orange) }
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
                    ForEach(KeySource.allCases, id: \.self) { source in
                        GridRow {
                            Text(source.title)
                            Text(model.latest[source] ?? "Not seen yet").foregroundStyle(.secondary)
                        }
                    }
                }
                HStack {
                    Text("Listening tap: \(model.listenTapRunning ? "running" : "not allowed yet"). Active tap: \(model.activeTapRunning ? "running" : "not allowed yet").")
                        .font(.callout)
                    Spacer()
                    Button("Restart listening") { model.restartListeners() }
                        .help("Use this if you changed a permission and nothing is seen.")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(6)
        }
    }

    // MARK: Insertion

    private var insertion: some View {
        GroupBox("Insertion test") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Press Start, switch to another app within 5 seconds and click in a blank text box. Each ticked test adds one line. Use an empty document, not a chat you could send.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(InsertionMethod.allCases, id: \.self) { method in
                    Toggle(isOn: isChosen(method)) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(method.title)
                            Text(method.explanation).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .disabled(model.isBusy)
                }
                HStack {
                    Button(startTitle) { model.runInsertionTests() }
                        .disabled(model.isBusy || model.chosenMethods.isEmpty)
                        .keyboardShortcut(.defaultAction)
                    if model.isInserting { ProgressView().controlSize(.small) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(6)
        }
    }

    private var startTitle: String {
        if let countdown = model.countdown { return "Switch app now: \(countdown)" }
        return model.isInserting ? "Testing" : "Start"
    }

    private func isChosen(_ method: InsertionMethod) -> Binding<Bool> {
        Binding {
            model.chosenMethods.contains(method)
        } set: { isOn in
            model.choose(method, isOn)
        }
    }

    // MARK: Microphone

    private var microphone: some View {
        GroupBox("Microphone test") {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Say a few words after pressing Test. It listens for 3 seconds, times the first sound and keeps no audio.")
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let result = model.results.microphone { Text(result.summary) }
                }
                Spacer()
                Button(model.isTestingMicrophone ? "Listening" : "Test") { model.testMicrophone() }
                    .disabled(model.isTestingMicrophone)
            }
            .padding(6)
        }
    }

    // MARK: Results

    private var results: some View {
        GroupBox("Results so far") {
            VStack(alignment: .leading, spacing: 10) {
                if model.results.keys.isEmpty, model.results.insertions.isEmpty {
                    Text("Nothing recorded yet. Results are kept if the app restarts.").foregroundStyle(.secondary)
                }
                ForEach(model.results.keys, id: \.setup) { key in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Keys with \(key.setup.title)").fontWeight(.medium)
                        Text(KeySource.allCases.map { "\($0.title): \(key.describe($0))" }.joined(separator: " · "))
                            .font(.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                ForEach(model.results.insertions) { result in
                    Divider()
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(result.appName): \(result.method.title)").fontWeight(.medium)
                            Text("\(result.outcome). With \(result.setup.title).")
                                .font(.caption).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Picker("Did the text appear?", selection: answer(for: result)) {
                            ForEach(InsertionResult.Seen.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .fixedSize()
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(6)
        }
    }

    private func answer(for result: InsertionResult) -> Binding<InsertionResult.Seen> {
        Binding {
            model.results.insertions.first { $0.id == result.id }?.seen ?? .notAnswered
        } set: {
            model.answer(result.id, $0)
        }
    }

    private var footer: some View {
        HStack {
            Text(model.notice ?? "The report lists app names and results. It contains nothing you typed or said.")
                .font(.callout).foregroundStyle(.secondary)
            Spacer()
            Button("Clear results") { model.clearResults() }
                .help("Forgets every result, so you can start again.")
            Button("Copy report") { model.copyReport() }
                .buttonStyle(.borderedProminent)
                .help("Copies the results as text, ready to paste into the chat.")
        }
        .padding(12)
        .background(.bar)
    }
}
