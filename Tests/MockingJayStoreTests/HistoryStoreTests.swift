import MockingJayCore
import Foundation
import Testing
@testable import MockingJayStore

@Suite struct HistoryStoreTests {
    @Test func roundTripSurvivesReopening() async throws {
        let fixture = Fixture()
        let id = UUID()
        let first = try fixture.open()
        let target = InsertionTarget(bundleID: "com.example.mail", appName: "Mail", processID: 1, category: .email)
        try await first.begin(id: id, startedAt: fixture.clock.now, target: target)
        try await first.appendAudio(id: id, tone(1600))
        try await first.appendAudio(id: id, tone(40_000)) // split into several chunks
        try await first.saveRaw(id: id, text: "um hello there", speechProvider: "parakeet")
        try await first.saveFinal(id: id, text: "Hello there.", source: .cleanup, cleanupProvider: "gemma")
        try await first.saveOutcome(id: id, .inserted)
        var timings = DictationTimings()
        timings.firstAudio = 90
        timings.inserted = 640
        try await first.saveTimings(id: id, timings)

        let store = try fixture.open()
        let record = try #require(try await store.record(id: id))
        #expect(record.rawText == "um hello there")
        #expect(record.finalText == "Hello there.")
        #expect(record.finalSource == .cleanup)
        #expect(record.cleanupProvider == "gemma")
        #expect(record.outcome == .inserted)
        #expect(record.target == StoredTarget(bundleID: "com.example.mail", appName: "Mail", category: .email))
        #expect(record.hasAudio)
        let audio = try #require(try await store.audio(id: id))
        #expect(audio.samples.count == 41_600)
        #expect(audio.isComplete)
        #expect(audio.samples[0] == 16_384 && audio.samples[1] == -16_384)
        let wav = try #require(try await store.wav(id: id))
        #expect(wav.count == 44 + 83_200)
        #expect(wav.prefix(4) == Data("RIFF".utf8))
        let entry = try #require(try await store.performanceLog().first)
        #expect(entry.timings == timings)
        #expect(entry.speechProvider == "parakeet" && entry.cleanupProvider == "gemma")
    }

