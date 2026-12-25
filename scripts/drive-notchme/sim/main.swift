// Simulated mode: sends agent events through notch-hook to a test copy of the app, moves the real pointer, clicks
// the Panel, and checks what notch-hook prints. The test copy has a temporary home, so your agent settings do not change.
//   swift build && scripts/drive-notchme.sh sim [scenario ...]
// It needs the Accessibility and Screen Recording permissions, and it moves your pointer: do not use the Mac while it runs.
import AppKit
import ApplicationServices

// MARK: Test copy of the app

let home = "/tmp/nm-drive.\(getpid())"   // short: a socket path must stay under 104 bytes
let app = Process()
let startPointer = CGEvent(source: nil)?.location

func environment() -> [String: String] {
    ProcessInfo.processInfo.environment.merging(["CFFIXED_USER_HOME": home]) { $1 }
}

func finish(_ code: Int32) -> Never {
    if app.isRunning { app.terminate(); app.waitUntilExit() }
    try? FileManager.default.removeItem(atPath: home)
    if let p = startPointer { movePointer(to: p) }
    exit(code)
}

func startApp() throws {
    try FileManager.default.createDirectory(atPath: home, withIntermediateDirectories: false,
                                            attributes: [.posixPermissions: 0o700])
    app.executableURL = URL(fileURLWithPath: appPath)
    app.environment = environment()
    app.standardError = FileHandle.nullDevice
    try app.run()
    appPid = app.processIdentifier

    let socket = home + "/Library/Application Support/Notchme/notch.sock"
    _ = try waitFor("Socket") { FileManager.default.fileExists(atPath: socket) ? true : nil }
}

/// One call of notch-hook, as an agent makes it.
final class HookCall {
    private let process = Process()
    private let output = Pipe()

    init(_ event: String, session: String, _ fields: [String: Any] = [:]) throws {
        let blocks = event == "PermissionRequest"
        let input = Pipe()
        // This script stands in for the agent process. Else notch-hook finds the agent that runs the script.
        process.arguments = ["--source", "claude", "--pid", "\(getpid())"] + (blocks ? ["--block"] : [])
        process.executableURL = URL(fileURLWithPath: hookPath)
        process.environment = environment()
        process.standardInput = input
        process.standardOutput = output
        try process.run()

        let payload = fields.merging(["session_id": session, "hook_event_name": event, "cwd": home]) { $1 }
        input.fileHandleForWriting.write(try JSONSerialization.data(withJSONObject: payload))
        try input.fileHandleForWriting.close()
    }

    var isWaiting: Bool { process.isRunning }

    /// The JSON that the agent gets; empty when notch-hook prints nothing.
    func reply() throws -> [String: Any] {
        defer { if process.isRunning { process.terminate() } }
        _ = try waitFor("reply from notch-hook") { process.isRunning ? nil : true }

        let data = output.fileHandleForReading.readDataToEndOfFile()
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    }

    /// The decision of a permission request.
    func decision() throws -> [String: Any] {
        let reply = try reply()
        let specific = reply["hookSpecificOutput"] as? [String: Any]

        guard let decision = specific?["decision"] as? [String: Any] else { throw Failure(text: "no decision in \(reply)") }
        return decision
    }
}

// MARK: Scenarios

/// Sends a permission request and waits until its card takes clicks.
func request(_ session: String, tool: String, input: [String: Any], heading: String) throws -> HookCall {
    let call = try HookCall("PermissionRequest", session: session, ["tool_name": tool, "tool_input": input])

    try shows(heading)
    pause(armDelay)
    try capture(session)
    try expect(call.isWaiting, "notch-hook did not wait for the answer")
    return call
}

func question(_ session: String) throws -> HookCall {
    let options = [["label": "Red", "description": "Choose red"], ["label": "Blue", "description": "Choose blue"]]
    let question: [String: Any] = ["question": "Pick a color?", "header": "Color", "options": options, "multiSelect": false]

    return try request(session, tool: "AskUserQuestion", input: ["questions": [question]], heading: "Pick a color?")
}

func answer(_ call: HookCall) throws -> String? {
    let input = try call.decision()["updatedInput"] as? [String: Any]
    return (input?["answers"] as? [String: String])?["Pick a color?"]
}

