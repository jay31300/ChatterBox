import MockingJayCloud
import MockingJayMac
import MockingJayModels
import SwiftUI

/// A short line of help under a control.
struct Hint: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
}

/// Says whether something is done with words as well as a symbol, so colour is never needed.
struct StateLabel: View {
    let isDone: Bool
    let done: String
    let waiting: String

    var body: some View {
        Label(isDone ? done : waiting, systemImage: isDone ? "checkmark.circle.fill" : "circle.dotted")
            .foregroundStyle(isDone ? Color(nsColor: Glow.accent) : Color.secondary)
            .accessibilityElement(children: .combine)
    }
}

/// One downloadable model: what it is, how big, its licence, and the one button that fits its state.
struct ModelRow: View {
    let model: AppModel
    let item: ModelList.Item
    @State private var isConfirmingRemoval = false

    private var state: ModelState { model.modelStates[item.id] ?? .notInstalled }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(item.name).fontWeight(.medium)
                Spacer()
                controls
            }
            if let advice = item.advice { Text(advice).font(.callout) }
            Text("\(item.size) · Licence \(item.licence)\(item.credit.map { " · \($0)" } ?? "")")
                .font(.callout).foregroundStyle(.secondary)
            if let source = item.source { Link("Where it comes from", destination: source).font(.callout) }
            progress
            if case .failed(let reason) = state { Text(reason).font(.callout).foregroundStyle(.red) }
            if needsDownload, model.settings.nothingLeavesThisMac {
                Hint("This contacts huggingface.co once to fetch the file. Nothing about you or your dictations is sent.")
            }
        }
        .padding(.vertical, 2)
        .confirmationDialog("Remove \(item.name)?", isPresented: $isConfirmingRemoval) {
            Button("Remove", role: .destructive) { model.removeModel(item.id) }
        } message: {
            Text("It can be downloaded again later.")
        }
    }

    private var needsDownload: Bool {
        switch state {
        case .notInstalled, .failed: true
        default: false
        }
    }

    @ViewBuilder private var controls: some View {
        switch state {
        case .notInstalled:
            Button("Download \(item.size)") { model.download(item.id) }
                .accessibilityLabel("Download \(item.name), \(item.size), licence \(item.licence)")
        case .failed:
            Button("Try Again, \(item.size)") { model.download(item.id) }
                .accessibilityLabel("Try downloading \(item.name) again, \(item.size)")
        case .downloading:
            Button("Stop") { model.cancelDownload(item.id) }.accessibilityLabel("Stop downloading \(item.name)")
        case .verifying:
            EmptyView()
        case .installed:
            Menu("Installed") {
                Button("Check Files") { model.checkModel(item.id) }
                Button("Remove…", role: .destructive) { isConfirmingRemoval = true }
            }
            .fixedSize()
            .accessibilityLabel("\(item.name) is installed")
        }
    }

    @ViewBuilder private var progress: some View {
        switch state {
        case .downloading(let fraction):
            ProgressView(value: fraction) { Text("Downloading, \(Int(fraction * 100))%").font(.callout) }
        case .verifying:
            ProgressView { Text("Checking the files").font(.callout) }.controlSize(.small)
        default:
            EmptyView()
        }
    }
}
