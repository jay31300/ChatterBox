import ChatterBoxCloud
import Foundation
import Synchronization
@testable import ChatterBoxModels

let revision = String(repeating: "a", count: 40)

func sha(_ data: Data) -> String {
    var hasher = FileHasher()
    hasher.update(data)
    return hasher.hexDigest()
}

/// Deterministic bytes, long enough to arrive in several chunks.
func bytes(_ count: Int, seed: Int) -> Data {
    Data((0..<count).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ seed) })
}

let weights = bytes(5000, seed: 1)
let config = bytes(300, seed: 2)
let contents = ["weights/weight.bin": weights, "config.json": config]

/// Decoded without `validate()`, so the store's own checks can be exercised.
func makeCatalogue(_ files: [String: Data] = contents, location: String = "inApp",
                   revision pinned: String? = revision) throws -> ModelCatalogue {
    var entry: [String: Any] = [
        "id": "test-model", "purpose": "speech", "provider": "x", "model": "weights.bin",
        "host": "in-app", "location": location, "licence": "MIT",
        "sourceURL": "https://huggingface.co/org/repo", "status": "default",
        "files": files.keys.sorted(by: >).map { name -> [String: Any] in
            let data = files[name] ?? Data()
            return ["name": name, "size": data.count, "sha256": sha(data)]
        },
    ]
    if let pinned { entry["revision"] = pinned }
    let json: [String: Any] = ["version": 1, "updated": "2027-01-01", "models": [entry]]
    return try JSONDecoder().decode(ModelCatalogue.self, from: JSONSerialization.data(withJSONObject: json))
}

final class FakeDownloader: FileDownloading {
    enum Behaviour: Sendable {
        case normal
        case ignoreRange
        case rangeNotSatisfiable
        /// Sends this many bytes, then the connection drops.
        case dropAfter(Int)
        /// Sends this many bytes, then waits until cancelled.
        case stallAfter(Int)
        case status(Int)
    }

    struct Request: Sendable, Equatable {
        var url: URL
        var offset: Int64
    }

    private struct Shared {
        var files: [String: Data]
        var behaviours: [Behaviour] = []
        var requests: [Request] = []
    }

    private let shared: Mutex<Shared>

    init(_ files: [String: Data] = contents, _ behaviours: [Behaviour] = []) {
        shared = Mutex(Shared(files: files, behaviours: behaviours))
    }

    var requests: [Request] { shared.withLock { $0.requests } }

    func download(
        _ url: URL, from offset: Int64,
        onResponse: @escaping @Sendable (DownloadResponse) throws -> Void,
        onData: @escaping @Sendable (Data) throws -> Void
    ) async throws {
        let prefix = "/org/repo/resolve/\(revision)/"
        let (data, behaviour) = shared.withLock { state in
            state.requests.append(Request(url: url, offset: offset))
            let behaviour = state.behaviours.isEmpty ? Behaviour.normal : state.behaviours.removeFirst()
            return (state.files[String(url.path.dropFirst(prefix.count))] ?? Data(), behaviour)
        }
        await Task.yield()
        var start = Int(offset)
        var limit = data.count
        var stall = false
        var drop = false
        switch behaviour {
        case .normal: break
        case .ignoreRange: start = 0
        case .rangeNotSatisfiable:
            try onResponse(DownloadResponse(status: 416))
            return
        case .status(let code):
            try onResponse(DownloadResponse(status: code))
            return
        case .dropAfter(let count):
            limit = min(data.count, start + count)
            drop = true
        case .stallAfter(let count):
            limit = min(data.count, start + count)
            stall = true
        }
        try onResponse(start > 0 ? DownloadResponse(status: 206, rangeStart: Int64(start))
                                 : DownloadResponse(status: 200))
        while start < limit {
            let end = min(limit, start + 700)
            try onData(data.subdata(in: start..<end))
            start = end
        }
        if drop { throw URLError(.networkConnectionLost) }
        if stall { try await Task.sleep(for: .seconds(600)) }
    }
}

struct Sandbox {
    let directory: URL

    init() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("models-\(UUID().uuidString)")
    }

    func store(_ downloader: FakeDownloader, catalogue: ModelCatalogue? = nil,
               allowed: Bool = true, free: Int64 = 1_000_000_000_000) throws -> ModelStore {
        try ModelStore(directory: directory, catalogue: catalogue ?? makeCatalogue(), downloader: downloader,
                       freeSpace: { _ in free }, allowDownload: { allowed })
    }

    func url(_ path: String) -> URL { directory.appendingPathComponent(path) }

    var partialWeights: URL { url(".partial/test-model/\(revision)/weights/weight.bin") }

    func cleanUp() { try? FileManager.default.removeItem(at: directory) }
}
