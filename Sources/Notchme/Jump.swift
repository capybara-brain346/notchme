import AppKit
import NotchmeCore

/// Jump (technical-spec section 12): bring the terminal or the Claude desktop session that hosts a session to the front.
/// Never runs a payload string as a command: every external program gets its own argument list.
@MainActor
enum Jump {
    static func run(process: AgentProcess, cwd: String?, session: String, store: Store) {
        store.release(session)
        Task { await jump(process, cwd) }
    }

    private static func jump(_ p: AgentProcess, _ cwd: String?) async {
        let t = p.term
        let bundle = t["__CFBundleIdentifier"] ?? t["TERM_PROGRAM"].flatMap { Config.termProgramBundleIds[$0] }

        if let surface = t["CMUX_SURFACE_ID"] {
            activate(Config.cmuxBundleId)
            // Not the cmux CLI: by default its socket refuses processes started outside cmux.
            let script = "tell application id \(literal(Config.cmuxBundleId)) to focus (first terminal whose id is \(literal(surface)))"
            _ = await exec(Config.osascriptPath, ["-e", script])
        } else if let pane = t["TMUX_PANE"] {
            let env = t["TMUX"].map { ["TMUX": $0] } ?? [:]
            _ = await exec("tmux", ["select-window", "-t", pane], env: env)
            _ = await exec("tmux", ["select-pane", "-t", pane], env: env)
            if let b = bundle { activate(b) }
        } else if bundle == Config.iTermBundleId || t["ITERM_SESSION_ID"] != nil {
            activate(Config.iTermBundleId)
            _ = await exec(Config.osascriptPath, ["-e", iTermScript(sessionID: t["ITERM_SESSION_ID"], tty: p.tty)])
        } else if bundle == Config.terminalAppBundleId, let tty = p.tty {
            activate(Config.terminalAppBundleId)
            _ = await exec(Config.osascriptPath, ["-e", terminalScript(tty: tty)])
        } else if bundle == Config.weztermBundleId, let id = t["WEZTERM_PANE"], Int(id) != nil {
            activate(Config.weztermBundleId)
            _ = await exec("wezterm", ["cli", "activate-pane", "--pane-id", id])
        } else if bundle == Config.kittyBundleId, let id = t["KITTY_WINDOW_ID"], Int(id) != nil,
                  let to = ProcessInfo.processInfo.environment["KITTY_LISTEN_ON"] {
            activate(Config.kittyBundleId)
            _ = await exec("kitten", ["@", "--to", to, "focus-window", "--match", "id:\(id)"])
        } else if bundle == Config.claudeDesktopBundleId, let url = p.desktopSessionURL {
            activate(Config.claudeDesktopBundleId)
            NSWorkspace.shared.open(url)
        } else if let b = bundle {
            // Ghostty: activate() would pop its quick terminal when it has no window, so only open it.
            activate(b, raise: b != Config.ghosttyBundleId)
        }
    }

    private static func activate(_ bundleID: String, raise: Bool = true) {
        if raise, let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first {
            app.unhide()
            app.activate()
        }
        // Opening the app also switches to its Space.
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    // MARK: AppleScript

    /// Escape for an AppleScript string literal.
    static func literal(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    /// ITERM_SESSION_ID is "w0t0p0:<GUID>"; match the GUID, else the tty.
    private static func iTermScript(sessionID: String?, tty: String?) -> String {
        let guid = sessionID.flatMap { $0.split(separator: ":").last.map(String.init) }
        let test = guid.map { "unique ID of s is \(literal($0))" } ?? tty.map { "tty of s is \(literal($0))" } ?? "false"

        return """
        tell application "iTerm2"
          repeat with w in windows
            repeat with t in tabs of w
              repeat with s in sessions of t
                if \(test) then
                  if miniaturized of w then set miniaturized of w to false
                  try
                    select w
                  end try
                  select t
                  select s
                  return
                end if
              end repeat
            end repeat
          end repeat
        end tell
        """
    }

    private static func terminalScript(tty: String) -> String {
        """
        tell application "Terminal"
          set targetTty to \(literal(tty))
          repeat with w in windows
            try
              repeat with t in tabs of w
                if tty of t is targetTty then
                  if miniaturized of w then set miniaturized of w to false
                  set selected tab of w to t
                  set index of w to 1
                  activate
                  return
                end if
              end repeat
            end try
          end repeat
        end tell
        """
    }

    // MARK: Process

    /// Run a program with an argument list (no shell). Killed after Config.jumpCommandTimeout. Failures are ignored.
    private static func exec(_ program: String, _ args: [String], env: [String: String] = [:]) async -> Bool {
        guard let path = find(program) else { return false }

        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        p.environment = ProcessInfo.processInfo.environment.merging(env) { _, new in new }
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice

        return await withCheckedContinuation { cont in
            p.terminationHandler = { cont.resume(returning: $0.terminationStatus == 0) }
            do { try p.run() } catch { p.terminationHandler = nil; return cont.resume(returning: false) }

            DispatchQueue.global().asyncAfter(deadline: .now() + Config.jumpCommandTimeout) { if p.isRunning { p.terminate() } }
        }
    }

    private static func find(_ program: String) -> String? {
        if program.hasPrefix("/") { return program }

        return Config.cliSearchDirs.map { "\($0)/\(program)" }.first { FileManager.default.isExecutableFile(atPath: $0) }
    }
}
