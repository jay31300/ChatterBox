import ChatterBoxCloud
import Foundation
import Testing
@testable import ChatterBoxModels

private let id = "test-model"

/// Starts an install that stalls part-way through the first file, and waits until bytes are on disk.
private func startStalled(_ store: ModelStore, _ sandbox: Sandbox) async throws -> Task<Void, any Error> {
    let task = Task { try await store.install(id) }
    while Disk.size(of: sandbox.partialWeights) != 1400 { try await Task.sleep(for: .milliseconds(5)) }
    return task
}

@Suite(.timeLimit(.minutes(1)))
struct ModelStoreTests {
    @Test func happyPath() async throws {
        let sandbox = try Sandbox()
        defer { sandbox.cleanUp() }
        let server = FakeDownloader()
        let store = try sandbox.store(server)
        let changes = await store.changes()
        #expect(await store.folder(for: id) == nil)

        try await store.install(id)

        let folder = try #require(await store.folder(for: id))
        #expect(try Data(contentsOf: folder.appendingPathComponent("weights/weight.bin")) == weights)
        #expect(await store.state(of: id) == .installed)
        #expect(await store.file(for: id) == nil)
        #expect(!Disk.exists(sandbox.url(".partial/test-model")))
        #expect(server.requests.first?.url.absoluteString
            == "https://huggingface.co/org/repo/resolve/\(revision)/weights/weight.bin")
        var seen: [ModelState] = []
        for await change in changes {
            seen.append(change.state)
            if change.state == .installed { break }
        }
        #expect(seen.first == .downloading(0))
        #expect(seen.suffix(2) == [.verifying, .installed])
        let fractions = seen.compactMap { if case .downloading(let f) = $0 { f } else { nil } }
        #expect(fractions == fractions.sorted() && fractions.count > 2)
    }

    @Test func singleFileModel() async throws {
        let sandbox = try Sandbox()
        defer { sandbox.cleanUp() }
        let files = ["model.gguf": weights]
        let store = try sandbox.store(FakeDownloader(files), catalogue: makeCatalogue(files))
        try await store.install(id)
        #expect(await store.file(for: id)?.lastPathComponent == "model.gguf")
    }

    @Test func alreadyInstalledMakesNoRequestEvenAfterRestart() async throws {
        let sandbox = try Sandbox()
        defer { sandbox.cleanUp() }
        try await sandbox.store(FakeDownloader()).install(id)
        let server = FakeDownloader()
        let restarted = try sandbox.store(server, allowed: false)
        #expect(await restarted.state(of: id) == .installed)
        try await restarted.install(id)
        try await restarted.verify(id)
        #expect(server.requests.isEmpty)
    }

    @Test func interruptedThenRestartedResumes() async throws {
        let sandbox = try Sandbox()
        defer { sandbox.cleanUp() }
        let first = try sandbox.store(FakeDownloader(contents, [.dropAfter(1400)]))
        await #expect(throws: ModelStoreError.interrupted) { try await first.install(id) }
        #expect(await first.folder(for: id) == nil)
        #expect(await first.state(of: id) == .failed(ModelStoreError.interrupted.errorDescription ?? ""))

        let server = FakeDownloader()
        let second = try sandbox.store(server)
        try await second.install(id)
        #expect(server.requests.map(\.offset) == [1400, 0])
        try await second.verify(id)
    }

    @Test(arguments: [FakeDownloader.Behaviour.ignoreRange, .rangeNotSatisfiable])
    func restartsWhenServerWillNotResume(_ behaviour: FakeDownloader.Behaviour) async throws {
        let sandbox = try Sandbox()
        defer { sandbox.cleanUp() }
        let server = FakeDownloader(contents, [.dropAfter(1400), behaviour])
        let store = try sandbox.store(server)
        await #expect(throws: ModelStoreError.interrupted) { try await store.install(id) }
        try await store.install(id)
        try await store.verify(id)
        #expect(server.requests.dropFirst().first?.offset == 1400)
    }

    @Test(arguments: [bytes(5000, seed: 9), bytes(6000, seed: 1)])
    func wrongContentIsDeleted(_ served: Data) async throws {
        let sandbox = try Sandbox()
        defer { sandbox.cleanUp() }
        var files = contents
        files["weights/weight.bin"] = served
        let store = try sandbox.store(FakeDownloader(files))
        await #expect(throws: ModelStoreError.mismatch(file: "weights/weight.bin")) {
            try await store.install(id)
        }
        #expect(!Disk.exists(sandbox.partialWeights))
        #expect(await store.folder(for: id) == nil)
    }

    @Test func cancelKeepsThePartialForLater() async throws {
        let sandbox = try Sandbox()
        defer { sandbox.cleanUp() }
        let server = FakeDownloader(contents, [.stallAfter(1400)])
        let store = try sandbox.store(server)
        let task = try await startStalled(store, sandbox)
        if case .downloading = await store.state(of: id) {} else { Issue.record("not downloading") }
        await store.cancel(id)
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(await store.state(of: id) == .notInstalled)
        try await store.install(id)
        #expect(server.requests.map(\.offset) == [0, 1400, 0])
    }

    @Test func removeStopsADownloadAndDeletesEverything() async throws {
        let sandbox = try Sandbox()
        defer { sandbox.cleanUp() }
        let store = try sandbox.store(FakeDownloader(contents, [.stallAfter(1400)]))
        let task = try await startStalled(store, sandbox)
        try await store.remove(id)
        _ = await task.result
        #expect(!Disk.exists(sandbox.url(".partial/test-model")))
        try await store.install(id)
        try await store.remove(id)
        #expect(!Disk.exists(sandbox.url(id)))
        #expect(await store.state(of: id) == .notInstalled)
    }

    @Test func concurrentInstallsShareOneDownload() async throws {
        let sandbox = try Sandbox()
        defer { sandbox.cleanUp() }
        let server = FakeDownloader()
        let store = try sandbox.store(server)
        async let first: Void = store.install(id)
        async let second: Void = store.install(id)
        async let third: Void = store.install(id)
        _ = try await (first, second, third)
        #expect(server.requests.count == 2)
    }

    @Test func refusedWhenDownloadsAreNotAllowed() async throws {
        let sandbox = try Sandbox()
        defer { sandbox.cleanUp() }
        let server = FakeDownloader()
        let store = try sandbox.store(server, allowed: false)
        await #expect(throws: ModelStoreError.downloadsNotAllowed) { try await store.install(id) }
        #expect(server.requests.isEmpty)
        #expect(await store.state(of: id) == .notInstalled)
    }

    @Test(arguments: ["../escape.bin", "/etc/passwd", "a/../../b", "a//b", ".chatterbox-receipt.json"])
    func unsafePathIsRefused(_ path: String) async throws {
        let sandbox = try Sandbox()
        defer { sandbox.cleanUp() }
        let server = FakeDownloader()
        let store = try sandbox.store(server, catalogue: makeCatalogue([path: config]))
        await #expect(throws: ModelStoreError.unsafePath(path)) { try await store.install(id) }
        #expect(server.requests.isEmpty)
    }

    @Test func unpinnedOrExternalEntriesAreRefused() async throws {
        let sandbox = try Sandbox()
        defer { sandbox.cleanUp() }
        for catalogue in [try makeCatalogue(revision: nil), try makeCatalogue(revision: "main"),
                          try makeCatalogue(location: "cloud")] {
            let store = try sandbox.store(FakeDownloader(), catalogue: catalogue)
            await #expect(throws: ModelStoreError.notDownloadable(id)) { try await store.install(id) }
        }
    }

    @Test func notEnoughSpaceMakesNoRequest() async throws {
        let sandbox = try Sandbox()
        defer { sandbox.cleanUp() }
        let server = FakeDownloader()
        let store = try sandbox.store(server, free: 1000)
        await #expect(throws: ModelStoreError.notEnoughSpace(needed: 5300 + Installer.margin)) {
            try await store.install(id)
        }
        #expect(server.requests.isEmpty)
    }

    @Test func serverErrorFails() async throws {
        let sandbox = try Sandbox()
        defer { sandbox.cleanUp() }
        let store = try sandbox.store(FakeDownloader(contents, [.status(503)]))
        await #expect(throws: ModelStoreError.serverError(503)) { try await store.install(id) }
    }

    @Test func corruptReceiptIsRepairedWithoutDownloadingAgain() async throws {
        let sandbox = try Sandbox()
        defer { sandbox.cleanUp() }
        try await sandbox.store(FakeDownloader()).install(id)
        try Data("{oops".utf8).write(to: sandbox.url("\(id)/\(DownloadPlan.receiptName)"))
        let server = FakeDownloader()
        let store = try sandbox.store(server)
        #expect(await store.state(of: id) == .notInstalled)
        #expect(await store.folder(for: id) == nil)
        try await store.install(id)
        #expect(await store.state(of: id) == .installed)
        #expect(server.requests.isEmpty)
    }

    @Test func verifyDeletesADamagedFileAndOnlyThatIsFetchedAgain() async throws {
        let sandbox = try Sandbox()
        defer { sandbox.cleanUp() }
        let server = FakeDownloader()
        let store = try sandbox.store(server)
        try await store.install(id)
        let damaged = sandbox.url("\(id)/config.json")
        try bytes(300, seed: 7).write(to: damaged)
        // Same size, so only the full re-hash can notice.
        #expect(await store.state(of: id) == .installed)
        await #expect(throws: ModelStoreError.mismatch(file: "config.json")) { try await store.verify(id) }
        #expect(!Disk.exists(damaged))
        #expect(await store.folder(for: id) == nil)
        try await store.install(id)
        #expect(server.requests.count == 3)
        try await store.verify(id)
    }
}

