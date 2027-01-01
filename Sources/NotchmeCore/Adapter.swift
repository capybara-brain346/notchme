import Foundation

/// One per agent. The only agent-specific code in the app (technical-spec section 7).
public protocol Adapter: Sendable {
    /// "claude". Same value as notch-hook --source.
    var source: String { get }

    /// nil = ignore this message.
    func event(from msg: HookMessage) -> Event?

    /// Agent JSON for the sender of the message. nil = no opinion (print nothing).
    /// `request` is the Event that opened the connection.
    func reply(_ d: Decision, to request: Event) -> JSON?

    /// True when a Stop reply ends the turn and maybe no further event follows.
    var refusalEndsTurn: Bool { get }
}

extension Adapter {
    public var refusalEndsTurn: Bool { true }
}

public enum Adapters {
    /// Every Adapter, by source. Add a new agent here and in Config.agents.
    public static let all: [String: any Adapter] = Dictionary(
        uniqueKeysWithValues: registered.map { ($0.source, $0) }
    )

    static let registered: [any Adapter] = [
        ClaudeAdapter(), CodexAdapter(), GeminiAdapter(), AntigravityAdapter(), GrokAdapter(),
        RelayAdapter(source: "pi", gate: { PiGate.current.asks($0, $1) }),
        RelayAdapter(source: "opencode"),
    ]

    public static func event(from msg: HookMessage) -> Event? {
        all[msg.source]?.event(from: msg)
    }
}
