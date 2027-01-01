import Foundation
import Testing
@testable import NotchmeCore

private let grok = GrokAdapter()

private func grokEvent(_ fields: String, block: Bool? = nil) -> Event? {
    grok.event(from: HookMessage(source: "grok", payload: json(fields), block: block))
}

struct GrokAdapterTests {
    @Test func nativeNamesFieldsToolAliasesAndResultsAreRead() throws {
        // The installed CLI sends both names (hook_event_name PascalCase, hookEventName snake_case) and both field forms.
        let bash = try #require(grokEvent(#"""
        {"hookEventName":"pre_tool_use","hook_event_name":"PreToolUse","sessionId":"s1","session_id":"s1",
         "toolName":"run_terminal_command","tool_name":"run_terminal_command",
         "toolInput":{"command":"ls -la"},"tool_input":{"command":"ls -la"}}
        """#))
        #expect(bash.kind == .toolStart && bash.session == "grok:s1" && bash.tool == "Bash")
        #expect(bash.detail == "ls -la")
        #expect(bash.input?["command"] == "ls -la")

        let snake = try #require(grokEvent(#"""
        {"hookEventName":"pre_tool_use","sessionId":"s1","toolName":"run_terminal_command","toolInput":{"command":"pwd"}}
        """#))
        #expect(snake.kind == .toolStart && snake.tool == "Bash" && snake.detail == "pwd")

        let pascal = try #require(grokEvent(#"""
        {"hook_event_name":"PreToolUse","session_id":"s1","tool_name":"Bash","tool_input":{"command":"pwd"}}
        """#))
        #expect(pascal.kind == .toolStart && pascal.tool == "Bash")

        let edit = try #require(grokEvent(#"""
        {"hookEventName":"pre_tool_use","sessionId":"s1","toolName":"search_replace",
         "toolInput":{"file_path":"a.swift","old_string":"x","new_string":"y"}}
        """#))
        #expect(edit.tool == "Edit" && edit.detail == "a.swift")

        // Cursor's per-operation aliases are not the installed CLI's native event names.
        #expect(grokEvent(#"""
        {"hookEventName":"beforeShellExecution","sessionId":"s1","toolName":"run_terminal_command","toolInput":{"command":"ls"}}
        """#) == nil)
        #expect(grokEvent(#"{"hookEventName":"beforeSubmitPrompt","sessionId":"s1","prompt":"Fix it"}"#) == nil)

        let prompt = try #require(grokEvent(#"""
        {"hookEventName":"user_prompt_submit","hook_event_name":"UserPromptSubmit","sessionId":"s1","prompt":"Fix it"}
        """#))
        #expect(prompt.kind == .prompt && prompt.detail == "Fix it")

        let start = try #require(grokEvent(#"""
        {"hookEventName":"session_start","hook_event_name":"SessionStart","sessionId":"s1","source":"new","modelId":"grok-4"}
        """#))
        #expect(start.kind == .sessionStart && start.model == "grok-4")

        let stop = try #require(grokEvent(#"""
        {"hookEventName":"stop","hook_event_name":"Stop","sessionId":"s1","reason":"end_turn","lastAssistantMessage":"All done."}
        """#))
        #expect(stop.kind == .turnEnd && stop.result == "All done.")
        #expect(grokEvent(#"""
        {"hookEventName":"stop","hook_event_name":"Stop","sessionId":"s1","reason":"shutdown","stopHookActive":false}
        """#) == nil)

        let failed = try #require(grokEvent(#"""
        {"hookEventName":"stop_failure","hook_event_name":"StopFailure","sessionId":"s1","error":"rate_limit",
         "errorDetails":"quota","lastAssistantMessage":"Limit reached"}
        """#))
        #expect(failed.kind == .error && failed.detail == "Limit reached")

        let cancelled = try #require(grokEvent(#"""
        {"hookEventName":"stop_cancelled","hook_event_name":"StopCancelled","sessionId":"s1","reason":"permission_rejected",
         "reasonDetails":"run_terminal_command: no","lastAssistantMessage":"partial"}
        """#))
        #expect(cancelled.kind == .interrupted && cancelled.detail == "run_terminal_command: no")

        let subStart = try #require(grokEvent(#"""
        {"hookEventName":"subagent_start","hook_event_name":"SubagentStart","sessionId":"s1",
         "subagentId":"a1","subagentType":"explore"}
        """#))
        #expect(subStart.kind == .subagentStart && subStart.agent == "a1" && subStart.agentType == "explore")

        let subStop = try #require(grokEvent(#"""
        {"hookEventName":"subagent_stop","hook_event_name":"SubagentStop","sessionId":"s1",
         "subagentId":"a1","subagentType":"explore"}
        """#))
        #expect(subStop.kind == .turnEnd && subStop.agent == "a1" && subStop.agentType == "explore")
        // No real id: never invent one, and never let it end the main turn.
        #expect(grokEvent(#"""
        {"hookEventName":"subagent_stop","hook_event_name":"SubagentStop","sessionId":"s1","subagentType":"explore"}
        """#) == nil)

        #expect(grokEvent(#"{"hookEventName":"pre_compact","sessionId":"s1","source":"auto"}"#) == nil)
        #expect(grokEvent(#"{"hookEventName":"post_compact","sessionId":"s1","source":"auto"}"#) == nil)
        #expect(grokEvent(#"{"hookEventName":"session_end","hook_event_name":"SessionEnd","sessionId":"s1","reason":"shutdown"}"#)?.kind == .sessionEnd)
    }

    @Test func permissionNotificationIsPassiveAndPermissionDeniedEndsIt() throws {
        let prompt = try #require(grokEvent(#"""
        {"hookEventName":"notification","hook_event_name":"Notification","sessionId":"s1",
         "notificationType":"permission_prompt","message":"Tool permission requested"}
        """#))
        #expect(prompt.kind == .permission && !prompt.canAnswer && !prompt.canAlwaysAllow)
        #expect(prompt.detail == "Tool permission requested")

        for decision in [Decision.allow, .alwaysAllow, .deny(), .release, .stop] {
            #expect(grok.reply(decision, to: prompt) == nil)
        }
        #expect(grok.reply(.answer(["q": ["a"]]), to: prompt) == nil)

        let denied = try #require(grokEvent(#"""
        {"hookEventName":"permission_denied","hook_event_name":"PermissionDenied","sessionId":"s1",
         "toolName":"run_terminal_command","toolInput":{"command":"rm -rf build"}}
        """#))
        #expect(denied.kind == .toolEnd && denied.failed && denied.tool == "Bash")

        let idle = try #require(grokEvent(#"""
        {"hookEventName":"notification","hook_event_name":"Notification","sessionId":"s1",
         "notificationType":"idle_prompt","message":"Waiting for your next prompt"}
        """#))
        #expect(idle.kind == .idle)
        #expect(grokEvent(#"""
        {"hookEventName":"notification","hook_event_name":"Notification","sessionId":"s1","notificationType":"task_complete"}
        """#) == nil)
    }

    @MainActor
    @Test func passivePermissionCardClearsOnPermissionDeniedWithoutCountingTheTool() throws {
        let store = Store()
        let permission = try #require(grokEvent(#"""
        {"hookEventName":"notification","hook_event_name":"Notification","sessionId":"s1",
         "notificationType":"permission_prompt","message":"Tool permission requested"}
        """#))
        store.receive(permission) { _ in }
        #expect(store.requests.count == 1)
        #expect(store.sessions["grok:s1"]?.state == .needsYou)

        let denied = try #require(grokEvent(#"""
        {"hookEventName":"permission_denied","hook_event_name":"PermissionDenied","sessionId":"s1",
         "toolName":"run_terminal_command","toolInput":{"command":"rm -rf build"}}
        """#))
        store.receive(denied) { _ in }
        #expect(store.requests.isEmpty)
        #expect(store.sessions["grok:s1"]?.state == .working)
        #expect(store.sessions["grok:s1"]?.activity.commands == 0)
    }

    @Test func blockingQuestionAnswersThroughDenyAndOnlyPreToolUseStops() throws {
        // The installed CLI's ask_user_question input: questions[].id, prompt and options[].label.
        let question = try #require(grokEvent(#"""
        {"hookEventName":"pre_tool_use","hook_event_name":"PreToolUse","sessionId":"s1","session_id":"s1",
         "toolName":"ask_user_question","tool_name":"ask_user_question",
         "toolInput":{"questions":[{"id":"label","prompt":"Which label?","options":[
           {"id":"red","label":"red"},{"id":"blue","label":"blue"}]}]},
         "tool_input":{"questions":[{"id":"label","prompt":"Which label?","options":[
           {"id":"red","label":"red"},{"id":"blue","label":"blue"}]}]}}
        """#, block: true))
        #expect(question.kind == .question && question.canAnswer && question.holdsPrompt)
        #expect(question.questions.map(\.id) == ["label"])
        #expect(question.questions.first?.text == "Which label?")
        #expect(question.questions.first?.options.map(\.label) == ["red", "blue"])
        #expect(question.questions.first?.options.first?.description == nil)

        let passive = try #require(grokEvent(#"""
        {"hookEventName":"pre_tool_use","sessionId":"s1","toolName":"ask_user_question",
         "toolInput":{"questions":[{"id":"label","prompt":"Which label?","options":[{"id":"red","label":"red"}]}]}}
        """#))
        #expect(passive.kind == .question && !passive.canAnswer && !passive.holdsPrompt)

        #expect(grok.reply(.answer(["label": ["red"]]), to: question)
            == HookOutput.denyToolUse("\(Config.grokAnswerPreamble)\n\nQuestion: Which label?\nAnswer: red"))
        #expect(grok.reply(.answer(["label": []]), to: question)
            == HookOutput.denyToolUse("\(Config.grokAnswerPreamble)\n\nQuestion: Which label?\nAnswer: (no answer)"))
        #expect(grok.reply(.allow, to: question) == nil)
        #expect(grok.reply(.alwaysAllow, to: question) == nil)
        #expect(grok.reply(.release, to: question) == nil)
        #expect(grok.reply(.deny(), to: question) == HookOutput.denyToolUse(Config.denyReason))

        let shell = try #require(grokEvent(#"""
        {"hookEventName":"pre_tool_use","sessionId":"s1","toolName":"run_terminal_command","toolInput":{"command":"ls"}}
        """#))
        #expect(grok.reply(.stop, to: shell) == HookOutput.denyToolUse(Config.stopReason))
        #expect(grok.reply(.stop, to: question) == HookOutput.denyToolUse(Config.stopReason))

        let end = try #require(grokEvent(#"""
        {"hookEventName":"post_tool_use","sessionId":"s1","toolName":"run_terminal_command","toolInput":{"command":"ls"}}
        """#))
        let stop = try #require(grokEvent(#"""
        {"hookEventName":"stop","sessionId":"s1","reason":"end_turn"}
        """#))
        #expect(end.kind == .toolEnd && grok.reply(.stop, to: end) == nil)
        #expect(grok.reply(.stop, to: stop) == nil)
        #expect(!grok.refusalEndsTurn)
    }

    @MainActor
    @Test func todoWriteUsesTheCompletedSnapshotAndIgnoringPartialInput() throws {
        let store = Store()

        let preFirst = try #require(grokEvent(#"""
        {"hookEventName":"pre_tool_use","hook_event_name":"PreToolUse","sessionId":"s1","session_id":"s1",
         "toolName":"todo_write","tool_name":"todo_write",
         "toolInput":{"merge":false,"todos":[{"id":"task-a","content":"Task A","status":"pending"},{"id":"task-b","content":"Task B","status":"pending"}]},
         "tool_input":{"merge":false,"todos":[{"id":"task-a","content":"Task A","status":"pending"},{"id":"task-b","content":"Task B","status":"pending"}]}}
        """#))
        #expect(preFirst.tool == "TodoWrite")
        #expect(HookPayload.todos(preFirst.tool, preFirst.input) == nil)
        store.receive(preFirst) { _ in }
        #expect(store.sessions["grok:s1"]?.activity.tasks.isEmpty == true)

        let postFirst = try #require(grokEvent(#"""
        {"hookEventName":"post_tool_use","hook_event_name":"PostToolUse","sessionId":"s1","session_id":"s1",
         "toolName":"todo_write","tool_name":"todo_write",
         "toolInput":{"merge":false,"todos":[{"id":"task-a","content":"Task A","status":"pending"},{"id":"task-b","content":"Task B","status":"pending"}]},
         "toolResult":{"success":{"todos":[
           {"id":"task-a","content":"Task A","status":"TODO_STATUS_PENDING","createdAt":"1798843745517","updatedAt":"1798843745517"},
           {"id":"task-b","content":"Task B","status":"TODO_STATUS_PENDING","createdAt":"1798843745517","updatedAt":"1798843745517"}],"totalCount":2}},
         "hook_event_name":"PostToolUse","session_id":"s1","tool_name":"todo_write",
         "tool_input":{"merge":false,"todos":[{"id":"task-a","content":"Task A","status":"pending"},{"id":"task-b","content":"Task B","status":"pending"}]},
         "tool_response":{"success":{"todos":[
           {"id":"task-a","content":"Task A","status":"TODO_STATUS_PENDING","createdAt":"1798843745517","updatedAt":"1798843745517"},
           {"id":"task-b","content":"Task B","status":"TODO_STATUS_PENDING","createdAt":"1798843745517","updatedAt":"1798843745517"}],"totalCount":2}}}
        """#))
        store.receive(postFirst) { _ in }
        #expect(store.sessions["grok:s1"]?.activity.tasks == [
            TaskItem(text: "Task A", status: "pending"), TaskItem(text: "Task B", status: "pending")])

        // A merge update carries only changed items; it must not replace the full list.
        let preMerge = try #require(grokEvent(#"""
        {"hookEventName":"pre_tool_use","hook_event_name":"PreToolUse","sessionId":"s1","session_id":"s1",
         "toolName":"todo_write","tool_name":"todo_write",
         "toolInput":{"merge":true,"todos":[{"id":"task-a","status":"completed"}]},
         "tool_input":{"merge":true,"todos":[{"id":"task-a","status":"completed"}]}}
        """#))
        store.receive(preMerge) { _ in }
        #expect(store.sessions["grok:s1"]?.activity.tasks == [
            TaskItem(text: "Task A", status: "pending"), TaskItem(text: "Task B", status: "pending")])

        let postCompleted = try #require(grokEvent(#"""
        {"hookEventName":"post_tool_use","hook_event_name":"PostToolUse","sessionId":"s1","session_id":"s1",
         "toolName":"todo_write","tool_name":"todo_write",
         "toolInput":{"merge":true,"todos":[{"id":"task-a","status":"completed"}]},
         "toolResult":{"success":{"todos":[
           {"id":"task-a","content":"Task A","status":"TODO_STATUS_COMPLETED","createdAt":"1798843745517","updatedAt":"1798843748190"},
           {"id":"task-b","content":"Task B","status":"TODO_STATUS_PENDING","createdAt":"1798843745517","updatedAt":"1798843745517"}],"totalCount":2,"wasMerge":true}},
         "hook_event_name":"PostToolUse","session_id":"s1","tool_name":"todo_write",
         "tool_input":{"merge":true,"todos":[{"id":"task-a","status":"completed"}]},
         "tool_response":{"success":{"todos":[
           {"id":"task-a","content":"Task A","status":"TODO_STATUS_COMPLETED","createdAt":"1798843745517","updatedAt":"1798843748190"},
           {"id":"task-b","content":"Task B","status":"TODO_STATUS_PENDING","createdAt":"1798843745517","updatedAt":"1798843745517"}],"totalCount":2,"wasMerge":true}}}
        """#))
        #expect(HookPayload.todos(postCompleted.tool, postCompleted.input)?.map { $0.first("status") } == ["completed", "pending"])
        store.receive(postCompleted) { _ in }
        #expect(store.sessions["grok:s1"]?.activity.tasks == [
            TaskItem(text: "Task A", status: "completed"), TaskItem(text: "Task B", status: "pending")])
        #expect(store.sessions["grok:s1"]?.tasks == (1, 2))
    }

    @MainActor
    @Test func bashExitCodeSignalsFailureAndCountsNothing() throws {
        let ok = try #require(grokEvent(#"""
        {"hookEventName":"post_tool_use","hook_event_name":"PostToolUse","sessionId":"s1","session_id":"s1",
         "toolName":"run_terminal_command","tool_name":"run_terminal_command",
         "toolInput":{"command":"printf notchme-live"},"tool_input":{"command":"printf notchme-live"},
         "toolResult":{"type":"Bash","exit_code":0},"tool_response":{"type":"Bash","exit_code":0}}
        """#))
        #expect(ok.kind == .toolEnd && !ok.failed)

        let failed = try #require(grokEvent(#"""
        {"hookEventName":"post_tool_use","hook_event_name":"PostToolUse","sessionId":"s1","session_id":"s1",
         "toolName":"run_terminal_command","tool_name":"run_terminal_command",
         "toolInput":{"command":"exit 2"},"tool_input":{"command":"exit 2"},
         "toolResult":{"type":"Bash","exit_code":2},"tool_response":{"type":"Bash","exit_code":2}}
        """#))
        #expect(failed.kind == .toolEnd && failed.failed)

        let store = Store()
        store.receive(ok) { _ in }
        store.receive(failed) { _ in }
        #expect(store.sessions["grok:s1"]?.activity.commands == 1)
    }

    @MainActor
    @Test func subagentEventsNeverEndTheParentTurn() throws {
        let store = Store()
        store.receive(Event(session: "grok:s1", source: "grok", kind: .prompt)) { _ in }
        #expect(store.sessions["grok:s1"]?.state == .working)

        let start = try #require(grokEvent(#"""
        {"hookEventName":"subagent_start","hook_event_name":"SubagentStart","sessionId":"s1",
         "subagentId":"a1","subagentType":"explore"}
        """#))
        store.receive(start) { _ in }
        #expect(store.sessions["grok:s1"]?.activity.subagents.map(\.type) == ["explore"])

        let subStop = try #require(grokEvent(#"""
        {"hookEventName":"subagent_stop","hook_event_name":"SubagentStop","sessionId":"s1",
         "subagentId":"a1","subagentType":"explore"}
        """#))
        store.receive(subStop) { _ in }
        #expect(store.sessions["grok:s1"]?.state == .working)
        #expect(store.sessions["grok:s1"]?.activity.subagents.first?.endedAt != nil)

        // A child session's own events carry subagentType; none may end the parent.
        for fields in [
            #"{"hookEventName":"stop_failure","hook_event_name":"StopFailure","sessionId":"s1","subagentType":"explore","error":"rate_limit"}"#,
            #"{"hookEventName":"stop_cancelled","hook_event_name":"StopCancelled","sessionId":"s1","subagentType":"explore","reason":"no_progress"}"#,
            #"{"hookEventName":"session_end","hook_event_name":"SessionEnd","sessionId":"s1","subagentType":"explore"}"#,
            #"{"hookEventName":"pre_tool_use","hook_event_name":"PreToolUse","sessionId":"s1","subagentType":"explore","toolName":"read_file","toolInput":{"path":"a"}}"#,
        ] {
            #expect(grokEvent(fields) == nil)
        }
        #expect(store.sessions["grok:s1"]?.state == .working)

        let stop = try #require(grokEvent(#"""
        {"hookEventName":"stop","hook_event_name":"Stop","sessionId":"s1","reason":"end_turn","lastAssistantMessage":"Done"}
        """#))
        store.receive(stop) { _ in }
        #expect(store.sessions["grok:s1"]?.state == .done)
        #expect(store.sessions["grok:s1"]?.result == "Done")
    }
}
