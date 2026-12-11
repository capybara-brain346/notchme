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
    /// Drop duplicate payloads (Cursor, Grok, Kiro can deliver one event twice) within this window.
    public static let duplicateWindow: TimeInterval = 2

    /// Longest detail one-liner on a card (command, file path, pattern).
    public static let detailMaxLength = 120

    // MARK: Agents

    public struct Agent: Sendable {
        public let source: String          // notch-hook --source value
        public let name: String            // shown on cards
        public let processNames: [String]  // executable basenames notch-hook walks up to; empty: IDE-hosted, no pid (Kill hidden)
    }

    /// Every agent the app supports. Adapter and Installer entries are keyed by `source`.
    public static let agents: [Agent] = [
        Agent(source: "claude", name: "Claude Code", processNames: ["claude"]),
        Agent(source: "codex", name: "Codex", processNames: ["codex"]),
        Agent(source: "gemini", name: "Gemini CLI", processNames: ["gemini", "node"]),
        Agent(source: "cursor", name: "Cursor", processNames: []),
        Agent(source: "grok", name: "Grok Build", processNames: ["grok"]),
        Agent(source: "copilot", name: "Copilot CLI", processNames: ["copilot", "node"]),
        Agent(source: "droid", name: "Factory Droid", processNames: ["droid"]),
        Agent(source: "qwen", name: "Qwen Code", processNames: ["qwen", "node"]),
        Agent(source: "qoder", name: "Qoder", processNames: ["qodercli", "qoder"]),
        Agent(source: "codebuddy", name: "CodeBuddy", processNames: ["codebuddy"]),
        Agent(source: "kimi", name: "Kimi Code", processNames: ["kimi"]),
        Agent(source: "kiro", name: "Kiro", processNames: ["kiro-cli", "kiro"]),
        Agent(source: "antigravity", name: "Antigravity", processNames: []),
        Agent(source: "cline", name: "Cline", processNames: []),
        Agent(source: "opencode", name: "OpenCode", processNames: ["opencode", "bun", "node"]),
    ]

    public static func agent(_ source: String) -> Agent? { agents.first { $0.source == source } }
}

// MARK: Hook events per agent

/// One hook the Installer registers. `timeout` is in the unit the agent wants (seconds, or ms for Gemini and Qwen).
public struct HookEvent: Sendable {
    public let name: String
    public let timeout: Int
    public let blocks: Bool           // notch-hook gets --block
    public let matcher: String?       // overrides the format's default matcher

    public init(name: String, timeout: Int, blocks: Bool, matcher: String? = nil) {
        self.name = name
        self.timeout = timeout
        self.blocks = blocks
        self.matcher = matcher
    }
}

public enum HookFormat: Equatable, Sendable {
    case nested(matcher: String?)   // {"hooks":{Event:[{matcher?,hooks:[{type,command,timeout}]}]}}  (Claude, Codex, Gemini, ...)
    case flat                       // Cursor: {"version":1,"hooks":{event:[{command}]}}
    case copilot                    // {"version":1,"hooks":{event:[{type,bash,timeoutSec}]}}
    case kiro                       // {"version":"v1","hooks":[{name,trigger,action{type,command},timeout}]}
    case antigravity                // {"<installName>":{Event:[{matcher,hooks:[handler]}] or [handler]}}
    case kimiToml                   // [[hooks]] tables appended to config.toml
    case clineFiles                 // one executable script per event
    case opencodePlugin             // plugin file, no hook entries
}

/// Where and how the Installer writes hooks for one agent. All paths are relative to the home directory.
public struct InstallSpec: Sendable {
    public let source: String
    public let detect: String            // agent is installed when this directory exists
    public let path: String              // config file (Cline: hooks folder, OpenCode: plugins folder)
    public let format: HookFormat
    public let events: [HookEvent]
    public let passEvent: Bool           // payload has no event name: add --event <Name>
    public let approvalsPath: String?    // Kiro: blocking events go to a second file, so an older Kiro still loads the first
    public let featuresToml: String?     // Codex: config.toml that needs features.hooks = true
}

