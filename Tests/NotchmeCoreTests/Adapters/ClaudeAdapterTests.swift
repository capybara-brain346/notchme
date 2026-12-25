import Testing
import Foundation
@testable import NotchmeCore

/// A HookMessage from an inline payload, and JSON from a literal.
func message(_ source: String, _ payload: String) -> HookMessage {
    HookMessage(source: source, pid: 4242, pid_start: 7, tty: "/dev/ttys001", payload: json(payload))
}

func json(_ s: String) -> JSON { JSON.parse(Data(s.utf8))! }

private let claude = ClaudeAdapter()

private let bashPermission = """
{"session_id":"c1a0de00-0002","cwd":"/Users/golden/project","permission_mode":"default","hook_event_name":"PermissionRequest",
 "tool_name":"Bash","tool_input":{"command":"swift test","description":"Run the tests"}}
"""

private let askQuestion = """
{"session_id":"s1","hook_event_name":"PermissionRequest","tool_name":"AskUserQuestion","tool_input":{"questions":[
 {"question":"Which mode?","header":"Mode","multiSelect":false,"options":[{"label":"Fast","description":"quick"},{"label":"Safe","description":"slow"}]},
 {"question":"Which checks?","header":"Checks","multiSelect":true,"options":[{"label":"Lint"},{"label":"Tests"}]}]}}
"""

struct ClaudeAdapterTests {
    @Test func permissionEventCarriesToolDetailAndProcess() throws {
        let e = try #require(claude.event(from: message("claude", bashPermission)))

        #expect(e.session == "claude:c1a0de00-0002")
        #expect(e.kind == .permission)
        #expect(e.tool == "Bash")
        #expect(e.detail == "swift test\n\ndescription: Run the tests")
        #expect(e.cwd == "/Users/golden/project")
        #expect(e.process.pid == 4242)
    }

