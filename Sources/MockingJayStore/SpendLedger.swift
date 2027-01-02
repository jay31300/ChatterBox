import Foundation

/// Monthly cloud totals, kept apart from history so that deleting history cannot reset the spending limit.
/// Holds months, provider names and amounts only, and needs no key.
struct SpendLedger {
    static let fileName = "cloud-spend.sqlite"

    let url: URL

    init(directory: URL) { url = directory.appendingPathComponent(Self.fileName) }

    func add(microAUD: Int64, provider: String, month: String) throws {
        try open().run("""
            INSERT INTO spend (month, provider, micro_aud) VALUES (?, ?, ?)
            ON CONFLICT (month, provider) DO UPDATE SET micro_aud = micro_aud + excluded.micro_aud
            """, [.text(month), .text(provider), .int(microAUD)])
    }

    /// Zero only when there is no record. A record that cannot be read throws.
    func total(month: String) throws -> Int64 {
        if access(url.path, F_OK) != 0, errno == ENOENT { return 0 }
        let rows = try open().query("SELECT COALESCE(SUM(micro_aud), 0) FROM spend WHERE month = ?", [.text(month)])
        guard let total = rows.first?.first?.int else { throw StoreError.corrupted("spend") }
        return total
    }

    private func open() throws -> Database {
        let db = try Database(path: url.path)
        try db.run("PRAGMA synchronous = FULL")
        try db.run("PRAGMA fullfsync = ON")
        try db.run("""
            CREATE TABLE IF NOT EXISTS spend (month TEXT NOT NULL, provider TEXT NOT NULL,
                micro_aud INTEGER NOT NULL, PRIMARY KEY (month, provider))
            """)
        return db
    }
}
