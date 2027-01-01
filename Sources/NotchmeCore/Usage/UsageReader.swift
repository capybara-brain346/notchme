import Foundation

/// Reads the usage of all agents from local files, and takes the status line input of Claude Code. Memory only.
public actor UsageReader {
    private let home: URL
    private var day = Date.distantPast
    private var cursors: [String: FileCursor] = [:]
    private var records: [String: UsageRecord] = [:]
    private var codexTotals: [String: Int] = [:]          // by file: the last total of its session
    private var openCode: [UsageRecord] = []
    private var grok: [String: GrokUsage.Session] = [:]
    private var limits: [String: [LimitWindow: LimitReading]] = [:]
    private var costs: [String: Double] = [:]             // by session: what Claude Code reports

    public init(home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.home = home
    }

    /// Reads what is new. `live` holds the ids of the sessions in the Panel.
    public func refresh(live: Set<String>, now: Date = .now) -> UsageSnapshot {
        let today = Calendar.current.startOfDay(for: now)

        // A new day starts again from the files, so that memory does not grow without end.
        if today != day { (day, cursors, records, codexTotals, openCode, grok) = (today, [:], [:], [:], [], [:]) }

        readClaude(live)
        readCodex(live)
        readPi(live)
        readGrok(live)

        let database = home.appendingPathComponent(Config.openCodeDatabase)
        openCode = OpenCodeUsage.read(database, since: today, live: ids(live, of: "opencode")) ?? openCode

        return snapshot(now)
    }

    /// One status line input of Claude Code.
    public func statusLine(_ payload: JSON, now: Date = .now) -> UsageSnapshot {
        if let id = payload.first("session_id"), case .number(let cost)? = payload["cost"]?["total_cost_usd"] {
            costs["claude:\(id)"] = cost
        }

        for (window, key) in [(LimitWindow.fiveHour, "five_hour"), (.sevenDay, "seven_day")] {
            guard case .number(let used)? = payload["rate_limits"]?[key]?["used_percentage"],
                  case .number(let resets)? = payload["rate_limits"]?[key]?["resets_at"] else { continue }

            let new = LimitReading(usedPercent: used, resetsAt: Date(timeIntervalSince1970: resets), readAt: now)

            // Within one window the use only grows: a lower value is the old reading of an idle session.
            if let old = limits["claude"]?[window], old.percent(at: now) != nil,
               (new.resetsAt, new.usedPercent) < (old.resetsAt, old.usedPercent) { continue }

            limits["claude", default: [:]][window] = new
        }

        return snapshot(now)
    }

    // MARK: Private

    private func readClaude(_ live: Set<String>) {
        for url in files(Config.claudeProjectsDir, live: ids(live, of: "claude")) {
            cursors[url.path, default: FileCursor()].read(url) { line, _ in
                if let (key, record) = UsageParsers.claude(line) { records[key] = record }
            }
        }
    }

    private func readCodex(_ live: Set<String>) {
        for url in files(Config.codexSessionsDir, live: ids(live, of: "codex")) {
            // "rollout-<time>-<session id>.jsonl"
            let session = "codex:" + url.deletingPathExtension().lastPathComponent.suffix(36)

            cursors[url.path, default: FileCursor()].read(url) { line, offset in
                if offset == 0 { codexTotals[url.path] = nil }
                guard let count = UsageParsers.codex(line) else { return }

                for (window, reading) in count.limits where reading.readAt >= limits["codex"]?[window]?.readAt ?? .distantPast {
                    limits["codex", default: [:]][window] = reading
                }

                guard let tokens = count.tokens else { return }

                // The growth of the total: Codex can write the same count twice.
                let previous = codexTotals[url.path]
                let used = previous.map { tokens.total >= $0 ? tokens.total - $0 : tokens.last } ?? tokens.last
                codexTotals[url.path] = tokens.total
                records["codex:\(url.path):\(offset)"] = UsageRecord(source: "codex", session: session, date: count.date, tokens: used)
            }
        }
    }

    private func readPi(_ live: Set<String>) {
        for url in files(Config.piSessionsDir, live: ids(live, of: "pi")) {
            // "<time>_<session id>.jsonl"
            let name = url.deletingPathExtension().lastPathComponent
            let session = "pi:" + (name.split(separator: "_", maxSplits: 1).last.map(String.init) ?? name)

            cursors[url.path, default: FileCursor()].read(url) { line, _ in
                if let (key, record) = UsageParsers.pi(line, session: session) { records[key] = record }
            }
        }
    }

    private func readGrok(_ live: Set<String>) {
        for (id, session) in GrokUsage.read(home: home, day: day, live: Set(ids(live, of: "grok"))) {
            grok[id] = session
        }
    }

    private func ids(_ live: Set<String>, of source: String) -> [String] {
        live.filter { $0.hasPrefix("\(source):") }.map { String($0.dropFirst(source.count + 1)) }
    }

    /// The transcripts that changed today, and those of the live sessions. Oldest first: the newest copy of a message wins.
    private func files(_ dir: String, live: [String]) -> [URL] {
        let root = home.appendingPathComponent(dir).resolvingSymlinksInPath()
        let all = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.contentModificationDateKey])
        var found: [(url: URL, modified: Date)] = []

        while let url = all?.nextObject() as? URL {
            guard url.pathExtension == "jsonl",
                  let modified = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
                  modified >= day || live.contains(where: { url.path.contains($0) }) else { continue }

            found.append((url, modified))
        }

        return found.sorted { $0.modified < $1.modified }.map(\.url)
    }

    private func snapshot(_ now: Date) -> UsageSnapshot {
        let today = Calendar.current.startOfDay(for: now)
        var out = UsageSnapshot()
        out.limits = limits

        for record in Array(records.values) + openCode where record.tokens > 0 || record.cost > 0 {
            out.sessions[record.session, default: UsageTotals()].tokens += record.tokens
            out.sessions[record.session, default: UsageTotals()].cost += record.cost
            guard record.date >= today else { continue }

            out.today[record.source, default: UsageTotals()].tokens += record.tokens
            out.today[record.source, default: UsageTotals()].cost += record.cost
        }

        // Claude reports the cost of a session, not of a message: it is in no day total.
        for (session, cost) in costs { out.sessions[session, default: UsageTotals()].cost = cost }

        // Grok reports a session all-time total and per-turn totals: live cards show the former, Today the latter.
        for session in grok.values {
            if session.totalTokens > 0 || session.cost > 0 {
                let key = "grok:\(session.id)"
                out.sessions[key, default: UsageTotals()].tokens = session.totalTokens
                out.sessions[key, default: UsageTotals()].cost = session.cost
            }

            guard session.today == today else { continue }

            if session.todayTokens > 0 {
                let current = out.today["grok"]?.tokens ?? 0
                out.today["grok", default: UsageTotals()].tokens = GrokUsage.saturatingAdd(current, session.todayTokens)
            }
            if session.todayCost > 0 {
                out.today["grok", default: UsageTotals()].cost += session.todayCost
            }
        }

        return out
    }
}
