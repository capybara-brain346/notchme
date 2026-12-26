import Testing
import Foundation
@testable import NotchmeCore

private func permission(_ source: String, _ tool: String, _ input: String) throws -> Event {
    try #require(Adapters.all[source]?.event(from: message(source, """
    {"session_id":"s1","hook_event_name":"PermissionRequest","tool_name":"\(tool)","tool_input":\(input)}
    """)))
}

struct EditDiffTests {
    @Test func anEditShowsItsTextAndEveryOtherField() throws {
        let edit = try permission("claude", "Edit", #"{"file_path":"/p/a.swift","old_string":"a","new_string":"b","replace_all":true,"extra":1}"#)

        #expect(edit.changes == [Change(removed: "a", added: "b", note: "Replaces every match")])
        #expect(edit.detail == "/p/a.swift\n\nextra: 1")
        #expect(edit.input?["old_string"] == "a")     // the reply echoes the input as the agent sent it

        let multi = try permission("claude", "MultiEdit", #"{"file_path":"a","edits":[{"old_string":"1","new_string":"2"},{"old_string":"3","new_string":"","why":"x"}]}"#)

        #expect(multi.changes.map(\.removed) == ["1", "3"])
        #expect(multi.changes.map(\.note) == ["Edit 1 of 2", "Edit 2 of 2\nwhy: x"])
        #expect(multi.detail == "a")

        let cell = try permission("claude", "NotebookEdit", #"{"notebook_path":"n.ipynb","new_source":"x = 1","cell_id":"c1"}"#)

        #expect(cell.changes == [Change(added: "x = 1")])
        #expect(cell.detail == "n.ipynb\n\ncell_id: c1")
        #expect(try permission("claude", "Write", #"{"file_path":"a","content":"hi"}"#).changes == [Change(added: "hi")])
        // Not from Adapters.all: its Pi gate reads the user's setting.
        let pi = RelayAdapter(source: "pi").event(from: message("pi", #"""
        {"session_id":"s1","hook_event_name":"PermissionRequest","tool_name":"edit","tool_input":{"path":"a","edits":[{"oldText":"x","newText":"y"}]}}
        """#))
        #expect(pi?.changes == [Change(removed: "x", added: "y")])
    }

    @Test func whatIsNoEditStaysAField() throws {
        // An unknown edit shape: the whole list shows.
        let odd = try permission("claude", "MultiEdit", #"{"file_path":"a","edits":[{"old_string":"1","new_string":"2"},{"delete":3}]}"#)

        #expect(odd.changes.isEmpty)
        #expect(odd.detail?.contains(#""delete":3"#) == true)

        // Another tool's "content" is not a file change, and a command does not hide the fields next to it.
        let mcp = try permission("claude", "mcp__mail__send", #"{"content":"hi","path":"a","to":"b"}"#)

        #expect(mcp.changes.isEmpty)
        #expect(mcp.detail == "a\n\ncontent: hi\nto: b")
        #expect(try permission("claude", "Bash", #"{"command":["ls",1]}"#).detail == "command: [\"ls\",1]")
    }
}

struct VisibleTextTests {
    @Test func hiddenAndDirectionCharactersShowAsEscapes() {
        #expect(visibleText("ls \u{202E}txt.sh\r\u{200B}\n\tok \u{1B}") == "ls \\u{202E}txt.sh\\u{D}\\u{200B}\n\tok \\u{1B}")
        #expect(visibleText("👨\u{200D}👩 é ❤\u{FE0F}") == "👨\u{200D}👩 é ❤\u{FE0F}")

        for hidden in ["AD", "2028", "2061", "2064", "3164", "E0041", "E0100"] {
            let scalar = Unicode.Scalar(UInt32(hidden, radix: 16)!)!
            #expect(visibleText("a\(scalar)b") == "a\\u{\(hidden)}b")
        }
    }

    @Test func aNumberThatIsTooLargeIsNoInteger() {
        #expect(JSON.number(1e300).int == nil)
        #expect(JSON.number(1.9).int == 1)
    }
}

struct CodexReviewTests {
    /// The answer for a rollout with these lines.
    private func isAutomatic(_ lines: [String], tailBytes: Int = Config.codexRolloutTailBytes) throws -> Bool {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("notchme-rollout-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: file) }
        try Data((lines.joined(separator: "\n") + "\n").utf8).write(to: file)

        return CodexReview.isAutomatic(rollout: file.path, tailBytes: tailBytes, reviewers: Config.codexAutomaticReviewers)
    }

    private func context(_ reviewer: String) -> String {
        #"{"type":"turn_context","payload":{"approvals_reviewer":"\#(reviewer)"}}"#
    }

    @Test func onlyTheNewestTurnContextCounts() throws {
        let mention = #"{"type":"response_item","payload":{"output":"turn_context"}}"#

        #expect(try isAutomatic([context("user"), context("auto_review"), mention]))
        #expect(try isAutomatic([context("guardian_subagent")]))
        #expect(try !isAutomatic([context("auto_review"), context("user")]))
    }

    @Test func onDoubtTheUserIsAsked() throws {
        #expect(try !isAutomatic([context("somebody")]))
        #expect(try !isAutomatic([context("auto_review"), #"{"type":"turn_context","payload":{}}"#]))
        #expect(try !isAutomatic([context("auto_review"), #"{"type":"turn_context","payl"#]))
        #expect(try !isAutomatic([#"{"type":"session_meta","payload":{}}"#]))
        // The record is before the part of the file that is read.
        #expect(try !isAutomatic([context("auto_review"), String(repeating: "x", count: 100)], tailBytes: 50))
        #expect(!CodexReview.isAutomatic(rollout: "/nonexistent", tailBytes: 1, reviewers: Config.codexAutomaticReviewers))
    }
}

@MainActor
struct CodexQuestionTests {
    private let payload = """
    {"session_id":"s1","hook_event_name":"PreToolUse","tool_name":"request_user_input","tool_input":{"questions":[
    {"id":"q1","question":"Which mode?","options":[{"label":"Fast"}]}]}}
    """

    @Test func theTwoHooksMakeOneCardAndItsAnswerIsARefusalWithTheAnswer() throws {
        let store = Store()
        var waiting = message("codex", payload)
        waiting.block = true
        var replies: [JSON?] = []

        // Codex runs both hooks at once, in any order.
        for first in [true, false] {
            for msg in first ? [waiting, message("codex", payload)] : [message("codex", payload), waiting] {
                store.receive(try #require(Adapters.event(from: msg))) { replies.append($0) }
            }

            let card = try #require(store.requests.first)
            #expect(store.requests.count == 1 && card.event.canAnswer && card.event.holdsPrompt)

            store.decide(card.id, .answer(["q1": ["Fast"]]))
        }

        let output = try #require(replies.last??["hookSpecificOutput"])

        #expect(output["permissionDecision"] == "deny")
        #expect(output["permissionDecisionReason"]?.string == Config.codexAnswerPreamble + "\n\nQuestion: Which mode?\nAnswer: Fast")
        #expect(CodexAdapter().reply(.release, to: try #require(Adapters.event(from: waiting))) == nil)
    }
}

struct DenyReasonTests {
    @Test func eachAgentGetsTheReasonInItsOwnForm() throws {
        for source in ["claude", "codex"] {
            let e = try permission(source, "Bash", #"{"command":"ls"}"#)
            let reply = Adapters.all[source]?.reply(.deny("use rg"), to: e)

            #expect(reply?["hookSpecificOutput"]?["decision"] == ["behavior": "deny", "message": "use rg"])
        }

        let relay = RelayAdapter(source: "pi")
        let asked = try #require(relay.event(from: message("pi", #"{"session_id":"s1","hook_event_name":"PermissionRequest","tool_name":"bash"}"#)))
        let pi = relay.reply(.deny("use rg"), to: asked)
        #expect(pi == ["decision": "deny", "message": "use rg"])

        let request = OpenCodeRequest(id: "p1", path: "/p")
        #expect(request.call(for: pi)?.body == ["decision": "reject", "message": "use rg"])
    }
}
