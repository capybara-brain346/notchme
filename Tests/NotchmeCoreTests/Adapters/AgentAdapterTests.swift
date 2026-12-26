import AppKit
import Testing
@testable import NotchmeCore

private func codexEvent(_ fields: String) -> Event? {
    CodexAdapter().event(from: message("codex", #"{"session_id":"s1","cwd":"/p","transcript_path":"/t.jsonl",\#(fields)}"#))
}

struct CodexAdapterTests {
    let codex = CodexAdapter()

    @Test func eventsAndRepliesInCodexForm() throws {
        let bash = try #require(codexEvent(#"""
        "hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"rm -rf build"}
        """#))
        #expect(bash.kind == .permission)
        #expect(bash.detail == "rm -rf build")
        #expect(!bash.canAlwaysAllow)
        #expect(bash.transcript == nil)     // only Claude's transcripts are read
        #expect(codex.reply(.allow, to: bash)
            == json(#"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}"#))

        let question = try #require(codexEvent(#"""
        "hook_event_name":"PreToolUse","tool_name":"request_user_input","tool_input":{"questions":[
        {"id":"q1","header":"Mode","question":"Which mode?","options":[{"label":"Fast","description":"quick"}]}]}
        """#))
        #expect(question.kind == .question && !question.canAnswer)
        #expect(question.questions.map(\.id) == ["q1"])

        let patch = try #require(codexEvent(##"""
        "hook_event_name":"PreToolUse","tool_name":"apply_patch",
        "tool_input":{"command":"*** Begin Patch\n*** Update File: a.swift\n*** End Patch"}
        """##))
        #expect(patch.detail == "a.swift")

        let plan = try #require(codexEvent(#"""
        "hook_event_name":"PostToolUse","tool_name":"update_plan",
        "tool_input":{"plan":[{"step":"a","status":"completed"},{"step":"b","status":"pending"}]}
        """#))
        #expect(HookPayload.todos(plan.tool, plan.input)?.count == 2)

        #expect(codexEvent(#""hook_event_name":"SessionStart","source":"compact""#) == nil)
        #expect(codexEvent(#""hook_event_name":"PostModelRequest","status":"completed""#) == nil)
        #expect(codexEvent(#""hook_event_name":"PostModelRequest","status":"failed","error":"quota""#)?.detail == "quota")
    }

    @Test func aSubagentStopEndsOnlyTheSubagent() throws {
        let stop = try #require(codexEvent(#""hook_event_name":"SubagentStop","agent_id":"a1""#))
        #expect(stop.kind == .turnEnd && stop.agent == "a1")
        #expect(codex.reply(.release, to: stop) == nil)
        #expect(codexEvent(#""hook_event_name":"SubagentStop""#) == nil)

        guard case .hooks(let events, _) = Config.installSpecs.first(where: { $0.source == "codex" })?.format else {
            Issue.record("expected hooks for codex")
            return
        }

        #expect(events.contains { $0.name == "SubagentStop" && !$0.blocks })
    }

    /// The user allows what the card shows, so it must show all that Codex asks for.
    @Test func aCardShowsEachFieldOfTheRequest() {
        func detail(_ tool: String, _ input: String) -> String? {
            codexEvent(#""hook_event_name":"PermissionRequest","tool_name":"\#(tool)","tool_input":\#(input)"#)?.detail
        }

        #expect(detail("Bash", #"{"command":"curl x","description":"network-access x:443","sandbox_permissions":"require_escalated"}"#)
            == "curl x\n\ndescription: network-access x:443\nsandbox_permissions: require_escalated")
        #expect(detail("request_permissions", #"{"reason":null,"permissions":{"network":true}}"#) == #"permissions: {"network":true}"#)
        #expect(detail("write_stdin", #"{"chars":"y"}"#) == "chars: y")

        // Every agent: a tool of an MCP server has fields that we do not know.
        let mcp = ClaudeAdapter().event(from: message("claude", #"""
        {"session_id":"s1","hook_event_name":"PermissionRequest","tool_name":"mcp__db__drop","tool_input":{"table":"users"}}
        """#))
        #expect(mcp?.detail == "table: users")
    }

    /// Codex ignores a reply with any of these fields, and then the refused tool runs.
    @Test func aRefusalHasNoFieldThatCodexRejects() throws {
        let permission = try #require(codexEvent(#""hook_event_name":"PermissionRequest","tool_name":"Bash""#))
        let tool = try #require(codexEvent(#""hook_event_name":"PreToolUse","tool_name":"Bash""#))

        for (decision, event) in [(Decision.deny(), permission), (.stop, permission), (.stop, tool)] {
            let reply = try #require(codex.reply(decision, to: event))
            let text = String(decoding: reply.data(), as: UTF8.self)

            #expect(text.contains("\"deny\""))
            #expect(!["continue", "stopReason", "interrupt", "updated"].contains { text.contains($0) })
        }
    }
}

struct GeminiAdapterTests {
    let gemini = GeminiAdapter()

    func event(_ fields: String) -> Event? {
        gemini.event(from: message("gemini", #"{"session_id":"s1",\#(fields)}"#))
    }

    @Test func promptsArePassiveAndOnlyStopHasAReply() throws {
        let exec = try #require(event(#"""
        "hook_event_name":"Notification","notification_type":"ToolPermission","message":"Confirm",
        "details":{"type":"exec","title":"Confirm Shell Command","command":"rm -rf build","rootCommand":"rm"}
        """#))
        #expect(exec.kind == .permission && !exec.canAnswer)
        #expect(exec.tool == "Bash" && exec.detail == "rm -rf build")
        #expect(gemini.reply(.stop, to: exec) == nil)

        let ask = try #require(event(#"""
        "hook_event_name":"BeforeTool","tool_name":"ask_user","tool_input":{"questions":[
        {"question":"Which name?","header":"Name","type":"text"}]}
        """#))
        #expect(ask.kind == .question && !ask.canAnswer)
        #expect(ask.questions.first?.options == [])
        #expect(event(#""hook_event_name":"Notification","notification_type":"ToolPermission","details":{"type":"ask_user"}"#) == nil)

        let shell = try #require(event(#"""
        "hook_event_name":"BeforeTool","tool_name":"run_shell_command","tool_input":{"command":"ls"}
        """#))
        #expect(shell.tool == "Bash")
        #expect(gemini.reply(.stop, to: shell) == json(#"{"continue":false,"stopReason":"Stopped from notch"}"#))

        #expect(event(#""hook_event_name":"AfterAgent","prompt_response":"Done.""#)?.result == "Done.")
    }
}

struct AntigravityAdapterTests {
    let agy = AntigravityAdapter()

    func event(_ name: String, _ fields: String, conversation: String = "c1") -> Event? {
        agy.event(from: message("antigravity",
            #"{"hookEventName":"\#(name)","conversationId":"\#(conversation)","rootConversationId":"c1",\#(fields)}"#))
    }

    @Test func eventsOfATurnAndTheStopReplies() throws {
        let prompt = try #require(event("PreInvocation", #""invocationNum":0,"lastUserInput":"Fix the bug""#))
        #expect(prompt.kind == .prompt && prompt.detail == "Fix the bug")
        #expect(prompt.session == "antigravity:c1" && prompt.agent == nil)

        let next = try #require(event("PreInvocation", #""invocationNum":1"#))
        #expect(next.kind == .toolEnd)
        #expect(agy.reply(.stop, to: next) == ["terminationBehavior": "terminate"])

        let sub = try #require(event("PreInvocation", #""invocationNum":0"#, conversation: "c2"))
        #expect(sub.kind == .toolEnd && sub.session == "antigravity:c1" && sub.agent == "c2")

        let shell = try #require(event("PreToolUse", #""toolCall":{"name":"run_command","args":{"CommandLine":"ls"}}"#))
        #expect(shell.kind == .toolStart && shell.tool == "Bash" && shell.detail == "ls")
        #expect(agy.reply(.stop, to: shell) == ["decision": "deny", "reason": "Stopped from notch"])

        let ask = try #require(event("PreToolUse", #"""
        "toolCall":{"name":"ask_question","args":{"questions":[
        {"question":"Which?","options":["A",{"label":"B"}],"is_multi_select":true}]}}
        """#))
        #expect(ask.kind == .question && !ask.canAnswer)
        #expect(ask.questions.first?.options.map(\.label) == ["A", "B"])
        #expect(ask.questions.first?.multiSelect == true)

        #expect(event("Stop", #""terminationReason":"NO_TOOL_CALL","error":"""#)?.kind == .turnEnd)
        #expect(event("Stop", #""terminationReason":"USER_CANCELED""#)?.kind == .interrupted)

        let failed = try #require(event("Stop", #""terminationReason":"ERROR","error":"quota""#))
        #expect(failed.kind == .error && failed.detail == "quota")
    }
}

struct RelayAdapterTests {
    let permission = #"{"session_id":"s1","hook_event_name":"PermissionRequest","tool_name":"bash","always":true}"#

    @Test func theGateDecidesAndEachDecisionHasANeutralReply() throws {
        let pi = RelayAdapter(source: "pi", gate: { tool, _ in tool == "Bash" })
        let gated = try #require(pi.event(from: message("pi", permission)))
        #expect(gated.kind == .permission && gated.canAlwaysAllow)

        let open = RelayAdapter(source: "pi", gate: { _, _ in false })
        #expect(open.event(from: message("pi", permission))?.kind == .toolStart)

        #expect(pi.reply(.allow, to: gated) == ["decision": "allow"])
        #expect(pi.reply(.alwaysAllow, to: gated) == ["decision": "always"])
        #expect(pi.reply(.deny(), to: gated) == ["decision": "deny"])
        #expect(pi.reply(.release, to: gated) == ["decision": "ask"])
        #expect(pi.reply(.answer(["q": ["a", "b"]]), to: gated) == json(#"{"answers":{"q":["a","b"]}}"#))
        #expect(pi.reply(.stop, to: gated) == ["abort": true])
    }

    @Test func openCodeOffersNoKillAndADialogIsPassive() throws {
        let opencode = RelayAdapter(source: "opencode")
        let request = try #require(opencode.event(from: message("opencode", permission)))
        #expect(request.kind == .permission)
        #expect(request.process.pid == nil)

        let dialog = try #require(opencode.event(from: message("opencode", #"""
        {"session_id":"s1","hook_event_name":"Notification","notification_type":"ui_prompt","message":"Pick one","title":"Fix"}
        """#)))
        #expect(dialog.kind == .question && !dialog.canAnswer)
        #expect(dialog.questions.first?.text == "Pick one")
        #expect(dialog.title == "Fix")
    }
}

struct AgentIconTests {
    /// Loading is not enough: CoreSVG loads a path it cannot parse and draws a dot.
    @Test func everyAgentHasAnAdapterAndAnIconThatDraws() throws {
        for agent in Config.agents {
            #expect(Adapters.all[agent.source] != nil)

            let image = try #require(NSImage(data: Data(agent.icon.utf8)), "\(agent.source)")
            #expect(coveredPixels(image) > 80, "\(agent.source)")
        }
    }

    /// Opaque pixels of the image drawn at 24 x 24.
    private func coveredPixels(_ image: NSImage) -> Int {
        let side = 24
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8,
                                      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                      bytesPerRow: 0, bitsPerPixel: 0)!

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        image.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        NSGraphicsContext.restoreGraphicsState()

        return (0..<side * side).count { (bitmap.colorAt(x: $0 % side, y: $0 / side)?.alphaComponent ?? 0) > 0.5 }
    }
}
