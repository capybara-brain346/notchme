import Foundation
import Testing
@testable import NotchmeCore

private func envelope(_ type: String, _ data: String) -> JSON {
    json(#"{"id":"evt_1","created":0,"type":"\#(type)","data":\#(data)}"#)
}

/// What the Adapter makes of the outputs: the Events that the Store gets.
private func events(_ outputs: [OpenCodeTranslator.Output]) -> [Event] {
    outputs.compactMap { output in
        switch output {
        case .event(let p), .request(let p, _): RelayAdapter(source: "opencode").event(from: HookMessage(source: "opencode", payload: p))
        case .close: nil
        }
    }
}

private func request(_ outputs: [OpenCodeTranslator.Output]) -> OpenCodeRequest? {
    if case .request(_, let r) = outputs.first { r } else { nil }
}

private func translator() -> OpenCodeTranslator {
    var t = OpenCodeTranslator()
    _ = t.translate(envelope("session.created", #"{"sessionID":"ses_root","location":{"directory":"/p"}}"#))
    _ = t.translate(envelope("session.created",
                             #"{"sessionID":"ses_child","parentID":"ses_root","location":{"directory":"/p"}}"#))
    return t
}

struct OpenCodeTranslatorTests {
    @Test func aTurnWithAToolReportsOnTheRootSession() throws {
        var t = translator()
        _ = t.translate(envelope("session.inbox.enqueued",
                                 #"{"sessionID":"ses_root","item":{"type":"user","payload":{"text":"run the tests"}}}"#))

        let start = events(t.translate(envelope("session.execution.started", #"{"sessionID":"ses_root"}"#)))
        #expect(start.map(\.kind) == [.prompt, .stopListener])
        #expect(start.first?.detail == "run the tests" && start.first?.cwd == "/p")

        #expect(t.translate(envelope("session.tool.input.started",
                                     #"{"sessionID":"ses_root","id":"call_1","name":"shell"}"#)).isEmpty)
        let tool = events(t.translate(envelope("session.tool.called",
                                               #"{"sessionID":"ses_root","id":"call_1","input":{"command":"npm test"}}"#)))
        #expect(tool.first?.kind == .toolStart && tool.first?.tool == "Bash" && tool.first?.detail == "npm test")

        // The end of a subagent turn says nothing about the root's: it ends the subagent only.
        let child = events(t.translate(envelope("session.execution.succeeded", #"{"sessionID":"ses_child"}"#)))
        #expect(child.map(\.kind) == [.turnEnd] && child.first?.agent == "ses_child")

        _ = t.translate(envelope("session.text.ended", #"{"sessionID":"ses_root","text":"All pass."}"#))
        let end = events(t.translate(envelope("session.execution.succeeded", #"{"sessionID":"ses_root"}"#)))
        #expect(end.map(\.kind) == [.turnEnd] && end.first?.result == "All pass.")
    }

    @Test func aChildPermissionShowsOnTheRootAndIsAnsweredOnTheChild() throws {
        var t = translator()
        let asked = envelope("permission.asked", #"""
        {"id":"per_1","sessionID":"ses_child","action":"shell","resources":["rm -rf build"],"save":["rm *"]}
        """#)
        let outputs = t.translate(asked)
        let event = try #require(events(outputs).first)

        #expect(event.session == "opencode:ses_root" && event.agent == "ses_child")
        #expect(event.kind == .permission && event.detail == "rm -rf build" && event.canAlwaysAllow)
        #expect(t.translate(asked).isEmpty)     // one card for each id

        let r = try #require(request(outputs))
        #expect(r.call(for: ["decision": "allow"]) == OpenCodeCall(
            method: "POST", path: "/api/session/ses_child/permission/per_1/reply", body: ["decision": "once"]))
        #expect(r.call(for: ["decision": "ask"]) == nil)    // released: the prompt in the TUI stays

        // Answered in the TUI.
        #expect(t.translate(envelope("permission.replied", #"{"sessionID":"ses_child","requestID":"per_1","reply":"once"}"#))
            == [.close("per_1")])
        #expect(t.reopen("per_1").isEmpty)
    }

    @Test func aFormAnswerCarriesTheValuesOfTheChosenLabels() throws {
        var t = translator()
        let outputs = t.translate(envelope("form.created", #"""
        {"form":{"id":"frm_1","sessionID":"ses_root","title":"Questions","fields":[
          {"key":"q0","type":"string","title":"Mode","description":"Which mode?","custom":true,"required":true,
           "options":[{"value":"f","label":"Fast"}]},
          {"key":"q1","type":"multiselect","title":"Which targets?","options":[{"value":"a","label":"App"},
           {"value":"w","label":"Web"}]}]}}
        """#))
        let event = try #require(events(outputs).first)

        #expect(event.kind == .question && event.canAnswer)
        #expect(event.questions.map(\.text) == ["Which mode?", "Which targets?"])
        #expect(event.questions.map(\.header) == ["Mode", nil])
        #expect(event.questions.map(\.multiSelect) == [false, true])
        #expect(event.questions.map(\.allowsOther) == [true, false])
        #expect(event.questions.map(\.optional) == [false, true])

        let r = try #require(request(outputs))
        #expect(r.call(for: ["answers": ["q0": ["Slow and careful"], "q1": ["App", "Web"]]]) == OpenCodeCall(
            method: "POST", path: "/api/session/ses_root/form/frm_1/reply",
            body: ["answer": ["q0": "Slow and careful", "q1": ["a", "w"]]]))
        #expect(r.call(for: ["answers": ["q0": ["Fast"], "q1": []]])?.body == ["answer": ["q0": "f"]])
    }

    @Test func aFormThatTheCardCannotFillIsPassive() throws {
        var t = translator()
        let outputs = t.translate(envelope("form.created",
            #"{"form":{"id":"frm_2","sessionID":"ses_root","title":"Sign in","fields":[{"key":"n","type":"number"}]}}"#))
        let event = try #require(events(outputs).first)

        #expect(event.kind == .question && !event.canAnswer && event.questions.map(\.text) == ["Sign in"])
        // Its end has no connection to close: a tool end removes the card.
        #expect(events(t.translate(envelope("form.cancelled", #"{"id":"frm_2","sessionID":"ses_root"}"#))).map(\.kind) == [.toolEnd])
    }

    @Test func aReconnectClosesWhatWasSettledAndShowsNoCardTwice() {
        var t = translator()
        _ = t.translate(envelope("session.execution.started", #"{"sessionID":"ses_root"}"#))
        let kept = json(#"{"id":"per_kept","sessionID":"ses_root","action":"edit","resources":["b"]}"#)
        _ = t.translate(envelope("permission.asked", #"{"id":"per_old","sessionID":"ses_root","action":"edit","resources":["a"]}"#))
        _ = t.translate(envelope("permission.asked", #"{"id":"per_kept","sessionID":"ses_root","action":"edit","resources":["b"]}"#))

        #expect(t.resync(active: ["ses_root"], permissions: [kept], forms: []) == [.close("per_old")])

        // The turn ended while we did not listen.
        let idle = t.resync(active: [], permissions: [kept], forms: [])
        #expect(events(idle).map(\.kind) == [.turnEnd])
    }
}

struct OpenCodeServiceTests {
    private func parse(_ url: String, owner: uid_t = 501) -> OpenCodeService? {
        let file = #"{"url":"\#(url)","pid":42,"password":"p","version":"2.4.5"}"#
        return OpenCodeService.parse(Data(file.utf8), owner: owner, user: 501)
    }

    @Test func thePasswordStaysOnThisMachine() {
        #expect(parse("http://127.0.0.1:4096")?.pid == 42)
        #expect(parse("http://[::1]:4096") != nil)

        #expect(parse("http://10.0.0.2:4096") == nil)
        #expect(parse("http://127.0.0.1.example.com:4096") == nil)
        #expect(parse("http://127.0.0.1@example.com") == nil)
        #expect(parse("https://127.0.0.1:4096") == nil)
        #expect(parse("http://127.0.0.1:4096", owner: 0) == nil)    // not our file
    }
}

struct SSEParserTests {
    @Test func onlyANewlineEndsALineAndOnlyDataLinesAreEvents() {
        // U+2028 is a line end for Foundation, not for the event stream.
        let text = ": heartbeat\n\ndata: {\"type\":\"a\",\"text\":\"é\u{2028}x\"}\r\n\ndata: {\"type\":\"b\"}\n\ndata: {\"cut"
        var parser = SSEParser()

        // One byte at a time: no chunk border can matter, in UTF-8 text too.
        let out = text.utf8.compactMap { parser.push($0) }

        #expect(out == [["type": "a", "text": "é\u{2028}x"], ["type": "b"]])
    }
}
