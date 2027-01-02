import Foundation

/// Versioned migrations. Append only: never edit one that has shipped.
/// Every column holding words is a sealed BLOB.
enum Schema {
    static let migrations: [[String]] = [
        [
            "CREATE TABLE meta (name TEXT PRIMARY KEY, value BLOB NOT NULL)",
            """
            CREATE TABLE dictations (
                id TEXT PRIMARY KEY, started_at REAL NOT NULL, target BLOB,
                raw_text BLOB, final_text BLOB, final_source TEXT,
                speech_provider TEXT, cleanup_provider TEXT, outcome TEXT)
            """,
            "CREATE INDEX dictations_started ON dictations (started_at)",
            "CREATE TABLE dictionary (id TEXT PRIMARY KEY, body BLOB NOT NULL, created_at REAL NOT NULL, last_used_at REAL)",
            "CREATE TABLE snippets (id TEXT PRIMARY KEY, body BLOB NOT NULL, created_at REAL NOT NULL, last_used_at REAL)",
            "CREATE TABLE settings (id INTEGER PRIMARY KEY CHECK (id = 1), version INTEGER NOT NULL, body BLOB NOT NULL)",
        ],
        [
            // No foreign key: these rows hold no words and have their own 30-day life.
            """
            CREATE TABLE performance_log (
                dictation_id TEXT PRIMARY KEY, recorded_at REAL NOT NULL,
                speech_provider TEXT, cleanup_provider TEXT,
                first_audio INTEGER, audio_end INTEGER, transcript INTEGER,
                cleanup_start INTEGER, cleanup_end INTEGER, inserted INTEGER)
            """,
            "CREATE TABLE cloud_spend (id INTEGER PRIMARY KEY, recorded_at REAL NOT NULL, provider TEXT NOT NULL, micro_aud INTEGER NOT NULL)",
        ],
        [
            // Lets history lists leave out empty rows in SQL, before their limit applies.
            "ALTER TABLE dictations ADD COLUMN has_audio INTEGER NOT NULL DEFAULT 0",
            // Spend moved to its own file, which deleting history leaves alone.
            "DROP TABLE cloud_spend",
        ],
    ]

    static func version(of db: Database) throws -> Int {
        Int(try db.query("PRAGMA user_version").first?.first?.int ?? 0)
    }

    static func migrate(_ db: Database) throws {
        try db.transaction {
            // Read inside the write lock, so two openers cannot both migrate.
            let current = try version(of: db)
            guard current <= migrations.count else { throw StoreError.newerVersion(current) }
            for (index, statements) in migrations.enumerated().dropFirst(current) {
                for sql in statements { try db.run(sql) }
                try db.run("PRAGMA user_version = \(index + 1)")
            }
        }
    }
}
