import MockingJayCore
import Foundation

extension HistoryStore {
    private static var recordColumns: String {
        "id, started_at, target, raw_text, final_text, final_source, speech_provider, cleanup_provider, outcome"
    }

    // MARK: History

    /// Rows worth listing: those with text, or with audio that was not cancelled unless asked for.
    /// Discarded rows never show. Applied in SQL, so hidden rows do not use up a limit.
    private static func listed(includingCancelled: Bool) -> String {
        let cancelled = includingCancelled ? "" : "AND outcome IS NOT 'cancelled'"
        return """
            outcome IS NOT 'discarded'
            AND (raw_text IS NOT NULL OR final_text IS NOT NULL OR (has_audio = 1 \(cancelled)))
            """
    }

    /// Newest first. Pass `includingCancelled` to also get cancelled dictations that only have audio,
    /// for example in a history window that offers retry.
    public func recent(limit: Int = 50, includingCancelled: Bool = false) throws -> [DictationRecord] {
        try records("WHERE \(Self.listed(includingCancelled: includingCancelled))", limit: limit)
    }

    /// Any row, listed or not. Throws if this one is damaged.
    public func record(id: UUID) throws -> DictationRecord? {
        try db().query("SELECT \(Self.recordColumns) FROM dictations WHERE id = ?", [.text(id.uuidString)])
            .first.map(decode)
    }

