import Foundation

/// OpenCode has no shell hooks. OpenCodePlugin runs notch-hook with a Claude-style payload and
/// reads the reply below from its stdout (the contract is in the OpenCodePlugin header comment).
public struct OpenCodeAdapter: Adapter {
    public let source = "opencode"
    private let parser = ClaudeStyleAdapter(source: "opencode", richReplies: true)

    public func event(from msg: HookMessage) -> Event? {
        parser.event(from: msg)
    }

    public func reply(_ d: Decision, to request: Event) -> JSON? {
        switch d {
        case .release:
            return nil

        case .allow:
            return ["reply": "once"]

        case .alwaysAllow:
            return ["reply": "always"]

        case .deny:
            return request.kind == .question ? ["reject": true] : ["reply": "reject"]

        case .answer(let chosen):
            return ["answers": .array(request.questions.map { q in .array((chosen[q.id] ?? []).map { .string($0) }) })]

        case .stop:
            switch request.kind {
            case .permission: return ["reply": "reject", "abort": true]
            case .question: return ["reject": true, "abort": true]
            default: return ["abort": true]
            }
        }
    }
}
