import Testing
import Foundation
@testable import NotchmeCore

private func request(_ a: any Adapter, _ source: String, _ payload: String, event: String? = nil) throws -> Event {
    try #require(a.event(from: message(source, payload, event: event)))
}

/// One parse test and one reply test per agent whose shape differs from Claude.
struct AgentAdapterTests {
    @Test func codexAlwaysAllowIsPlainAllowBecauseItFailsClosed() throws {
        let a = ClaudeStyleAdapter.codex
        let e = try request(a, "codex", #"{"session_id":"x1","hook_event_name":"PermissionRequest","tool_name":"shell","tool_input":{"command":["rm","-rf","build"]}}"#)

        #expect(e.kind == .permission)
        #expect(e.detail == "rm -rf build")
        #expect(a.reply(.alwaysAllow, to: e) == json(#"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}"#))
    }

    @Test func geminiBeforeToolIsObservedAndStopDeniesIt() throws {
        let a = ObserveAdapter.gemini
        let e = try request(a, "gemini", #"{"session_id":"g1","hook_event_name":"BeforeTool","tool_name":"run_shell_command","tool_input":{"command":"ls"}}"#)

        #expect(e.kind == .toolStart)
        #expect(e.detail == "ls")
        #expect(a.reply(.stop, to: e) == json(#"{"decision":"deny","reason":"Stopped from notch"}"#))
    }

    @Test func kiroPermissionUsesItsOwnDecisionShape() throws {
        let a = ClaudeStyleAdapter.kiro
        let e = try request(a, "kiro", #"{"hook_event_name":"PermissionRequest","session_id":"k1","tool_name":"read_file","tool_input":{"path":"/Users/u/todo.md"}}"#)

        #expect(e.kind == .permission && e.canAnswer)
        #expect(e.detail == "/Users/u/todo.md")
        #expect(a.reply(.allow, to: e) == json(#"{"hookSpecificOutput":{"decision":{"behavior":"allow"}}}"#))
        #expect(a.reply(.stop, to: e) == json(#"{"hookSpecificOutput":{"decision":{"behavior":"deny"}}}"#))
    }

    @Test func antigravityNamesEventByFlagAndReadsToolCall() throws {
        let a = ObserveAdapter.antigravity
        let e = try request(a, "antigravity", #"{"conversationId":"agy-1","toolCall":{"name":"run_command","args":{"CommandLine":"npm test"}}}"#, event: "PreToolUse")

        #expect(e.session == "antigravity:agy-1")
        #expect(e.tool == "run_command")
        #expect(e.detail == "npm test")
        #expect(a.reply(.stop, to: e) == json(#"{"decision":"deny","reason":"Stopped from notch"}"#))
    }

    @Test func cursorShellHookIsObservedAndStopDeniesIt() throws {
        let a = ObserveAdapter.cursor
        let e = try request(a, "cursor", #"{"conversation_id":"cu1","hook_event_name":"beforeShellExecution","command":"swift test","cwd":"","workspace_roots":["/Users/golden/project"]}"#)

        #expect(e.kind == .toolStart)
        #expect(e.detail == "swift test")
        #expect(e.cwd == "/Users/golden/project")
        #expect(a.reply(.stop, to: e)?["permission"] == "deny")
    }

    @Test func copilotPermissionPromptIsDisplayOnlyAndToolArgsAreParsed() throws {
        let a = ObserveAdapter.copilot
        let tool = try request(a, "copilot", #"{"sessionId":"c0p1","cwd":"/Users/u/app","toolName":"bash","toolArgs":"{\"command\":\"ls -la\"}"}"#, event: "preToolUse")
        let prompt = try request(a, "copilot", #"{"sessionId":"c0p1","hook_event_name":"Notification","notification_type":"permission_prompt","message":"Copilot wants to run: rm -rf build"}"#)

        #expect(tool.detail == "ls -la")
        #expect(a.reply(.stop, to: tool) == json(#"{"permissionDecision":"deny","permissionDecisionReason":"Stopped from notch"}"#))
        #expect(prompt.kind == .permission && !prompt.canAnswer)
    }

    @Test func droidPermissionPromptNotificationIsDisplayOnly() throws {
        let e = try request(ClaudeStyleAdapter.droid, "droid", #"{"session_id":"d1","hook_event_name":"Notification","notification_type":"permission_prompt","message":"Run make?"}"#)

        #expect(e.kind == .permission && !e.canAnswer)
    }

    @Test func openCodePermissionAndQuestionRepliesMatchThePluginContract() throws {
        let a = OpenCodeAdapter()
        let perm = try request(a, "opencode", #"{"session_id":"ses_1","hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"patterns":["ls"],"command":"ls"}}"#)
        let ask = try request(a, "opencode", #"{"session_id":"ses_1","hook_event_name":"PermissionRequest","tool_name":"AskUserQuestion","tool_input":{"questions":[{"question":"Which?","options":[{"label":"A"},{"label":"B"}],"multiSelect":true}]}}"#)

        #expect(perm.session == "opencode:ses_1")
        #expect(a.reply(.alwaysAllow, to: perm) == json(#"{"reply":"always"}"#))
        #expect(a.reply(.stop, to: perm) == json(#"{"reply":"reject","abort":true}"#))
        #expect(ask.kind == .question && ask.canAnswer)
        #expect(a.reply(.answer(["Which?": ["A", "B"]]), to: ask) == json(#"{"answers":[["A","B"]]}"#))
        #expect(a.reply(.deny, to: ask) == json(#"{"reject":true}"#))
    }

    @Test func openCodePluginRunsTheConfiguredNotchHook() {
        #expect(OpenCodePlugin.source.contains(Config.hookPath.path))
        #expect(OpenCodePlugin.source.contains(#""--source", "opencode""#))
    }
}
