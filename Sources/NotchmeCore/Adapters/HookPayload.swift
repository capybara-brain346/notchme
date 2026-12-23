import Foundation

/// Field lookups in a hook payload (technical-spec section 7).
enum HookPayload {
    /// Lowercased event name -> kind. Names not listed are ignored.
    static let kinds: [String: EventKind] = [
        "sessionstart": .sessionStart, "sessionend": .sessionEnd, "userpromptsubmit": .prompt,
        "pretooluse": .toolStart, "posttooluse": .toolEnd, "posttoolusefailure": .toolEnd,
        "stop": .turnEnd, "stopfailure": .error, "interrupt": .interrupted, "permissionrequest": .permission,
        "notification": .idle,
    ]

    static func name(_ msg: HookMessage) -> String {
        (msg.payload.first("hook_event_name") ?? "").lowercased()
    }

    /// "<source>:<id>".
    static func session(_ msg: HookMessage) -> String? {
        msg.payload.first("session_id").map { "\(msg.source):\($0)" }
    }

    /// The Event fields read the same way for every kind. Callers adjust kind, detail and questions.
    static func base(_ msg: HookMessage, _ session: String, _ kind: EventKind) -> Event {
        let p = msg.payload
        let tool = p.first("tool_name")
        let input = p["tool_input"]

        var e = Event(
            session: session, source: msg.source, kind: kind, tool: tool, detail: detail(kind, p, input), cwd: p.first("cwd"),
            process: AgentProcess(pid: msg.pid, pidStart: msg.pid_start, tty: msg.tty, term: msg.term),
            input: input, tasks: tasks(tool, input),
            result: kind == .turnEnd ? p.first("last_assistant_message") : nil
        )
        e.agent = p.first("agent_id")
        e.transcript = p.first("transcript_path")

        return e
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

    private static func tasks(_ tool: String?, _ input: JSON?) -> (done: Int, total: Int)? {
        guard tool == "TodoWrite", let todos = input?["todos"]?.array else { return nil }

        return (todos.filter { $0["status"]?.string == "completed" }.count, todos.count)
    }

    private static func detail(_ kind: EventKind, _ p: JSON, _ input: JSON?) -> String? {
        switch kind {
        case .prompt: return p.first("prompt").map(oneLine)
        case .idle: return p.first("message").map(oneLine)
        case .error: return p.first("last_assistant_message", "error_details", "error").map(oneLine)
        default: break
        }

        for key in ["command", "file_path", "filePath", "path", "pattern", "url", "query"] {
            // The user approves what the card shows, so a permission request is never cut.
            if let v = input?[key], let t = text(v) { return kind == .permission ? t : oneLine(t) }
        }

        return nil
    }

    /// A string, or an argv array joined by spaces (MCP tools choose their own input shape).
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
