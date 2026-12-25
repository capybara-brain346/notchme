// Claude Code: Stop, Kill, two sessions, subagents and an MCP tool.
import AppKit

private func noKill(_ agent: Agent) throws {
    try expect(buttons("Kill \(agent.row?.name ?? "")").isEmpty, "Kill shows before 10 s")
}

/// Stop with a long command, then Kill when it is offered. The dialog must name our own process.
private func openKillDialog(_ agent: Agent) throws {
    let kill: Element = try waitFor("Kill button", 20) { try? agent.rowAction("Kill") }
    kill.press()
    _ = try waitFor("dialog for pid \(agent.pty.pid)") { textShows("(pid \(agent.pty.pid))?") ? true : nil }
    pause(armDelay)
}

private func dialogButton(_ label: String, _ agent: Agent) throws {
    try expect(textShows("(pid \(agent.pty.pid))?"), "the dialog does not name our process")
    let found = buttons(label)
    try expect(found.count == 1, "\(found.count) buttons \"\(label)\"")
    found[0].press()
}

func claudeStop() throws {
    let a = try startClaude()
    let m = a.marker

    check("CC-31") {
        let file = "\(m)-stop-card"
        ask(a, runCommand("touch \(file)"))
        try commandCard(a, file)
        try a.pressRow("Stop")
        try a.waitRow("stopped", 20)
        pause(5)
        try expect(!a.exists(file), "the command ran after Stop")
        try cardGone(file)
    }

    check("CC-33") {
        let file = "\(m)-again"
        ask(a, runCommand("touch \(file)"))
        try commandCard(a, file)
        try a.waitRow("needs you", 5)
        try a.press("Allow", card: file)
        try a.waitFile(file)
        try a.waitRow("done")
    }

    check("CC-32") {
        let file = "\(m)-second"
        ask(a, "Run these two shell commands one after the other, in the foreground. First: \(sleepCommand(20)) . "
            + "Second: touch \(file)")
        try commandCard(a, "time.sleep(20)")
        try a.press("Allow", card: "time.sleep(20)")
        try a.waitRow("working", 10)
        try a.pressRow("Stop")
        try expect(try a.rowText("CC-32").contains("Stopping"), "the row does not show Stopping")
        try expect(try a.rowAction("Stop").isEnabled == false, "Stop stays enabled")
        try a.waitRow("stopped", 60)
        pause(3)
        try expect(!a.exists(file), "the second command ran")
    }

    let dialog = check("CC-34") {
        ask(a, runCommand(sleepCommand(100)))
        try commandCard(a, "time.sleep(100)")
        try a.press("Allow", card: "time.sleep(100)")
        try a.waitRow("working", 10)
        try a.pressRow("Stop")
        let stopped = Date()
        pause(6)
        try noKill(a)
        try openKillDialog(a)
        try expect(Date().timeIntervalSince(stopped) >= 9, "Kill showed too early")
        try capture("CC-34")
        try dialogButton("Cancel", a)
        pause(5)
        try expect(a.pty.isRunning, "the process ended after Cancel")
    }

    if dialog {
        check("CC-35") {
            try openKillDialog(a)
            try dialogButton("Kill", a)
            _ = try waitFor("the process to end", 15) { a.pty.isRunning ? nil : true }
            try a.waitNoRow()
        }
    }
    // A dialog that a failed check left open would block Notchme.
    if textShows("(pid \(a.pty.pid))?") { buttons("Cancel").first?.press() }
    closePanel()
}

func claudeSessions() throws {
    let a = try startClaude()
    let b = try startClaude(named: false)

    check("CC-06") {
        ask(b, "Reply with exactly: ok. This session is about sorting old library books by colour.")
        _ = try waitFor("the first line of the prompt as the name", 30) { () -> Bool? in
            try b.findRow()?.name.hasPrefix("\(b.marker): Reply") == true ? true : nil
        }
        try b.waitRow("done")
        _ = try waitFor("a title from Claude in the transcript", 60) { claudeTitles(b).first }
        // Notchme reads the title when the next event of the session arrives.
        ask(b, "Reply with exactly: ok")
        let row = try waitFor("the row with the title", 30) { () -> Row? in
            let found = try b.findRow()
            return claudeTitles(b).contains(found?.name ?? "") ? found : nil
        }
        let text = try b.rowText("CC-06")
        try expect(text.contains(b.marker), "the row does not show the repository name: \(text)")
        print("     CC-06 title: \(row.name)")
        try b.waitRow("done")
    }

    check("CC-05") {
        ask(a, runCommand("touch \(a.marker)-two"))
        try commandCard(a, "\(a.marker)-two")
        try expect(a.row?.state == "needs you", "first row is \(a.row?.state ?? "gone")")
        try expect(b.row?.state == "done", "second row is \(b.row?.state ?? "gone")")
        try expect(a.row?.name != b.row?.name, "the two rows have the same name")
        let row = try a.rowText("CC-05-a")
        try expect(row.components(separatedBy: a.marker).count > 2, "the row does not show name and repository: \(row)")
        try capture("CC-05")
        try a.press("Allow", card: "\(a.marker)-two")
        try a.waitRow("done")
    }

    closePanel()
    exitClaude(b)
    exitClaude(a)
}

func claudeTools() throws {
    let a = try startClaude()

    check("CC-21") {
        let one = "\(a.marker)-sub1", two = "\(a.marker)-sub2"
        ask(a, "Make two Agent tool calls in one message, both with run_in_background true, subagent_type general-purpose and "
            + "model haiku. The first agent runs only this shell command: touch \(one) . The second agent runs only: touch \(two) . "
            + "A denied command must not be tried again.")
        _ = try waitFor("\"1 of 2\"", agentWait) { () -> Bool? in
            if textShows("1 of 2") { return true }
            if try a.findRow()?.state == "needs you", !textShows(a.marker + "-sub") { a.row?.element.press(); pause(1) }
            return nil
        }
        try capture("CC-21")
        pause(armDelay)
        let first = textShows(one) ? one : two
        let second = first == one ? two : one
        try a.press("Allow", card: first)
        try a.card(second, heading: "Run this command?")
        try a.press("Deny", card: second)
        try a.waitFile(first)
        try a.waitRow("done")
        pause(5)
        try expect(!a.exists(second), "the denied command ran")
    }

    let tool = "aws___search_documentation"
    check("CC-18") {
        for (answer, text) in [("Allow", "\(a.marker)-mcp-one"), ("Deny", "\(a.marker)-mcp-two")] {
            ask(a, "Call the MCP tool \(tool) of the aws-mcp server exactly once, with the search phrase \(text). "
                + "Do nothing else.")
            try a.card(text, heading: tool)
            try expect(textShows("search_phrase: \(text)"), "the card does not show the input fields")
            try capture("CC-18-\(answer)")
            try a.press(answer, card: text)
            try a.waitRow("done")
        }
        try expect(transcript(a).contains("\"is_error\":true"), "the denied call did not fail")
    }

    closePanel()
    exitClaude(a)
}

