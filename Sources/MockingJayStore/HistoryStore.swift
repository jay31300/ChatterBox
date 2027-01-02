import MockingJayCore
import Foundation

/// Encrypted history on this Mac: SQLite for text, one sealed file per dictation for audio.
///
/// Open one per directory. Every method is on disk before it returns.
public actor HistoryStore: DictationStore {
    static let databaseName = "history.sqlite"
    static let audioFolderName = "audio"
    static let keyCheckPlaintext = Data("mockingjay-key-check".utf8)
    static let keyCheckContext = Data("meta.key_check".utf8)

    let directory: URL
    let secrets: any SecretStore
    let cipher: any FieldCipher
    let now: @Sendable () -> Date
    let calendar: Calendar
    private var database: Database?
    var writers: [UUID: AudioWriter] = [:]
    /// Ids that must never come back, whatever is still queued for them.
    private var discarded: Set<UUID> = []
    var damagedRows: Set<String> = []
    /// Set when a charge could not be written, which leaves the monthly total unknown.
    var lostSpend = false

    /// Damaged rows that lists have left out so far, so the app can say so.
    public var skippedRowCount: Int { damagedRows.count }

    /// Opens or creates the store. A key is only made when there is no data to lock out.
    public init(directory: URL, secrets: any SecretStore, makeCipher: CipherFactory,
                calendar: Calendar = .current, now: @escaping @Sendable () -> Date = { Date() }) throws {
        let files = FileManager.default
        let audio = directory.appendingPathComponent(Self.audioFolderName)
        try files.createDirectory(at: audio, withIntermediateDirectories: true,
                                  attributes: [.posixPermissions: 0o700])
        let path = directory.appendingPathComponent(Self.databaseName).path
        let db = try Database(path: path)

        // Check the key before changing anything.
        var check: Data?
        if try !db.query("SELECT 1 FROM sqlite_master WHERE name = 'meta'").isEmpty {
            check = try db.query("SELECT value FROM meta WHERE name = 'key_check'").first?.first?.blob
        }
        let stored = try secrets.read(.databaseKey)
        let cipher: any FieldCipher
        if let check {
            guard let stored else { throw StoreError.keyMissing }
            cipher = try makeCipher(stored)
            guard (try? cipher.unseal(check, context: Self.keyCheckContext)) == Self.keyCheckPlaintext else {
                throw StoreError.wrongKey
            }
        } else {
            guard try files.contentsOfDirectory(atPath: audio.path).isEmpty || stored != nil else {
                throw StoreError.keyMissing
            }
            let key: Data
            if let stored {
                key = stored
            } else {
                var generator = SystemRandomNumberGenerator()
                key = Data((0..<32).map { _ in UInt8.random(in: .min ... .max, using: &generator) })
                try secrets.write(key, for: .databaseKey)
            }
            cipher = try makeCipher(key)
        }

        try db.configure()
        let previousVersion = try Schema.version(of: db)
        try Schema.migrate(db)
        if (1..<3).contains(previousVersion) {
            for file in try files.contentsOfDirectory(atPath: audio.path) {
                try db.run("UPDATE dictations SET has_audio = 1 WHERE id = ?",
                           [.text((file as NSString).deletingPathExtension)])
            }
        }
        if check == nil {
            let sealed = try cipher.seal(Self.keyCheckPlaintext, context: Self.keyCheckContext)
            try db.run("INSERT OR IGNORE INTO meta (name, value) VALUES ('key_check', ?)", [.blob(sealed)])
        }
        try? files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: path)

        self.directory = directory
        self.secrets = secrets
        self.cipher = cipher
        self.calendar = calendar
        self.now = now
        database = db
    }

    #if canImport(CryptoKit)
    /// The shipping configuration: AES-GCM with the key in `secrets`.
    public init(directory: URL, secrets: any SecretStore) throws {
        try self.init(directory: directory, secrets: secrets, makeCipher: { try AESGCMCipher(key: $0) })
    }
    #endif

    // MARK: DictationStore

    public func begin(id: UUID, startedAt: Date, target: InsertionTarget?) throws {
        guard !discarded.contains(id) else { return }
        let stored = target.map { StoredTarget(bundleID: $0.bundleID, appName: $0.appName, category: $0.category) }
        let sealed = try stored.map { try seal(JSONEncoder().encode($0), "dictations.target", id) }
        try db().run("INSERT INTO dictations (id, started_at, target) VALUES (?, ?, ?)",
                     [.text(id.uuidString), .real(startedAt.timeIntervalSince1970), sealed ?? .null])
    }

    public func appendAudio(id: UUID, _ chunk: AudioChunk) throws {
        guard !discarded.contains(id) else { return }
        if let writer = writers[id] { return try writer.append(chunk.samples) }
        // Marked before the first write, so a crash cannot leave audio that recovery overlooks.
        try update(id, "UPDATE dictations SET has_audio = 1 WHERE id = ?", [])
        let writer = try AudioWriter(url: audioURL(id), id: id, cipher: cipher)
        writers[id] = writer
        syncAudioFolder()
        try writer.append(chunk.samples)
    }

    public func saveRaw(id: UUID, text: String, speechProvider: String) throws {
        guard !discarded.contains(id) else { return }
        let sealed = try seal(Data(text.utf8), "dictations.raw_text", id)
        try update(id, "UPDATE dictations SET raw_text = ?, speech_provider = ? WHERE id = ?",
                   [sealed, .text(speechProvider)])
    }

    public func saveFinal(id: UUID, text: String, source: FinalTextSource, cleanupProvider: String?) throws {
        guard !discarded.contains(id) else { return }
        let sealed = try seal(Data(text.utf8), "dictations.final_text", id)
        try update(id, "UPDATE dictations SET final_text = ?, final_source = ?, cleanup_provider = ? WHERE id = ?",
                   [sealed, .text(source.rawValue), .optional(cleanupProvider)])
    }

    public func saveOutcome(id: UUID, _ outcome: DictationOutcome) throws {
        guard !discarded.contains(id) else { return }
        try update(id, "UPDATE dictations SET outcome = ? WHERE id = ?", [.text(outcome.rawValue)])
        writers[id] = nil
        guard try settings().audioRetention == .never else { return }
        // A failure with no text keeps its audio for a while, or the speech would be lost (see purge).
        let hasText = try !db().query("SELECT 1 FROM dictations WHERE id = ? AND raw_text IS NOT NULL",
                                      [.text(id.uuidString)]).isEmpty
        if outcome != .failed || hasText { try removeAudio(id) }
    }

    public func saveTimings(id: UUID, _ timings: DictationTimings) throws {
        guard !discarded.contains(id) else { return }
        let row = try db().query("SELECT speech_provider, cleanup_provider FROM dictations WHERE id = ?",
                                 [.text(id.uuidString)]).first
        guard let row else { throw StoreError.unknownDictation(id) }
        let values = [timings.firstAudio, timings.audioEnd, timings.transcript,
                      timings.cleanupStart, timings.cleanupEnd, timings.inserted]
            .map { $0.map { SQLValue.int(Int64($0)) } ?? .null }
        try db().run("INSERT OR REPLACE INTO performance_log VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                     [.text(id.uuidString), .real(now().timeIntervalSince1970), row[0], row[1]] + values)
    }

    /// Removes every trace, audio and timings included, and ignores anything saved for `id` afterwards.
    public func discard(id: UUID) throws {
        discarded.insert(id)
        try delete(id: id)
    }

    // MARK: Deleting

    public func delete(id: UUID) throws {
        writers[id] = nil
        try removeAudio(id)
        try db().transaction {
            try db().run("DELETE FROM dictations WHERE id = ?", [.text(id.uuidString)])
            try db().run("DELETE FROM performance_log WHERE dictation_id = ?", [.text(id.uuidString)])
        }
        damagedRows.remove(id.uuidString)
        try db().run("PRAGMA wal_checkpoint(TRUNCATE)")
    }

    /// Removes the database, all audio and the database key. Provider API keys and
    /// the monthly cloud spend stay.
    public func deleteEverything() throws {
        writers = [:]
        database?.close()
        database = nil
        try Self.erase(directory: directory, secrets: secrets)
    }

    /// The way out when a store will not open because its key is gone. Only on the user's say-so.
    public static func erase(directory: URL, secrets: any SecretStore) throws {
        // Key first: whatever a failed file removal leaves behind is then unreadable.
        try secrets.delete(.databaseKey)
        for name in [databaseName, databaseName + "-wal", databaseName + "-shm",
                     databaseName + "-journal", audioFolderName] {
            let url = directory.appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
        }
    }

    /// Applies the retention settings. Call at launch and about once a day.
    public func purge() throws {
        let settings = try settings()
        let time = now().timeIntervalSince1970
        let day = 86_400.0
        try db().run("DELETE FROM performance_log WHERE recorded_at < ?", [.real(time - 30 * day)])

        if let days = settings.textRetentionDays {
            for row in try db().query("SELECT id FROM dictations WHERE started_at < ?",
                                      [.real(time - Double(days) * day)]) {
                if let id = row[0].text.flatMap(UUID.init(uuidString:)) { try delete(id: id) }
            }
        }

        var known: Set<String> = []
        for row in try db().query("SELECT id, started_at, outcome, raw_text IS NOT NULL FROM dictations") {
            guard let text = row[0].text, let id = UUID(uuidString: text), let started = row[1].real else { continue }
            known.insert(text)
            let age = time - started
            let expired = switch settings.audioRetention {
            case .days(let days): age > Double(days) * day
            case .never:
                // Unfinished audio waits to be offered back to the user.
                row[2].text.map { $0 != DictationOutcome.failed.rawValue || row[3].int == 1 || age > day } ?? false
            }
            if expired {
                writers[id] = nil
                try removeAudio(id)
            }
        }

        // Audio with no history row can never be shown or deleted by the user.
        let folder = directory.appendingPathComponent(Self.audioFolderName)
        for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        where !known.contains(file.deletingPathExtension().lastPathComponent) {
            try FileManager.default.removeItem(at: file)
        }
        try db().run("PRAGMA wal_checkpoint(TRUNCATE)")
    }

    // MARK: Internals

    func db() throws -> Database {
        guard let database else { throw StoreError.erased }
        return database
    }

    func audioURL(_ id: UUID) -> URL {
        directory.appendingPathComponent(Self.audioFolderName).appendingPathComponent("\(id.uuidString).cba")
    }

    func removeAudio(_ id: UUID) throws {
        let url = audioURL(id)
        if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
        try db().run("UPDATE dictations SET has_audio = 0 WHERE id = ? AND has_audio = 1", [.text(id.uuidString)])
    }

    /// Makes a new file's directory entry durable too.
    private func syncAudioFolder() {
        let descriptor = open(directory.appendingPathComponent(Self.audioFolderName).path, O_RDONLY)
        guard descriptor >= 0 else { return }
        _ = fsync(descriptor)
        _ = close(descriptor)
    }

    func seal(_ data: Data, _ column: String, _ id: UUID) throws -> SQLValue {
        .blob(try cipher.seal(data, context: Data("\(column):\(id.uuidString)".utf8)))
    }

    func unseal(_ value: SQLValue, _ column: String, _ id: UUID) throws -> Data? {
        guard let blob = value.blob else { return nil }
        return try cipher.unseal(blob, context: Data("\(column):\(id.uuidString)".utf8))
    }

    private func update(_ id: UUID, _ sql: String, _ values: [SQLValue]) throws {
        guard try db().run(sql, values + [.text(id.uuidString)]) == 1 else { throw StoreError.unknownDictation(id) }
    }
}
