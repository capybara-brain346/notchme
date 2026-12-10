import Foundation

/// The Adapter of every Claude-style agent: same payload keys, same hookSpecificOutput reply.
/// Per-agent differences are the fields below; the presets are in ClaudeStyleAgents.swift.
public struct ClaudeStyleAdapter: Adapter {
    /// What a PermissionRequest (or permission Notification) means for this agent.
    enum Approval: Sendable {
        case answer             // PermissionRequest waits for our reply
        case observe            // PermissionRequest is sent, but the agent never reads a reply
        case notificationOnly   // no PermissionRequest hook: only Notification(permission_prompt)
    }

    enum Dialect: Sendable {
        case claude             // {"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{...}}}
        case kiro               // same without hookEventName; behavior only
    }

    public let source: String
    var approval: Approval = .answer
    var dialect: Dialect = .claude
    var alwaysAllowRule = false     // agent keeps updatedPermissions rules (Claude, Qoder); others get a plain allow
    var richReplies = false         // agent honours updatedInput: AskUserQuestion and ExitPlanMode can be answered
    var continueFalse = true        // agent honours {"continue":false}; else a stop is a deny

    public func event(from msg: HookMessage) -> Event? {
        guard let session = HookPayload.session(msg), let kind = HookPayload.kinds[HookPayload.name(msg)] else { return nil }

        var e = HookPayload.base(msg, session, kind)

        switch kind {
        case .idle:
            let type = msg.payload.first("notification_type")

            // Claude sends this with the PermissionRequest: the PermissionRequest card is enough.
            if type == "permission_prompt", approval == .notificationOnly {
                e.kind = .permission
                e.canAnswer = false
            } else if type == "permission_prompt" || type == "auth_success" {
                return nil
            }

        case .permission:
            e.canAnswer = approval == .answer

            if e.tool == "AskUserQuestion" {
                e.kind = .question
                e.questions = HookPayload.questions(e.input)
                e.canAnswer = e.canAnswer && richReplies
            } else if e.tool == "ExitPlanMode" {
                e.kind = .plan
                e.detail = e.input?.first("plan")
                e.canAnswer = e.canAnswer && richReplies
            }

        default:
            break
        }

        return e
    }

    public func reply(_ d: Decision, to request: Event) -> JSON? {
        switch d {
        case .release:
            return nil

        case .deny:
            return decision("deny")

        case .allow:
            return allow(request)

        case .alwaysAllow:
            guard alwaysAllowRule, request.kind == .permission, let tool = request.tool else { return allow(request) }

            // An MCP rule with ruleContent never matches (CodeIsland #224).
            var rule: [String: JSON] = ["toolName": .string(tool)]
            if !tool.hasPrefix("mcp__") { rule["ruleContent"] = "*" }

            let permissions: JSON = [["type": "addRules", "rules": [.object(rule)], "behavior": "allow", "destination": "session"]]
            return decision("allow", ["updatedPermissions": permissions])

        case .answer(let chosen):
            guard richReplies, request.kind == .question, var input = request.input?.object else { return allow(request) }

            // Claude reads answers[question text]; the questions array must stay in updatedInput.
            var answers: [String: JSON] = [:]
            for q in request.questions {
                if let labels = chosen[q.id] { answers[q.text] = .string(labels.joined(separator: ", ")) }
            }

            input["answers"] = .object(answers)
            return decision("allow", ["updatedInput": .object(input)])

        case .stop:
            let deny: JSON? = request.isRequest ? decision("deny") : nil
            guard continueFalse else { return deny }

            var out: [String: JSON] = ["continue": false, "stopReason": .string(Config.stopReason)]
            if let deny { out.merge(deny.object ?? [:]) { $1 } }

            return .object(out)
        }
    }

    // MARK: Private

    /// Plan approval echoes the original input: the plan is accepted as shown.
    private func allow(_ request: Event) -> JSON {
        guard richReplies, request.kind == .plan, let input = request.input else { return decision("allow") }

        return decision("allow", ["updatedInput": input])
    }

    private func decision(_ behavior: String, _ extra: [String: JSON] = [:]) -> JSON {
        switch dialect {
        case .claude:
            let d = ["behavior": JSON.string(behavior)].merging(extra) { $1 }
            return ["hookSpecificOutput": ["hookEventName": "PermissionRequest", "decision": .object(d)]]

        case .kiro:
            return ["hookSpecificOutput": ["decision": ["behavior": .string(behavior)]]]
        }
    }
}
