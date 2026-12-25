import Testing
import Foundation
import SQLite3
@testable import NotchmeCore

struct UsageTests {
    let home: URL
    let now = Date.now

    init() throws {
        home = FileManager.default.temporaryDirectory.appendingPathComponent("notchme-usage-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    }

    var time: String { now.ISO8601Format() }

    func append(_ path: String, _ text: String) throws {
        let url = home.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let old = (try? Data(contentsOf: url)) ?? Data()
        try (old + Data(text.utf8)).write(to: url)
    }

    func claude(_ id: String, output: Int, session: String = "s1") -> String {
        #"{"sessionId":"\#(session)","timestamp":"\#(time)","requestId":"r","message":{"id":"\#(id)","usage":{"input_tokens":1,"output_tokens":\#(output),"cache_read_input_tokens":2}}}"# + "\n"
    }

    @Test func aRepeatedMessageCountsOnceAndAPartialLineWaits() async throws {
        let reader = UsageReader(home: home)
        let next = claude("m2", output: 100)
        try append(".claude/projects/p/s1.jsonl", claude("m1", output: 1) + claude("m1", output: 7) + String(next.prefix(40)))

        #expect(await reader.refresh(live: []).today["claude"]?.tokens == 10)

        // The rest of the line arrives, and another file repeats m1: the last record wins.
        try append(".claude/projects/p/s1.jsonl", String(next.dropFirst(40)))
        try append(".claude/projects/p/s1/subagents/agent-a.jsonl", claude("m1", output: 17))

        let snapshot = await reader.refresh(live: [])
        #expect(snapshot.today["claude"]?.tokens == 20 + 103)
        #expect(snapshot.sessions["claude:s1"]?.tokens == 20 + 103)
    }

    @Test func aLimitIsUnknownAfterItsResetOrWhenOld() async {
        let resets = now.addingTimeInterval(7200).timeIntervalSince1970
        let payload = JSON.parse(Data(#"{"session_id":"s1","cost":{"total_cost_usd":0.5},"rate_limits":{"five_hour":{"used_percentage":42,"resets_at":\#(resets)}}}"#.utf8))!

        let snapshot = await UsageReader(home: home).statusLine(payload, now: now)
        let reading = snapshot.limits["claude"]?[.fiveHour]

        #expect(reading?.percent(at: now) == 42)
        #expect(reading?.percent(at: now.addingTimeInterval(Config.usageStaleAfter + 1)) == nil)
        #expect(LimitReading(usedPercent: 42, resetsAt: now, readAt: now).percent(at: now) == nil)
        #expect(snapshot.sessions["claude:s1"]?.cost == 0.5)
        #expect(snapshot.today["claude"] == nil)
    }

    @Test func aLowerReadingReplacesOnlyAnExpiredOne() async {
        let reader = UsageReader(home: home)
        let resets = now.addingTimeInterval(Config.usageStaleAfter * 3).timeIntervalSince1970
        let payload = { (used: Int) in
            JSON.parse(Data(#"{"rate_limits":{"five_hour":{"used_percentage":\#(used),"resets_at":\#(resets)}}}"#.utf8))!
        }

        _ = await reader.statusLine(payload(42), now: now)
        #expect(await reader.statusLine(payload(10), now: now).limits["claude"]?[.fiveHour]?.usedPercent == 42)

        let later = now.addingTimeInterval(Config.usageStaleAfter + 1)
        #expect(await reader.statusLine(payload(10), now: later).limits["claude"]?[.fiveHour]?.usedPercent == 10)
    }

    @Test func codexWindowsGoByLengthAndARepeatedCountAddsNothing() async throws {
        let count = { (total: Int, last: Int) in
            #"{"timestamp":"\#(time)","type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"total_tokens":\#(total)},"last_token_usage":{"total_tokens":\#(last)}},"rate_limits":{"primary":{"used_percent":7,"window_minutes":10080,"resets_at":2000000000},"secondary":{"used_percent":3,"window_minutes":300,"resets_at":2000000000}}}}"# + "\n"
        }
        let id = "0199aaaa-bbbb-cccc-dddd-eeeeffff0000"
        try append(".codex/sessions/2026/01/01/rollout-2026-01-01T00-00-00-\(id).jsonl", count(100, 100) + count(100, 100) + count(150, 50))

        let snapshot = await UsageReader(home: home).refresh(live: [])

        #expect(snapshot.sessions["codex:\(id)"]?.tokens == 150)
        #expect(snapshot.limits["codex"]?[.fiveHour]?.usedPercent == 3)
        #expect(snapshot.limits["codex"]?[.sevenDay]?.usedPercent == 7)
    }

    @Test func piReportsItsTokensAndCost() async throws {
        let line = #"{"type":"message","id":"e1","timestamp":"\#(time)","message":{"usage":{"input":1,"output":2,"totalTokens":9,"cost":{"total":0.25}}}}"# + "\n"
        try append(".pi/agent/sessions/--p--/2026-01-01T00-00-00_abc.jsonl", line)

        #expect(await UsageReader(home: home).refresh(live: []).sessions["pi:abc"] == UsageTotals(tokens: 9, cost: 0.25))
    }

    @Test func openCodeReadsBothTablesOnceAndIgnoresAnUnknownSchema() throws {
        let url = home.appendingPathComponent("opencode.db")
        let ms = Int(now.timeIntervalSince1970 * 1000)
        let data = #"{"cost":0.5,"tokens":{"input":1,"output":2,"reasoning":3,"cache":{"read":4,"write":5}}}"#
        var db: OpaquePointer?
        #expect(sqlite3_open(url.path, &db) == SQLITE_OK)
        defer { sqlite3_close(db) }
        let run = { (sql: String) in _ = #expect(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK) }

        run("CREATE TABLE session_message (session_id text, other text)")
        #expect(OpenCodeUsage.read(url, since: now.addingTimeInterval(-60), live: []) == [])

        run("DROP TABLE session_message")
        for table in ["session_message", "message"] {
            run("CREATE TABLE \(table) (session_id text, time_created integer, data text)")
            run("INSERT INTO \(table) VALUES ('a', \(ms), '\(data)')")
        }
        run("INSERT INTO message VALUES ('old', 0, '\(data)'), ('b', \(ms), 'not json')")

        let records = try #require(OpenCodeUsage.read(url, since: now.addingTimeInterval(-60), live: []))
        #expect(records.map(\.session) == ["opencode:a"])
        #expect(records.first?.tokens == 15)

        // A live session is read whole.
        #expect(OpenCodeUsage.read(url, since: now.addingTimeInterval(-60), live: ["old"])?.count == 2)
    }
}
