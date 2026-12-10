import Foundation

/// Field lookups shared by every Adapter. Agents name the same field differently (technical-spec section 7).
enum HookPayload {
    /// Lowercased event name of any agent -> kind. Names not listed are ignored.
    static let kinds: [String: EventKind] = [
        "sessionstart": .sessionStart, "agentspawn": .sessionStart, "taskstart": .sessionStart, "taskresume": .sessionStart,
        "sessionend": .sessionEnd, "sessionshutdown": .sessionEnd,
        "userpromptsubmit": .prompt, "userpromptsubmitted": .prompt, "beforesubmitprompt": .prompt, "beforeagent": .prompt,
        "pretooluse": .toolStart, "beforetool": .toolStart, "beforeshellexecution": .toolStart,
        "beforereadfile": .toolStart, "beforemcpexecution": .toolStart,
        "posttooluse": .toolEnd, "posttoolusefailure": .toolEnd, "aftertool": .toolEnd, "aftershellexecution": .toolEnd,
        "afterfileedit": .toolEnd, "aftermcpexecution": .toolEnd,
        "stop": .turnEnd, "agentstop": .turnEnd, "afteragent": .turnEnd, "taskcomplete": .turnEnd,
        "taskcancel": .turnEnd, "interrupt": .turnEnd,
        "stopfailure": .error, "erroroccurred": .error, "taskerror": .error,
        "permissionrequest": .permission, "notification": .idle,
    ]

    /// Payload names the event for most agents; notch-hook --event names it for the rest (Copilot, Antigravity).
    static func name(_ msg: HookMessage) -> String {
        (msg.payload.first("hook_event_name", "hookEventName", "hookName") ?? msg.event ?? "").lowercased()
    }

    /// "<source>:<id>". Copilot can omit the id: fall back to the agent pid.
    static func session(_ msg: HookMessage) -> String? {
        let id = msg.payload.first("session_id", "sessionId", "conversationId", "conversation_id", "taskId")
            ?? msg.pid.map { "ppid-\($0)" }

        return id.map { "\(msg.source):\($0)" }
    }

    /// The Event fields every agent has. Callers adjust kind, canAnswer and questions.
    static func base(_ msg: HookMessage, _ session: String, _ kind: EventKind) -> Event {
        let p = msg.payload
        let tool = toolName(p)
        let input = toolInput(p)

        return Event(
            session: session, source: msg.source, kind: kind, tool: tool, detail: detail(kind, p, input), cwd: cwd(p),
            process: AgentProcess(pid: msg.pid, pidStart: msg.pid_start, tty: msg.tty, term: msg.term),
            input: input, tasks: tasks(tool, input),
            result: kind == .turnEnd ? p.first("last_assistant_message", "prompt_response") : nil
        )
    }

    static func questions(_ input: JSON?) -> [Question] {
        (input?["questions"]?.array ?? []).compactMap { q in
            guard let text = q.first("question") else { return nil }

            let options = (q["options"]?.array ?? []).compactMap { o in
                o.first("label").map { QuestionOption(label: $0, description: o.first("description")) }
            }

            return Question(id: text, text: text, header: q.first("header"), options: options,
                            multiSelect: q["multiSelect"]?.bool ?? false)
        }
    }

    // MARK: Fields

    private static func toolName(_ p: JSON) -> String? {
        if let n = p.first("tool_name", "toolName") { return n }
        if let n = p["toolCall"]?.first("name") { return n }
        if let n = p["preToolUse"]?.first("toolName") ?? p["postToolUse"]?.first("toolName") { return n }

        return p.first("command") != nil ? "Shell" : nil    // Cursor shell hooks carry no tool name
    }

    private static func toolInput(_ p: JSON) -> JSON? {
        if let i = p["tool_input"] ?? p["toolInput"] ?? p["toolCall"]?["args"] { return i }
        if let i = p["preToolUse"]?["parameters"] ?? p["postToolUse"]?["parameters"] { return i }

        return p["toolArgs"]?.string.flatMap { JSON.parse(Data($0.utf8)) }    // Copilot: JSON inside a string
    }

    private static func cwd(_ p: JSON) -> String? {
        p.first("cwd", "workspaceRoot") ?? p["workspace_roots"]?.array?.first?.string ?? p["workspaceRoots"]?.array?.first?.string
    }

    private static func tasks(_ tool: String?, _ input: JSON?) -> (done: Int, total: Int)? {
        guard tool == "TodoWrite", let todos = input?["todos"]?.array else { return nil }

        return (todos.filter { $0["status"]?.string == "completed" }.count, todos.count)
    }

    private static func detail(_ kind: EventKind, _ p: JSON, _ input: JSON?) -> String? {
        switch kind {
        case .prompt: return p.first("prompt", "initialPrompt").map(oneLine)
        case .idle: return p.first("message").map(oneLine)
        case .error: return (p.first("error_message", "error", "message") ?? p["error"]?.first("message")).map(oneLine)
        default: break
        }

        for key in ["command", "CommandLine", "file_path", "filePath", "path", "AbsolutePath", "pattern", "url", "query"] {
            if let v = input?[key] ?? p[key], let t = text(v) { return oneLine(t) }
        }

        return nil
    }

    /// A string, or an argv array (Codex) joined by spaces.
    private static func text(_ v: JSON) -> String? {
        if let s = v.string, !s.isEmpty { return s }

        let joined = v.array?.compactMap(\.string).joined(separator: " ") ?? ""
        return joined.isEmpty ? nil : joined
    }

    private static func oneLine(_ s: String) -> String {
        let line = s.split(whereSeparator: \.isNewline).first.map(String.init) ?? s
        let t = line.trimmingCharacters(in: .whitespaces)

        return t.count > Config.detailMaxLength ? String(t.prefix(Config.detailMaxLength)) + "…" : t
    }
}
