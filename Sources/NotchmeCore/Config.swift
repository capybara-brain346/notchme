import Foundation

/// Every configurable value of the app (technical-spec section 2, part 7). Import from here; define nowhere else.
public enum Config {
    // MARK: Paths

    public static let appSupportDir = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Notchme", isDirectory: true)

    public static let binDir = appSupportDir.appendingPathComponent("bin", isDirectory: true)
    public static let hookPath = binDir.appendingPathComponent("notch-hook")
    public static let socketPath = appSupportDir.appendingPathComponent("notch.sock").path

    /// Our installer entries are the ones whose command contains this marker. Keep fixed: a changed value orphans the entries of an existing install.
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

    // MARK: Jump

    /// Each external command (osascript, tmux, cmux, ...) is killed after this long.
    public static let jumpCommandTimeout: TimeInterval = 10
    public static let osascriptPath = "/usr/bin/osascript"
    /// Where Jump looks for terminal CLIs, in order.
    public static let cliSearchDirs = [
        "/opt/homebrew/bin", "/usr/local/bin", "/usr/bin",
        "/Applications/cmux.app/Contents/Resources/bin", "/Applications/WezTerm.app/Contents/MacOS",
        "/Applications/kitty.app/Contents/MacOS",
    ]
    /// TERM_PROGRAM value -> bundle id, for terminals that do not set __CFBundleIdentifier.
    public static let termProgramBundleIds = [
        "iTerm.app": "com.googlecode.iterm2", "Apple_Terminal": "com.apple.Terminal",
        "ghostty": "com.mitchellh.ghostty", "WezTerm": "com.github.wez.wezterm",
        "kitty": "net.kovidgoyal.kitty", "vscode": "com.microsoft.VSCode", "cmux": "com.cmuxterm.app",
    ]
    public static let cmuxBundleId = "com.cmuxterm.app"
    public static let iTermBundleId = "com.googlecode.iterm2"
    public static let terminalAppBundleId = "com.apple.Terminal"
    public static let ghosttyBundleId = "com.mitchellh.ghostty"
    public static let weztermBundleId = "com.github.wez.wezterm"
    public static let kittyBundleId = "net.kovidgoyal.kitty"

    // MARK: Panel

    public static let pillWidth: CGFloat = 200
    public static let collapsedHeight: CGFloat = 32
    public static let expandedWidth: CGFloat = 520
    public static let expandedMaxHeight: CGFloat = 560
    public static let donePulseDuration: TimeInterval = 1.2
    /// Collapsed panel: width of each side area next to the notch (dots on the right, done badge on the left).
    public static let collapsedSideWidth: CGFloat = 64
    public static let expandedCornerRadius: CGFloat = 22
    public static let collapsedCornerRadius: CGFloat = 10
    public static let maxDots = 8
    /// Delay before the expanded panel collapses after the pointer leaves (stops flicker).
    public static let hoverCollapseDelay: TimeInterval = 0.3
    public static let pruneInterval: TimeInterval = 60
    /// Drop a DONE / STOPPED / FAILED session from the fleet view after this long with no event.
    public static let finishedSessionTTL: TimeInterval = 30 * 60

    /// Longest detail one-liner on a card (command, file path, pattern).
    public static let detailMaxLength = 120

    // MARK: Agents

    public struct Agent: Sendable {
        public let source: String          // notch-hook --source value
        public let name: String            // shown on cards
        public let processNames: [String]  // executable basenames notch-hook walks up to
    }

    /// Every agent the app supports. Adapter and Installer entries are keyed by `source`.
    public static let agents: [Agent] = [
        Agent(source: "claude", name: "Claude Code", processNames: ["claude"]),
    ]

    public static func agent(_ source: String) -> Agent? { agents.first { $0.source == source } }
}

// MARK: Hook events per agent

/// One hook the Installer registers. `timeout` is in seconds.
public struct HookEvent: Sendable {
    public let name: String
    public let timeout: Int
    public let blocks: Bool           // notch-hook gets --block
}

/// Where the Installer writes hooks for one agent. All paths are relative to the home directory.
public struct InstallSpec: Sendable {
    public let source: String
    public let detect: String            // agent is installed when this directory exists
    public let path: String              // config file
    public let events: [HookEvent]
}

extension Config {
    /// Matcher of every Claude hook group.
    public static let claudeMatcher = ""

    /// Only permission requests block. Never a plain tool event: that would stall every tool call.
    private static func events(_ names: [String], blocking: Set<String> = []) -> [HookEvent] {
        names.map { name in
            let timeout = blocking.contains(name) ? blockingHookTimeout : nonBlockingHookTimeout
            return HookEvent(name: name, timeout: timeout, blocks: blocking.contains(name))
        }
    }

    private static let claudeEvents = ["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "PermissionRequest",
                                       "Notification", "Stop", "SubagentStart", "SubagentStop", "SessionEnd"]

    public static let installSpecs: [InstallSpec] = [
        InstallSpec(source: "claude", detect: ".claude", path: ".claude/settings.json",
                    events: events(claudeEvents, blocking: ["PermissionRequest"])),
    ]
}
