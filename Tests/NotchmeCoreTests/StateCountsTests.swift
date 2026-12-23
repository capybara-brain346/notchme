import Foundation
import Testing
@testable import NotchmeCore

struct StateCountsTests {
    private func strip(_ states: [SessionState]) -> [String] {
        stripCounts(states).map { "\($0.count) \($0.state.rawValue)" }
    }

    @Test func stripShowsTheTwoMostUrgentStatesWhileBothCountsFit() {
        #expect(strip([.done, .working, .needsYou, .needsYou]) == ["2 needsYou", "1 working"])
        #expect(strip([.done] + Array(repeating: .working, count: 9)) == ["9 working", "1 done"])

        #expect(strip([.working, .failed]) == ["1 failed", "1 working"])

        // Two digits in either place leave room for the most urgent state only.
        #expect(strip([.done] + Array(repeating: .working, count: 10)) == ["10 working"])
        #expect(strip([.needsYou] + Array(repeating: .working, count: 10)) == ["1 needsYou"])
    }

    @Test func stripShowsTheThreeLatestActiveAgentsSortedByName() {
        // (agent, seconds of the last event)
        let activity = [("e", 9), ("a", 1), ("b", 8), ("c", 2), ("d", 3), ("b", 4), ("a", 5), ("c", 6)]
        let sessions = activity.map { agent, time in
            Session(id: "\(agent):\(time)", source: agent, process: AgentProcess(), state: .working,
                    startedAt: .distantPast, updatedAt: Date(timeIntervalSince1970: TimeInterval(time)))
        }

        #expect(stripAgents(sessions) == ["b", "c", "e"])
    }
}
