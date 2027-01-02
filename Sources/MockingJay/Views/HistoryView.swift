import MockingJayCore
import MockingJayMac
import MockingJayStore
import SwiftUI

struct HistoryView: View {
    let model: AppModel
    @State private var query = ""
    @State private var records: [DictationRecord] = []
    @State private var selection: UUID?
    @State private var isConfirmingDeleteAll = false
    @State private var replayer = Replayer()

    private struct Search: Equatable {
        var query: String
        var version: Int
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                TextField("Search your dictations", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Search history")
                Button("Delete Everything…", role: .destructive) { isConfirmingDeleteAll = true }
            }
            .padding(12)
            Divider()
            if let words = StatusText.skipped(model.skippedRows) {
                Hint(words).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 6)
            }
            HSplitView {
                list.frame(minWidth: 260, idealWidth: 320)
                detail.frame(minWidth: 340, maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 680, minHeight: 420)
        .glowWindow()
        .task(id: Search(query: query, version: model.historyVersion)) { await load() }
        .onDisappear { replayer.stop() }
        .confirmationDialog("Delete everything you have dictated?", isPresented: $isConfirmingDeleteAll) {
            DeleteEverythingButton(model: model)
        } message: {
            Text(DeleteEverythingButton.explanation)
        }
    }

    @ViewBuilder private var list: some View {
        if model.storeProblem != nil {
            ContentUnavailableView("History cannot be opened", systemImage: "lock",
                                   description: Text("Choose Fix This in the MockingJay menu."))
        } else if records.isEmpty {
            ContentUnavailableView {
                Label {
                    Text(query.isEmpty ? "Nothing here yet" : "No matches")
                } icon: {
                    if query.isEmpty {
                        BirdShape().fill(Color(nsColor: Glow.accent)).frame(width: 64, height: 64)
                    } else {
                        Image(systemName: "magnifyingglass")
                    }
                }
            } description: {
                Text(query.isEmpty ? "Your dictations will appear here." : "Try a different word.")
            }
        } else {
            List(records, selection: $selection) { record in
                VStack(alignment: .leading, spacing: 3) {
                    Text(record.bestText.flatMap { $0.isEmpty ? nil : $0 } ?? record.emptyTitle).lineLimit(2)
                    Text(record.caption).font(.caption).foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
                .accessibilityElement(children: .combine)
                .contextMenu { Button("Delete", role: .destructive) { delete(record.id) } }
            }
            .scrollContentBackground(.hidden)
            .onDeleteCommand { if let selection { delete(selection) } }
        }
    }

    @ViewBuilder private var detail: some View {
        if let record = records.first(where: { $0.id == selection }) {
            HistoryDetailView(model: model, replayer: replayer, record: record) { delete(record.id) }.id(record.id)
        } else {
            ContentUnavailableView("Choose a dictation", systemImage: "text.alignleft")
        }
    }

    private func load() async {
        if !query.isEmpty {
            // Wait for a pause in typing, because every search opens each dictation.
            try? await Task.sleep(for: .milliseconds(200))
            if Task.isCancelled { return }
        }
        guard let store = try? model.services.store.current() else { return records = [] }
        let found = query.isEmpty ? try? await store.recent(limit: 200, includingCancelled: true) : try? await store.search(query, limit: 200, includingCancelled: true)
        guard !Task.isCancelled else { return }
        records = found ?? []
        if !records.contains(where: { $0.id == selection }) { selection = records.first?.id }
    }

    private func delete(_ id: UUID) {
        if replayer.playing == id { replayer.stop() }
        Task { await model.delete([id]) }
    }
}

struct DeleteEverythingButton: View {
    static let explanation = "This deletes every dictation, recording, dictionary term and setting on this Mac. "
        + "It cannot be undone. Downloaded models, cloud keys and this month’s spending total stay."
    let model: AppModel

    var body: some View {
        Button("Delete Everything", role: .destructive) { Task { await model.deleteEverything() } }
    }
}

extension DictationRecord {
    var caption: String {
        let time = startedAt.formatted(date: .abbreviated, time: .shortened)
        return [time, target?.appName, outcomeWords].compactMap { $0 }.joined(separator: " · ")
    }

    var emptyTitle: String { outcome == .noSpeech ? "Nothing was heard" : "No text yet" }

    /// Nil when it simply worked.
    private var outcomeWords: String? {
        switch outcome {
        case .inserted, .noSpeech, .discarded: nil
        case .insertedUnconfirmed: "Perhaps not inserted"
        case .notInserted: "Not inserted"
        case .cancelled: "Cancelled"
        case .failed: "Could not be read"
        case nil: "Unfinished"
        }
    }
}
