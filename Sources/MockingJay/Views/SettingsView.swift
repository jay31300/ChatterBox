import MockingJayMac
import SwiftUI

enum SettingsPage: String, CaseIterable, Identifiable {
    case general, tidying, models, cloud, dictionary, privacy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .tidying: "Tidying Up"
        case .models: "Models"
        case .cloud: "Cloud"
        case .dictionary: "Dictionary"
        case .privacy: "Privacy and Data"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .tidying: "text.badge.checkmark"
        case .models: "shippingbox"
        case .cloud: "cloud"
        case .dictionary: "character.book.closed"
        case .privacy: "hand.raised"
        }
    }
}

struct SettingsView: View {
    let model: AppModel
    @State private var page: SettingsPage? = .general

    var body: some View {
        NavigationSplitView {
            List(SettingsPage.allCases, selection: $page) { page in
                Label(page.title, systemImage: page.symbol).tag(page)
            }
            .scrollContentBackground(.hidden)
            .safeAreaInset(edge: .top, alignment: .leading) { Masthead().padding(.horizontal, 10).padding(.bottom, 4) }
            .background(KeyGlow(hasHalo: false))
            .navigationSplitViewColumnWidth(min: 170, ideal: 190, max: 220)
        } detail: {
            VStack(spacing: 0) {
                if let notice = model.notice {
                    HStack {
                        Text(notice)
                        Spacer()
                        Button("OK") { model.notice = nil }
                    }
                    .padding(12)
                    .background(Color(nsColor: Glow.halo).opacity(0.2))
                }
                content
            }
            .background(KeyGlow())
            .navigationTitle((page ?? .general).title)
        }
        .frame(minWidth: 680, minHeight: 440)
        .tint(Color(nsColor: Glow.accent))
        .task {
            while !Task.isCancelled {
                model.refreshFacts()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch page ?? .general {
        case .general: GeneralSettings(model: model)
        case .tidying: TidyingSettings(model: model)
        case .models: ModelSettings(model: model)
        case .cloud: CloudSettings(model: model)
        case .dictionary: DictionarySettings(model: model)
        case .privacy: PrivacySettings(model: model)
        }
    }
}

struct ModelSettings: View {
    let model: AppModel

    var body: some View {
        Form {
            Section("Speech") {
                ForEach(model.services.list.items(for: .speech)) { ModelRow(model: model, item: $0) }
                if model.speechLoading.readiness == .preparing { ProgressView("Getting the speech model ready").controlSize(.small) }
                if model.speechLoading.readiness == .failed {
                    Text("This model could not be loaded. Use Check Files, and download it again if they are damaged.")
                    Button("Try Loading Again") { model.loadLocalModels() }
                }
            }
            Section("Tidying up") {
                ForEach(model.services.list.items(for: .cleanup)) { ModelRow(model: model, item: $0) }
                Hint("Optional. Without it, simple rules still remove “um” and fix your dictionary words.")
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }
}
