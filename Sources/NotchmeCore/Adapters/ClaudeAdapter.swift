import Foundation

/// The Adapter of Claude Code: reads its hook payload and answers with hookSpecificOutput.
public struct ClaudeAdapter: Adapter {
    public let source = "claude"

    public func event(from msg: HookMessage) -> Event? {
        guard let session = HookPayload.session(msg), let kind = HookPayload.kinds[HookPayload.name(msg)] else { return nil }

        var e = HookPayload.base(msg, session, kind)
        // Only Claude transcripts hold titles.
        e.transcript = msg.payload.first("transcript_path")

        switch kind {
        case .sessionStart:
            // Compaction happens in the middle of a turn.
            if msg.payload.first("source") == "compact" { return nil }

        case .idle:
            // Only these types say something about the turn. "permission_prompt" is not one: the PermissionRequest card is enough.
            switch msg.payload.first("notification_type") {
            case "idle_prompt": break
            case "elicitation_dialog", "elicitation_url_dialog", "quota_auto_resume_stale": e.kind = .needsInput
            case "elicitation_complete", "elicitation_response": e.kind = .toolEnd
            // The turn continues by itself. No detail: a prompt's detail can become the title.
            case "quota_auto_resume_fired": (e.kind, e.detail) = (.prompt, nil)
            default: return nil
            }

        case .permission:
            e.suggestions = msg.payload["permission_suggestions"]?.array ?? []

            if e.tool == "AskUserQuestion" {
                e.kind = .question
                e.questions = HookPayload.questions(e.input)
            } else if e.tool == "ExitPlanMode" {
                e.kind = .plan
                // Next to the plan it can ask for permissions: those show too.
                e.detail = [e.input?.first("plan"), HookPayload.fields(e.input, except: "plan")]
                    .compactMap { $0 }.joined(separator: "\n\n")
            }

        case .turnEnd:
            // Without its agent, the end of a subagent would end the turn of the main thread.
            if HookPayload.name(msg) == "subagentstop", e.agent == nil { return nil }

        default:
            break
        }

        return e
    }

    public func reply(_ d: Decision, to request: Event) -> JSON? {
        switch d {
        case .release:
            return nil

        case .deny(let reason):
            return HookOutput.permission("deny", reason.map { ["message": .string($0)] } ?? [:])

        case .allow:
            return allow(request)

        case .alwaysAllow:
            // Echo Claude's own "don't ask again" rules; without them a plain allow is all we can safely say.
            guard request.kind == .permission, !request.suggestions.isEmpty else { return allow(request) }

            return HookOutput.permission("allow", ["updatedPermissions": .array(request.suggestions)])

        case .answer(let chosen):
            guard request.kind == .question, var input = request.input?.object else { return allow(request) }

            // Claude reads answers[question text]; the questions array must stay in updatedInput.
            var answers: [String: JSON] = [:]
            for q in request.questions {
                if let labels = chosen[q.id] { answers[q.text] = .string(labels.joined(separator: ", ")) }
            }

            input["answers"] = .object(answers)
            return HookOutput.permission("allow", ["updatedInput": .object(input)])

        case .stop:
            var out: [String: JSON] = ["continue": false, "stopReason": .string(Config.stopReason)]

            // continue:false alone does not block the tool call or the request in hand.
            if request.kind == .toolStart {
                out.merge(HookOutput.denyToolUse(Config.stopReason).object ?? [:]) { $1 }
            } else if request.isRequest {
                out.merge(HookOutput.permission("deny", ["interrupt": true]).object ?? [:]) { $1 }
            }

            return .object(out)
        }
    }

    // MARK: Private

    /// Plan approval echoes the original input: the plan is accepted as shown.
    private func allow(_ request: Event) -> JSON {
        guard request.kind == .plan, let input = request.input else { return HookOutput.permission("allow") }

        return HookOutput.permission("allow", ["updatedInput": input])
    }
}
