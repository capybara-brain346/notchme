import Foundation

/// One line from notch-hook to the Socket (technical-spec section 6).
public struct HookMessage: Codable, Sendable {
    public var v: Int
    public var source: String
    public var pid: Int32?
    public var pid_start: Int?
    public var tty: String?
    public var term: [String: String]
    public var payload: JSON
    public var block: Bool?             // notch-hook --block: the sender waits for a Decision
    public var type: String?             // nil for a hook event; Config.statusLineMessageType for a status line input

    public init(v: Int = 1, source: String, pid: Int32? = nil, pid_start: Int? = nil,
                tty: String? = nil, term: [String: String] = [:], payload: JSON, block: Bool? = nil) {
        self.v = v; self.source = source; self.pid = pid
        self.pid_start = pid_start; self.tty = tty; self.term = term; self.payload = payload; self.block = block
    }
}

/// One line from the app back to notch-hook. `stdout == nil` means print nothing.
public struct HookReply: Codable, Sendable {
    public var stdout: JSON?
    public init(stdout: JSON?) { self.stdout = stdout }
}

/// Facts only the notch-hook child process can see.
public struct AgentProcess: Equatable, Sendable {
    public var pid: Int32?
    public var pidStart: Int?
    public var tty: String?
    public var term: [String: String]

    public init(pid: Int32? = nil, pidStart: Int? = nil, tty: String? = nil, term: [String: String] = [:]) {
        self.pid = pid; self.pidStart = pidStart; self.tty = tty; self.term = term
    }

    /// Link to this session in the Claude desktop app. nil for an id of another form: it must not change the link's route.
    public var desktopSessionURL: URL? {
        guard let id = term[Config.claudeDesktopSessionKey],
              id.wholeMatch(of: #/local_[A-Za-z0-9-]+/#) != nil else { return nil }

        return URL(string: Config.claudeDesktopSessionLink + id)
    }
}

public enum EventKind: String, Sendable {
    case sessionStart, prompt, toolStart, toolEnd, permission, question, plan, idle, turnEnd, sessionEnd, error, interrupted, needsInput
    case subagentStart
    case attach                             // the terminal of a session: it never changes a state
    case stopListener                       // a connection that waits to be answered when the user presses Stop
}

public struct QuestionOption: Equatable, Sendable {
    public var label: String
    public var description: String?
    public init(label: String, description: String? = nil) { self.label = label; self.description = description }
}

public struct Question: Equatable, Sendable {
    public var id: String
    public var text: String
    public var header: String?
    public var options: [QuestionOption]
    public var multiSelect: Bool
    public var allowsOther: Bool
    public var optional: Bool

    public init(id: String, text: String, header: String? = nil, options: [QuestionOption],
                multiSelect: Bool = false, allowsOther: Bool = true, optional: Bool = false) {
        self.id = id; self.text = text; self.header = header; self.options = options
        self.multiSelect = multiSelect; self.allowsOther = allowsOther; self.optional = optional
    }
}

/// The shared event an Adapter makes from a HookMessage.
public struct Event: Sendable {
    public var session: String              // namespaced: "claude:<session_id>"
    public var source: String
    public var kind: EventKind
    public var tool: String?
    public var detail: String?              // "npm test", "auth.ts", plan text, notification text
    public var cwd: String?
    public var process: AgentProcess
    public var input: JSON?                 // raw tool input, echoed back in replies
    public var changes: [Change] = []       // kind == .permission: the text of an edit; `detail` holds the other fields
    public var questions: [Question]        // kind == .question
    public var tasks: (done: Int, total: Int)?
    public var result: String?              // last assistant message, on turnEnd
    public var agent: String? = nil         // subagent id; nil on the main thread
    public var agentType: String? = nil     // "Explore"
    public var model: String? = nil         // model id or name, when the agent sends it
    public var response: JSON? = nil        // tool response of a finished tool
    public var failed: Bool = false         // a finished tool that did not succeed
    public var cleared: Bool = false        // a session start after "clear": what the session did starts from zero
    public var transcript: String? = nil    // path of the session's JSONL transcript
    public var suggestions: [JSON] = []     // permission_suggestions of a PermissionRequest: the agent's own "always allow" rules
    public var title: String? = nil         // session title that the agent gives; it wins over the prompt
    public var canAnswer: Bool = true       // false: a "passive" request, the agent can be answered only in its terminal
    public var canAlwaysAllow: Bool = true  // false: no "Always allow" button
    public var holdsPrompt: Bool = false    // true: the agent shows no prompt of its own while the request waits here

    public init(session: String, source: String, kind: EventKind, tool: String? = nil, detail: String? = nil,
                cwd: String? = nil, process: AgentProcess = AgentProcess(), input: JSON? = nil,
                questions: [Question] = [], tasks: (done: Int, total: Int)? = nil, result: String? = nil) {
        self.session = session; self.source = source; self.kind = kind; self.tool = tool; self.detail = detail
        self.cwd = cwd; self.process = process; self.input = input; self.questions = questions
        self.tasks = tasks; self.result = result
    }

    /// permission / question / plan wait for a user Decision on the open connection.
    public var isRequest: Bool { kind == .permission || kind == .question || kind == .plan }
}

/// What the user decided on a card.
public enum Decision: Equatable, Sendable {
    case allow
    case deny(String? = nil)              // the text tells the agent why
    case alwaysAllow
    case answer([String: [String]])         // questionID -> chosen labels (or the "Other" free text)
    case stop                               // soft stop: continue:false
    case release                            // no opinion: the agent shows its own prompt
}