let scenarios: [(name: String, run: (String) throws -> Void)] = [
    ("allow", { session in
        let call = try request(session, tool: "Bash", input: ["command": "echo drive-allow"], heading: "Run this command?")
        try shows("echo drive-allow")
        try clickButton("Allow")
        let behavior = try call.decision()["behavior"] as? String
        try expect(behavior == "allow", "expected allow, got \(behavior ?? "nothing")")
    }),
    ("deny", { session in
        let call = try request(session, tool: "Bash", input: ["command": "echo drive-deny"], heading: "Run this command?")
        try clickButton("Deny")
        let behavior = try call.decision()["behavior"] as? String
        try expect(behavior == "deny", "expected deny, got \(behavior ?? "nothing")")
    }),
    ("question", { session in
        let call = try question(session)
        try expect(find(role: kAXButtonRole) { $0 == "Submit" }?.isEnabled == false, "Submit is enabled with no choice")
        try clickButton("Blue") { $0.hasPrefix("Blue") }
        try clickButton("Submit")
        let text = try answer(call)
        try expect(text == "Blue", "expected Blue, got \(text ?? "nothing")")
    }),
    ("other", { session in
        let call = try question(session)
        try clickButton("Other") { $0.hasPrefix("Other") }
        let field: CGRect = try waitFor("text field") { panelElements().first { $0.role == kAXTextFieldRole }?.frame }
        pause(armDelay)
        try click("text field", at: CGPoint(x: field.midX, y: field.midY))
        try type("dark, green")
        try capture(session + "-typed")
        try clickButton("Submit")
        let text = try answer(call)
        try expect(text == "dark, green", "expected \"dark, green\", got \(text ?? "nothing")")
    }),
    ("plan", { session in
        let call = try request(session, tool: "ExitPlanMode", input: ["plan": "Sort the books."], heading: "Approve this plan?")
        try clickButton("Approve")
        let behavior = try call.decision()["behavior"] as? String
        try expect(behavior == "allow", "expected allow, got \(behavior ?? "nothing")")
    }),
    ("hover", { session in
        _ = try HookCall("UserPromptSubmit", session: session, ["prompt": "Hover test"]).reply()
        let strip: CGRect = try waitFor("strip") { find { $0.hasPrefix("Claude Code: ") }?.frame }
        try capture(session + "-strip")
        movePointer(to: CGPoint(x: strip.midX, y: strip.midY))
        _ = try waitFor("open Panel") { find(role: kAXButtonRole) { $0.hasPrefix("Stop ") } }
        pause(armDelay)
        try capture(session)
        movePointer(to: parkedPointer)
        _ = try waitFor("closed Panel") { find(role: kAXButtonRole) { $0.hasPrefix("Stop ") } == nil ? true : nil }
    }),
    ("stop", { session in
        // The prompt becomes the row label, so it must not start with "Stop ".
        _ = try HookCall("UserPromptSubmit", session: session, ["prompt": "Halt test"]).reply()
        let strip: CGRect = try waitFor("strip") { find { $0.hasPrefix("Claude Code: ") }?.frame }
        movePointer(to: CGPoint(x: strip.midX, y: strip.midY))
        _ = try waitFor("open Panel") { find(role: kAXButtonRole) { $0.hasPrefix("Stop ") } }
        pause(armDelay)
        try clickButton("Stop") { $0.hasPrefix("Stop ") }
        // The accessibility label of the row hides the text "Stopping…"; the capture shows it.
        _ = try waitFor("disabled Stop button") { find(role: kAXButtonRole) { $0.hasPrefix("Stop ") }?.isEnabled == false ? true : nil }
        try capture(session)
        let tool = try HookCall("PreToolUse", session: session, ["tool_name": "Bash", "tool_input": ["command": "echo no"]])
        let reply = try tool.reply()
        try expect(reply["continue"] as? Bool == false, "the next tool call was not stopped: \(reply)")
    }),
    // Drags the Panel to each edge and back. It starts at the top, on a screen with a notch.
    ("dock", { session in
        _ = try HookCall("UserPromptSubmit", session: session, ["prompt": "Dock test"]).reply()

        let screens = NSScreen.screens
        guard let screen = screens.first(where: { $0.safeAreaInsets.top > 0 }) else { throw Failure(text: "no screen with a notch") }

        // Events and accessibility count down from the top of the first screen, AppKit up from its bottom.
        let flip = screens[0].frame.maxY
        let (frame, visible) = (screen.frame, screen.visibleFrame)
        let (top, middle) = (flip - frame.maxY, flip - visible.midY)
        let slack: CGFloat = 8                  // more than the gap between the strip and its edge

        func strip(_ what: String, _ docked: (CGRect) -> Bool) throws -> CGPoint {
            let found: CGRect = try waitFor("strip at the \(what)") {
                find { $0.hasPrefix("Claude Code: ") }?.frame.flatMap { docked($0) ? $0 : nil }
            }
            pause(armDelay)                     // the drop animation is a window of its own
            try capture("\(session)-\(what)")
            return CGPoint(x: found.midX, y: found.midY)
        }

        // At the top, hover opens the body over the strip: the notch is the handle.
        _ = try strip("start") { $0.width > $0.height }
        try drag("notch", from: CGPoint(x: frame.midX, y: top + 10), to: CGPoint(x: frame.maxX - 40, y: middle)) {
            pause(0.2)
            try capture("\(session)-drag")
        }

        let right = try strip("right") { $0.height > $0.width && abs(visible.maxX - $0.maxX) < slack && abs($0.midY - middle) < slack }
        movePointer(to: right)
        _ = try waitFor("open Panel at the right") { find(role: kAXButtonRole) { $0.hasPrefix("Stop ") } }
        pause(armDelay)
        try capture("\(session)-right-open")
        try drag("strip", from: right, to: CGPoint(x: frame.minX + 40, y: middle))

        let left = try strip("left") { $0.height > $0.width && abs($0.minX - visible.minX) < slack && abs($0.midY - middle) < slack }
        // The dots of the open Panel are the other handle.
        movePointer(to: left)
        pause(armDelay)
        let dots: CGRect = try waitFor("drag dots") { find { $0 == "Drag to move" }?.frame }
        try capture("\(session)-left-open")
        try drag("dots", from: CGPoint(x: dots.midX, y: dots.midY), to: CGPoint(x: frame.midX, y: top + 80))

        _ = try strip("top") { $0.width > $0.height && abs($0.midX - frame.midX) < slack }
    }),
]

