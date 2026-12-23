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

        case .permission:
            // Codex has no reply that stores a rule.
            e.canAlwaysAllow = false
            // While the hook waits, the terminal shows only "Running hook".
            e.holdsPrompt = true
            // Next to the command it can ask for the network or for a run without the sandbox.
            e.detail = [e.input?.first("command"), HookPayload.fields(e.input, except: "command")]
                .compactMap { $0 }.joined(separator: "\n\n")

        case .toolStart where e.tool == "request_user_input":
            // A hook cannot answer it: the card only shows that the terminal waits.
            (e.kind, e.canAnswer) = (.question, false)
            e.questions = HookPayload.questions(e.input)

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
        case .release, .answer:
            return nil

        case .allow, .alwaysAllow:
            return HookOutput.permission("allow")

        case .deny:
            return HookOutput.permission("deny", ["message": .string(Config.denyReason)])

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
