import Foundation

/// Field lookups in a hook payload (technical-spec section 7).
enum HookPayload {
    /// Lowercased event name -> kind. Names not listed are ignored.
    static let kinds: [String: EventKind] = [
        "sessionstart": .sessionStart, "sessionend": .sessionEnd, "userpromptsubmit": .prompt,
        "pretooluse": .toolStart, "posttooluse": .toolEnd, "posttoolusefailure": .toolEnd,
        "stop": .turnEnd, "subagentstop": .turnEnd, "stopfailure": .error, "interrupt": .interrupted,
        "stopcancelled": .interrupted,
        "permissionrequest": .permission, "subagentstart": .subagentStart,
        "notification": .idle,
        // Gemini.
        "beforeagent": .prompt, "afteragent": .turnEnd, "beforetool": .toolStart, "aftertool": .toolEnd,
        // Codex: a failed model request is the only sign of a failed turn.
        "postmodelrequest": .error,
        // Ours: the Pi extension and the OpenCode client.
        "attach": .attach, "stoplistener": .stopListener,
    ]

    /// One name per tool for all agents, so that the UI shows a shell or an edit the same way.
    private static let toolNames = [
        "run_shell_command": "Bash", "bash": "Bash", "shell": "Bash", "replace": "Edit", "edit": "Edit",
        "write_file": "Write", "write": "Write", "read_file": "Read", "read": "Read",
        "run_command": "Bash", "edit_file": "Edit",
        // Grok.
        "run_terminal_command": "Bash", "search_replace": "Edit", "hashline_edit": "Edit",
        "hashline_read": "Read", "grep": "Grep", "hashline_grep": "Grep", "list_dir": "Glob",
        "spawn_subagent": "Task", "todo_write": "TodoWrite", "web_search": "WebSearch", "web_fetch": "WebFetch",
    ]

    static func name(_ msg: HookMessage) -> String {
        (msg.payload.first("hook_event_name") ?? "").lowercased()
    }

    /// "<source>:<id>".
    static func session(_ msg: HookMessage) -> String? {
        msg.payload.first("session_id").map { "\(msg.source):\($0)" }
    }

    /// nil without a session id or a known event name.
    static func event(_ msg: HookMessage) -> Event? {
        guard let session = session(msg), let kind = kinds[name(msg)] else { return nil }

        return base(msg, session, kind)
    }

    /// The Event fields read the same way for every kind. Callers adjust kind, detail and questions.
    static func base(_ msg: HookMessage, _ session: String, _ kind: EventKind) -> Event {
        let p = msg.payload
        let tool = p.first("tool_name").map { toolNames[$0] ?? $0 }
        let input = p["tool_input"]
        // For the card only: e.input stays as the agent sent it, for the reply.
        let (changes, shown) = kind == .permission ? EditDiff.split(tool, input) : ([], input)

        var e = Event(
            session: session, source: msg.source, kind: kind, tool: tool, detail: detail(kind, p, shown), cwd: p.first("cwd"),
            process: AgentProcess(pid: msg.pid, pidStart: msg.pid_start),
            input: input,
            result: kind == .turnEnd ? p.first("last_assistant_message", "prompt_response") : nil
        )
        e.agent = p.first("agent_id")
        e.changes = changes
        e.agentType = p.first("agent_type")
        e.model = p["model"]?.string ?? p["model"]?.first("display_name", "id")
        e.response = p["tool_response"]
        // Some tools report a failure in their response and still count as run.
        e.failed = name(msg) == "posttoolusefailure" || e.response?["success"]?.bool == false
            || e.response?["error"].map { $0 != .null } == true
        e.cleared = kind == .sessionStart && p.first("source") == "clear"

        return e
    }

    static func questions(_ input: JSON?) -> [Question] {
        (input?["questions"]?.array ?? []).compactMap { q in
            guard let text = q.first("question", "prompt") else { return nil }

            let options = (q["options"]?.array ?? []).compactMap { o in
                (o.string ?? o.first("label")).map { QuestionOption(label: $0, description: o.first("description")) }
            }

            return Question(id: q.first("id") ?? text, text: text, header: q.first("header"), options: options,
                            multiSelect: (q["multiSelect"] ?? q["multi_select"] ?? q["is_multi_select"])?.bool ?? false, allowsOther: q["allowsOther"]?.bool ?? true, optional: q["optional"]?.bool ?? false)
        }
    }

    /// The whole task list, from a tool that sends one. Codex names it "plan", and only its update_plan tool sends one.
    static func todos(_ tool: String?, _ input: JSON?) -> [JSON]? {
        input?["todos"]?.array ?? (tool == "update_plan" ? input?["plan"]?.array : nil)
    }

    // MARK: Fields

    private static func detail(_ kind: EventKind, _ p: JSON, _ input: JSON?) -> String? {
        switch kind {
        case .prompt: return p.first("prompt").map(oneLine)
        case .idle: return p.first("message").map(oneLine)
        case .error: return p.first("last_assistant_message", "error_details", "error").map(oneLine)
        case .interrupted: return p.first("reason_details", "last_assistant_message", "reason").map(oneLine)
        default: break
        }

        // Antigravity's keys. It sends no permission request, where one of them would hide the other fields.
        let antigravityKeys = kind == .permission ? [] : ["CommandLine", "Path"]

        for key in ["command", "file_path", "filePath", "notebook_path", "path", "pattern", "url", "query"] + antigravityKeys {
            guard let v = input?[key], let t = text(v) else { continue }
            guard kind == .permission else { return oneLine(t) }

            // The user approves what the card shows: a permission request is never cut, and no field hides.
            return [t, fields(input, except: key)].compactMap { $0 }.joined(separator: "\n\n")
        }

        // Nor may it hide what it asks for.
        return kind == .permission ? fields(input) : nil
    }

    /// Each field of a tool input as "name: value". nil when there is none.
    static func fields(_ input: JSON?, except: String? = nil) -> String? {
        let lines = (input?.object ?? [:])
            .filter { $0.key != except && $0.value != .null }
            .sorted { $0.key < $1.key }
            .map { "\($0.key): \($0.value.string ?? String(decoding: $0.value.data(), as: UTF8.self))" }

        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }

    /// A string, or an argv array joined by spaces (MCP tools choose their own input shape).
    private static func text(_ v: JSON) -> String? {
        if let s = v.string, !s.isEmpty { return s }

        // An array with another value in it is no argv: joining would drop that value.
        let words = v.array ?? []
        let joined = words.compactMap(\.string)
        return joined.isEmpty || joined.count != words.count ? nil : joined.joined(separator: " ")
    }

    private static func oneLine(_ s: String) -> String {
        let line = s.split(maxSplits: 1, whereSeparator: \.isNewline).first.map(String.init) ?? s
        let t = line.trimmingCharacters(in: .whitespaces)

        return t.count > Config.detailMaxLength ? String(t.prefix(Config.detailMaxLength)) + "…" : t
    }
}
