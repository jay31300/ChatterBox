import SwiftUI

/// Offers back what was being said when MockingJay stopped unexpectedly.
struct RecoveryView: View {
    let model: AppModel
    let close: @MainActor () -> Void
    @State private var isWorking = false
    @State private var result: String?

    private var count: Int { model.unfinished.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(result == nil ? "MockingJay stopped before it finished" : "Done")
                .font(.title3).fontWeight(.semibold).accessibilityAddTraits(.isHeader)
            if let result {
                Text(result)
                HStack {
                    Spacer()
                    Button("Open History") {
                        model.openWindow(.history)
                        close()
                    }
                    Button("Close") { close() }.keyboardShortcut(.defaultAction)
                }
            } else {
                Text(count == 1 ? "One recording was saved but never turned into text. It was made \(when)."
                    : "\(count) recordings were saved but never turned into text. The newest was made \(when).")
                if !model.plan.canListen { Text("Download the speech model first, then recover them from History.") }
                Spacer()
                if isWorking { ProgressView("Turning them into text").controlSize(.small) }
                HStack {
                    Button("Delete", role: .destructive) {
                        Task {
                            await model.delete(model.unfinished.map(\.id))
                            close()
                        }
                    }
                    Spacer()
                    Button("Not Now") { close() }
                    Button("Turn Into Text") { recover() }
                        .keyboardShortcut(.defaultAction)
                        .disabled(!model.plan.canListen)
                }
                .disabled(isWorking)
            }
        }
        .padding(22)
        .frame(width: 460, height: 260, alignment: .topLeading)
    }

    private var when: String {
        model.unfinished.first?.startedAt.formatted(.relative(presentation: .named)) ?? "recently"
    }

    private func recover() {
        let total = count
        isWorking = true
        Task {
            let recovered = await model.recoverUnfinished()
            isWorking = false
            result = recovered == total
                ? "The text is at the top of History, ready to copy."
                : "\(recovered) of \(total) became text. The others are in History, where you can listen to them."
        }
    }
}
