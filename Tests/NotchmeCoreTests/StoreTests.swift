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

    @Test func runTimeCountsFromTheSessionStartAndHoldsAfterTheTurn() {
        var time = Date(timeIntervalSince1970: 0)
        let store = Store(adapters: [:], now: { time })
        func send(_ kind: EventKind, at seconds: TimeInterval) -> TimeInterval? {
            time = Date(timeIntervalSince1970: seconds)
            store.receive(ev(kind)) { _ in }
            return store.sessions["echo:1"]?.runTime(at: time)
        }

        #expect(send(.prompt, at: 0) == 0)
        #expect(send(.toolStart, at: 600) == 600)
        #expect(send(.turnEnd, at: 605) == 605)
        #expect(send(.idle, at: 665) == 605)        // a late event does not extend the turn
        #expect(send(.prompt, at: 700) == 700)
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
    }

    @Test func stopHoldsForParallelToolsUntilTheNextPrompt() {
        var sent: [JSON?] = []
        store.receive(ev(.toolStart)) { sent.append($0) }

        store.stop("echo:1")
        store.receive(ev(.toolStart)) { sent.append($0) }
        #expect(store.sessions["echo:1"]?.state == .stopped)       // no turnEnd follows

        store.receive(ev(.toolStart)) { sent.append($0) }
        store.receive(ev(.prompt)) { sent.append($0) }
        store.receive(ev(.toolStart)) { sent.append($0) }

        #expect(sent == [nil, .string("stop"), .string("stop"), nil, nil])
        #expect(store.sessions["echo:1"]?.state == .working)
    }

    @Test func stopOfCodexHoldsUntilCodexEndsItsTurn() {
        let store = Store()
        func send(_ kind: EventKind) -> SessionState? {
            store.receive(Event(session: "codex:1", source: "codex", kind: kind)) { _ in }
            return store.sessions["codex:1"]?.state
        }

        #expect(send(.permission) == .needsYou)
        store.stop("codex:1")
        #expect(store.sessions["codex:1"]?.state == .working)       // Codex goes on after a refusal
        #expect(send(.toolStart) == .working)
        #expect(send(.toolEnd) == .working)
        #expect(send(.turnEnd) == .stopped)
    }

    @Test func stopOfASubagentKeepsTheMainThreadStoppable() {
        var sent: [JSON?] = []
        var sub = ev(.toolStart)
        sub.agent = "a1"
        store.receive(sub) { sent.append($0) }

        store.stop("echo:1")
        store.receive(sub) { sent.append($0) }

        var subEnd = ev(.turnEnd)
        subEnd.agent = "a1"
        store.receive(subEnd) { sent.append($0) }
        #expect(store.sessions["echo:1"]?.state == .working)

        store.receive(ev(.toolStart)) { sent.append($0) }
        #expect(sent == [nil, .string("stop"), nil, .string("stop")])
        #expect(store.sessions["echo:1"]?.state == .stopped)
    }

    @Test func usageLimitFailsTheSessionWithItsMessage() throws {
        let claude = Store()
        let failure = try #require(ClaudeAdapter().event(from: message("claude", """
        {"session_id":"s1","hook_event_name":"StopFailure","error":"rate_limit","last_assistant_message":"You've hit your 5-hour limit"}
        """)))

        claude.receive(Event(session: "claude:s1", source: "claude", kind: .prompt)) { _ in }
        claude.receive(failure) { _ in }

        #expect(claude.sessions["claude:s1"]?.state == .failed)
        #expect(claude.sessions["claude:s1"]?.result == "You've hit your 5-hour limit")
    }

    @Test func interruptStopsAndALateToolDoesNotRevive() {
        store.receive(ev(.toolStart)) { _ in }
        store.receive(ev(.interrupted)) { _ in }
        store.receive(ev(.toolEnd)) { _ in }

        #expect(store.sessions["echo:1"]?.state == .stopped)
    }

    @Test func aStartedSessionDoesNotShowAsWorking() {
        store.receive(ev(.sessionStart)) { _ in }

        #expect(store.sessions["echo:1"]?.state == .done)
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

        #expect(sent == [.string("release")])
        #expect(store.requests.isEmpty)
        #expect(store.sessions.isEmpty)
    }

    @Test func clearKeepsAPendingStop() {
        var sent: [JSON?] = []
        store.receive(ev(.prompt)) { _ in }
        store.stop("echo:1")
        store.remove("echo:1")
        store.receive(ev(.toolStart)) { sent.append($0) }

        #expect(sent == [.string("stop")])
        #expect(store.sessions["echo:1"]?.state == .stopped)
    }

    @Test func backgroundSubagentNeitherEscapesAStopNorHidesAFailure() {
        var sent: [JSON?] = []
        var sub = ev(.toolStart)
        sub.agent = "sub"

        store.receive(ev(.prompt)) { _ in }
        store.stop("echo:1")
        store.receive(ev(.turnEnd)) { _ in }
        store.receive(sub) { sent.append($0) }
        #expect(sent == [.string("stop")])
        #expect(store.sessions["echo:1"]?.state == .stopped)

        store.receive(ev(.prompt)) { _ in }
        store.receive(ev(.error)) { _ in }
        store.receive(sub) { sent.append($0) }
        #expect(sent == [.string("stop"), nil])
        #expect(store.sessions["echo:1"]?.state == .failed)
    }

    @Test func passiveRequestIsAnsweredAtOnceAndOnlyTheAgentRemovesIt() {
        var sent: [JSON?] = []
        var e = ev(.question)
        e.canAnswer = false
        #expect(store.receive(e) { sent.append($0) } == nil)
        #expect(sent == [nil])

        // Neither a card button nor Jump answers it: the terminal still waits.
        store.decide(store.requests[0].id, .allow)
        store.release("echo:1")
        #expect(store.requests.count == 1)
        #expect(store.sessions["echo:1"]?.state == .needsYou)

        var sub = ev(.toolEnd)
        sub.agent = "a1"
        store.receive(sub) { _ in }
        #expect(store.requests.count == 1)

        store.receive(ev(.toolEnd)) { _ in }
        #expect(store.requests.isEmpty)
        #expect(store.sessions["echo:1"]?.state == .working)

        store.receive(e) { _ in }
        store.receive(ev(.turnEnd)) { _ in }
        #expect(store.requests.isEmpty)
        #expect(store.sessions["echo:1"]?.state == .done)
    }

    @Test func stopListenerGetsTheStopAndATurnEndReleasesIt() {
        var sent: [JSON?] = []
        store.receive(ev(.stopListener)) { sent.append($0) }
        #expect(store.sessions.isEmpty)

        store.receive(ev(.prompt)) { _ in }
        store.receive(ev(.stopListener)) { sent.append($0) }        // a newer one releases the older
        #expect(sent == [nil])

        store.stop("echo:1")
        #expect(sent == [nil, .string("stop")])
        store.receive(ev(.stopListener)) { sent.append($0) }        // the stop is already pending
        #expect(sent == [nil, .string("stop"), .string("stop")])

        store.receive(ev(.prompt)) { _ in }
        store.receive(ev(.stopListener)) { sent.append($0) }
        store.receive(ev(.turnEnd)) { _ in }
        #expect(sent.count == 4 && sent[3] == nil)
    }

    @Test func attachNeverChangesAStateAndKeepsATerminalWithoutPid() {
        var attach = ev(.attach)
        attach.title = "Login fix"
        attach.process.tty = "/dev/ttys004"
        store.receive(attach) { _ in }
        #expect(store.sessions["echo:1"]?.state == .done)
        #expect(store.sessions["echo:1"]?.title == "Login fix")

        store.receive(ev(.toolStart)) { _ in }
        store.receive(ev(.attach)) { _ in }

        #expect(store.sessions["echo:1"]?.state == .working)
        #expect(store.sessions["echo:1"]?.process.tty == "/dev/ttys004")
    }
}
