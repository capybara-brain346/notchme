import Foundation

/// Session counts per state, in Config.stateOrder; states with no session are left out.
public func stateCounts(_ states: some Sequence<SessionState>) -> [(state: SessionState, count: Int)] {
    let counts = states.reduce(into: [SessionState: Int]()) { $0[$1, default: 0] += 1 }

    return Config.stateOrder.compactMap { state in counts[state].map { (state, $0) } }
}

/// What the strip shows: the most urgent state, and the next one only if both counts fit.
public func stripCounts(_ states: some Sequence<SessionState>) -> [(state: SessionState, count: Int)] {
    let pair = Array(stateCounts(states).prefix(2))

    return pair.allSatisfy { $0.count <= Config.stripPairMaxCount } ? pair : Array(pair.prefix(1))
}

/// The agents of the strip: at most Config.stripMaxAgents, those with the latest activity.
/// Sorted by name, so that icons do not swap places on each event.
public func stripAgents(_ sessions: some Sequence<Session>) -> [String] {
    let latest = sessions.reduce(into: [String: Date]()) { $0[$1.source] = max($0[$1.source] ?? .distantPast, $1.updatedAt) }

    return latest.sorted { $0.value > $1.value }.prefix(Config.stripMaxAgents).map(\.key).sorted()
}
