import Foundation

public struct TaskItem: Equatable, Sendable {
    public var id: String?                  // Claude's Task tools only: a whole-list tool needs none
    public var text: String
    public var status: String               // as the agent names it: "pending", "in_progress", "completed"

    public var isDone: Bool { status == "completed" }
}

public struct Subagent: Identifiable, Equatable, Sendable {
    public let id: String                   // agent_id
    public var type: String?                // agent_type
    public var doing: String?               // its current tool
    public let startedAt: Date
    public var endedAt: Date?               // nil while it runs
}

public struct ActivityItem: Identifiable, Equatable, Sendable {
    public let id: Int
    public let at: Date
    public let text: String
    public let bySubagent: Bool
}

/// What a session did since Notchme first saw it. In memory only.
public struct SessionActivity: Equatable, Sendable {
    public private(set) var files: Set<String> = []
    public private(set) var commands = 0
    public private(set) var added = 0
    public private(set) var removed = 0
    public private(set) var tasks: [TaskItem] = []
    public private(set) var subagents: [Subagent] = []
    public private(set) var timeline: [ActivityItem] = []   // newest first
    private var logged = 0

    public init() {}

    /// `doing` names the tool of `e` in one line.
    mutating func record(_ e: Event, doing: String?, at now: Date) {
        if let agent = e.agent { track(agent, e, doing: doing, at: now) }

        switch e.kind {
        case .prompt:
            subagents.removeAll { $0.endedAt != nil }
            if let prompt = e.detail { log("Prompt: \(prompt)", e, now) }

        case .toolStart:
            if let doing { log(doing, e, now) }

        case .toolEnd where !e.failed:
            count(e)

        case .turnEnd where e.agent == nil:
            log("Turn done", e, now)

        case .error, .interrupted:
            guard e.agent == nil else { break }
            log(e.kind == .error ? "Turn failed" : "Interrupted", e, now)

            // A subagent may get no end of its own. One that goes on shows again with its next tool.
            for i in subagents.indices where subagents[i].endedAt == nil {
                (subagents[i].endedAt, subagents[i].doing) = (now, nil)
            }

        default:
            break
        }

        if let todos = HookPayload.todos(e.tool, e.input) {
            tasks = todos.map {
                TaskItem(text: $0.first("content", "step", "description", "subject") ?? "", status: $0.first("status") ?? "pending")
            }
        }
    }

    // MARK: Private

    private mutating func track(_ agent: String, _ e: Event, doing: String?, at now: Date) {
        let found = subagents.firstIndex { $0.id == agent }
        // Only a start opens a record: Claude also ends internal agents that it never started.
        guard found != nil || e.kind == .subagentStart || e.kind == .toolStart else { return }

        let i = found ?? subagents.count
        if found == nil {
            subagents.append(Subagent(id: agent, type: e.agentType, startedAt: now))
            log("\(e.agentType ?? "Subagent") started", e, now)
        }

        switch e.kind {
        case .subagentStart, .toolStart:
            (subagents[i].doing, subagents[i].endedAt) = (e.kind == .toolStart ? doing : nil, nil)

        case .toolEnd:
            subagents[i].doing = nil

        case .turnEnd, .error, .interrupted:
            guard subagents[i].endedAt == nil else { return }

            (subagents[i].doing, subagents[i].endedAt) = (nil, now)
            log("\(subagents[i].type ?? "Subagent") finished", e, now)

        default:
            break
        }
    }

    /// One successful tool call, from its input.
    private mutating func count(_ e: Event) {
        guard let input = e.input else { return }

        switch e.tool {
        case "Bash":
            if input["command"] != nil { commands += 1 }

        case "Edit", "MultiEdit":
            guard let path = input.first("file_path", "filePath", "path") else { return }
            files.insert(path)

            // shortcut: a replace_all edit counts once; read the tool response if the totals must be exact.
            for edit in input["edits"]?.array ?? [input] {
                change(from: edit.first("old_string", "oldString", "oldText"), to: edit.first("new_string", "newString", "newText"))
            }

        case "Write":
            guard let path = input.first("file_path", "filePath", "path") else { return }
            files.insert(path)
            added += Self.lines(input.first("content")).count

        case "apply_patch":
            patch(input.first("command", "patchText", "input") ?? "")

        case "TaskCreate":
            guard let id = Self.id(e.response?["task"]?["id"]), let text = input.first("subject") else { return }

            tasks.removeAll { $0.id == id }
            tasks.append(TaskItem(id: id, text: text, status: "pending"))

        case "TaskUpdate":
            let id = Self.id(input["taskId"] ?? input["id"] ?? input["task_id"])
            // A task from before Notchme saw the session has no text to show.
            guard let id, let i = tasks.firstIndex(where: { $0.id == id }) else { return }

            if input.first("status") == "deleted" {
                tasks.remove(at: i)
            } else {
                tasks[i].status = input.first("status") ?? tasks[i].status
                tasks[i].text = input.first("subject") ?? tasks[i].text
            }

        default:
            break
        }
    }

    /// Lines that stay at the start and the end of an edit are context, not a change.
    private mutating func change(from old: String?, to new: String?) {
        var before = Self.lines(old)[...], after = Self.lines(new)[...]

        while let line = before.first, line == after.first { (before, after) = (before.dropFirst(), after.dropFirst()) }
        while let line = before.last, line == after.last { (before, after) = (before.dropLast(), after.dropLast()) }

        removed += before.count
        added += after.count
    }

    /// Codex's patch format: "*** Update File: a.swift", then lines that start with "+", "-" or a space.
    private mutating func patch(_ text: String) {
        for line in Self.lines(text) {
            if let file = line.firstMatch(of: #/^\*\*\* (?:Add|Update|Delete) File: (.+)/#) {
                files.insert(String(file.1))
            } else if line.hasPrefix("+") {
                added += 1
            } else if line.hasPrefix("-") {
                removed += 1
            }
        }
    }

    private mutating func log(_ text: String, _ e: Event, _ now: Date) {
        logged += 1
        timeline.insert(ActivityItem(id: logged, at: now, text: text, bySubagent: e.agent != nil), at: 0)
        if timeline.count > Config.timelineLimit { timeline.removeLast() }
    }

    /// The last line break ends a line; it does not start an empty one.
    private static func lines(_ text: String?) -> [Substring] {
        guard let text, !text.isEmpty else { return [] }

        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        return text.hasSuffix("\n") ? lines.dropLast() : lines
    }

    private static func id(_ value: JSON?) -> String? {
        value?.string ?? value?.int.map(String.init)
    }
}
