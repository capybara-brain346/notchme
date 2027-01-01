import Foundation

/// The Adapter of Grok CLI. Its envelopes mix camelCase fields with Claude's snake_case names, and its permission prompt is only a notification.
public struct GrokAdapter: Adapter {
    public let source = "grok"
    /// A denied PreToolUse is a tool result, and the turn continues until its own Stop.
    public let refusalEndsTurn = false

    public func event(from msg: HookMessage) -> Event? {
        let p = msg.payload
        guard let name = canonicalName(p) else { return nil }

        // The session-end Stop is an observe-only echo of SessionEnd, not a turn that ended.
        if name == "Stop", let reason = p.first("reason"), reason != "end_turn" { return nil }

        // Grok puts a child session's type in subagentType: its events must not touch the parent row.
        let subagentType = p.first("subagentType", "subagent_type")
        if subagentType != nil, name != "SubagentStart", name != "SubagentStop" { return nil }

        guard var e = HookPayload.event(normalized(msg, name: name)) else { return nil }
        // A subagent stop without an identity would end the main thread.
        if name == "SubagentStop", e.agent == nil { return nil }

        switch e.kind {
        case .idle:
            switch p.first("notificationType", "notification_type") {
            case "idle_prompt":
                break
            case "permission_prompt":
                // Grok asks in its terminal; only the notification reaches a hook.
                (e.kind, e.canAnswer, e.canAlwaysAllow, e.holdsPrompt) = (.permission, false, false, false)
            default:
                return nil
            }

        case .toolStart where e.tool == Config.grokQuestionTool:
            e.kind = .question
            e.questions = HookPayload.questions(e.input)
            // A non-blocking hook cannot answer, and a question without choices has nothing to show.
            e.canAnswer = msg.block == true && !e.questions.isEmpty
            e.holdsPrompt = e.canAnswer

        default:
            break
        }

        if e.tool == "Bash", let response = e.response,
           let code = response["exit_code"]?.int ?? response["exitCode"]?.int, code != 0 {
            e.failed = true
        }

        if e.tool == "TodoWrite" {
            if e.kind == .toolEnd, !e.failed, let todos = completedTodos(e.response) {
                var input = e.input?.object ?? [:]
                input["todos"] = .array(todos)
                e.input = .object(input)
            } else {
                // A merge update holds only its changes; it must not replace the full list.
                e.input = nil
            }
        }

        return e
    }

    public func reply(_ d: Decision, to request: Event) -> JSON? {
        switch d {
        case .release, .allow, .alwaysAllow:
            // A passive permission notification has no reply; a PreToolUse allow is only "no opinion".
            return nil

        case .deny(let reason):
            guard request.kind == .toolStart || request.kind == .question else { return nil }
            return HookOutput.denyToolUse(reason ?? Config.denyReason)

        case .answer(let chosen):
            guard request.kind == .question else { return nil }

            // A hook cannot return a tool result: it refuses ask_user_question, and the reason carries the answers.
            let answers = request.questions.map { q in
                let labels = chosen[q.id]?.joined(separator: ", ") ?? ""
                return "Question: \(q.text)\nAnswer: \(labels.isEmpty ? "(no answer)" : labels)"
            }

            return HookOutput.denyToolUse(([Config.grokAnswerPreamble] + answers).joined(separator: "\n\n"))

        case .stop:
            // Only a PreToolUse (and the question that is one) can refuse a tool. Stop and PostToolUse must never be blocked.
            switch request.kind {
            case .toolStart, .question: return HookOutput.denyToolUse(Config.stopReason)
            default: return nil
            }
        }
    }

    // MARK: Envelope

    /// The event names the installed CLI sends, as canonical names that HookPayload knows.
    /// It writes PascalCase in hook_event_name and snake_case in hookEventName.
    private func canonicalName(_ p: JSON) -> String? {
        let raw = p.first("hook_event_name", "hookEventName") ?? ""
        switch raw.lowercased().replacingOccurrences(of: "_", with: "") {
        case "sessionstart": return "SessionStart"
        case "sessionend": return "SessionEnd"
        case "userpromptsubmit": return "UserPromptSubmit"
        case "pretooluse": return "PreToolUse"
        case "posttooluse": return "PostToolUse"
        // PermissionDenied is the end of a passive permission card, not a completed tool.
        case "posttoolusefailure", "permissiondenied": return "PostToolUseFailure"
        case "notification": return "Notification"
        case "stop": return "Stop"
        case "stopfailure": return "StopFailure"
        case "stopcancelled": return "StopCancelled"
        case "subagentstart": return "SubagentStart"
        case "subagentstop": return "SubagentStop"
        default: return nil
        }
    }

    /// The full task list from a successful todo_write response, in the shape that HookPayload reads.
    private func completedTodos(_ response: JSON?) -> [JSON]? {
        guard let todos = response?["success"]?["todos"]?.array else { return nil }

        return todos.compactMap { todo in
            guard let content = todo.first("content") else { return nil }
            let raw = todo.first("status") ?? "pending"
            let status = (raw.hasPrefix("TODO_STATUS_") ? String(raw.dropFirst("TODO_STATUS_".count)) : raw).lowercased()
            return ["content": .string(content), "status": .string(status)]
        }
    }

    /// The same payload with the snake_case keys that HookPayload reads.
    private func normalized(_ msg: HookMessage, name: String) -> HookMessage {
        let p = msg.payload
        let subagentType = p.first("subagentType", "subagent_type")
        let subagentId = p.first("subagentId", "subagent_id")

        var fields: [String: JSON] = ["hook_event_name": .string(name)]

        func set(_ field: String, _ keys: String...) {
            for key in keys {
                if let value = p[key], value != .null {
                    fields[field] = value
                    return
                }
            }
        }

        set("session_id", "session_id", "sessionId")
        set("cwd", "cwd", "workspaceRoot", "workspace_root")
        set("tool_name", "tool_name", "toolName")
        set("tool_input", "tool_input", "toolInput")
        set("tool_response", "tool_response", "toolResult", "tool_result")
        set("prompt", "prompt")
        set("source", "source")
        set("message", "message")
        set("error", "error")
        set("reason", "reason")
        set("model", "modelId", "model_id", "model")

        if let value = p.first("lastAssistantMessage", "last_assistant_message") {
            fields["last_assistant_message"] = .string(value)
        }
        if let value = p.first("errorDetails", "error_details") {
            fields["error_details"] = .string(value)
        }
        if let value = p.first("reasonDetails", "reason_details") {
            fields["reason_details"] = .string(value)
        }
        if let value = p.first("notificationType", "notification_type") {
            fields["notification_type"] = .string(value)
        }

        if let value = subagentType {
            fields["agent_type"] = .string(value)
        }
        if let value = subagentId {
            fields["agent_id"] = .string(value)
        }

        return HookMessage(v: msg.v, source: msg.source, pid: msg.pid, pid_start: msg.pid_start,
                           payload: .object(fields), block: msg.block)
    }
}
