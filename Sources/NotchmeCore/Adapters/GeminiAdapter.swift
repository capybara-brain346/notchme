/// The Adapter of Gemini CLI. Its hooks cannot answer a prompt, so each request is passive.
public struct GeminiAdapter: Adapter {
    public let source = "gemini"

    public func event(from msg: HookMessage) -> Event? {
        guard let session = HookPayload.session(msg), let kind = HookPayload.kinds[HookPayload.name(msg)] else { return nil }

        var e = HookPayload.base(msg, session, kind)

        switch kind {
        case .toolStart where e.tool == "ask_user":
            (e.kind, e.canAnswer) = (.question, false)
            e.questions = HookPayload.questions(e.input)

        case .idle:
            // The only notification of Gemini: a tool waits for the user's approval.
            guard msg.payload.first("notification_type") == "ToolPermission",
                  let details = msg.payload["details"] else { return nil }

            (e.kind, e.canAnswer) = (.permission, false)
            e.detail = nil

            // The user decides in the terminal from what the card shows, so a detail is never cut.
            switch details.first("type") {
            // The BeforeTool card shows the question already.
            case "ask_user": return nil
            case "exit_plan_mode": e.kind = .plan
            case "exec": (e.tool, e.detail) = ("Bash", details.first("command"))
            case "edit": (e.tool, e.detail) = ("Edit", details.first("filePath"))
            case "mcp": e.tool = [details.first("serverName"), details.first("toolName")].compactMap { $0 }.joined(separator: ": ")
            case "info": e.detail = details.first("prompt")
            default: e.detail = msg.payload.first("message")
            }

        default:
            break
        }

        return e
    }

    /// Stop is the only reply. A question is the BeforeTool of ask_user, so a Stop refuses it too.
    public func reply(_ d: Decision, to request: Event) -> JSON? {
        guard d == .stop, [.toolStart, .toolEnd, .question].contains(request.kind) else { return nil }

        return ["continue": false, "stopReason": .string(Config.stopReason)]
    }
}
