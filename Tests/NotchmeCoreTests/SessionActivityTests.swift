import Testing
import Foundation
@testable import NotchmeCore

@MainActor
struct SessionActivityTests {
    let store = Store()

    /// One Claude hook payload through the Adapter into the Store.
    private func send(_ name: String, _ fields: [String: JSON] = [:]) {
        var payload = fields
        payload["session_id"] = "s1"
        payload["hook_event_name"] = .string(name)

        let message = HookMessage(source: "claude", payload: .object(payload))
        if let event = Adapters.event(from: message) { store.receive(event) { _ in } }
    }

    private func tool(_ name: String, _ tool: String, _ input: String, _ fields: [String: JSON] = [:]) {
        send(name, fields.merging(["tool_name": .string(tool), "tool_input": json(input)]) { $1 })
    }

    private var session: Session? { store.sessions["claude:s1"] }

    @Test func countsChangedLinesFilesAndCommands() {
        tool("PostToolUse", "Edit", #"{"file_path":"/a","old_string":"x\nold\ny","new_string":"x\nnew\nmore\ny"}"#)
        tool("PostToolUse", "MultiEdit", #"{"file_path":"/a","edits":[{"old_string":"1\n2","new_string":""}]}"#)
        tool("PostToolUse", "Write", #"{"file_path":"/b","content":"1\n2\n3\n"}"#)
        tool("PostToolUse", "apply_patch", #"{"command":"*** Begin Patch\n*** Update File: c\n@@\n same\n-gone\n+here\n*** End Patch"}"#)
        tool("PostToolUse", "Bash", #"{"command":"ls"}"#, ["agent_id": "a1"])

        #expect(session?.activity.files == ["/a", "/b", "c"])
        #expect(session?.activity.added == 2 + 3 + 1)
        #expect(session?.activity.removed == 1 + 2 + 1)
        #expect(session?.activity.commands == 1)
    }

    @Test func aFailedToolCountsNothingAndAPromptKeepsTheCounts() {
        tool("PostToolUse", "Bash", #"{"command":"ls"}"#)
        tool("PostToolUseFailure", "Bash", #"{"command":"false"}"#)
        tool("PostToolUse", "Write", #"{"file_path":"/a","content":"x"}"#, ["tool_response": json(#"{"error":"denied"}"#)])
        send("UserPromptSubmit", ["prompt": "again"])
        send("SessionStart", ["source": "resume"])

        #expect(session?.activity.commands == 1)
        #expect(session?.activity.files.isEmpty == true)

        send("SessionStart", ["source": "clear"])
        #expect(session?.activity.commands == 0)
    }

    @Test func aSubagentNeverEndsOrRevivesTheMainTurn() {
        let sub: [String: JSON] = ["agent_id": "a1", "agent_type": "Explore"]
        send("UserPromptSubmit", ["prompt": "go"])
        send("Stop")

        send("SubagentStart", sub)
        #expect(session?.state == .done)

        tool("PreToolUse", "Read", #"{"file_path":"/a"}"#, sub)
        #expect(session?.activity.subagents.map(\.doing) == ["Read: /a"])

        send("Stop")
        send("SubagentStop", sub)
        send("SubagentStop", ["agent_id": "internal"])
        #expect(session?.state == .done)
        #expect(session?.activity.subagents.map(\.type) == ["Explore"])
        #expect(session?.activity.subagents.first?.endedAt != nil)

        send("UserPromptSubmit", ["prompt": "next"])
        #expect(session?.activity.subagents.isEmpty == true)
        #expect(session?.activity.timeline.first?.text == "Prompt: next")
    }

    @Test func taskToolsBuildTheListAndTheCounts() {
        for (id, subject) in [("1", "Write it"), ("2", "Test it")] {
            tool("PostToolUse", "TaskCreate", #"{"subject":"\#(subject)"}"#,
                 ["tool_response": json(#"{"task":{"id":"\#(id)","subject":"\#(subject)"}}"#)])
        }
        tool("PostToolUse", "TaskUpdate", #"{"taskId":"1","status":"completed"}"#)

        #expect(session?.activity.tasks.map(\.text) == ["Write it", "Test it"])
        #expect(session?.tasks.map { [$0.done, $0.total] } == [1, 2])

        tool("PostToolUse", "TaskUpdate", #"{"taskId":"2","status":"deleted"}"#)
        #expect(session?.tasks.map { [$0.done, $0.total] } == [1, 1])

        // A whole list replaces it.
        tool("PreToolUse", "TodoWrite", #"{"todos":[{"content":"Ship it","status":"in_progress"}]}"#)
        #expect(session?.activity.tasks == [TaskItem(text: "Ship it", status: "in_progress")])
        #expect(session?.tasks.map { [$0.done, $0.total] } == [0, 1])
    }
}
