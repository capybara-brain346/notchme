// Claude Code: questions and plans.
import AppKit

private func question(_ text: String, _ options: [String], multi: Bool = false) -> String {
    "a \(multi ? "multiSelect" : "single-choice") question '\(text)' with the options \(options.joined(separator: ", "))"
}

private func askQuestions(_ agent: Agent, _ questions: String) {
    ask(agent, "Call the AskUserQuestion tool once, now, with \(questions). After the answer reply with exactly: ok. "
        + "Do not ask anything else.")
}

/// What Claude received from its last AskUserQuestion call: question -> answer.
private func answers(_ agent: Agent) -> [String: String] {
    let found = transcript(agent).split(separator: "\n").compactMap { line -> [String: String]? in
        let record = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any]
        return (record?["toolUseResult"] as? [String: Any])?["answers"] as? [String: String]
    }
    return found.last ?? [:]
}

private func waitAnswers(_ agent: Agent, _ key: String) throws -> [String: String] {
    try waitFor("the answer in the transcript", agentWait) { answers(agent)[key] == nil ? nil : answers(agent) }
}

private func submitDisabled() throws {
    try expect(buttons("Submit").first?.isEnabled == false, "Submit is on before the choice")
}

func claudeQuestions() throws {
    let a = try startClaude()
    let m = a.marker

    check("CC-22") {
        let text = "Color \(m)?"
        askQuestions(a, question(text, ["Red", "Green", "Blue"]))
        try a.card(text, heading: text)
        try submitDisabled()
        try capture("CC-22")
        try a.choose("Green", card: text)
        try a.press("Submit", card: text)
        let got = try waitAnswers(a, text)[text]
        try expect(got == "Green", "Claude received \(got ?? "nothing")")
        try a.waitRow("done")
    }

    check("CC-23") {
        let text = "Langs \(m)?"
        askQuestions(a, question(text, ["Swift", "Rust", "Go", "Zig"], multi: true))
        try a.card(text, heading: text)
        try a.choose("Swift", card: text)
        try a.choose("Go", card: text)
        try capture("CC-23")
        try a.press("Submit", card: text)
        let got = try waitAnswers(a, text)[text]
        try expect(got == "Swift, Go" || got == "Go, Swift", "Claude received \(got ?? "nothing")")
        try a.waitRow("done")
    }

    check("CC-24") {
        let text = "Drink \(m)?"
        askQuestions(a, question(text, ["Tea", "Coffee"]))
        try a.card(text, heading: text)
        try a.choose("Other", card: text)
        pause(armDelay)
        let field: CGRect = try waitFor("text field") { panelElements().first { $0.role == kAXTextFieldRole }?.frame }
        let pointer = CGEvent(source: nil)?.location
        try click("text field", at: CGPoint(x: field.midX, y: field.midY))
        if let pointer { movePointer(to: pointer) }
        try type("hot water, no sugar")
        try capture("CC-24")
        try a.press("Submit", card: text)
        let got = try waitAnswers(a, text)[text]
        try expect(got == "hot water, no sugar", "Claude received \(got ?? "nothing")")
        try a.waitRow("done")
    }

    check("CC-25") {
        let size = "Size \(m)?", extras = "Extras \(m)?"
        askQuestions(a, "two questions in one call: " + question(size, ["Small", "Large"]) + ", and "
                     + question(extras, ["Milk", "Sugar"], multi: true))
        try a.card(extras, heading: size)
        try submitDisabled()
        try a.choose("Large", card: size)
        try submitDisabled()
        try a.choose("Milk", card: extras)
        try capture("CC-25")
        try a.press("Submit", card: extras)
        let got = try waitAnswers(a, extras)
        try expect(got[size] == "Large" && got[extras] == "Milk", "Claude received \(got)")
        try a.waitRow("done")
    }

    check("CC-26") {
        let text = "Pet \(m)?"
        askQuestions(a, question(text, ["Cat", "Dog"]))
        try a.card(text, heading: text)
        try a.pty.waitScreen("to select", 20)
        a.pty.key("\r")
        let got = try waitAnswers(a, text)[text]
        try expect(got == "Cat", "Claude received \(got ?? "nothing")")
        _ = try waitFor("the card to go away") { textShows(text) && !buttons("Submit").isEmpty ? nil : true }
        try a.waitRow("done")
    }

    closePanel()
    exitClaude(a)
}

/// The mode of the next turn. Claude writes it in its transcript with each prompt, so this sends one.
private func mode(_ agent: Agent) throws -> String {
    ask(agent, "Reply with exactly: ok. Do not use a tool.")
    try agent.waitRow("working", 15)
    try agent.waitRow("done")

    let found = transcript(agent).split(separator: "\n").compactMap { line -> String? in
        (try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any])?["permissionMode"] as? String
    }
    return found.last ?? "?"
}

private func askPlan(_ agent: Agent, _ title: String, _ steps: String) {
    ask(agent, "Do not read files and do not explore. Write a plan with the title '\(title)' and \(steps). "
        + "Submit it with the ExitPlanMode tool now.")
}

private func planCard(_ agent: Agent, _ title: String) throws {
    try agent.card(title, heading: "Approve this plan?")
}

func claudePlans() throws {
    let a = try startClaude(mode: "plan")
    let m = a.marker

    check("CC-27") {
        askPlan(a, "LONG-\(m)", "exactly 25 numbered steps about sorting books, one line each")
        try planCard(a, "LONG-\(m)")
        try expect(textShows("Scroll to see"), "no scroll hint")
        try expect(textShows("25."), "the plan is not complete")
        try capture("CC-27")
        try a.press("Keep planning", card: "LONG-\(m)")
        try a.waitRow("done")
        let now = try mode(a)
        try expect(now == "plan", "after Keep planning Claude is in mode \(now)")
    }

    check("CC-28") {
        let file = "\(m)-planned.txt"
        askPlan(a, "SHORT-\(m)", "one step only: create the file \(file) with the content ok. After I approve, do it")
        try planCard(a, "SHORT-\(m)")
        try expect(!textShows("LONG-\(m)"), "the card shows the old plan")
        try a.press("Approve", card: "SHORT-\(m)")
        _ = try waitFor("the work to start", agentWait) { () -> Bool? in
            // Outside plan mode, Claude can write; it may still ask first.
            if textShows(file), textShows("Allow Write?") { try a.press("Allow", card: file) }
            return a.exists(file) ? true : nil
        }
        try a.waitRow("done")
        let now = try mode(a)
        try expect(now != "plan", "Claude is still in plan mode")
    }

    check("CC-29") {
        a.pty.mark()
        _ = try waitFor("plan mode in the terminal", 20) { () -> Bool? in
            if a.pty.shows("plan mode on") { return true }
            a.pty.key("\u{1b}[Z")
            pause(1)
            return nil
        }
        askPlan(a, "TERM-\(m)", "two numbered steps about sorting books")
        try planCard(a, "TERM-\(m)")
        try a.pty.waitScreen("manually", 20)
        let screen = a.pty.screen()
        guard let choice = screen.range(of: #"\d\.Yes,manually"#, options: [.regularExpression, .backwards]) else {
            throw Failure(text: "no \"Yes, manually approve\" option in the terminal")
        }
        a.pty.key(String(screen[choice].prefix(1)))
        _ = try waitFor("the card to go away", 15) { buttons("Keep planning").isEmpty || !textShows("TERM-\(m)") ? true : nil }
        let state = a.row?.state ?? "gone"
        print("     CC-29 row after the approval in the terminal: \(state)")
        try expect(state == "working" || state == "done", "row is \(state)")
    }

    closePanel()
    exitClaude(a)
}
