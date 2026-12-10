import Foundation

/// Every configurable value of the app (technical-spec section 2, part 7). Import from here; define nowhere else.
public enum Config {
    // MARK: Paths

    public static let appSupportDir = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Notchme", isDirectory: true)

    public static let binDir = appSupportDir.appendingPathComponent("bin", isDirectory: true)
    public static let hookPath = binDir.appendingPathComponent("notch-hook")
    public static let socketPath = appSupportDir.appendingPathComponent("notch.sock").path

    /// Our installer entries are the ones whose command contains this marker. Keep fixed: Codex trusts a hook by its command hash.
    public static let hookMarker = "notch-hook --source"

    // MARK: Socket

    public static let socketMaxMessageBytes = 10 * 1024 * 1024
    public static let socketIdleTimeout: TimeInterval = 120
    public static let socketDirMode: mode_t = 0o700
    public static let socketFileMode: mode_t = 0o600

    // MARK: notch-hook

    /// A non-blocking event waits this long for the app's reply.
    public static let nonBlockingReplyTimeout: TimeInterval = 2
    /// A blocking event waits (event timeout - this) so notch-hook exits before the agent kills it.
    public static let blockingReplyMargin: TimeInterval = 10
    /// Timeout written into agent configs for blocking events (seconds).
    public static let blockingHookTimeout = 86400
    /// Timeout written into agent configs for non-blocking events (seconds).
    public static let nonBlockingHookTimeout = 5

    /// Env keys notch-hook forwards for Jump.
    public static let termEnvKeys = [
        "TERM_PROGRAM", "__CFBundleIdentifier", "ITERM_SESSION_ID", "TMUX", "TMUX_PANE",
        "CMUX_SURFACE_ID", "CMUX_WORKSPACE_ID", "KITTY_WINDOW_ID", "WEZTERM_PANE", "ZELLIJ_SESSION_NAME",
    ]

    // MARK: Stop and kill

    public static let stopReason = "Stopped from notch"
    /// Show Kill when a soft stop has no effect after this long.
    public static let killOfferDelay: TimeInterval = 10
    /// SIGTERM, then SIGKILL after this long.
    public static let killGrace: TimeInterval = 3

    // MARK: Panel

    public static let pillWidth: CGFloat = 200
    public static let collapsedHeight: CGFloat = 32
    public static let expandedWidth: CGFloat = 520
    public static let expandedMaxHeight: CGFloat = 560
    public static let donePulseDuration: TimeInterval = 1.2
    /// Drop a DONE / STOPPED / FAILED session from the fleet view after this long with no event.
    public static let finishedSessionTTL: TimeInterval = 30 * 60
    /// Drop duplicate payloads (Cursor, Grok, Kiro can deliver one event twice) within this window.
    public static let duplicateWindow: TimeInterval = 2

    // MARK: Agents

    public struct Agent: Sendable {
        public let source: String          // notch-hook --source value
        public let name: String            // shown on cards
        public let processNames: [String]  // executable names notch-hook walks up to
    }

    /// Every agent the app supports. Adapter and Installer entries are keyed by `source`.
    public static let agents: [Agent] = [
        Agent(source: "claude", name: "Claude Code", processNames: ["claude"]),
        Agent(source: "codex", name: "Codex", processNames: ["codex"]),
        Agent(source: "gemini", name: "Gemini CLI", processNames: ["gemini", "node"]),
        Agent(source: "cursor", name: "Cursor", processNames: ["cursor-agent", "Cursor"]),
        Agent(source: "grok", name: "Grok Build", processNames: ["grok"]),
        Agent(source: "copilot", name: "Copilot CLI", processNames: ["copilot", "node"]),
        Agent(source: "droid", name: "Factory Droid", processNames: ["droid"]),
        Agent(source: "qwen", name: "Qwen Code", processNames: ["qwen", "node"]),
        Agent(source: "qoder", name: "Qoder", processNames: ["qodercli", "qoder"]),
        Agent(source: "codebuddy", name: "CodeBuddy", processNames: ["codebuddy"]),
        Agent(source: "kimi", name: "Kimi Code", processNames: ["kimi"]),
        Agent(source: "kiro", name: "Kiro", processNames: ["kiro-cli", "kiro"]),
        Agent(source: "antigravity", name: "Antigravity", processNames: ["Antigravity", "agy"]),
        Agent(source: "cline", name: "Cline", processNames: ["cline", "node"]),
        Agent(source: "opencode", name: "OpenCode", processNames: ["opencode", "bun", "node"]),
    ]

    public static func agent(_ source: String) -> Agent? { agents.first { $0.source == source } }
}
