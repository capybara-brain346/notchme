import Foundation

extension Config {
    /// Where the installed Grok agent keeps per-session usage metadata, relative to the home directory.
    public static let grokAgentHostSessionsDir = ".grok/agent-host/sessions"
    /// Where Grok's public source keeps per-session usage metadata; deduplicated with the host root.
    public static let grokSessionsDir = ".grok/sessions"
    /// The usage snapshot below a Grok sessions directory.
    public static let grokUsageFile = "usage.json"
    /// Grok reports cost in integer USD ticks: 10^10 ticks per USD (xai-grok-shell USD_TICKS_PER_USD).
    public static let grokUsdTicksPerUSD = 10_000_000_000.0
}

/// Reads Grok's per-session `usage.json` snapshots. It reads usage metadata only, never transcript content.
enum GrokUsage {
    struct Session: Equatable, Sendable {
        var id: String
        var totalTokens: Int
        var cost: Double
        var today: Date
        var todayTokens: Int
        var todayCost: Double
        var updatedAt: Date?
    }

    /// Token counts in local files are arbitrary: saturate instead of trapping on overflow.
    static func saturatingAdd(_ a: Int, _ b: Int) -> Int {
        let (sum, overflow) = a.addingReportingOverflow(b)
        return overflow ? (b >= 0 ? .max : .min) : sum
    }

    /// The snapshots changed since `day` and those of the `live` sessions. A session present in both roots counts once.
    static func read(home: URL, day: Date, live: Set<String>) -> [String: Session] {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(86_400)
        var found: [String: (session: Session, modified: Date)] = [:]

        for root in [Config.grokAgentHostSessionsDir, Config.grokSessionsDir] {
            for url in usageFiles(home.appendingPathComponent(root, isDirectory: true)) {
                let name = url.deletingLastPathComponent().lastPathComponent
                guard let modified = modificationDate(url), modified >= day || live.contains(name) else { continue }
                guard let session = parse(try? Data(contentsOf: url), fallbackID: name,
                                          day: day, tomorrow: tomorrow) else { continue }

                if let old = found[session.id] {
                    let newKey = (session.updatedAt ?? .distantPast, modified)
                    let oldKey = (old.session.updatedAt ?? .distantPast, old.modified)
                    guard newKey > oldKey else { continue }
                }

                found[session.id] = (session, modified)
            }
        }

        return found.mapValues(\.session)
    }

    /// The immediate `usage.json` files of a sessions directory: `<root>/<session>/usage.json`.
    private static func usageFiles(_ root: URL) -> [URL] {
        guard let directories = try? FileManager.default.contentsOfDirectory(
            at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else { return [] }

        return directories.compactMap { directory in
            let file = directory.appendingPathComponent(Config.grokUsageFile, isDirectory: false)
            return FileManager.default.fileExists(atPath: file.path) ? file : nil
        }
    }

    private static func modificationDate(_ url: URL) -> Date? {
        try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }

    /// A snapshot rewritten with the same turn replaces that turn; repeated refreshes never add it twice.
    /// Only the session totals and today's turn totals are kept: all-time turn rows are not retained.
    private static func parse(_ data: Data?, fallbackID: String, day: Date, tomorrow: Date) -> Session? {
        guard let data else { return nil }

        struct File: Decodable {
            struct Totals: Decodable {
                var totalTokens: Int?
                var costUsdTicks: Int?
                var costIsPartial: Bool?
                var usageIsIncomplete: Bool?
            }

            struct Turn: Decodable {
                var turnNumber: Int?
                var turnId: String?
                var endedAt: String?
                var totalTokens: Int?
                var costUsdTicks: Int?
                var costIsPartial: Bool?
                var usageIsIncomplete: Bool?
            }

            var sessionId: String?
            var updatedAt: String?
            var session: Totals?
            var turns: [Turn]?
        }

        guard let file = try? JSONDecoder().decode(File.self, from: data) else { return nil }

        struct TurnTotals {
            var endedAt: Date
            var tokens: Int
            var cost: Double
        }

        var turns: [String: TurnTotals] = [:]
        for (index, turn) in (file.turns ?? []).enumerated() {
            guard let text = turn.endedAt, let endedAt = UsageParsers.date(text) else { continue }
            let id = turn.turnId ?? "\(turn.turnNumber.map(String.init) ?? String(index))@\(text)"
            turns[id] = TurnTotals(
                endedAt: endedAt,
                tokens: max(turn.totalTokens ?? 0, 0),
                cost: reportedCost(ticks: turn.costUsdTicks, partial: turn.costIsPartial,
                                   incomplete: turn.usageIsIncomplete))
        }

        var sum = 0
        var todayTokens = 0
        var todayCost = 0.0
        for turn in turns.values {
            sum = saturatingAdd(sum, turn.tokens)
            guard turn.endedAt >= day && turn.endedAt < tomorrow else { continue }
            todayTokens = saturatingAdd(todayTokens, turn.tokens)
            todayCost += turn.cost
        }

        let session = file.session
        let total = session?.totalTokens.map { max($0, 0) } ?? sum
        let cost = reportedCost(ticks: session?.costUsdTicks, partial: session?.costIsPartial,
                                incomplete: session?.usageIsIncomplete)

        return Session(id: file.sessionId ?? fallbackID, totalTokens: total, cost: cost,
                       today: day, todayTokens: todayTokens, todayCost: todayCost,
                       updatedAt: file.updatedAt.flatMap(UsageParsers.date))
    }

    /// Only a positive, non-partial tick value is reported; missing cost is never estimated.
    private static func reportedCost(ticks: Int?, partial: Bool?, incomplete: Bool?) -> Double {
        guard let ticks, ticks > 0, partial != true, incomplete != true else { return 0 }
        return Double(ticks) / Config.grokUsdTicksPerUSD
    }
}
