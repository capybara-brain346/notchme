import Foundation

/// Turns the events of one OpenCode service into Claude-style payloads for RelayAdapter.
/// It remembers what a later event does not repeat. No I/O.
public struct OpenCodeTranslator: Sendable {
    public enum Output: Equatable, Sendable {
        case event(JSON)                        // the only reply that matters to it is "abort"
        case request(JSON, OpenCodeRequest)     // a card that the user can answer
        case close(String)                      // the id of a request that was settled elsewhere
    }

    private struct Info: Sendable {
        var parent: String?
        var directory: String?
        var title: String?
    }

    private struct Open: Sendable {
        var session: String
        var card: Output?       // nil: a passive card, only the terminal can answer it
    }

    private var sessions: [String: Info] = [:]
    private var tools: [String: String] = [:]       // session and call id -> tool name
    private var inputs: [String: JSON] = [:]        // session and call id -> tool input
    private var prompts: [String: String] = [:]     // by session, until its turn starts
    private var texts: [String: String] = [:]       // last assistant text of the turn, by session
    private var open: [String: Open] = [:]          // by permission or form id
    private var shown: Set<String> = []             // root sessions that got an event
    private var running: Set<String> = []           // root sessions with a turn

    public init() {}

    // MARK: Sessions

    /// The session that an event is about, when the event needs its parent and directory.
    public static func session(of envelope: JSON) -> String? {
        let type = envelope.first("type")
        guard type != "session.created", type != "session.deleted", let data = envelope["data"] else { return nil }

        let id = data["form"]?.first("sessionID") ?? data.first("sessionID")

        // "global": a form of an MCP server that belongs to no session.
        return id == "global" ? nil : id
    }

    /// The session, or its first ancestor, that `register` has not seen. nil: the whole chain is known.
    public func missing(_ session: String) -> String? {
        var seen: Set<String> = []
        var id = session

        while let info = sessions[id] {
            guard let parent = info.parent, seen.insert(parent).inserted else { return nil }
            id = parent
        }

        return id
    }

    /// `info` is a session object of the service; nil when the service does not have it.
    public mutating func register(_ session: String, _ info: JSON?) {
        sessions[session] = Info(parent: info?.first("parentID"), directory: info?["location"]?.first("directory"),
                                 title: info?.first("title"))
    }

    /// Sessions that have a card.
    public var openSessions: Set<String> { Set(open.values.map(\.session)) }

    // MARK: Events

    public mutating func translate(_ envelope: JSON) -> [Output] {
        guard let type = envelope.first("type"), let data = envelope["data"] else { return [] }

        switch type {
        case "permission.asked": return permission(data)
        case "permission.replied": return settle(data.first("requestID"))
        case "form.created": return data["form"].map { form($0) } ?? []
        case "form.replied", "form.cancelled": return settle(data.first("id"))
        default: break
        }

        guard type.hasPrefix("session."), let session = data.first("sessionID") else { return [] }

        // A subagent reports on its root session, and its turns say nothing about that session.
        let isChild = root(session) != session
        let call = "\(session)/\(data.first("id") ?? "")"

        switch type {
        case "session.created":
            register(session, data)

        case "session.moved":
            sessions[session]?.directory = data["location"]?.first("directory")

        case "session.renamed":
            sessions[session]?.title = data.first("title")

            // Attach only updates a row. A session that never had one must not get one from a rename.
            if shown.contains(session) { return [.event(payload("Attach", session))] }

        case "session.deleted":
            var out = settleAll(of: session)
            if !isChild, shown.contains(session) { out.append(.event(payload("SessionEnd", session))) }
            sessions[session] = nil
            shown.remove(session)
            running.remove(session)
            return out

        case "session.inbox.enqueued":
            if let item = data["item"], item.first("type") == "user" { prompts[session] = item["payload"]?.first("text") }

        case "session.tool.input.started":
            tools[call] = data.first("name")

        case "session.tool.called":
            inputs[call] = data["input"]
            return [.event(payload("PreToolUse", session, ["tool_name": tools[call].map(JSON.string), "tool_input": data["input"]]))]

        case "session.tool.success", "session.tool.failed":
            let name = type == "session.tool.failed" ? "PostToolUseFailure" : "PostToolUse"
            let fields = ["tool_name": tools.removeValue(forKey: call).map(JSON.string), "tool_input": inputs.removeValue(forKey: call)]

            return [.event(payload(name, session, fields))]

        case "session.text.ended":
            texts[session] = data.first("text")

        case "session.execution.started":
            texts[session] = nil
            return isChild ? [] : start(session)

        case "session.execution.succeeded", "session.execution.failed", "session.execution.interrupted":
            // Nothing can wait for an answer after the turn.
            var out = settleAll(of: session)
            let text = texts.removeValue(forKey: session)

            if isChild {
                out.append(.event(payload("SubagentStop", session)))
            } else {
                running.remove(session)
                out.append(.event(end(of: session, type, data, text)))
            }

            return out

        default:
            break
        }

        return []
    }

    /// After a (re)connect: the difference between what we hold and what the service holds now.
    public mutating func resync(active: [String], permissions: [JSON], forms: [JSON]) -> [Output] {
        let pending = Set((permissions + forms).compactMap { $0.first("id") })
        var out = open.keys.filter { !pending.contains($0) }.sorted().flatMap { settle($0) }
        let live = Set(active.filter { root($0) == $0 })

        // Its turn ended while we did not listen.
        for session in running.subtracting(live).sorted() {
            running.remove(session)
            out.append(.event(payload("Stop", session)))
        }

        for session in live.subtracting(running).sorted() { out += start(session) }

        return out + permissions.flatMap { permission($0) } + forms.flatMap { form($0) }
    }

