import MockingJayCloud
import Foundation

/// The downloadable models this build can really run. The catalogue also lists candidates that
/// still need an engine or a prompt format, and offering those would be a control that does nothing.
struct ModelList: Sendable {
    struct Item: Sendable, Equatable, Identifiable {
        var id: String
        var purpose: ModelCatalogue.Purpose
        var name: String
        var bytes: Int64
        var licence: String
        var source: URL?
        var credit: String?
        var advice: String?

        var size: String { ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) }
    }

    static let runnable: Set<String> = ["parakeet-ultra", "spokenly-cleanup-1-q8_0", "gemma-4-e2b-qat-q4_k_xl"]

    let items: [Item]

    init(_ catalogue: ModelCatalogue) {
        // The recommended model comes first, in the list and when the app chooses for itself.
        let ordered = catalogue.models.filter { $0.status == .default } + catalogue.models.filter { $0.status != .default }
        items = ordered.filter {
            Self.runnable.contains($0.id) && $0.location == .inApp && $0.status != .disabled
        }.map { entry in
            Item(id: entry.id, purpose: entry.purpose, name: ModelNames.name(entry.id),
                 bytes: (entry.files ?? []).reduce(0) { $0 + $1.size }, licence: entry.licence,
                 source: URL(string: entry.sourceURL), credit: Self.credits[entry.id],
                 advice: Self.advice[entry.id])
        }
    }

    func items(for purpose: ModelCatalogue.Purpose) -> [Item] { items.filter { $0.purpose == purpose } }

    subscript(id: String) -> Item? { items.first { $0.id == id } }

    private static let advice = [
        "spokenly-cleanup-1-q8_0": "Recommended. Small and quick.",
        "gemma-4-e2b-qat-q4_k_xl": "More accurate, but slower. Best on a newer Mac.",
    ]

    private static let credits = [
        "parakeet-ultra": "Made by Moondream, NVIDIA and FluidInference",
        "spokenly-cleanup-1-q8_0": "Made by Spokenly",
        "gemma-4-e2b-qat-q4_k_xl": "Made by Google, packaged by Unsloth",
    ]
}

enum CatalogueFile {
    /// The copy inside the app, or the repository's own when run with `swift run`.
    static func locate(in bundle: Bundle = .main) -> URL? {
        if let url = bundle.url(forResource: "catalogue", withExtension: "json") { return url }
        // Only an unbundled build may look around the disk.
        guard bundle.bundleURL.pathExtension != "app" else { return nil }
        let development = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("models/catalogue.json")
        return FileManager.default.fileExists(atPath: development.path) ? development : nil
    }
}
