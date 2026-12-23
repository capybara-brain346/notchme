/// The hookSpecificOutput replies that Claude Code and Codex share.
enum HookOutput {
    /// Answers a PermissionRequest. `behavior` is "allow" or "deny".
    static func permission(_ behavior: String, _ extra: [String: JSON] = [:]) -> JSON {
        let decision = ["behavior": JSON.string(behavior)].merging(extra) { $1 }

        return ["hookSpecificOutput": ["hookEventName": "PermissionRequest", "decision": .object(decision)]]
    }

    /// Refuses the tool call of a PreToolUse.
    static func denyToolUse(_ reason: String) -> JSON {
        ["hookSpecificOutput": ["hookEventName": "PreToolUse", "permissionDecision": "deny",
                                "permissionDecisionReason": .string(reason)]]
    }
}