// MARK: Main

func refuse(_ text: String) -> Never {
    print(text)
    exit(2)
}

setvbuf(stdout, nil, _IOLBF, 0)

let names = Array(CommandLine.arguments.dropFirst())
let unknown = names.filter { name in !scenarios.contains { $0.name == name } }
if !unknown.isEmpty { refuse("Unknown: \(unknown.joined(separator: ", ")). Scenarios: \(scenarios.map(\.name).joined(separator: ", "))") }

for path in [appPath, hookPath] where !FileManager.default.isExecutableFile(atPath: path) {
    refuse("\(path) is missing. Run this from the repository root, after `swift build`.")
}

// Two Panels share one place on the screen: a click could answer a real request.
let others = NSWorkspace.shared.runningApplications.filter { $0.executableURL?.lastPathComponent == "Notchme" }
if !others.isEmpty { refuse("Notchme is running (pid \(others.map { "\($0.processIdentifier)" }.joined(separator: ", "))). Quit it first.") }

if !AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary) {
    refuse("No Accessibility permission. Turn it on for the app that runs this script, in System Settings > Privacy & Security > Accessibility.")
}
if !CGRequestScreenCaptureAccess() {
    refuse("No Screen Recording permission. Turn it on for the app that runs this script, in System Settings > Privacy & Security.")
}

signal(SIGINT, SIG_IGN)
let interrupt = DispatchSource.makeSignalSource(signal: SIGINT, queue: .global())
interrupt.setEventHandler { finish(130) }
interrupt.resume()

var failed = 0

do {
    try? FileManager.default.removeItem(atPath: captureDir)
    try FileManager.default.createDirectory(atPath: captureDir, withIntermediateDirectories: true)
    try startApp()
} catch {
    print("FAIL start: \(error)")
    finish(1)
}

for scenario in scenarios where names.isEmpty || names.contains(scenario.name) {
    movePointer(to: parkedPointer)

    do {
        try scenario.run(scenario.name)
        print("ok   \(scenario.name)")
    } catch {
        failed += 1
        _ = try? capture(scenario.name + "-FAILED")
        print("FAIL \(scenario.name): \((error as? Failure)?.text ?? "\(error)")")
    }

    // Removes the row and any card that still waits, so that the next scenario starts clean.
    _ = try? HookCall("SessionEnd", session: scenario.name).reply()
}

print(failed == 0 ? "All passed. Captures: \(captureDir)" : "\(failed) failed. Captures: \(captureDir)")
finish(failed == 0 ? 0 : 1)
