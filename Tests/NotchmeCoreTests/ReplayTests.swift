import Foundation
import Testing
@testable import NotchmeCore

/// Replays recorded agent sessions into the Store: every card that an agent settled by itself must be gone.
private func lines(_ fixture: String) throws -> [JSON] {
    let url = try #require(Bundle.module.url(forResource: fixture, withExtension: "jsonl", subdirectory: "Fixtures"))

    return try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map { json(String($0)) }
}

@MainActor
struct ReplayTests {
    @Test(arguments: [
        ("claude-allowed-in-terminal", SessionState.done),
        ("claude-denied-in-host", .done),
        ("claude-edit-allowed-in-host", .done),
        ("claude-plan-approved-in-host", .done),
        ("claude-question-answered-in-host", .done),
        ("claude-subagent-denied-in-host", .done),
        ("codex-escaped-in-terminal", .stopped),
    ])
    func hookSessionLeavesNoCard(fixture: String, state: SessionState) throws {
        let store = Store()
        let source = String(fixture.prefix { $0 != "-" })
        var ids: [Int: UUID] = [:]
        var asked: String?                  // tool of the last request
        var seen = 0

        for line in try lines(fixture) {
            let hook = try #require(line["hook"]?.int)

            guard let payload = line["payload"] else {
                ids[hook].map(store.connectionClosed)
                continue
            }

            guard let event = Adapters.event(from: HookMessage(source: source, payload: payload)) else { continue }

            ids[hook] = store.receive(event) { _ in }

            if event.isRequest { (asked, seen) = (event.tool, seen + 1) }

            // The card goes when its own call ends, not only at the end of the turn.
            if event.kind == .toolEnd, event.tool == asked { #expect(store.requests.isEmpty) }
        }

        #expect(seen > 0)
        #expect(store.requests.isEmpty)
        #expect(store.sessions["\(source):s1"]?.state == state)
    }

    @Test func openCodeSessionLeavesNoCard() throws {
        let store = Store()
        var translator = OpenCodeTranslator()
        var ids: [String: UUID] = [:]
        var seen = 0

        for envelope in try lines("opencode-four-decisions") {
            if let session = OpenCodeTranslator.session(of: envelope) {
                while let id = translator.missing(session) { translator.register(id, nil) }
            }

            for output in translator.translate(envelope) {
                switch output {
                case .event(let payload), .request(let payload, _):
                    let message = HookMessage(source: "opencode", payload: payload)
                    let event = try #require(Adapters.event(from: message))
                    let id = store.receive(event) { _ in }

                    if case .request(_, let request) = output {
                        ids[request.id] = id
                        seen += 1
                    }

                case .close(let request):
                    ids[request].map(store.connectionClosed)
                }
            }
        }

        #expect(seen == 4)
        #expect(store.requests.isEmpty)
    }

    @Test func aPassedPiRequestIsReleasedNotAllowed() {
        let store = Store()
        var sent: [JSON?] = []
        store.receive(Event(session: "pi:1", source: "pi", kind: .permission, tool: "Bash")) { sent.append($0) }
        store.receive(Event(session: "pi:1", source: "pi", kind: .turnEnd)) { _ in }

        // An empty reply would make Pi run the tool.
        #expect(sent == [["decision": "ask"]])
    }

    @Test func anotherThreadOrAnotherCallKeepsTheCard() {
        let store = Store()
        func send(_ kind: EventKind, _ command: String, agent: String? = nil) {
            var e = Event(session: "claude:1", source: "claude", kind: kind, tool: "Bash",
                          input: ["command": .string(command)])
            e.agent = agent
            store.receive(e) { _ in }
        }

        send(.permission, "ls")
        send(.toolEnd, "ls", agent: "a1")       // same call, but of a subagent
        send(.toolEnd, "pwd")                   // same tool, another input
        #expect(store.requests.count == 1)

        send(.permission, "ls", agent: "a1")
        send(.turnEnd, "")                      // drops the card of the main thread only
        #expect(store.requests.map(\.event.agent) == ["a1"])
    }
}
