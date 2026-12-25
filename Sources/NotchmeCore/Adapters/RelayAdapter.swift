/// The Adapter of the agents whose sender is our code: the Pi extension and the OpenCode client.
/// They send a payload in Claude's form and read one neutral reply.
public struct RelayAdapter: Adapter {
    public let source: String

    /// True when a tool call needs the user's approval; a call that does not is a plain tool start.
    /// nil: the agent asks only when it needs approval, so each PermissionRequest is a request.
    private let gate: (@Sendable (_ tool: String, _ input: JSON?) -> Bool)?

    public init(source: String, gate: (@Sendable (_ tool: String, _ input: JSON?) -> Bool)? = nil) {
        self.source = source
        self.gate = gate
    }

    public func event(from msg: HookMessage) -> Event? {
        guard let session = HookPayload.session(msg), let kind = HookPayload.kinds[HookPayload.name(msg)] else { return nil }

        var e = HookPayload.base(msg, session, kind)

        if kind == .permission, e.tool != "AskUserQuestion", let gate, !gate(e.tool ?? "", e.input) {
            e = HookPayload.base(msg, session, .toolStart)
        }

        switch e.kind {
        case .permission where e.tool == "AskUserQuestion":
            e.kind = .question
            e.questions = HookPayload.questions(e.input)

        case .permission:
            e.canAlwaysAllow = msg.payload["always"]?.bool ?? false

        case .idle:
            // A dialog in the terminal that we cannot answer.
            guard msg.payload.first("notification_type") == "ui_prompt" else { return nil }

            (e.kind, e.canAnswer, e.detail) = (.question, false, nil)
            e.questions = msg.payload.first("message").map { [Question(id: $0, text: $0, options: [], allowsOther: false)] } ?? []

        default:
            break
        }

        // Only our senders use "title": Claude's Notification has a title of its own.
        e.title = msg.payload.first("title")

        // The OpenCode service runs the session, not the sender's process: Kill must not be offered.
        if source == "opencode" { (e.process.pid, e.process.pidStart) = (nil, nil) }

        return e
    }

    public func reply(_ d: Decision, to request: Event) -> JSON? {
        switch d {
        case .allow: ["decision": "allow"]
        case .alwaysAllow: ["decision": "always"]
        case .deny(let reason): .object(["decision": "deny"].merging(reason.map { ["message": .string($0)] } ?? [:]) { $1 })
        case .release: ["decision": "ask"]
        case .answer(let chosen): ["answers": .object(chosen.mapValues { .array($0.map(JSON.string)) })]
        case .stop: ["abort": true]
        }
    }
}
