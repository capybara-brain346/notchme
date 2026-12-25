// Claude Code: how this script starts it, and what it reads from its transcript.
import Foundation

func startClaude(named: Bool = true, mode: String = "default") throws -> Agent {
    let agent = try Agent()
    var argv = ["claude", "--model", claudeModel, "--permission-mode", mode, "--settings", claudeSettings]
    if named { argv += ["--name", agent.marker] }
    agent.readTitles = { claudeTitles($0) }
    try agent.start(argv)

    var asked = false
    _ = try waitFor("Claude input box or trust question", 60) { () -> Bool? in
        if !asked, agent.pty.shows("trust this folder") {
            // Only our own new work folder.
            print("     Claude asked to trust work/\(agent.marker): accepted for this folder")
            asked = true
            pause(2)
            agent.pty.key("\u{1b}[B")       // the cursor starts on "No, exit"
            pause(1)
            agent.pty.key("\r")
            return nil
        }
        return agent.pty.shows("mode on") ? true : nil
    }
    pause(1)
    return agent
}

/// The marker starts each prompt: the first one is the session title until the agent makes a title.
func ask(_ agent: Agent, _ prompt: String) {
    agent.pty.mark()
    agent.pty.submit("\(agent.marker): \(prompt)")
}

func runCommand(_ command: String) -> String {
    "Run exactly this shell command, once, in the foreground, and nothing else: \(command)"
}

/// The JSONL transcript of this session; its folder is named after the work folder.
func transcript(_ agent: Agent) -> String {
    let slug = String(agent.folder.map { $0.isLetter || $0.isNumber ? $0 : "-" })
    let dir = NSHomeDirectory() + "/.claude/projects/" + slug
    let files = (try? FileManager.default.contentsOfDirectory(atPath: dir)) ?? []

    return files.filter { $0.hasSuffix(".jsonl") }.compactMap { try? String(contentsOfFile: dir + "/" + $0, encoding: .utf8) }.joined()
}

func claudeTitles(_ agent: Agent) -> Set<String> {
    let text = transcript(agent)
    let found = ["aiTitle", "customTitle"].flatMap { key in
        text.split(separator: "\n").compactMap { line -> String? in
            (try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any])?[key] as? String
        }
    }
    return Set(found)
}

/// Waits until the transcript of our session holds `text`: what the agent really received.
func waitTranscript(_ agent: Agent, _ text: String) throws {
    _ = try waitFor("\"\(text)\" in the transcript", agentWait) { transcript(agent).contains(text) ? true : nil }
}

func exitClaude(_ agent: Agent) {
    agent.pty.submit("/exit")
    _ = try? waitFor("exit", exitWait) { agent.pty.isRunning ? nil : true }
}
