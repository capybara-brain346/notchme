/// The Adapter of Codex. Its hooks look like Claude Code's, but it refuses reply fields that Claude accepts.
public struct CodexAdapter: Adapter {
    public let source = "codex"
    /// Codex takes a refusal as a tool result and goes on: its turn ends with its own Stop event.
    public let refusalEndsTurn = false

    public func event(from msg: HookMessage) -> Event? {
        guard let session = HookPayload.session(msg), let kind = HookPayload.kinds[HookPayload.name(msg)] else { return nil }

        var e = HookPayload.base(msg, session, kind)

        switch kind {
        case .sessionStart:
            // Compaction happens in the middle of a turn.
            if msg.payload.first("source") == "compact" { return nil }

        case .error:
            // A background compaction says nothing about the turn.
            if msg.payload.first("status") != "failed" || msg.payload.first("kind") == "background_compaction" { return nil }

        case .turnEnd:
            // Without its agent, the end of a subagent would end the turn of the main thread.
            if HookPayload.name(msg) == "subagentstop", e.agent == nil { return nil }

        case .permission:
            // Codex has no reply that stores a rule.
            e.canAlwaysAllow = false
            // While the hook waits, the terminal shows only "Running hook".
            e.holdsPrompt = true

        case .toolStart where e.tool == Config.codexQuestionTool:
            e.kind = .question
            e.questions = HookPayload.questions(e.input)
            // Two hooks report the question. Only the one that waits can answer it, and only with a question to show.
            e.canAnswer = msg.block == true && !e.questions.isEmpty
            e.holdsPrompt = e.canAnswer

        default:
            break
        }

        // The patch starts with a fixed line: a row shows the changed file instead.
        if e.tool == "apply_patch", e.kind != .permission, let patch = e.input?.first("command") {
            e.detail = patch.firstMatch(of: #/\*\*\* (?:Add|Update|Delete) File: (.+)/#).map { String($0.1) }
        }

        return e
    }

    /// Never continue, stopReason, interrupt, updatedInput or updatedPermissions:
    /// Codex then ignores the reply, and a refused tool runs.
    public func reply(_ d: Decision, to request: Event) -> JSON? {
        switch d {
        case .release:
            return nil

        case .answer(let chosen):
            guard request.kind == .question else { return nil }

            // A hook cannot return a tool result: it refuses the tool, and the reason carries the answers.
            let answers = request.questions.map { q in
                let labels = chosen[q.id]?.joined(separator: ", ") ?? ""
                return "Question: \(q.text)\nAnswer: \(labels.isEmpty ? "(no answer)" : labels)"
            }

            return HookOutput.denyToolUse(([Config.codexAnswerPreamble] + answers).joined(separator: "\n\n"))

        case .allow, .alwaysAllow:
            return HookOutput.permission("allow")

        case .deny(let reason):
            return HookOutput.permission("deny", ["message": .string(reason ?? Config.denyReason)])

        case .stop:
            switch request.kind {
            // A question is the PreToolUse of request_user_input.
            case .toolStart, .question: return HookOutput.denyToolUse(Config.stopReason)
            case .permission: return HookOutput.permission("deny", ["message": .string(Config.stopReason)])
            default: return nil
            }
        }
    }
}
