import AppKit
import ChatterBoxCloud
import ChatterBoxCore
import ChatterBoxLocal
import ChatterBoxMac
import ChatterBoxModels
import ChatterBoxSpeech
import ChatterBoxStore
import Foundation
import Security
import Synchronization

/// The long-lived parts, made once at launch and joined together here.
@MainActor
final class AppServices {
    enum Signal: Sendable {
        case hearsKeys(Bool)
        case pressed(DictationKey)
        /// Which key it was is never known.
        case otherKey
        case refused(GestureDriver.Gate)
        case spent(Double, provider: String)
    }

    enum Failure: Error { case catalogueMissing }

    let folder: URL
    let secrets: any SecretStore
    let catalogue: ModelCatalogue
    let list: ModelList
    let models: ModelStore
    let downloads = DownloadPermit()
    let installed = InstalledModels()

    let store = LiveStore()
    let pipeline = LivePipeline()
    let health = ProviderHealthTracker()
    let cloud = CloudPermit()
    let listener = KeyListener()
    let context = AppContext()
    let microphone: MicrophoneCapture
    let inserter: PasteInserter
    let panel: PillPanel
    let controller: DictationController
    let driver: GestureDriver
    let signals: AsyncStream<Signal>
    private let output: AsyncStream<Signal>.Continuation

    init(folder: URL) throws {
        guard let file = CatalogueFile.locate() else { throw Failure.catalogueMissing }
        let catalogue = try ModelCatalogue.load(from: file)
        self.folder = folder
        self.catalogue = catalogue
        list = ModelList(catalogue)
        secrets = KeychainSecretStore(
            service: AppFolder.identifier, useDataProtectionKeychain: Signing.hasApplicationIdentifier)
        models = ModelStore(
            directory: folder.appendingPathComponent("Models", isDirectory: true), catalogue: catalogue,
            allowDownload: { [downloads] in downloads.isGranted })

        let meter = LevelMeter()
        microphone = MicrophoneCapture(meter: meter)
        inserter = PasteInserter(context: context)
        // Amber marks a development build, which can run beside the real one.
        let amber = NSColor(srgbRed: 1, green: 0.72, blue: 0.3, alpha: 1)
        panel = PillPanel(meter: meter, accent: AppFolder.isDevelopment ? amber : PillPanel.defaultAccent)

        let (signals, output) = AsyncStream.makeStream(of: Signal.self)
        self.signals = signals
        self.output = output
        // Starts with no providers and the strictest privacy. The saved settings replace both.
        let controller = DictationController(
            dependencies: .init(audio: microphone, inserter: inserter, store: store, pipeline: pipeline),
            providers: ProviderChoices(), settings: DictationSettings())
        self.controller = controller
        driver = GestureDriver(hotkey: .fn, outputs: .init(
            send: { controller.send($0) },
            captureEscape: { [listener] in listener.setEscapeCapture($0) },
            keyIsDown: { [listener] in await listener.isHeld($0) },
            refused: { output.yield(.refused($0)) }))
    }

    /// Key presses go straight to the gesture driver. Only what the windows need comes back here.
    func followKeys() {
        Task.detached(priority: .userInitiated) { [listener, driver, output] in
            for await event in listener.events {
                await driver.handle(event)
                switch event.kind {
                case .listening(let isListening): output.yield(.hearsKeys(isListening))
                case .down(let key, _): output.yield(.pressed(key))
                case .otherKeyDown: output.yield(.otherKey)
                case .up, .escape: break
                }
            }
        }
    }

    func makeBuilders() -> ProviderBuilders {
        let keys = StoredKeys(secrets: secrets)
        let meter = CloudMeter(
            health: health, spent: { [output] in output.yield(.spent($0, provider: $1)) }, permit: cloud)
        let engines = folder.appendingPathComponent("Engines", isDirectory: true)
        let versions = Dictionary(catalogue.models.map { ($0.id, $0.revision ?? $0.id) }) { first, _ in first }
        return ProviderBuilders(
            localSpeech: { [installed] id in
                guard let found = installed.location(of: id),
                      let folder = try? SpeechModelFolder.linked(to: found, under: engines) else { return nil }
                // `ModelStore` is the only thing allowed to download.
                return ParakeetSpeech(directory: folder, allowDownload: { false })
            },
            cloudSpeech: { MeteredSpeech(base: DeepgramSpeech(keys: keys), meter: meter) },
            cleanup: { [installed] choice in
                switch choice {
                case .installed(let id):
                    guard let file = installed.location(of: id), let format = PromptFormat.known(for: id) else {
                        return nil
                    }
                    return LlamaCleanup(id: id, file: file, version: versions[id] ?? id, format: format)
                case .ollama(let model):
                    return try? OllamaCleanup(model: model, prompt: cleanupMessages)
                case .cloud(let host):
                    let base = OpenAICompatibleCleanup(
                        host: host == .cerebras ? .cerebras : .groq, keys: keys, prompt: cleanupMessages)
                    return MeteredCleanup(base: base, host: host, meter: meter)
                }
            })
    }

    /// Opening may wait for a Keychain question, so it must not hold up the main thread.
    nonisolated static func openStore(in folder: URL, secrets: any SecretStore) async throws -> HistoryStore {
        let directory = historyFolder(in: folder)
        return try await Task.detached { try HistoryStore(directory: directory, secrets: secrets) }.value
    }

    nonisolated static func historyFolder(in folder: URL) -> URL {
        folder.appendingPathComponent("History", isDirectory: true)
    }
}

/// Reads keys from Keychain each time, so they are never held in memory between requests.
struct StoredKeys: KeyProvider {
    let secrets: any SecretStore

    func key(for service: KeyService) async throws -> String? {
        try secrets.read(service.secret).map { String(decoding: $0, as: UTF8.self) }
    }
}

extension KeyService {
    var secret: SecretName {
        switch self {
        case .deepgram: .deepgramAPIKey
        case .cerebras: .cerebrasAPIKey
        case .groq: .groqAPIKey
        }
    }
}

/// True only while a download the user clicked is running. This holds whatever the privacy setting.
final class DownloadPermit: Sendable {
    private let count = Mutex(0)
    var isGranted: Bool { count.withLock { $0 > 0 } }
    func grant() { count.withLock { $0 += 1 } }
    func withdraw() { count.withLock { $0 -= 1 } }
}

final class InstalledModels: Sendable {
    private let locations = Mutex<[String: URL]>([:])
    func location(of id: String) -> URL? { locations.withLock { $0[id] } }
    func forget(_ id: String) { locations.withLock { $0[id] = nil } }
    func replace(with new: [String: URL]) { locations.withLock { $0 = new } }
}

enum Signing {
    /// macOS only opens its stricter Keychain to apps signed with an application identifier. Free and
    /// ad-hoc signatures have none, and every Keychain call would fail.
    static var hasApplicationIdentifier: Bool {
        guard let task = SecTaskCreateFromSelf(nil) else { return false }
        return SecTaskCopyValueForEntitlement(task, "com.apple.application-identifier" as CFString, nil) != nil
    }
}
