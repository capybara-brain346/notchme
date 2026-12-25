import Foundation
import SQLite3

/// The usage in OpenCode's database, opened read-only. A schema that does not fit gives no usage.
enum OpenCodeUsage {
    /// The current table, then the legacy one.
    private static let tables = ["session_message", "message"]

    /// The messages since `since` and all messages of the `live` sessions. nil when the database is busy: keep the last result.
    static func read(_ database: URL, since: Date, live: [String]) -> [UsageRecord]? {
        guard FileManager.default.fileExists(atPath: database.path) else { return [] }

        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        guard sqlite3_open_v2(database.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { return [] }
        sqlite3_busy_timeout(db, Config.openCodeBusyMilliseconds)

        var records: [UsageRecord] = []

        for table in tables {
            // A migrated database holds a session in both tables: the current one counts.
            let done = Set(records.map(\.session))
            guard let rows = rows(db, table, since: since, live: live) else { return nil }

            records += rows.filter { !done.contains($0.session) }
        }

        return records
    }

    private static func rows(_ db: OpaquePointer?, _ table: String, since: Date, live: [String]) -> [UsageRecord]? {
        let value = { (path: String) in "COALESCE(json_extract(data, '$.\(path)'), 0)" }
        let tokens = ["tokens.input", "tokens.output", "tokens.reasoning", "tokens.cache.read", "tokens.cache.write"]
            .map(value).joined(separator: " + ")
        let marks = live.map { _ in "?" }.joined(separator: ",")
        // shortcut: a subagent session counts in today's total, not in the total of its parent session.
        let query = """
        SELECT session_id, time_created, \(tokens), \(value("cost")) FROM \(table)
        WHERE (time_created >= ? OR session_id IN (\(marks)))
        AND CASE WHEN json_valid(data) THEN json_extract(data, '$.tokens') END IS NOT NULL
        """

        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        // No such table or column.
        guard sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK else {
            return sqlite3_errcode(db) == SQLITE_BUSY ? nil : []
        }

        sqlite3_bind_int64(statement, 1, Int64(since.timeIntervalSince1970 * 1000))

        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (i, id) in live.enumerated() { sqlite3_bind_text(statement, Int32(i + 2), id, -1, transient) }

        var records: [UsageRecord] = []

        while true {
            let step = sqlite3_step(statement)
            if step == SQLITE_DONE { return records }
            guard step == SQLITE_ROW else { return nil }
            guard let session = sqlite3_column_text(statement, 0) else { continue }

            records.append(UsageRecord(
                source: "opencode", session: "opencode:\(String(cString: session))",
                date: Date(timeIntervalSince1970: Double(sqlite3_column_int64(statement, 1)) / 1000),
                tokens: Int(sqlite3_column_int64(statement, 2)), cost: sqlite3_column_double(statement, 3)))
        }
    }
}
