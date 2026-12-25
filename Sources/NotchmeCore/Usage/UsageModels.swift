import Foundation

public struct UsageTotals: Equatable, Sendable {
    public var tokens = 0
    public var cost = 0.0          // USD, only what the agent itself reports

    public init(tokens: Int = 0, cost: Double = 0) {
        self.tokens = tokens
        self.cost = cost
    }
}

public enum LimitWindow: CaseIterable, Sendable {
    case fiveHour, sevenDay

    public var label: String { self == .fiveHour ? "5h" : "7d" }

    var minutes: Int { self == .fiveHour ? Config.fiveHourWindowMinutes : Config.sevenDayWindowMinutes }
}

/// How much of one rate limit window an agent said is used.
public struct LimitReading: Equatable, Sendable {
    public var usedPercent: Double
    public var resetsAt: Date
    public var readAt: Date

    /// nil when the reading says nothing about now: the window ended, or the reading is old.
    public func percent(at now: Date) -> Double? {
        now < resetsAt && now.timeIntervalSince(readAt) <= Config.usageStaleAfter ? usedPercent : nil
    }
}

public struct UsageSnapshot: Sendable {
    public var today: [String: UsageTotals] = [:]                  // by source
    public var sessions: [String: UsageTotals] = [:]               // by session id, "claude:<session_id>"
    public var limits: [String: [LimitWindow: LimitReading]] = [:] // by source

    public init() {}
}

/// The usage of one message.
struct UsageRecord: Equatable, Sendable {
    var source: String
    var session: String
    var date: Date
    var tokens: Int
    var cost = 0.0
}