extension Config {
    /// Name of our own files and config keys inside agent folders.
    public static let installName = "notchme"
    public static let kimiToolMatcher = ".*"
    /// Seconds. Codex kills SessionEnd and Interrupt hooks after 3 s; Antigravity gates every tool call, so it gets longer.
    public static let codexShortTimeout = 3
    public static let antigravityToolTimeout = 30

    /// Only permission requests block. Never a plain tool event: that would stall every tool call.
    private static func events(_ names: [String], blocking: Set<String> = [], ms: Bool = false, custom: [String: Int] = [:]) -> [HookEvent] {
        names.map { name in
            let seconds = blocking.contains(name) ? blockingHookTimeout : nonBlockingHookTimeout
            return HookEvent(name: name, timeout: custom[name] ?? seconds * (ms ? 1000 : 1), blocks: blocking.contains(name))
        }
    }

    private static let claudeEvents = ["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "PermissionRequest",
                                       "Notification", "Stop", "SubagentStart", "SubagentStop", "SessionEnd"]
    private static let claudeLikeEvents = claudeEvents.filter { $0 != "PermissionRequest" }

    public static let installSpecs: [InstallSpec] = [
        InstallSpec(source: "claude", detect: ".claude", path: ".claude/settings.json", format: .nested(matcher: ""),
                    events: events(claudeEvents, blocking: ["PermissionRequest"]),
                    passEvent: false, approvalsPath: nil, featuresToml: nil),
        InstallSpec(source: "codex", detect: ".codex", path: ".codex/hooks.json", format: .nested(matcher: nil),
                    events: events(["SessionStart", "SessionEnd", "UserPromptSubmit", "PreToolUse", "PostToolUse", "PermissionRequest", "Stop", "Interrupt"],
                                   blocking: ["PermissionRequest"], custom: ["SessionEnd": codexShortTimeout, "Interrupt": codexShortTimeout]),
                    passEvent: false, approvalsPath: nil, featuresToml: ".codex/config.toml"),
        // BeforeTool stays non-blocking: blocking it would hold every tool call, including auto-allowed ones.
        InstallSpec(source: "gemini", detect: ".gemini", path: ".gemini/settings.json", format: .nested(matcher: nil),
                    events: events(["SessionStart", "SessionEnd", "BeforeTool", "AfterTool", "BeforeAgent", "AfterAgent"], ms: true),
                    passEvent: true, approvalsPath: nil, featuresToml: nil),
        InstallSpec(source: "cursor", detect: ".cursor", path: ".cursor/hooks.json", format: .flat,
                    events: events(["beforeSubmitPrompt", "beforeShellExecution", "afterShellExecution", "beforeReadFile", "afterFileEdit",
                                    "beforeMCPExecution", "afterMCPExecution", "afterAgentThought", "afterAgentResponse", "stop"]),
                    passEvent: true, approvalsPath: nil, featuresToml: nil),
        InstallSpec(source: "grok", detect: ".grok", path: ".grok/hooks/\(installName).json", format: .nested(matcher: nil),
                    events: events(["SessionStart", "SessionEnd", "UserPromptSubmit", "PreToolUse", "PostToolUse", "PostToolUseFailure", "PermissionDenied",
                                    "Stop", "StopFailure", "Notification", "SubagentStart", "SubagentStop", "PreCompact", "PostCompact"]),
                    passEvent: false, approvalsPath: nil, featuresToml: nil),
        InstallSpec(source: "copilot", detect: ".copilot", path: ".copilot/hooks/\(installName).json", format: .copilot,
                    events: events(["sessionStart", "sessionEnd", "userPromptSubmitted", "preToolUse", "postToolUse", "agentStop", "notification", "errorOccurred"]),
                    passEvent: true, approvalsPath: nil, featuresToml: nil),
        // Droid and CodeBuddy: no PermissionRequest, because no source confirms they emit it.
        InstallSpec(source: "droid", detect: ".factory", path: ".factory/settings.json", format: .nested(matcher: "*"),
                    events: events(claudeLikeEvents + ["PreCompact"]),
                    passEvent: false, approvalsPath: nil, featuresToml: nil),
        InstallSpec(source: "qwen", detect: ".qwen", path: ".qwen/settings.json", format: .nested(matcher: "*"),
                    events: events(claudeEvents + ["PostToolUseFailure", "PreCompact"], blocking: ["PermissionRequest"], ms: true),
                    passEvent: false, approvalsPath: nil, featuresToml: nil),
        InstallSpec(source: "qoder", detect: ".qoder", path: ".qoder/settings.json", format: .nested(matcher: "*"),
                    events: events(claudeEvents + ["PostToolUseFailure", "PreCompact"], blocking: ["PermissionRequest"]),
                    passEvent: false, approvalsPath: nil, featuresToml: nil),
        InstallSpec(source: "codebuddy", detect: ".codebuddy", path: ".codebuddy/settings.json", format: .nested(matcher: "*"),
                    events: events(claudeLikeEvents + ["PreCompact"]),
                    passEvent: false, approvalsPath: nil, featuresToml: nil),
        // Kimi: only ~/.kimi-code. Legacy kimi-cli (~/.kimi) is not covered.
        InstallSpec(source: "kimi", detect: ".kimi-code", path: ".kimi-code/config.toml", format: .kimiToml,
                    events: events(["UserPromptSubmit", "PreToolUse", "PostToolUse", "PostToolUseFailure", "Stop", "SubagentStart",
                                    "SubagentStop", "SessionStart", "SessionEnd", "Notification"]).map {
                        $0.name.hasSuffix("ToolUse") || $0.name == "PostToolUseFailure"
                            ? HookEvent(name: $0.name, timeout: $0.timeout, blocks: false, matcher: kimiToolMatcher) : $0
                    },
                    passEvent: false, approvalsPath: nil, featuresToml: nil),
        InstallSpec(source: "kiro", detect: ".kiro", path: ".kiro/hooks/\(installName).json", format: .kiro,
                    events: events(["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "Stop", "SessionEnd", "PermissionRequest"],
                                   blocking: ["PermissionRequest"]),
                    passEvent: false, approvalsPath: ".kiro/hooks/\(installName)-approvals.json", featuresToml: nil),
        InstallSpec(source: "antigravity", detect: ".gemini/antigravity", path: ".gemini/config/hooks.json", format: .antigravity,
                    events: [HookEvent(name: "PreToolUse", timeout: antigravityToolTimeout, blocks: false, matcher: "*"),
                             HookEvent(name: "PostToolUse", timeout: nonBlockingHookTimeout, blocks: false, matcher: "*"),
                             HookEvent(name: "Stop", timeout: nonBlockingHookTimeout, blocks: false)],
                    passEvent: true, approvalsPath: nil, featuresToml: nil),
        InstallSpec(source: "cline", detect: "Documents/Cline", path: "Documents/Cline/Hooks", format: .clineFiles,
                    events: events(["UserPromptSubmit", "PreToolUse", "PostToolUse", "TaskStart", "TaskResume", "TaskCancel",
                                    "TaskComplete", "TaskError", "SessionShutdown", "PreCompact"]),
                    passEvent: false, approvalsPath: nil, featuresToml: nil),
        // OpenCode loads every file in its plugins folder, so no opencode.json entry is written.
        InstallSpec(source: "opencode", detect: ".config/opencode", path: ".config/opencode/plugins", format: .opencodePlugin,
                    events: [], passEvent: false, approvalsPath: nil, featuresToml: nil),
    ]
}
