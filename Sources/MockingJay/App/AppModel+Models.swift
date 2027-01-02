import MockingJayCloud
import MockingJayCore
import MockingJayModels
import MockingJayStore
import Foundation

enum MemoryPressure: Int { case normal, warning, critical }

// Choosing, loading and downloading models.
extension AppModel {
    // MARK: Choosing

    /// Works out again which models should run and hands them to the session.
    func replan() {
        let installed = Set(services.list.items.map(\.id).filter { services.installed.location(of: $0) != nil })
        func ids(_ purpose: ModelCatalogue.Purpose) -> [String] {
            services.list.items(for: purpose).map(\.id).filter(installed.contains)
        }
        plan = ProviderPlan(ProviderPlan.Inputs(
            settings: settings, preferences: preferences, installedSpeech: ids(.speech),
            installedCleanup: ids(.cleanup), savedKeys: savedKeys, spend: spend?.level))
        let usedCloudCleanup = services.cloud.allowsCleanup
        // Before anything else, because this stops cloud requests already under way.
        if services.cloud.update(.init(speech: plan.usesCloudSpeech, cleanup: plan.usesCloudCleanup)) {
            stopCloudRetries(usedCloudCleanup: usedCloudCleanup)
        }
        services.inserter.fitting = settings.cleanupLevel == .none ? .spacingOnly : .full
        services.inserter.styles = preferences.styles
        services.inserter.recognisesSites = preferences.recognisesSites
        let retired = registry.adopt(plan)
        let choices = registry.choices
        let told = DictationSettings(settings, plan: plan, vocabulary: terms.map(\.term))
        let controller = services.controller
        let previous = applying
        // In order, so that an older plan can never replace a newer one.
        applying = Task {
            await previous?.value
            // Privacy first: this also cuts off a cloud stream that is already open.
            await controller.update(settings: told)
            await controller.update(providers: choices)
            for provider in retired { await provider.unload() }
        }
        updateGate()
        refreshFacts()
        loadLocalModels()
    }

    /// Loads local models ahead of the first dictation. Cloud providers are left alone, so nothing is
    /// sent until somebody speaks.
    func loadLocalModels() {
        if let speech = registry.choices.localSpeech {
            // A model that has never loaded is loaded even when memory is short, or set-up could not go on.
            if pressure == .normal || speechLoading.readiness != .ready { load(speech) }
        } else if speechLoading.readiness != .missing {
            speechLoading.forget()
            refreshFacts()
        }
        guard pressure == .normal else { return }
        let waiting = registry.cleanupToPreload(memory: ProcessInfo.processInfo.physicalMemory)
        Task { for cleanup in waiting { try? await cleanup.prepare() } }
    }

    private func load(_ speech: any SpeechProvider) {
        let load = speechLoading.begin()
        refreshFacts()
        Task {
            var problem: (any Error)?
            do { try await speech.prepare() } catch { problem = error }
            speechLoading.end(load, error: problem)
            refreshFacts()
        }
    }

    // MARK: Memory

    func watchMemory() {
        let source = DispatchSource.makeMemoryPressureSource(eventMask: [.normal, .warning, .critical], queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.memoryChanged() }
        }
        source.activate()
        pressureSource = source
    }

    private func memoryChanged() {
        guard let event = pressureSource?.data else { return }
        let old = pressure
        pressure = event.contains(.critical) ? .critical : event.contains(.warning) ? .warning : .normal
        if pressure == .normal {
            if old != .normal { loadLocalModels() }
        } else {
            relieveMemory()
        }
    }

    /// The session loads a model again when it next needs one. Each model waits for whoever is using it
    /// to finish. Speech is kept until memory is critical, because without it a dictation is slower,
    /// while without tidying it is only plainer.
    func relieveMemory() {
        guard pressure != .normal else { return }
        let keepsSpeech = pressure != .critical
        let models = registry.inMemory.filter { !(keepsSpeech && $0 is any SpeechProvider) }
        Task { for model in models { await model.unload() } }
    }

    // MARK: Downloading

    func refreshModels() async {
        var states: [String: ModelState] = [:]
        var locations: [String: URL] = [:]
        for item in services.list.items {
            states[item.id] = await services.models.state(of: item.id)
            locations[item.id] = item.purpose == .speech
                ? await services.models.folder(for: item.id) : await services.models.file(for: item.id)
        }
        modelStates = states
        services.installed.replace(with: locations)
        replan()
    }

    func followModels() async {
        // Asked for here rather than in the task, so that no change can be missed.
        let changes = await services.models.changes()
        Task {
            for await change in changes {
                modelStates[change.id] = change.state
                if change.state == .installed || change.state == .notInstalled { await refreshModels() }
            }
        }
    }

    /// Only ever called by the button that shows the model's size and licence.
    func download(_ id: String) {
        let models = services.models, permit = services.downloads
        permit.grant()
        modelStates[id] = .downloading(0)
        Task {
            defer { permit.withdraw() }
            do { try await models.install(id) } catch {}
            modelStates[id] = await models.state(of: id)
        }
    }

    func cancelDownloads() {
        for (id, state) in modelStates {
            if case .downloading = state { cancelDownload(id) }
        }
    }

    func cancelDownload(_ id: String) { Task { await services.models.cancel(id) } }

    func removeModel(_ id: String) {
        // Somebody who removes the tidying model has decided about it, so set-up must not ask again.
        if services.list.items(for: .cleanup).contains(where: { $0.id == id }) { preferences.skipsCleanupModel = true }
        // Out of use first, so that a dictation cannot load it while its files are going.
        services.installed.forget(id)
        replan()
        let retiring = applying
        Task {
            await retiring?.value
            do {
                try await services.models.remove(id)
            } catch {
                notice = "\(ModelNames.name(id)) could not be removed."
            }
            await refreshModels()
        }
    }

    func checkModel(_ id: String) {
        Task {
            do { try await services.models.verify(id) } catch {}
            await refreshModels()
        }
    }

    // MARK: Cloud keys and spending

    func refreshKeys() {
        savedKeys = Set(KeyService.allCases.filter { service in
            let key = try? services.secrets.read(service.secret)
            return key?.isEmpty == false
        })
    }

    func saveKey(_ key: String, for service: KeyService) {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            if trimmed.isEmpty {
                try services.secrets.delete(service.secret)
            } else {
                try services.secrets.write(Data(trimmed.utf8), for: service.secret)
            }
        } catch {
            notice = "Your Mac’s Keychain did not accept that change."
        }
        refreshKeys()
        replan()
    }

    func recordSpend(_ amount: Double, provider: String) async {
        let old = spend?.level
        do {
            let store = try services.store.current()
            try await store.recordSpend(aud: amount, provider: provider)
            spend = try await store.monthlySpend()
        } catch {
            // A cost that could not be written leaves the total unknown, and unknown blocks the cloud.
            spend = nil
            historyFailed = true
        }
        if spend?.level != old { replan() }
    }

    func checkOllama(model: String) async -> ProviderHealth {
        guard let ollama = try? OllamaCleanup(model: model, prompt: cleanupMessages) else {
            return .unavailable(reason: "not available")
        }
        return await ollama.refreshHealth()
    }
}
