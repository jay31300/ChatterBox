import MockingJayCore
import MockingJayStore
import SwiftUI

struct HistoryDetailView: View {
    let model: AppModel
    let replayer: Replayer
    let record: DictationRecord
    let delete: @MainActor () -> Void
    @State private var isRetrying = false
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(record.caption).font(.callout).foregroundStyle(.secondary)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(record.bestText ?? record.emptyTitle).textSelection(.enabled)
                    if let raw = record.rawText, let final = record.finalText, raw != final {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Original words").font(.headline)
                            Text(raw).textSelection(.enabled).foregroundStyle(.secondary)
                            Button("Copy Original") { model.services.inserter.copyToClipboard(raw) }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glowCard(padding: 14)
                .padding(8)
            }
            .padding(-8)
            if let madeBy { Hint(madeBy) }
            if let problem { Text(problem).font(.callout).foregroundStyle(.red) }
            HStack {
                if let text = record.bestText {
                    Button("Copy") { model.services.inserter.copyToClipboard(text) }.mainAction()
                }
                if record.hasAudio {
                    Button(replayer.playing == record.id ? "Stop" : "Listen") { listen() }
                    retryButtons
                }
                if isRetrying { ProgressView().controlSize(.small).accessibilityLabel("Working") }
                Spacer()
                Button("Delete", role: .destructive, action: delete)
            }
        }
        .padding(18)
    }

    @ViewBuilder private var retryButtons: some View {
        // An unfinished dictation may be the one being spoken now, unless it was left by a crash.
        let isOver = record.outcome != nil || model.unfinished.contains { $0.id == record.id }
        if model.plan.localSpeech != nil {
            Button("Try Again on This Mac") { retry(inCloud: false) }.disabled(isRetrying || !isOver)
        }
        if model.plan.usesCloudSpeech {
            Button("Try Again with Deepgram") { retry(inCloud: true) }.disabled(isRetrying || !isOver)
        }
    }

    private var madeBy: String? {
        guard let speech = record.speechProvider else { return nil }
        let heard = "Heard by \(ModelNames.name(speech))"
        return record.cleanupProvider.map { "\(heard), tidied by \(ModelNames.name($0))." } ?? "\(heard)."
    }

    private func listen() {
        if replayer.playing == record.id { return replayer.stop() }
        Task {
            let wav = try? await model.services.store.current().wav(id: record.id)
            guard let wav, replayer.play(wav, id: record.id) else {
                problem = "That recording could not be played."
                return
            }
            problem = nil
        }
    }

    private func retry(inCloud: Bool) {
        isRetrying = true
        problem = nil
        Task {
            do {
                try await model.retry(record, inCloud: inCloud)
            } catch {
                problem = switch (error as any Error) as? AppModel.RetryProblem {
                case .noSound: "The recording is no longer here."
                case .noModel: "There is no speech model to use."
                case .nothingHeard: "No words were found in this recording."
                case .stopped: "Stopped, because the cloud was switched off. The recording is unchanged."
                case .failed, nil: "That did not work. The recording is unchanged."
                }
            }
            isRetrying = false
        }
    }
}
