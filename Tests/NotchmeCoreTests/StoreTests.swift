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

    func ev(_ kind: EventKind) -> Event {
        Event(session: "echo:1", source: "echo", kind: kind)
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

    @Test func turnEndMarksDoneAndSessionEndRemoves() {
        var tool = ev(.toolStart)
        (tool.tool, tool.detail) = ("Edit", "auth.ts")
        store.receive(tool) { _ in }
        #expect(store.sessions["echo:1"]?.nowDoing == "Edit: auth.ts")

        (tool.tool, tool.detail) = ("Bash", "pnpm build")
        store.receive(tool) { _ in }
        #expect(store.sessions["echo:1"]?.nowDoing == "pnpm build")

        store.receive(ev(.turnEnd)) { _ in }
        #expect(store.sessions["echo:1"]?.state == .done)

        store.receive(ev(.sessionEnd)) { _ in }
        #expect(store.sessions.isEmpty)
    }

    @Test func promptGivesFallbackTitleAndDescribeOverridesIt() {
        var prompt = ev(.prompt)
        prompt.detail = "fix the login bug"
        store.receive(prompt) { _ in }
        #expect(store.sessions["echo:1"]?.title == "fix the login bug")

        store.describe("echo:1", title: "Login fix", repo: "notchme")
        store.describe("echo:1", title: nil, repo: nil)
        store.receive(prompt) { _ in }
        #expect(store.sessions["echo:1"]?.title == "Login fix")
        #expect(store.sessions["echo:1"]?.repo == nil)
    }

    @Test func parallelToolEventKeepsNeedsYou() {
        store.receive(ev(.permission)) { _ in }
        store.receive(ev(.toolEnd)) { _ in }

        #expect(store.sessions["echo:1"]?.state == .needsYou)
    }

    @Test func pruneOfADeadSessionReleasesItsRequest() {
        var sent: [JSON?] = []
        var e = ev(.permission)
        e.process.pid = Int32.max                          // no such process
        store.receive(e) { sent.append($0) }

        store.prune()

        #expect(sent == [nil])
        #expect(store.requests.isEmpty)
        #expect(store.sessions.isEmpty)
    }
}