    /// Text is encrypted, so SQL cannot search it: the newest `scanning` dictations are decrypted and
    /// filtered in memory, ignoring case and accents. Anything older is not found.
    public func search(_ query: String, limit: Int = 50, scanning: Int = 2000,
                       includingCancelled: Bool = false) throws -> [DictationRecord] {
        guard !query.isEmpty else { return [] }
        var found: [DictationRecord] = []
        for record in try recent(limit: scanning, includingCancelled: includingCancelled) where found.count < limit {
            let matches = [record.finalText, record.rawText].contains {
                $0?.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
            if matches { found.append(record) }
        }
        return found
    }

    /// The newest text worth pasting again.
    public func lastResult() throws -> DictationRecord? {
        try records("""
            WHERE (raw_text IS NOT NULL OR final_text IS NOT NULL)
            AND (outcome IS NULL OR outcome NOT IN ('cancelled', 'discarded', 'noSpeech'))
            """, limit: 1).first
    }

    /// Dictations a crash left without an outcome, which still have audio worth offering back.
    /// Call at launch, before recording starts.
    public func unfinished() throws -> [DictationRecord] {
        try records("WHERE outcome IS NULL AND has_audio = 1", limit: .max).filter { record in
            guard record.hasAudio else { return false }
            do {
                guard let audio = try audio(id: record.id) else { return false }
                if audio.samples.isEmpty, !audio.isComplete { damagedRows.insert(record.id.uuidString) }
                return !audio.samples.isEmpty
            } catch {
                damagedRows.insert(record.id.uuidString)
                return false
            }
        }
    }

    /// Audio for retry or playback. Nil when none was kept.
    public func audio(id: UUID) throws -> AudioRecording? {
        _ = try db()
        let url = audioURL(id)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let result = AudioFormat.read(try Data(contentsOf: url), id: id, cipher: cipher)
        return AudioRecording(samples: result.samples, isComplete: result.isComplete)
    }

    /// A WAV file held only in memory, so no plain audio reaches the disk.
    public func wav(id: UUID) throws -> Data? {
        try audio(id: id)?.wav()
    }

    /// Newest first. Damaged rows are counted and passed over, so they neither fail the list
    /// nor take up a place in it.
    private func records(_ clause: String, limit: Int) throws -> [DictationRecord] {
        var found: [DictationRecord] = []
        var offset = 0
        while found.count < limit {
            let page = min(limit - found.count, 500)
            let rows = try db().query("""
                SELECT \(Self.recordColumns) FROM dictations \(clause)
                ORDER BY started_at DESC, rowid DESC LIMIT ? OFFSET ?
                """, [.int(Int64(page)), .int(Int64(offset))])
            for row in rows {
                if let record = readable(row[0].text, { try decode(row) }) { found.append(record) }
            }
            if rows.count < page { break }
            offset += page
        }
        return found
    }

    /// Nil, and counted, when a row will not open. The key was proved at launch, so this is damage.
    private func readable<T>(_ rowID: String?, _ read: () throws -> T) -> T? {
        do {
            return try read()
        } catch {
            damagedRows.insert(rowID ?? "")
            return nil
        }
    }

    private func decode(_ row: [SQLValue]) throws -> DictationRecord {
        guard let id = row[0].text.flatMap(UUID.init(uuidString:)), let started = row[1].real else {
            throw StoreError.corrupted("dictation row")
        }
        func open(_ index: Int, _ column: String) throws -> Data? {
            if case .null = row[index] { return nil }
            guard let data = try unseal(row[index], column, id) else { throw StoreError.corrupted(column) }
            return data
        }
        return DictationRecord(
            id: id,
            startedAt: Date(timeIntervalSince1970: started),
            target: try open(2, "dictations.target").map { try JSONDecoder().decode(StoredTarget.self, from: $0) },
            rawText: try open(3, "dictations.raw_text").map { String(decoding: $0, as: UTF8.self) },
            finalText: try open(4, "dictations.final_text").map { String(decoding: $0, as: UTF8.self) },
            finalSource: row[5].text.flatMap(FinalTextSource.init(rawValue:)),
            speechProvider: row[6].text,
            cleanupProvider: row[7].text,
            outcome: row[8].text.flatMap(DictationOutcome.init(rawValue:)),
            hasAudio: FileManager.default.fileExists(atPath: audioURL(id).path))
    }

    // MARK: Dictionary

    private struct TermBody: Codable { var term: String; var soundsLike: String? }
    private struct SnippetBody: Codable { var phrase: String; var expansion: String }

    /// Most recently used first, which is also the order to pick vocabulary in.
    public func dictionaryTerms() throws -> [DictionaryTerm] {
        try items("dictionary", TermBody.self).map {
            DictionaryTerm(id: $0.id, term: $0.body.term, soundsLike: $0.body.soundsLike, lastUsedAt: $0.lastUsed)
        }
    }

    @discardableResult
    public func addTerm(_ term: String, soundsLike: String? = nil) throws -> UUID {
        try addItem("dictionary", TermBody(term: term, soundsLike: soundsLike))
    }

    public func editTerm(id: UUID, term: String, soundsLike: String? = nil) throws {
        try editItem("dictionary", id, TermBody(term: term, soundsLike: soundsLike))
    }

    public func removeTerm(id: UUID) throws { try removeItem("dictionary", id) }
    public func markTermUsed(id: UUID) throws { try markUsed("dictionary", id) }

    /// Marks every dictionary entry whose term is in `terms`, ignoring case. Others are ignored.
    public func markTermsUsed(_ terms: [String]) throws {
        let wanted = Set(terms.map { $0.lowercased() })
        guard !wanted.isEmpty else { return }
        let matches = try dictionaryTerms().filter { wanted.contains($0.term.lowercased()) }
        try db().transaction {
            for match in matches { try markUsed("dictionary", match.id) }
        }
    }

    // MARK: Snippets

    public func snippets() throws -> [Snippet] {
        try items("snippets", SnippetBody.self).map {
            Snippet(id: $0.id, phrase: $0.body.phrase, expansion: $0.body.expansion, lastUsedAt: $0.lastUsed)
        }
    }

    @discardableResult
    public func addSnippet(phrase: String, expansion: String) throws -> UUID {
        try addItem("snippets", SnippetBody(phrase: phrase, expansion: expansion))
    }

    public func editSnippet(id: UUID, phrase: String, expansion: String) throws {
        try editItem("snippets", id, SnippetBody(phrase: phrase, expansion: expansion))
    }

    public func removeSnippet(id: UUID) throws { try removeItem("snippets", id) }
    public func markSnippetUsed(id: UUID) throws { try markUsed("snippets", id) }

    // `table` is always one of the two literals above.
    private func items<Body: Decodable>(_ table: String, _: Body.Type) throws
        -> [(id: UUID, body: Body, lastUsed: Date?)] {
        try db().query("""
            SELECT id, body, last_used_at FROM \(table)
            ORDER BY last_used_at IS NULL, last_used_at DESC, created_at DESC
            """).compactMap { row in
            readable(row[0].text) {
                guard let id = row[0].text.flatMap(UUID.init(uuidString:)),
                      let data = try unseal(row[1], "\(table).body", id) else { throw StoreError.corrupted(table) }
                return (id, try JSONDecoder().decode(Body.self, from: data),
                        row[2].real.map(Date.init(timeIntervalSince1970:)))
            }
        }
    }

    private func addItem(_ table: String, _ body: some Encodable) throws -> UUID {
        let id = UUID()
        try db().run("INSERT INTO \(table) (id, body, created_at) VALUES (?, ?, ?)",
                     [.text(id.uuidString), try seal(JSONEncoder().encode(body), "\(table).body", id),
                      .real(now().timeIntervalSince1970)])
        return id
    }

    private func editItem(_ table: String, _ id: UUID, _ body: some Encodable) throws {
        let sealed = try seal(JSONEncoder().encode(body), "\(table).body", id)
        guard try db().run("UPDATE \(table) SET body = ? WHERE id = ?", [sealed, .text(id.uuidString)]) == 1 else {
            throw StoreError.unknownItem(id)
        }
    }

    private func removeItem(_ table: String, _ id: UUID) throws {
        guard try db().run("DELETE FROM \(table) WHERE id = ?", [.text(id.uuidString)]) == 1 else {
            throw StoreError.unknownItem(id)
        }
    }

    private func markUsed(_ table: String, _ id: UUID) throws {
        guard try db().run("UPDATE \(table) SET last_used_at = ? WHERE id = ?",
                           [.real(now().timeIntervalSince1970), .text(id.uuidString)]) == 1 else {
            throw StoreError.unknownItem(id)
        }
    }

    // MARK: Settings

    private static var settingsContext: Data { Data("settings.body".utf8) }

    /// The defaults until something is saved.
    public func settings() throws -> AppSettings {
        guard let row = try db().query("SELECT version, body FROM settings WHERE id = 1").first else {
            return AppSettings()
        }
        let version = Int(row[0].int ?? 0)
        guard version <= AppSettings.currentVersion else { throw StoreError.newerVersion(version) }
        guard let blob = row[1].blob else { throw StoreError.corrupted("settings") }
        return try JSONDecoder().decode(AppSettings.self,
                                        from: cipher.unseal(blob, context: Self.settingsContext))
    }

    public func saveSettings(_ settings: AppSettings) throws {
        let sealed = try cipher.seal(JSONEncoder().encode(settings), context: Self.settingsContext)
        try db().run("INSERT OR REPLACE INTO settings (id, version, body) VALUES (1, ?, ?)",
                     [.int(Int64(AppSettings.currentVersion)), .blob(sealed)])
    }

    // MARK: Logs

    public func performanceLog(limit: Int = 500) throws -> [PerformanceEntry] {
        try db().query("SELECT * FROM performance_log ORDER BY recorded_at DESC LIMIT ?", [.int(Int64(limit))])
            .compactMap { row in
                guard let id = row[0].text.flatMap(UUID.init(uuidString:)), let at = row[1].real else { return nil }
                var timings = DictationTimings()
                timings.firstAudio = row[4].int.map { Int($0) }
                timings.audioEnd = row[5].int.map { Int($0) }
                timings.transcript = row[6].int.map { Int($0) }
                timings.cleanupStart = row[7].int.map { Int($0) }
                timings.cleanupEnd = row[8].int.map { Int($0) }
                timings.inserted = row[9].int.map { Int($0) }
                return PerformanceEntry(dictationID: id, recordedAt: Date(timeIntervalSince1970: at),
                                        speechProvider: row[2].text, cleanupProvider: row[3].text, timings: timings)
            }
    }

    /// Adds an estimated cloud charge. Stored in millionths of a dollar so totals do not drift.
    public func recordSpend(aud: Double, provider: String) throws {
        guard aud.isFinite, aud > 0 else { return }
        do {
            _ = try db()
            try SpendLedger(directory: directory)
                .add(microAUD: Int64((aud * 1_000_000).rounded()), provider: provider, month: month())
        } catch {
            lostSpend = true
            throw error
        }
    }

    /// This calendar month's estimate, with whether to warn or stop using the cloud.
    /// Throwing means the spend is unknown, which is not zero: do not use the cloud.
    public func monthlySpend() throws -> SpendStatus {
        _ = try db()
        guard !lostSpend else { throw StoreError.corrupted("spend") }
        let total = try SpendLedger(directory: directory).total(month: month())
        return SpendStatus(totalAUD: Double(total) / 1_000_000)
    }

    private func month() throws -> String {
        let parts = calendar.dateComponents([.year, .month], from: now())
        guard let year = parts.year, let month = parts.month else { throw StoreError.corrupted("calendar") }
        return "\(year)-\(month)"
    }
}