struct DownloadPolicyTests {
    @Test(arguments: ["https://huggingface.co/a", "https://cdn-lfs.huggingface.co/a",
                      "https://cas-bridge.xethub.hf.co/a", "https://us.aws.cdn.hf.co:443/a"])
    func allowed(_ url: String) throws {
        #expect(DownloadPolicy.isAllowed(try #require(URL(string: url))))
    }

    @Test(arguments: ["http://huggingface.co/a", "https://evilhuggingface.co/a", "https://hf.co.example.com/a",
                      "https://huggingface.co.evil.test/a", "https://user@huggingface.co/a",
                      "https://huggingface.co:8443/a", "file:///etc/passwd"])
    func blocked(_ url: String) throws {
        #expect(!DownloadPolicy.isAllowed(try #require(URL(string: url))))
    }

    @Test func requestCarriesOnlyFixedHeaders() throws {
        let request = DownloadPolicy.request(for: try #require(URL(string: "https://huggingface.co/a")), offset: 12)
        #expect(request.allHTTPHeaderFields == [
            "User-Agent": "ChatterBox", "Accept-Language": "en", "Accept-Encoding": "identity", "Range": "bytes=12-",
        ])
    }

    @Test func shippedCatalogueEntriesAreAllDownloadable() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../..")
        let catalogue = try ModelCatalogue.load(from: root.appendingPathComponent("models/catalogue.json"))
        for entry in catalogue.models where entry.location == .inApp {
            let plan = try DownloadPlan(entry)
            for file in plan.files { #expect(DownloadPolicy.isAllowed(try plan.url(for: file))) }
        }
    }
}

struct SHA256Tests {
    @Test(arguments: [
        ("", "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"),
        ("abc", "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"),
        ("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
         "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"),
    ])
    func knownVectors(_ input: String, _ digest: String) {
        var hasher = PortableSHA256()
        hasher.update(Data(input.utf8))
        #expect(FileHasher.hex(hasher.finalize()) == digest)
    }

    @Test func millionAsInUnevenPieces() {
        var hasher = PortableSHA256()
        var left = 1_000_000
        var step = 1
        while left > 0 {
            let count = min(step, left)
            hasher.update(Data(repeating: 0x61, count: count))
            left -= count
            step = step % 977 + 13
        }
        #expect(FileHasher.hex(hasher.finalize()) == "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0")
    }

    /// Lengths around the padding boundary, checked against the incremental form.
    @Test func paddingBoundaries() {
        for count in 54...66 {
            let data = bytes(count, seed: 3)
            var whole = PortableSHA256(), split = PortableSHA256()
            whole.update(data)
            split.update(data.prefix(1))
            split.update(data.dropFirst())
            #expect(whole.finalize() == split.finalize())
        }
    }
}
