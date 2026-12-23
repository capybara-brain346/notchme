/// The Adapter of Antigravity CLI. Its payload is camelCase, and it has no permission or session-end event.
public struct AntigravityAdapter: Adapter {
    public let source = "antigravity"
    /// A Stop event follows a refused tool and a terminated turn.
    public let refusalEndsTurn = false

    public func event(from msg: HookMessage) -> Event? {
        let p = msg.payload
        let conversation = p.first("conversationId")
        let root = p.first("rootConversationId") ?? conversation
        let agent = conversation == root ? nil : conversation

        // The same payload with the field names that the other agents use.
        var fields: [String: JSON] = [:]
        fields["session_id"] = root.map(JSON.string)
        fields["agent_id"] = agent.map(JSON.string)
        fields["cwd"] = p["cwd"]
        fields["prompt"] = p["lastUserInput"]
        fields["tool_name"] = p["toolCall"]?["name"]
        fields["tool_input"] = p["toolCall"]?["args"]
        fields["error"] = p["error"]

        var shared = msg
        shared.payload = .object(fields)

        guard let session = HookPayload.session(shared), let kind = kind(p, subagent: agent != nil) else { return nil }

        var e = HookPayload.base(shared, session, kind)

        if kind == .toolStart, e.tool == "ask_question" {
            (e.kind, e.canAnswer) = (.question, false)
            e.questions = HookPayload.questions(e.input)
        }

        return e
    }

    private func kind(_ p: JSON, subagent: Bool) -> EventKind? {
        switch p.first("hookEventName") {
        // invocationNum is 0 on the first model call of each user turn. Each other call means "the model goes on".
        case "PreInvocation": return p["invocationNum"]?.int == 0 && !subagent ? .prompt : .toolEnd
        case "PreToolUse": return .toolStart
        case "Stop":
            switch p.first("terminationReason") {
            case "ERROR": return .error
            case "USER_CANCELED": return .interrupted
            default: return .turnEnd
            }
        default: return nil
        }
    }

    /// Stop is the only reply: it refuses a tool, or ends the turn before the next model call.
    public func reply(_ d: Decision, to request: Event) -> JSON? {
        guard d == .stop else { return nil }

        switch request.kind {
        case .toolStart, .question: return ["decision": "deny", "reason": .string(Config.stopReason)]
        case .toolEnd: return ["terminationBehavior": "terminate"]
        default: return nil
        }
    }
}