    /// The reply to a request failed, so it still waits: show its card again.
    public func reopen(_ id: String) -> [Output] {
        open[id]?.card.map { [$0] } ?? []
    }

    /// The service is gone.
    public mutating func end() -> [Output] {
        var out = open.keys.sorted().flatMap { settle($0) }
        for session in shown.sorted() { out.append(.event(payload("SessionEnd", session))) }
        self = OpenCodeTranslator()

        return out
    }

    // MARK: Private

    private func root(_ session: String) -> String {
        var seen: Set<String> = []
        var id = session

        while let parent = sessions[id]?.parent, seen.insert(parent).inserted { id = parent }

        return id
    }

    private mutating func payload(_ name: String, _ session: String, _ fields: [String: JSON?] = [:]) -> JSON {
        let root = root(session)
        shown.insert(root)

        var p = fields.compactMapValues { $0 }
        p["hook_event_name"] = .string(name)
        p["session_id"] = .string(root)
        p["cwd"] = sessions[root]?.directory.map(JSON.string)
        p["title"] = sessions[root]?.title.map(JSON.string)
        if root != session { p["agent_id"] = .string(session) }

        return .object(p)
    }

    /// A turn of a root session. The StopListener waits for the Stop button.
    private mutating func start(_ session: String) -> [Output] {
        running.insert(session)
        let prompt = prompts.removeValue(forKey: session).map(JSON.string)

        return [.event(payload("UserPromptSubmit", session, ["prompt": prompt])), .event(payload("StopListener", session))]
    }

    private mutating func end(of session: String, _ type: String, _ data: JSON, _ text: String?) -> JSON {
        switch type {
        case "session.execution.failed":
            payload("StopFailure", session, ["error_details": data["error"]?.first("message").map(JSON.string)])

        // A shutdown is no user stop: the service resumes the turn later.
        case "session.execution.interrupted" where data.first("reason") != "shutdown":
            payload("Interrupt", session)

        default:
            payload("Stop", session, ["last_assistant_message": text.map(JSON.string)])
        }
    }

    private mutating func permission(_ r: JSON) -> [Output] {
        guard let id = r.first("id"), let session = r.first("sessionID"), let action = r.first("action"), open[id] == nil
        else { return [] }

        let resources = r["resources"]?.array?.compactMap(\.string).joined(separator: "\n") ?? ""
        let fields: [String: JSON?] = [
            "tool_name": .string(action),
            "tool_input": .object(resources.isEmpty ? [:] : [action == "shell" ? "command" : "path": .string(resources)]),
            // Without "save" patterns, "always" saves nothing.
            "always": .bool(r["save"]?.array?.isEmpty == false),
        ]

        let request = OpenCodeRequest(id: id, path: "/api/session/\(session)/permission/\(id)")

        return show(id, session, .request(payload("PermissionRequest", session, fields), request))
    }

    /// A form of text and choice fields is a question card. Another form can only be answered in the terminal.
    private mutating func form(_ f: JSON) -> [Output] {
        guard let id = f.first("id"), let session = f.first("sessionID"), session != "global", open[id] == nil
        else { return [] }

        var request = OpenCodeRequest(id: id, path: "/api/session/\(session)/form/\(id)", fields: [:])
        var questions: [JSON] = []

        for field in f["fields"]?.array ?? [] {
            let type = field.first("type")

            guard let key = field.first("key"), type == "string" || type == "multiselect",
                  field["hidden"]?.bool != true, field["when"]?.array?.isEmpty != false
            else {
                open[id] = Open(session: session)
                let message = f.first("title").map(JSON.string)

                return [.event(payload("Notification", session, ["notification_type": "ui_prompt", "message": message]))]
            }

            let options = field["options"]?.array ?? []
            let title = field.first("title")
            let description = field.first("description")
            var labels: [String: String] = [:]

            var question: [String: JSON] = [
                "id": .string(key),
                "question": .string(description ?? title ?? key),
                "multiSelect": .bool(type == "multiselect"),
                "allowsOther": .bool(field["custom"]?.bool ?? options.isEmpty),
                "optional": .bool(field["required"]?.bool != true),
                "options": .array(options.compactMap { o in
                    guard let value = o.first("value") else { return nil }

                    let label = o.first("label") ?? value
                    labels[label] = value
                    var option: [String: JSON] = ["label": .string(label)]
                    option["description"] = o.first("description").map(JSON.string)

                    return .object(option)
                }),
            ]

            // Without a description the title is the question itself.
            if description != nil { question["header"] = title.map(JSON.string) }

            questions.append(.object(question))
            request.fields?[key] = OpenCodeRequest.Field(multi: type == "multiselect", values: labels)
        }

        let fields: [String: JSON?] = ["tool_name": "AskUserQuestion", "tool_input": .object(["questions": .array(questions)])]

        return show(id, session, .request(payload("PermissionRequest", session, fields), request))
    }

    private mutating func show(_ id: String, _ session: String, _ card: Output) -> [Output] {
        open[id] = Open(session: session, card: card)

        return [card]
    }

    private mutating func settle(_ id: String?) -> [Output] {
        guard let id, let request = open.removeValue(forKey: id) else { return [] }

        // A passive card has no connection to close: a tool end of its session removes it.
        return request.card == nil ? [.event(payload("PostToolUse", request.session))] : [.close(id)]
    }

    private mutating func settleAll(of session: String) -> [Output] {
        open.filter { $0.value.session == session }.keys.sorted().flatMap { settle($0) }
    }
}
