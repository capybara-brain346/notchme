import Foundation

/// Agents whose hooks we only watch: no approval or question can be answered from a hook.
/// A soft stop is a deny on the next pre-tool hook, in the agent's own shape.
public struct ObserveAdapter: Adapter {
    public let source: String
    let deny: (@Sendable (String) -> JSON)?

    public func event(from msg: HookMessage) -> Event? {
        guard let session = HookPayload.session(msg), let kind = HookPayload.kinds[HookPayload.name(msg)] else { return nil }

        var e = HookPayload.base(msg, session, kind)

        if kind == .idle {
            // Copilot reports its terminal approval prompt as this notification.
            guard msg.payload.first("notification_type") == "permission_prompt" else { return nil }
            e.kind = .permission
        }

        if e.kind == .permission { e.canAnswer = false }

        return e
    }

    public func reply(_ d: Decision, to request: Event) -> JSON? {
        guard d == .stop, request.kind == .toolStart else { return nil }

        return deny?(Config.stopReason)
    }

    static let gemini = ObserveAdapter(source: "gemini") { ["decision": "deny", "reason": .string($0)] }
    static let antigravity = ObserveAdapter(source: "antigravity") { ["decision": "deny", "reason": .string($0)] }
    static let cursor = ObserveAdapter(source: "cursor") { ["permission": "deny", "user_message": .string($0), "agent_message": .string($0)] }
    static let copilot = ObserveAdapter(source: "copilot") { ["permissionDecision": "deny", "permissionDecisionReason": .string($0)] }

    /// Cline hook files print their own {"cancel":false}.
    static let cline = ObserveAdapter(source: "cline", deny: nil)
}
