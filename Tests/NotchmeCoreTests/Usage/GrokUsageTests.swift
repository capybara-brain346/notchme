import Testing
import Foundation
@testable import NotchmeCore

struct GrokUsageTests {
    let home: URL
    let now = Date.now

    struct TurnInput {
        var number: Int
        var endedAt: Date
        var tokens: Int
        var id: String?
        var costTicks: Int? = nil
        var costIsPartial: Bool? = nil
        var usageIsIncomplete: Bool? = nil
    }

    init() throws {
        home = FileManager.default.temporaryDirectory.appendingPathComponent("notchme-grok-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    }

    /// RFC3339 with a fraction and an explicit +00:00 offset, as Grok writes it.
    func rfc3339(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS'+00:00'"
        return formatter.string(from: date)
    }

    func usageJSON(session id: String, total: Int?, updatedAt: Date,
                   sessionCostTicks: Int? = nil, sessionCostIsPartial: Bool? = nil,
                   sessionUsageIsIncomplete: Bool? = nil,
                   turns: [TurnInput]) -> Data {
        let turnsJSON = turns.map { turn -> [String: Any] in
            var object: [String: Any] = [
                "turnNumber": turn.number,
                "endedAt": rfc3339(turn.endedAt),
                "totalTokens": turn.tokens,
            ]
            if let turnID = turn.id { object["turnId"] = turnID }
            if let ticks = turn.costTicks { object["costUsdTicks"] = ticks }
            if let partial = turn.costIsPartial { object["costIsPartial"] = partial }
            if let incomplete = turn.usageIsIncomplete { object["usageIsIncomplete"] = incomplete }
            return object
        }
        var session: [String: Any] = [:]
        if let total { session["totalTokens"] = total }
        if let ticks = sessionCostTicks { session["costUsdTicks"] = ticks }
        if let partial = sessionCostIsPartial { session["costIsPartial"] = partial }
        if let incomplete = sessionUsageIsIncomplete { session["usageIsIncomplete"] = incomplete }
        let root: [String: Any] = [
            "sessionId": id,
            "updatedAt": rfc3339(updatedAt),
            "session": session,
            "turns": turnsJSON,
        ]
        return try! JSONSerialization.data(withJSONObject: root)
    }

    func write(_ root: String, _ id: String, _ data: Data, modified: Date? = nil) throws {
        let url = home.appendingPathComponent("\(root)/\(id)/\(Config.grokUsageFile)")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
        if let modified { try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path) }
    }

    @Test func grokCountsTurnDatesAndReplacesRepeatedSnapshots() async throws {
        let reader = UsageReader(home: home)
        let today = Calendar.current.startOfDay(for: now)
        let id = "11111111-1111-1111-1111-111111111111"

        let first = usageJSON(session: id, total: 90, updatedAt: now, turns: [
            TurnInput(number: 1, endedAt: today, tokens: 0, id: "placeholder"),
            TurnInput(number: 2, endedAt: today, tokens: 10, id: "usage:a"),
            TurnInput(number: 2, endedAt: today, tokens: 40, id: "usage:a"),  // repeated turn: last wins
            TurnInput(number: 2, endedAt: today.addingTimeInterval(1), tokens: 20, id: "turn-b"),
            TurnInput(number: 3, endedAt: today.addingTimeInterval(-1), tokens: 30, id: "turn-c"),
        ])
        try write(Config.grokAgentHostSessionsDir, id, first)

        let snapshot = await reader.refresh(live: [])
        #expect(snapshot.sessions["grok:\(id)"] == UsageTotals(tokens: 90))
        #expect(snapshot.today["grok"] == UsageTotals(tokens: 60))

        // A second refresh of the same file must not count it twice.
        let repeated = await reader.refresh(live: [])
        #expect(repeated.sessions["grok:\(id)"] == UsageTotals(tokens: 90))
        #expect(repeated.today["grok"] == UsageTotals(tokens: 60))

        // A rewritten snapshot replaces the session total and its turns.
        let rewritten = usageJSON(session: id, total: 105, updatedAt: now, turns: [
            TurnInput(number: 2, endedAt: today, tokens: 55, id: "usage:a"),
            TurnInput(number: 2, endedAt: today.addingTimeInterval(1), tokens: 20, id: "turn-b"),
            TurnInput(number: 3, endedAt: today.addingTimeInterval(-1), tokens: 30, id: "turn-c"),
        ])
        try write(Config.grokAgentHostSessionsDir, id, rewritten)

        let updated = await reader.refresh(live: [])
        #expect(updated.sessions["grok:\(id)"] == UsageTotals(tokens: 105))
        #expect(updated.today["grok"] == UsageTotals(tokens: 75))
    }

    @Test func grokLiveSessionReportsAllTimeButOnlyTodaysTurnsInToday() async throws {
        let id = "22222222-2222-2222-2222-222222222222"
        let today = Calendar.current.startOfDay(for: now)
        let yesterday = today.addingTimeInterval(-3600)
        let data = usageJSON(session: id, total: 500, updatedAt: yesterday, turns: [
            TurnInput(number: 1, endedAt: yesterday, tokens: 500, id: "turn-1"),
        ])
        try write(Config.grokAgentHostSessionsDir, id, data, modified: yesterday)

        let reader = UsageReader(home: home)
        let idle = await reader.refresh(live: [])
        #expect(idle.sessions["grok:\(id)"] == nil)
        #expect(idle.today["grok"] == nil)

        let live = await reader.refresh(live: ["grok:\(id)"])
        #expect(live.sessions["grok:\(id)"] == UsageTotals(tokens: 500))
        #expect(live.today["grok"] == nil)
    }

    @Test func grokDeduplicatesBothRootsAndUsesTheNewerSnapshot() async throws {
        let shared = "33333333-3333-3333-3333-333333333333"
        let other = "44444444-4444-4444-4444-444444444444"
        let today = Calendar.current.startOfDay(for: now)
        let earlier = now.addingTimeInterval(-60)

        let host = usageJSON(session: shared, total: 100, updatedAt: earlier,
                             turns: [TurnInput(number: 1, endedAt: today, tokens: 40, id: "turn-1")])
        let publicCopy = usageJSON(session: shared, total: 140, updatedAt: now,
                                   turns: [TurnInput(number: 1, endedAt: today, tokens: 80, id: "turn-1")])
        let otherData = usageJSON(session: other, total: 10, updatedAt: now,
                                  turns: [TurnInput(number: 1, endedAt: today, tokens: 10, id: "turn-1")])

        try write(Config.grokAgentHostSessionsDir, shared, host)
        try write(Config.grokSessionsDir, shared, publicCopy)
        try write(Config.grokSessionsDir, other, otherData)

        let snapshot = await UsageReader(home: home).refresh(live: [])
        #expect(snapshot.sessions["grok:\(shared)"] == UsageTotals(tokens: 140))
        #expect(snapshot.sessions["grok:\(other)"] == UsageTotals(tokens: 10))
        #expect(snapshot.today["grok"] == UsageTotals(tokens: 90))
    }

    @Test func grokReportsSessionCostForRowAndTurnCostsForToday() async throws {
        let id = "55555555-5555-5555-5555-555555555555"
        let today = Calendar.current.startOfDay(for: now)
        let data = usageJSON(session: id, total: 200, updatedAt: now,
                             sessionCostTicks: 530_780_000, turns: [
            TurnInput(number: 1, endedAt: today, tokens: 100, id: "t1", costTicks: 316_080_000),
            TurnInput(number: 2, endedAt: today.addingTimeInterval(1), tokens: 100, id: "t2",
                      costTicks: 214_700_000, costIsPartial: true),
        ])
        try write(Config.grokAgentHostSessionsDir, id, data)

        let reader = UsageReader(home: home)
        let snapshot = await reader.refresh(live: [])
        #expect(snapshot.sessions["grok:\(id)"] == UsageTotals(
            tokens: 200, cost: 530_780_000 / Config.grokUsdTicksPerUSD))
        #expect(snapshot.today["grok"] == UsageTotals(
            tokens: 200, cost: 316_080_000 / Config.grokUsdTicksPerUSD))

        // Refreshing the same snapshot again keeps the same cost.
        let repeated = await reader.refresh(live: [])
        #expect(repeated.sessions["grok:\(id)"] == UsageTotals(
            tokens: 200, cost: 530_780_000 / Config.grokUsdTicksPerUSD))
        #expect(repeated.today["grok"] == UsageTotals(
            tokens: 200, cost: 316_080_000 / Config.grokUsdTicksPerUSD))
    }

    @Test func grokCostIsUnreportedWhenPartialIncompleteMissingOrNonPositive() async throws {
        let today = Calendar.current.startOfDay(for: now)
        let partial = "66666666-6666-6666-6666-666666666661"
        let missing = "66666666-6666-6666-6666-666666666662"
        let incomplete = "66666666-6666-6666-6666-666666666663"
        let nonPositive = "66666666-6666-6666-6666-666666666664"

        try write(Config.grokAgentHostSessionsDir, partial, usageJSON(
            session: partial, total: 10, updatedAt: now,
            sessionCostTicks: 500_000_000, sessionCostIsPartial: true,
            turns: [TurnInput(number: 1, endedAt: today, tokens: 10, id: "t1", costTicks: 300_000_000)]))
        try write(Config.grokAgentHostSessionsDir, missing, usageJSON(
            session: missing, total: 20, updatedAt: now,
            turns: [TurnInput(number: 1, endedAt: today, tokens: 20, id: "t1", costTicks: 100_000_000)]))
        try write(Config.grokAgentHostSessionsDir, incomplete, usageJSON(
            session: incomplete, total: 30, updatedAt: now, sessionCostTicks: 200_000_000,
            turns: [TurnInput(number: 1, endedAt: today, tokens: 30, id: "t1",
                              costTicks: 400_000_000, usageIsIncomplete: true)]))
        try write(Config.grokAgentHostSessionsDir, nonPositive, usageJSON(
            session: nonPositive, total: 40, updatedAt: now, sessionCostTicks: 0,
            turns: [TurnInput(number: 1, endedAt: today, tokens: 40, id: "t1", costTicks: -5)]))

        let snapshot = await UsageReader(home: home).refresh(live: [])
        #expect(snapshot.sessions["grok:\(partial)"] == UsageTotals(tokens: 10, cost: 0))
        #expect(snapshot.sessions["grok:\(missing)"] == UsageTotals(tokens: 20, cost: 0))
        #expect(snapshot.sessions["grok:\(incomplete)"] == UsageTotals(
            tokens: 30, cost: 200_000_000 / Config.grokUsdTicksPerUSD))
        #expect(snapshot.sessions["grok:\(nonPositive)"] == UsageTotals(tokens: 40, cost: 0))

        // Today keeps only the complete positive turn costs: partial's turn plus missing's turn.
        #expect(snapshot.today["grok"]?.tokens == 100)
        let todayCost = snapshot.today["grok"]?.cost ?? 0
        #expect(abs(todayCost - 400_000_000 / Config.grokUsdTicksPerUSD) < 1e-12)
    }

    @Test func grokTokenSumsSaturateAtExtremeValues() async throws {
        let today = Calendar.current.startOfDay(for: now)
        let withTotal = "77777777-7777-7777-7777-777777777771"
        let withoutTotal = "77777777-7777-7777-7777-777777777772"

        try write(Config.grokAgentHostSessionsDir, withTotal, usageJSON(
            session: withTotal, total: .max, updatedAt: now, turns: [
                TurnInput(number: 1, endedAt: today, tokens: .max, id: "t1"),
                TurnInput(number: 2, endedAt: today, tokens: .max, id: "t2"),
            ]))
        try write(Config.grokAgentHostSessionsDir, withoutTotal, usageJSON(
            session: withoutTotal, total: nil, updatedAt: now, turns: [
                TurnInput(number: 1, endedAt: today.addingTimeInterval(-1), tokens: .max, id: "t1"),
                TurnInput(number: 2, endedAt: today, tokens: .max, id: "t2"),
            ]))

        let snapshot = await UsageReader(home: home).refresh(live: [])
        #expect(snapshot.sessions["grok:\(withTotal)"] == UsageTotals(tokens: .max))
        #expect(snapshot.sessions["grok:\(withoutTotal)"] == UsageTotals(tokens: .max))
        #expect(snapshot.today["grok"] == UsageTotals(tokens: .max))
    }
}
