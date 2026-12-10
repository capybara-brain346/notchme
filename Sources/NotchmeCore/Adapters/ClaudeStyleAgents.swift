import Foundation

/// One preset per Claude-style agent. Facts and open points: plan/technical-spec.md section 7.
extension ClaudeStyleAdapter {
    static let claude = ClaudeStyleAdapter(source: "claude", alwaysAllowRule: true, richReplies: true)
    static let qoder = ClaudeStyleAdapter(source: "qoder", alwaysAllowRule: true, richReplies: true)

    /// Codex fails closed on any field beyond allow or deny.
    static let codex = ClaudeStyleAdapter(source: "codex")
    static let qwen = ClaudeStyleAdapter(source: "qwen")

    /// No PermissionRequest hook: approvals only show as Notification(permission_prompt).
    static let droid = ClaudeStyleAdapter(source: "droid", approval: .notificationOnly)
    static let codebuddy = ClaudeStyleAdapter(source: "codebuddy", approval: .notificationOnly)
    static let grok = ClaudeStyleAdapter(source: "grok", approval: .notificationOnly)

    /// Kimi neither waits for nor reads a hook reply.
    static let kimi = ClaudeStyleAdapter(source: "kimi", approval: .observe, continueFalse: false)

    static let kiro = ClaudeStyleAdapter(source: "kiro", dialect: .kiro, continueFalse: false)
}
