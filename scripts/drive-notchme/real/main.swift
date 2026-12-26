// Real mode: runs real agent sessions (claude) in pseudo terminals against the installed,
// running Notchme, and reads and presses its Panel through accessibility. It never quits Notchme.
//   scripts/drive-notchme.sh real [flow ...]
// It uses your accounts (a few short turns), needs the Accessibility and Screen Recording permissions, and moves the
// pointer to open the Panel. Your own sessions stay: it presses only buttons of the sessions that it started.
import AppKit
import ApplicationServices

let flows: [(name: String, run: () throws -> Void)] = [
    ("claude-approvals", claudeApprovals), ("claude-questions", claudeQuestions), ("claude-plans", claudePlans),
    ("claude-stop", claudeStop), ("claude-sessions", claudeSessions), ("claude-tools", claudeTools),
]

// MARK: pointer and processes come back on each way out

func cleanUp() {
    closePanel()
    started.forEach { $0.pty.stop() }
    restorePointer()
}

// MARK: Main

setvbuf(stdout, nil, _IOLBF, 0)

let names = Array(CommandLine.arguments.dropFirst())
let unknown = names.filter { name in !flows.contains { $0.name == name } }
if !unknown.isEmpty { refuse("Unknown: \(unknown.joined(separator: ", ")). Flows: \(flows.map(\.name).joined(separator: ", "))") }

let running = NSWorkspace.shared.runningApplications.filter { $0.executableURL?.path == installedAppPath }
guard running.count == 1 else { refuse("Open /Applications/Notchme.app first. This script does not start or quit it.") }
appPid = running[0].processIdentifier

if !AXIsProcessTrusted() { refuse("No Accessibility permission for the app that runs this script.") }
if !CGPreflightScreenCaptureAccess() { refuse("No Screen Recording permission for the app that runs this script.") }

captureDir = ".build/drive-notchme-real"
try FileManager.default.createDirectory(atPath: workRoot, withIntermediateDirectories: true)
if !FileManager.default.fileExists(atPath: "\(captureDir)/results.txt") {
    FileManager.default.createFile(atPath: "\(captureDir)/results.txt", contents: nil)
}

signal(SIGINT, SIG_IGN)
signal(SIGTERM, SIG_IGN)
let signals = [SIGINT, SIGTERM].map { number in
    let source = DispatchSource.makeSignalSource(signal: number, queue: .global())
    source.setEventHandler { cleanUp(); exit(130) }
    source.resume()
    return source
}

for flow in flows where names.isEmpty || names.contains(flow.name) {
    print("== \(flow.name)")

    do {
        try flow.run()
    } catch {
        note(flow.name, "STOPPED", (error as? Failure)?.text ?? "\(error)")
        _ = try? capture("\(flow.name)-STOPPED")
    }

    // Each flow ends its own sessions; this is for one that stopped part way.
    closePanel()
    started.forEach { $0.pty.stop() }
}

cleanUp()
print("Captures and terminal logs: \(captureDir)")
exit(failures == 0 ? 0 : 1)
