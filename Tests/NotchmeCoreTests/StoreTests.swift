import Testing
import Foundation
@testable import NotchmeCore

/// Replies with a marker so a test can see which Decision reached the agent.
private struct EchoAdapter: Adapter {
    let source = "echo"
    func event(from msg: HookMessage) -> Event? { nil }
    func reply(_ d: Decision, to request: Event) -> JSON? { .string("\(d)") }
}

@MainActor
struct StoreTests {
    let store = Store(adapters: ["echo": EchoAdapter()])

    func ev(_ kind: EventKind, canAnswer: Bool = true) -> Event {
        Event(session: "echo:1", source: "echo", kind: kind, canAnswer: canAnswer)
    }

    @Test func permissionWaitsForDecisionThenReplies() {
        var sent: [JSON?] = []
        let id = store.receive(ev(.permission)) { sent.append($0) }

        #expect(id != nil)
        #expect(sent.isEmpty)
        #expect(store.sessions["echo:1"]?.state == .needsYou)

        store.decide(id!, .allow)
        #expect(sent == [.string("allow")])
        #expect(store.requests.isEmpty)
        #expect(store.sessions["echo:1"]?.state == .working)
    }

    @Test func stopAnswersPendingRequestAndNextEvent() {
        var sent: [JSON?] = []
        store.receive(ev(.toolStart)) { sent.append($0) }
        store.receive(ev(.permission)) { sent.append($0) }

        store.stop("echo:1")
        store.receive(ev(.toolStart)) { sent.append($0) }
        store.receive(ev(.turnEnd)) { sent.append($0) }

        #expect(sent == [nil, .string("stop"), .string("stop"), nil])
        #expect(store.sessions["echo:1"]?.state == .stopped)
        #expect(store.sessions["echo:1"]?.stopFlag == false)
    }

    @Test func stopIsSentOnceThenNextPromptRunsFree() {
        var sent: [JSON?] = []
        store.receive(ev(.toolStart)) { sent.append($0) }

        store.stop("echo:1")
        store.receive(ev(.toolStart)) { sent.append($0) }
        store.receive(ev(.prompt)) { sent.append($0) }
        store.receive(ev(.toolStart)) { sent.append($0) }

        #expect(sent == [nil, .string("stop"), nil, nil])
        #expect(store.sessions["echo:1"]?.state == .working)
    }

    @Test func unanswerableQuestionRepliesAtOnceAndShowsCard() {
        var sent: [JSON?] = []
        let id = store.receive(ev(.question, canAnswer: false)) { sent.append($0) }

        #expect(id == nil)
        #expect(sent == [nil])
        #expect(store.requests.first?.displayOnly == true)

        store.receive(ev(.toolStart)) { sent.append($0) }
        #expect(store.requests.isEmpty)
    }

    @Test func turnEndCountsDoneAndSessionEndRemoves() {
        store.receive(ev(.turnEnd)) { _ in }
        #expect(store.doneBadge == 1)
        #expect(store.sessions["echo:1"]?.state == .done)

        store.receive(ev(.sessionEnd)) { _ in }
        #expect(store.sessions.isEmpty)
    }
}
