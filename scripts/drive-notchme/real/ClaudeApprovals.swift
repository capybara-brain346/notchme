// Claude Code: approvals, states and row actions in one session.
import AppKit

let sleepCommand = { (seconds: Int) in "python3 -c \"import time; time.sleep(\(seconds))\"" }

/// The card of this command is open. The whole command must be in it.
func commandCard(_ agent: Agent, _ token: String) throws {
    try agent.card(token, heading: "Run this command?")
}

func cardGone(_ token: String, _ limit: TimeInterval = waitLimit) throws {
    _ = try waitFor("card with \(token) to go away", limit) { () -> Bool? in
        textShows(token) && !buttons("Deny").isEmpty ? nil : true
    }
}

/// The age at the end of a row, such as "1m 5s", read from a capture.
func age(_ agent: Agent, _ capture: String) throws -> String {
    try waitFor("the time in the row") {
        let text = try agent.rowText(capture)
        return text.range(of: #"(\d+h )?(\d+m )?\d+s"#, options: .regularExpression).map { String(text[$0]) }
    }
}

func claudeApprovals() throws {
    let a = try startClaude()
    let m = a.marker

    check("CC-01") {
        try a.waitRow("done", 20)
        let row = try a.rowText("CC-01")
        try expect(row.contains(m), "the row does not show the name: \(row)")
    }

    check("CC-13") {
        let file = "\(m)-allow"
        ask(a, runCommand("touch \(file)") + " . After it, reply with exactly: DONE-\(m)")
        try commandCard(a, file)
        try expect(textShows("touch \(file)"), "the card does not show the full command")
        try capture("CC-13")
        try a.press("Allow", card: file)
        try a.waitFile(file)
    }

    check("CC-04") {
        try a.waitRow("done")
        let first = try age(a, "CC-04")
        pause(3)
        let second = try age(a, "CC-04b")
        try expect(first == second, "the time did not stop: \(first) then \(second)")
        try a.openDetails(showing: "DONE-\(m)")
        try capture("CC-04-open")
    }

    check("CC-14") {
        let file = "\(m)-deny"
        ask(a, runCommand("touch \(file)"))
        try commandCard(a, file)
        try a.press("Deny", card: file)
        try a.waitRow("done")
        try expect(!a.exists(file), "the denied command ran")
    }

    check("CC-16") {
        let file = "\(m)-write.txt"
        ask(a, "Use the Write tool to create the file \(file) in the current folder with the content ok. Do nothing else.")
        try a.card(file, heading: "Allow Write?")
        try expect(textShows(a.folder), "the card does not show the file path")
        try a.press("Allow", card: file)
        try a.waitFile(file)
        try expect(a.text(file).trimmingCharacters(in: .whitespacesAndNewlines) == "ok", "content is \(a.text(file))")
        try a.waitRow("done")
    }

    let working = check("CC-02") {
        ask(a, runCommand(sleepCommand(14)) + " . Then use the Edit tool to change ok to okay in \(m)-write.txt .")
        try commandCard(a, "time.sleep(14)")
        try a.press("Allow", card: "time.sleep(14)")
        try a.waitRow("working", 10)
        let first = try age(a, "CC-02")
        pause(3)
        let second = try age(a, "CC-02b")
        try expect(first != second, "the time did not count up: \(first) then \(second)")
    }

    if working {
        check("CC-03") {
            let command = try a.rowText("CC-03-command")
            try expect(command.contains("python3 -c"), "the row does not show the command: \(command)")
            try a.card("\(m)-write.txt", heading: "Allow Edit?")
            try a.press("Allow", card: "\(m)-write.txt")
            var seen = ""
            _ = try waitFor("\"Edit:\" and the file in the row (last: \(seen))", 30) { () -> Bool? in
                seen = try a.rowText("CC-03-edit")
                return seen.contains("Edit:") ? true : nil
            }
        }
    }
    _ = try? a.waitRow("done")

    check("CC-09") {
        ask(a, "Run these two shell commands one after the other, in the foreground. First: python3 -c \"raise SystemExit(1)\" . "
            + "Second, even when the first fails: \(sleepCommand(9))")
        try commandCard(a, "SystemExit(1)")
        try a.press("Allow", card: "SystemExit(1)")
        try commandCard(a, "time.sleep(9)")
        try expect(a.row?.state == "needs you", "after the failed command the row is \(a.row?.state ?? "gone")")
        try a.press("Allow", card: "time.sleep(9)")
        try a.waitRow("working", 8)
        try a.waitRow("done")
    }

    check("CC-19") {
        let file = "\(m)-terminal"
        ask(a, runCommand("touch \(file)"))
        try commandCard(a, file)
        try a.pty.waitScreen("Do you want to proceed", 20)
        a.pty.key("\r")
        try a.waitFile(file, 20)
        try cardGone(file)
        try a.waitRow("done")
    }

    check("CC-20") {
        let file = "\(m)-terminal-no"
        ask(a, runCommand("touch \(file)"))
        try commandCard(a, file)
        try a.pty.waitScreen("Do you want to proceed", 20)
        // The number of "No" depends on the options that Claude offers for the command.
        let screen = a.pty.screen()
        guard let no = screen.range(of: #"\d\.No"#, options: [.regularExpression, .backwards]) else {
            throw Failure(text: "no \"No\" option in the terminal")
        }
        a.pty.key(String(screen[no].prefix(1)))
        pause(5)
        try expect(!a.exists(file), "the denied command ran")
        let stayed = textShows(file) && !buttons("Deny").isEmpty
        print("     CC-20: 5 s after No in the terminal the card \(stayed ? "stays" : "is gone"), row \(a.row?.state ?? "gone")")
        if stayed { try capture("CC-20-stays") }
    }
    ask(a, "Reply with exactly: ok")
    check("CC-20-after") {
        try a.waitRow("done")
        try cardGone("\(m)-terminal-no")
    }

    check("CC-07") {
        ask(a, "Reply with 25 lines and nothing else: line N is \(m)-line-N .")
        try waitTranscript(a, "\(m)-line-25")
        try a.waitRow("done")
        try a.openDetails(showing: "\(m)-line-")
        let more: Element = try waitFor("Show more") { buttons("Show more").first }
        let cut = try ocr(try capture("CC-07-cut"), crop: try panelWindow().bounds)
        try expect(cut.contains("line-6") && !cut.contains("line-9"), "the message is not cut at 6 lines")
        more.press()
        let less: Element = try waitFor("Show less") { buttons("Show less").first }
        pause(armDelay)
        // The list is capped, so the end of a long message is one scroll away.
        let text = try waitFor("the message") { panelElements().first { e in e.role != kAXButtonRole && e.labels.contains { $0.contains("\(m)-line-25") } }?.frame }
        let pointer = CGEvent(source: nil)?.location
        try scrollDown(at: CGPoint(x: text.midX, y: text.minY + 30))
        let whole = try ocr(try capture("CC-07-all"), crop: try panelWindow().bounds)
        if let pointer { movePointer(to: pointer) }
        try expect(whole.localizedCaseInsensitiveContains("line-25"), "Show more does not show all of it")
        less.press()
        _ = try waitFor("Show more again") { buttons("Show more").first }
    }

    check("CC-17") {
        let file = "\(m)-long.txt"
        ask(a, "Run exactly one shell command and nothing else: a heredoc, cat > \(file) <<'EOF' then the lines row-1 to row-30, "
            + "one per line, then EOF. Write out all 30 lines.")
        try commandCard(a, file)
        try expect(textShows("Scroll to see all 32 lines"), "no scroll hint for 32 lines")
        let box: Element = try waitFor("text box") {
            panelElements().first { e in e.role != kAXButtonRole && e.labels.contains { $0.contains("row-30") } }
        }
        let frame = try waitFor("box frame") { box.frame }
        let pointer = CGEvent(source: nil)?.location
        // The text is taller than the box, so the point near its top is in the box.
        try scrollDown(at: CGPoint(x: frame.midX, y: frame.minY + 60))
        let after = try ocr(try capture("CC-17-scrolled"), crop: try panelWindow().bounds)
        if let pointer { movePointer(to: pointer) }
        try expect(after.localizedCaseInsensitiveContains("-30") && after.contains("EOF"), "the last line is not visible after a scroll")
        try a.press("Allow", card: file)
        try a.waitFile(file)
        try a.waitRow("done")
        try expect(a.text(file).split(separator: "\n").count == 30, "the file does not have 30 lines")
    }

    check("CC-15") {
        // A command for which Claude offers a rule; for touch or mkdir it offers a session mode or a folder.
        let file = "\(m)-always"
        let command = "openssl rand -out \(file) 8"
        ask(a, runCommand(command))
        try commandCard(a, file)
        try a.press("Always allow", card: file)
        try a.waitFile(file)
        try a.waitRow("done")
        try FileManager.default.removeItem(atPath: a.path(file))
        ask(a, runCommand(command))
        _ = try waitFor("second run of the command", agentWait) { () -> Bool? in
            try expect(!(textShows(file) && !buttons("Allow").isEmpty), "the second call shows a card")
            return a.exists(file) ? true : nil
        }
        try a.waitRow("done")
        let rules = a.text(".claude/settings.local.json")
        try expect(rules.contains("openssl"), "no rule in the Claude settings: \(rules)")
        print("     CC-15 settings.local.json: \(rules.filter { !$0.isWhitespace })")
    }

    check("CC-10") {
        ask(a, runCommand(sleepCommand(31)))
        try commandCard(a, "time.sleep(31)")
        try a.press("Allow", card: "time.sleep(31)")
        try a.waitRow("working", 10)
        pause(2)
        a.pty.key("\u{1b}")
        try a.waitRow("stopped", 15)
    }

    check("CC-38") {
        ask(a, "Reply with exactly: ok")
        try a.waitRow("done")
        try a.pressRow("Clear")
        try a.waitNoRow()
        ask(a, "Reply with exactly: ok")
        try a.waitRow("done")
    }

    check("CC-12") {
        a.pty.mark()
        a.pty.submit("/compact")
        try a.pty.waitScreen("Compacted", agentWait)
        pause(3)
        try expect(try a.findRow() != nil, "the row went away")
        ask(a, "Reply with exactly: ok")
        try a.waitRow("working", 15)
        try a.waitRow("done")
    }

    closePanel()
    check("CC-11") {
        exitClaude(a)
        try a.waitNoRow()
    }
}