    @Test func unknownDictationThrows() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        let id = UUID()
        await #expect(throws: StoreError.unknownDictation(id)) {
            try await store.saveRaw(id: id, text: "x", speechProvider: "p")
        }
        await #expect(throws: StoreError.unknownDictation(id)) { try await store.appendAudio(id: id, tone(10)) }
        await #expect(throws: StoreError.unknownDictation(id)) { try await store.saveTimings(id: id, .init()) }
    }

    @Test func wrongOrMissingKeyFailsLoudly() async throws {
        let fixture = Fixture()
        try await fixture.open().add("secret words", at: fixture.clock.now)
        let key = try #require(try fixture.secrets.read(.databaseKey))

        try fixture.secrets.write(Data(repeating: 7, count: 32), for: .databaseKey)
        #expect(throws: StoreError.wrongKey) { try fixture.open() }

        try fixture.secrets.delete(.databaseKey)
        #expect(throws: StoreError.keyMissing) { try fixture.open() }
        #expect(try fixture.secrets.read(.databaseKey) == nil) // no replacement was minted

        try fixture.secrets.write(key, for: .databaseKey)
        #expect(try await fixture.open().recent().first?.rawText == "secret words")
    }

    @Test func orphanedAudioWithoutAKeyIsNotGivenANewOne() async throws {
        let fixture = Fixture()
        try await fixture.open().add("x", at: fixture.clock.now)
        for file in fixture.files() where file.lastPathComponent.hasPrefix("history") {
            try FileManager.default.removeItem(at: file)
        }
        try fixture.secrets.delete(.databaseKey)
        #expect(throws: StoreError.keyMissing) { try fixture.open() }
    }

    @Test func tamperedTextFailsLoudly() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        let one = try await store.add("one", at: fixture.clock.now)
        let two = try await store.add("two", at: fixture.clock.now)
        let db = try Database(path: fixture.directory.appendingPathComponent("history.sqlite").path)
        // A sealed value moved to another row must not open.
        try db.run("UPDATE dictations SET raw_text = (SELECT raw_text FROM dictations WHERE id = ?) WHERE id = ?",
                   [.text(one.uuidString), .text(two.uuidString)])
        await #expect(throws: StoreError.corrupted("unseal")) { try await store.record(id: two) }
    }

    @Test func migratesFromVersionOne() async throws {
        let fixture = Fixture()
        try FileManager.default.createDirectory(at: fixture.directory, withIntermediateDirectories: true)
        let key = Data(repeating: 3, count: 32)
        try fixture.secrets.write(key, for: .databaseKey)
        let cipher = try testCipher(key)
        let id = UUID()
        let crashed = UUID()
        do {
            let db = try Database(path: fixture.directory.appendingPathComponent("history.sqlite").path)
            for sql in Schema.migrations[0] { try db.run(sql) }
            try db.run("PRAGMA user_version = 1")
            try db.run("INSERT INTO meta VALUES ('key_check', ?)",
                       [.blob(try cipher.seal(HistoryStore.keyCheckPlaintext, context: HistoryStore.keyCheckContext))])
            let sealed = try cipher.seal(Data("old words".utf8),
                                         context: Data("dictations.raw_text:\(id.uuidString)".utf8))
            try db.run("INSERT INTO dictations (id, started_at, raw_text) VALUES (?, 1, ?)",
                       [.text(id.uuidString), .blob(sealed)])
            try db.run("INSERT INTO dictations (id, started_at) VALUES (?, 2)", [.text(crashed.uuidString)])
            try FileManager.default.createDirectory(at: fixture.audioFile(crashed).deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try AudioWriter(url: fixture.audioFile(crashed), id: crashed, cipher: cipher).append(tone(100).samples)
        }
        let store = try fixture.open()
        #expect(try await store.record(id: id)?.rawText == "old words")
        #expect(try await store.unfinished().map(\.id) == [crashed])
        try await store.saveTimings(id: id, .init())
        try await store.recordSpend(aud: 1, provider: "cerebras")
        let db = try Database(path: fixture.directory.appendingPathComponent("history.sqlite").path)
        #expect(try Schema.version(of: db) == Schema.migrations.count)
        #expect(try db.query("PRAGMA journal_mode").first?.first?.text == "wal")
    }

    @Test func refusesANewerDatabase() async throws {
        let fixture = Fixture()
        _ = try fixture.open()
        let db = try Database(path: fixture.directory.appendingPathComponent("history.sqlite").path)
        try db.run("PRAGMA user_version = 99")
        #expect(throws: StoreError.newerVersion(99)) { try fixture.open() }
    }

    @Test(arguments: [1, 3, 5, 100])
    func truncatedTailRecoversToTheLastWholeChunk(cut: Int) async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        let id = UUID()
        try await store.begin(id: id, startedAt: fixture.clock.now, target: nil)
        try await store.appendAudio(id: id, tone(1600))
        try await store.appendAudio(id: id, tone(1600))
        let data = try Data(contentsOf: fixture.audioFile(id))
        try data.dropLast(cut).write(to: fixture.audioFile(id))

        // A fresh store stands in for the app after a crash, and can carry on appending.
        let reopened = try fixture.open()
        var audio = try #require(try await reopened.audio(id: id))
        #expect(audio.samples.count == 1600)
        #expect(!audio.isComplete)
        try await reopened.appendAudio(id: id, tone(800))
        audio = try #require(try await reopened.audio(id: id))
        #expect(audio.samples.count == 2400)
        #expect(audio.isComplete)
    }

    @Test func corruptedOrGarbageTailIsDropped() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        let id = UUID()
        try await store.begin(id: id, startedAt: fixture.clock.now, target: nil)
        try await store.appendAudio(id: id, tone(1600))
        let oneChunk = try Data(contentsOf: fixture.audioFile(id)).count
        try await store.appendAudio(id: id, tone(1600))
        var data = try Data(contentsOf: fixture.audioFile(id))
        data[oneChunk + 20] ^= 0xFF
        try data.write(to: fixture.audioFile(id))
        var audio = try #require(try await store.audio(id: id))
        #expect(audio.samples.count == 1600 && !audio.isComplete)

        try (data.prefix(oneChunk) + Data(repeating: 0xFF, count: 64)).write(to: fixture.audioFile(id))
        audio = try #require(try await store.audio(id: id))
        #expect(audio.samples.count == 1600 && !audio.isComplete)
    }

    @Test func audioIsReadableBeforeAnythingIsClosed() async throws {
        let fixture = Fixture()
        let writer = try fixture.open()
        let id = UUID()
        try await writer.begin(id: id, startedAt: fixture.clock.now, target: nil)
        for _ in 0..<10 { try await writer.appendAudio(id: id, tone(160)) }
        #expect(try await fixture.open().audio(id: id)?.samples.count == 1600)
        _ = writer
    }

    @Test func concurrentWrites() async throws {
        let fixture = Fixture()
        let stores = [try fixture.open(), try fixture.open()]
        let date = fixture.clock.now
        try await withThrowingTaskGroup(of: Void.self) { group in
            for index in 0..<40 {
                group.addTask {
                    try await stores[index % 2].add("dictation \(index)", at: date)
                }
            }
            try await group.waitForAll()
        }
        let records = try await stores[0].recent(limit: 100)
        #expect(Set(records.compactMap(\.rawText)) == Set((0..<40).map { "dictation \($0)" }))
    }

    @Test func recentSearchAndLastResult() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        let start = fixture.clock.now
        try await store.add("Café meeting on Tuesday", at: start)
        try await store.add("ring the plumber", at: start + 1)
        try await store.add("never mind", at: start + 2, outcome: .cancelled)
        #expect(try await store.recent(limit: 2).map(\.rawText) == ["never mind", "ring the plumber"])
        #expect(try await store.search("cafe").map(\.rawText) == ["Café meeting on Tuesday"])
        #expect(try await store.search("cafe", scanning: 2).isEmpty)
        #expect(try await store.search("").isEmpty)
        #expect(try await store.lastResult()?.bestText == "ring the plumber")
    }

    @Test func unfinishedDictationsWithAudio() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        let date = fixture.clock.now
        try await store.add("done", at: date)
        let crashed = try await store.add("half", at: date, outcome: nil)
        try await store.begin(id: UUID(), startedAt: date, target: nil) // no audio
        let headerOnly = UUID()
        try await store.begin(id: headerOnly, startedAt: date, target: nil)
        try await store.appendAudio(id: headerOnly, AudioChunk([]))
        #expect(try await fixture.open().unfinished().map(\.id) == [crashed])
    }

    @Test func audioAndTextRetention() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        let old = try await store.add("old", at: fixture.clock.now)
        try await store.saveTimings(id: old, .init())
        fixture.clock.advance(days: 13)
        let new = try await store.add("new", at: fixture.clock.now)
        try await store.purge()
        #expect(try await store.record(id: old)?.hasAudio == true)

        fixture.clock.advance(days: 2)
        let orphan = fixture.audioFile(UUID())
        try Data("x".utf8).write(to: orphan)
        try await store.purge()
        #expect(try await store.record(id: old)?.hasAudio == false)
        #expect(try await store.record(id: old)?.rawText == "old") // text kept until deleted
        #expect(try await store.record(id: new)?.hasAudio == true)
        #expect(!FileManager.default.fileExists(atPath: orphan.path))
        #expect(try await store.performanceLog().count == 1)

        var settings = AppSettings()
        settings.textRetentionDays = 10
        try await store.saveSettings(settings)
        fixture.clock.advance(days: 16)
        try await store.purge()
        #expect(try await store.recent().isEmpty)
        #expect(try await store.performanceLog().isEmpty)
    }

    @Test func audioRetentionNever() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        var settings = AppSettings()
        settings.audioRetention = .never
        try await store.saveSettings(settings)
        let done = try await store.add("done", at: fixture.clock.now)
        #expect(try await store.audio(id: done) == nil)

        let crashed = try await store.add("half", at: fixture.clock.now, outcome: nil)
        let failed = UUID()
        try await store.begin(id: failed, startedAt: fixture.clock.now, target: nil)
        try await store.appendAudio(id: failed, tone(100))
        try await store.saveOutcome(id: failed, .failed)
        try await store.purge()
        #expect(try await store.audio(id: failed) != nil)
        #expect(try await store.audio(id: crashed) != nil)
        fixture.clock.advance(days: 2)
        try await store.purge()
        #expect(try await store.audio(id: failed) == nil)
        #expect(try await store.audio(id: crashed) != nil)
    }

    @Test func deleteOne() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        let gone = try await store.add("gone", at: fixture.clock.now)
        let kept = try await store.add("kept", at: fixture.clock.now)
        try await store.delete(id: gone)
        #expect(try await store.recent().map(\.id) == [kept])
        #expect(!FileManager.default.fileExists(atPath: fixture.audioFile(gone).path))
    }

    @Test func noPlainTextOnDiskAndDeleteEverything() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        let words = ["zebracorn-raw", "zebracorn-final", "zebracorn-app", "zebracorn-term",
                     "zebracorn-heard", "zebracorn-phrase", "zebracorn-expansion"]
        let id = UUID()
        let target = InsertionTarget(bundleID: words[2], appName: words[2], processID: 1)
        try await store.begin(id: id, startedAt: fixture.clock.now, target: target)
        try await store.appendAudio(id: id, tone(1600))
        try await store.saveRaw(id: id, text: words[0], speechProvider: "parakeet")
        try await store.saveFinal(id: id, text: words[1], source: .rules, cleanupProvider: nil)
        try await store.addTerm(words[3], soundsLike: words[4])
        try await store.addSnippet(phrase: words[5], expansion: words[6])
        try await store.saveSettings(AppSettings())
        try fixture.secrets.write(Data("provider".utf8), for: .deepgramAPIKey)

        let pcm = Data([0x00, 0x40, 0x00, 0xC0, 0x00, 0x40, 0x00, 0xC0]) // the tone as Int16
        let needles = words.map { Data($0.utf8) } + [pcm]
        func leaks() throws -> Int {
            try fixture.files().reduce(0) { count, file in
                let data = try Data(contentsOf: file)
                return count + needles.filter { data.range(of: $0) != nil }.count
            }
        }
        #expect(fixture.files().count >= 3) // database, WAL and audio are all scanned
        #expect(try leaks() == 0)

        try await store.deleteEverything()
        #expect(fixture.files().isEmpty)
        #expect(try fixture.secrets.read(.databaseKey) == nil)
        #expect(try fixture.secrets.read(.deepgramAPIKey) != nil)
        await #expect(throws: StoreError.erased) { try await store.recent() }
        await #expect(throws: StoreError.erased) { try await store.appendAudio(id: id, tone(10)) }
        #expect(try await fixture.open().recent().isEmpty)
    }

    @Test func dictionaryAndSnippets() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        let first = try await store.addTerm("Parakeet")
        fixture.clock.advance(days: 1)
        let second = try await store.addTerm("Wollongong", soundsLike: "woollen gong")
        try await store.markTermUsed(id: first)
        #expect(try await store.dictionaryTerms().map(\.id) == [first, second])
        try await store.editTerm(id: second, term: "Woolloomooloo")
        #expect(try await store.dictionaryTerms().last?.term == "Woolloomooloo")
        try await store.removeTerm(id: first)
        #expect(try await store.dictionaryTerms().count == 1)
        await #expect(throws: StoreError.unknownItem(first)) { try await store.removeTerm(id: first) }

        let snippet = try await store.addSnippet(phrase: "my sign off", expansion: "Cheers")
        try await store.editSnippet(id: snippet, phrase: "sign off", expansion: "Regards")
        try await store.markSnippetUsed(id: snippet)
        let saved = try #require(try await fixture.open().snippets().first)
        #expect(saved.phrase == "sign off" && saved.expansion == "Regards" && saved.lastUsedAt != nil)
        try await store.removeSnippet(id: snippet)
        #expect(try await store.snippets().isEmpty)
    }

    @Test func defaultsAndSettingsRoundTrip() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        var settings = try await store.settings()
        #expect(!settings.cloudSpeechEnabled && !settings.cloudCleanupEnabled)
        #expect(settings.nothingLeavesThisMac)
        #expect(settings.cleanupLevel == .light)
        #expect(settings.hotkey == .fn && settings.hotkeyMode == .hold)
        #expect(settings.audioRetention == .days(14))
        #expect(settings.textRetentionDays == nil)

        settings.cloudSpeechEnabled = true
        #expect(!settings.allowsCloudSpeech)
        settings.nothingLeavesThisMac = false
        #expect(settings.allowsCloudSpeech && !settings.allowsCloudCleanup)
        try await store.saveSettings(settings)
        #expect(try await fixture.open().settings() == settings)

        let partial = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"hotkey":"rightOption"}"#.utf8))
        #expect(partial.hotkey == .rightOption && partial.nothingLeavesThisMac)
    }

    @Test func monthlySpendWarnsAndStops() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        #expect(try await store.monthlySpend() == SpendStatus(totalAUD: 0))
        for _ in 0..<99 { try await store.recordSpend(aud: 0.1, provider: "cerebras") }
        #expect(try await store.monthlySpend().level == .ok)
        try await store.recordSpend(aud: 0.1, provider: "cerebras")
        #expect(try await store.monthlySpend().level == .warn)
        try await store.recordSpend(aud: 13, provider: "deepgram")
        #expect(try await store.monthlySpend() == SpendStatus(totalAUD: 23))
        #expect(try await store.monthlySpend().level == .stop)
        fixture.clock.advance(days: 32)
        #expect(try await store.monthlySpend().totalAUD == 0)
    }

    @Test func discardRemovesEveryTraceForGood() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        let date = fixture.clock.now
        let id = try await store.add("stray", at: date, outcome: nil)
        try await store.saveTimings(id: id, .init())

        func expectGone() async throws {
            #expect(try await store.record(id: id) == nil)
            #expect(try await store.performanceLog().isEmpty)
            #expect(!FileManager.default.fileExists(atPath: fixture.audioFile(id).path))
        }
        try await store.discard(id: id)
        try await expectGone()

        try await store.begin(id: id, startedAt: date, target: nil)
        try await store.appendAudio(id: id, tone(100))
        try await store.saveRaw(id: id, text: "late", speechProvider: "p")
        try await store.saveFinal(id: id, text: "late", source: .rules, cleanupProvider: nil)
        try await store.saveOutcome(id: id, .inserted)
        try await store.saveTimings(id: id, .init())
        try await expectGone()

        try await store.discard(id: id)
        let unknown = UUID()
        try await store.discard(id: unknown)
        try await store.begin(id: unknown, startedAt: date, target: nil)
        #expect(try await store.record(id: unknown) == nil)
    }

    @Test func emptyRowsDoNotCrowdOutHistory() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        let start = fixture.clock.now
        let real = try await store.add("real", at: start)
        // Newer than the real one: cancelled with audio only, cancelled and empty, and discarded.
        let cancelled = UUID()
        try await store.begin(id: cancelled, startedAt: start + 1, target: nil)
        try await store.appendAudio(id: cancelled, tone(100))
        try await store.saveOutcome(id: cancelled, .cancelled)
        for (offset, outcome) in [DictationOutcome.cancelled, .noSpeech].enumerated() {
            let empty = UUID()
            try await store.begin(id: empty, startedAt: start + 2 + Double(offset), target: nil)
            try await store.saveOutcome(id: empty, outcome)
        }
        try await store.add("stray", at: start + 5, outcome: .discarded)

        #expect(try await store.recent(limit: 1).map(\.id) == [real])
        #expect(try await store.recent(limit: 2, includingCancelled: true).map(\.id) == [cancelled, real])
        #expect(try await store.lastResult()?.id == real)
        #expect(try await store.search("real", scanning: 1).map(\.id) == [real])
        #expect(try await store.record(id: cancelled) != nil)
    }

    @Test func damagedRowsAreSkippedAndCounted() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        let start = fixture.clock.now
        let good = try await store.add("good words", at: start, outcome: nil)
        let bad = try await store.add("bad words", at: start + 1, outcome: nil)
        let odd = try await store.add("odd words", at: start + 2)
        try await store.addTerm("Kept")
        let broken = try await store.addTerm("Broken")
        let db = try Database(path: fixture.directory.appendingPathComponent("history.sqlite").path)
        try db.run("UPDATE dictations SET raw_text = x'00112233' WHERE id = ?", [.text(bad.uuidString)])
        try db.run("UPDATE dictations SET raw_text = 'not sealed' WHERE id = ?", [.text(odd.uuidString)])
        try db.run("UPDATE dictionary SET body = x'00' WHERE id = ?", [.text(broken.uuidString)])

        #expect(try await store.recent(limit: 1).map(\.id) == [good])
        #expect(try await store.search("words").map(\.id) == [good])
        #expect(try await store.lastResult()?.id == good)
        #expect(try await store.unfinished().map(\.id) == [good])
        #expect(await store.skippedRowCount == 2) // each row once, however often it is met
        #expect(try await store.dictionaryTerms().map(\.term) == ["Kept"])
        #expect(await store.skippedRowCount == 3)
        try await store.delete(id: bad)
        #expect(await store.skippedRowCount == 2)

        try fixture.secrets.write(Data(repeating: 9, count: 32), for: .databaseKey)
        #expect(throws: StoreError.wrongKey) { try fixture.open() }
    }

    @Test func spendSurvivesDeletingEverything() async throws {
        let fixture = Fixture()
        let first = try fixture.open()
        try await first.recordSpend(aud: 12, provider: "cerebras")
        try await first.deleteEverything()
        let second = try fixture.open()
        #expect(try await second.monthlySpend().totalAUD == 12)
        try HistoryStore.erase(directory: fixture.directory, secrets: fixture.secrets)
        #expect(try await fixture.open().monthlySpend().totalAUD == 12)
    }

    @Test func unreadableSpendIsNotZero() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        let ledger = fixture.directory.appendingPathComponent(SpendLedger.fileName)
        try Data(repeating: 0x5A, count: 4096).write(to: ledger)
        await #expect(throws: StoreError.self) { try await store.monthlySpend() }
        await #expect(throws: StoreError.self) { try await store.recordSpend(aud: 1, provider: "p") }
        // Even once readable again, a charge is missing from this run's total.
        try FileManager.default.removeItem(at: ledger)
        await #expect(throws: StoreError.self) { try await store.monthlySpend() }
        #expect(try await fixture.open().monthlySpend().totalAUD == 0)
    }

    @Test func marksTermsUsedIgnoringCase() async throws {
        let fixture = Fixture()
        let store = try fixture.open()
        try await store.addTerm("Parakeet")
        try await store.addTerm("Wollongong")
        try await store.addTerm("Unused")
        try await store.markTermsUsed(["parakeet", "WOLLONGONG", "missing"])
        let used = try await store.dictionaryTerms().filter { $0.lastUsedAt != nil }.map(\.term)
        #expect(Set(used) == ["Parakeet", "Wollongong"])
    }
}
