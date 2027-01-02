import MockingJayCore
import MockingJayMac
import Foundation

/// How dictations are tidied when that happens on this Mac.
enum LocalCleanupChoice: Codable, Equatable, Hashable, Sendable {
    /// The installed clean-up model if there is one, otherwise plain rules.
    case automatic
    case rulesOnly
    case installed(String)
    case ollama
}

enum CloudCleanupHost: String, Codable, CaseIterable, Sendable {
    case cerebras, groq
}

/// Choices about how the app looks and behaves. They contain nothing private, so unlike the
/// settings in the encrypted store they can be read before the store is open.
struct AppPreferences: Codable, Equatable, Sendable {
    static let defaultOllamaModel = "gemma4:e2b-it-qat"

    var pillDock = PillDock.bottom
    var showsRestingPill = true
    var playsSounds = true
    /// Offer to add a word to the dictionary after it is corrected in another app.
    var suggestsWords = true
    /// Nil chooses automatically, which avoids a Bluetooth headset's microphone.
    var microphoneUID: String?
    var localCleanup = LocalCleanupChoice.automatic
    var ollamaModel = AppPreferences.defaultOllamaModel
    var cloudCleanupHost = CloudCleanupHost.cerebras
    var styles = AppStyles()
    /// Ask the browser which site is open, so that webmail is styled as email.
    var recognisesSites = true

    // Set-up steps that macOS cannot tell us about.
    var keepsGlobeKey = false
    var skipsCleanupModel = false
    var hasPractised = false
    var hasTypedInRealApp = false

    init() {}

    /// Missing or unreadable fields keep their defaults, so one bad value never loses the rest.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, into field: inout T) {
            if let value = try? values.decodeIfPresent(T.self, forKey: key) { field = value }
        }
        read(.pillDock, into: &pillDock)
        read(.showsRestingPill, into: &showsRestingPill)
        read(.playsSounds, into: &playsSounds)
        read(.suggestsWords, into: &suggestsWords)
        microphoneUID = try? values.decodeIfPresent(String.self, forKey: .microphoneUID)
        read(.localCleanup, into: &localCleanup)
        read(.ollamaModel, into: &ollamaModel)
        read(.cloudCleanupHost, into: &cloudCleanupHost)
        read(.styles, into: &styles)
        read(.recognisesSites, into: &recognisesSites)
        read(.keepsGlobeKey, into: &keepsGlobeKey)
        read(.skipsCleanupModel, into: &skipsCleanupModel)
        read(.hasPractised, into: &hasPractised)
        read(.hasTypedInRealApp, into: &hasTypedInRealApp)
    }

    private static let key = "preferences"

    static func load(from defaults: UserDefaults = .standard) -> AppPreferences {
        guard let data = defaults.data(forKey: key) else { return AppPreferences() }
        return (try? JSONDecoder().decode(AppPreferences.self, from: data)) ?? AppPreferences()
    }

    func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
    }
}
