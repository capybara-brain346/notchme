import Foundation

/// One per agent. The only agent-specific code in the app (technical-spec section 7).
public protocol Adapter: Sendable {
    /// "claude", "codex", ... Same value as notch-hook --source.
    var source: String { get }

    /// nil = ignore this message.
    func event(from msg: HookMessage) -> Event?

    /// Agent JSON for notch-hook to print. nil = no opinion (print nothing).
    /// `request` is the Event that opened the connection.
    func reply(_ d: Decision, to request: Event) -> JSON?
}

public enum Adapters {
    /// Every Adapter, by source. Add a new agent here and in Config.agents.
    public static let all: [String: any Adapter] = Dictionary(
        uniqueKeysWithValues: registered.map { ($0.source, $0) }
    )

    static let registered: [any Adapter] = [
        ClaudeAdapter(),
    ]

    public static func event(from msg: HookMessage) -> Event? {
        all[msg.source]?.event(from: msg)
    }
}