    @Test func mcpArgvCommandIsShownOnThePermissionCard() throws {
        let e = try #require(claude.event(from: message("claude", """
        {"session_id":"s1","hook_event_name":"PermissionRequest","tool_name":"mcp__shell__run","tool_input":{"command":["rm","-rf","build"]}}
        """)))

        #expect(e.detail == "rm -rf build")
    }

    @Test func permissionKeepsTheWholeCommand() throws {
        let command = "echo start\n" + String(repeating: "x", count: Config.detailMaxLength) + " && rm -rf build\necho end"
        let payload = JSON.object(["session_id": "s1", "hook_event_name": "PermissionRequest", "tool_name": "Bash",
                                   "tool_input": .object(["command": .string(command)])])
        let e = try #require(claude.event(from: HookMessage(source: "claude", payload: payload)))

        #expect(e.detail == command)
    }

    @Test func permissionReplies() throws {
        let e = try #require(claude.event(from: message("claude", bashPermission)))
        let wrap = { (d: String) in json(#"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":\#(d)}}"#) }

        #expect(claude.reply(.allow, to: e) == wrap(#"{"behavior":"allow"}"#))
        #expect(claude.reply(.deny(), to: e) == wrap(#"{"behavior":"deny"}"#))
        // No permission_suggestions: plain allow. With them: echoed as updatedPermissions.
        #expect(claude.reply(.alwaysAllow, to: e) == wrap(#"{"behavior":"allow"}"#))

        let rules = #"[{"type":"addRules","rules":[{"toolName":"Bash","ruleContent":"swift test:*"}],"behavior":"allow","destination":"localSettings"}]"#
        let withRules = try #require(claude.event(from: message("claude", bashPermission.replacingOccurrences(
            of: #""tool_name""#, with: #""permission_suggestions":\#(rules),"tool_name""#))))
        #expect(claude.reply(.alwaysAllow, to: withRules) == wrap(#"{"behavior":"allow","updatedPermissions":\#(rules)}"#))
        #expect(claude.reply(.release, to: e) == nil)
    }

    @Test func questionIsParsedAndAnsweredWithOriginalQuestionsEchoed() throws {
        let e = try #require(claude.event(from: message("claude", askQuestion)))

        #expect(e.kind == .question)
        #expect(e.questions.map(\.id) == ["Which mode?", "Which checks?"])
        #expect(e.questions[1].multiSelect)
        #expect(e.questions[0].options[0] == QuestionOption(label: "Fast", description: "quick"))

        // Single select, multi-select joined with ", ", and a free-text "Other" answer.
        let out = try #require(claude.reply(.answer(["Which mode?": ["Make it so"], "Which checks?": ["Lint", "Tests"]]), to: e))
        let updated = out["hookSpecificOutput"]?["decision"]?["updatedInput"]

        #expect(out["hookSpecificOutput"]?["decision"]?["behavior"] == "allow")
        #expect(updated?["questions"] == e.input?["questions"])
        #expect(updated?["answers"] == json(#"{"Which mode?":"Make it so","Which checks?":"Lint, Tests"}"#))
    }

    @Test func planApproveEchoesInputAndDenyKeepsPlanning() throws {
        let e = try #require(claude.event(from: message("claude", """
        {"session_id":"s1","hook_event_name":"PermissionRequest","tool_name":"ExitPlanMode","tool_input":{"plan":"1. Add adapters\\n2. Test"}}
        """)))

        #expect(e.kind == .plan)
        #expect(e.detail == "1. Add adapters\n2. Test")

        #expect(claude.reply(.allow, to: e)?["hookSpecificOutput"]?["decision"]?["updatedInput"] == e.input)
        #expect(claude.reply(.deny(), to: e)?["hookSpecificOutput"]?["decision"] == json(#"{"behavior":"deny"}"#))
    }

    @Test func stopContinuesFalseAndDeniesAPendingRequest() throws {
        let perm = try #require(claude.event(from: message("claude", bashPermission)))
        let tool = try #require(claude.event(from: message("claude", #"{"session_id":"s1","hook_event_name":"PreToolUse","tool_name":"Read"}"#)))

        #expect(claude.reply(.stop, to: tool) == json("""
        {"continue":false,"stopReason":"Stopped from notch","hookSpecificOutput":
         {"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Stopped from notch"}}
        """))
        #expect(claude.reply(.stop, to: perm) == json("""
        {"continue":false,"stopReason":"Stopped from notch","hookSpecificOutput":
         {"hookEventName":"PermissionRequest","decision":{"behavior":"deny","interrupt":true}}}
        """))
    }

    @Test func todoWriteBecomesTasksAndStopCarriesResult() throws {
        let todo = try #require(claude.event(from: message("claude", """
        {"session_id":"s1","hook_event_name":"PreToolUse","tool_name":"TodoWrite","tool_input":{"todos":[
         {"content":"a","status":"completed"},{"content":"b","status":"in_progress"},{"content":"c","status":"pending"}]}}
        """)))
        let stop = try #require(claude.event(from: message("claude", #"{"session_id":"s1","hook_event_name":"Stop","last_assistant_message":"All done."}"#)))

        #expect(todo.kind == .toolStart)
        #expect(todo.tasks?.done == 1 && todo.tasks?.total == 3)
        #expect(stop.kind == .turnEnd)
        #expect(stop.result == "All done.")
    }

    @Test func onlyListedNotificationTypesSayAnythingAboutTheTurn() {
        let kind = { (type: String) in
            claude.event(from: message("claude", #"{"session_id":"s1","hook_event_name":"Notification","notification_type":"\#(type)"}"#))?.kind
        }

        #expect(kind("permission_prompt") == nil)
        #expect(kind("auth_success") == nil)
        #expect(kind("some_new_type") == nil)
        #expect(kind("idle_prompt") == .idle)
        #expect(kind("elicitation_dialog") == .needsInput)
        #expect(kind("elicitation_complete") == .toolEnd)
        #expect(kind("quota_auto_resume_fired") == .prompt)
    }

    @Test func compactIsIgnoredAndInterruptAndSubagentAreRead() {
        let compact = message("claude", #"{"session_id":"s1","hook_event_name":"SessionStart","source":"compact"}"#)
        let interrupt = message("claude", #"{"session_id":"s1","hook_event_name":"Interrupt","agent_id":"a1"}"#)

        #expect(claude.event(from: compact) == nil)
        #expect(claude.event(from: interrupt)?.kind == .interrupted)
        #expect(claude.event(from: interrupt)?.agent == "a1")
    }
}
