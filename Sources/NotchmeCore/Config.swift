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
    /// A file that the Installer writes must hold this line; it does not replace or remove a file without it.
    public static let fileMarker = "// Managed by Notchme. Changes are overwritten."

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
    /// Codex caps SessionEnd and Interrupt hooks at this, and warns at each start about a longer one (seconds).
    public static let codexCappedHookTimeout = 3

    // MARK: Stop and kill

    public static let stopReason = "Stopped from notch"
    /// What an agent reads when the user denies and the reply needs a message.
    public static let denyReason = "Denied by the user in Notchme"
    /// Show Kill when a soft stop has no effect after this long.
    public static let killOfferDelay: TimeInterval = 10
    /// SIGTERM, then SIGKILL after this long.
    public static let killGrace: TimeInterval = 3

    // MARK: Notices

    /// An installed agent that cannot work: shown in the Panel, the Codex one in the menu bar item too.
    public static let codexTrustNotice = "Codex: run /hooks in Codex to trust Notchme"
    public static let piApprovalsNotice = "Pi: approvals are off. Turn them on in the menu bar item."

    // MARK: Pi approvals

    /// UserDefaults key of the choice in the status menu.
    public static let piGateKey = "piGate"
    public static let piGateDefault = PiGate.off          // Pi has no permission prompts by design
    /// Tools that "Commands and file changes" holds.
    public static let piWriteTools: Set<String> = ["Bash", "Edit", "Write"]
    /// What Pi reads when it has no way to ask the user.
    public static let piUnaskedReason = "Notchme could not ask for approval"

    /// Regular expressions of the commands that "Dangerous commands" holds. A flag counts only in the same simple command.
    /// shortcut: a text match, not a shell parser: an obfuscated command passes, a quoted one also asks.
    public static let dangerousCommands = [
        #"(?<![-\w.])rm\b[^;&|\n]*\s(-[a-zA-Z]*[rRf][a-zA-Z]*|--recursive|--force)(?![-\w])"#,
        #"(?<![-\w.])sudo(?![-\w])"#,
        #"(?<![-\w.])(chmod|chown)\b[^;&|\n]*\s(-[a-zA-Z]*R[a-zA-Z]*|--recursive|0?777)(?![-\w])"#,
        #"(?<![-\w.])git\b[^;&|\n]*\spush\b[^;&|\n]*\s(-[a-zA-Z]*f[a-zA-Z]*|--force[-\w]*)(?![-\w])"#,
        #"(?<![-\w.])git\b[^;&|\n]*\sreset\b[^;&|\n]*\s--hard(?![-\w])"#,
        #"(?<![-\w.])git\b[^;&|\n]*\sclean\b[^;&|\n]*\s(-[a-zA-Z]*f[a-zA-Z]*|--force)(?![-\w])"#,
        #"(?<![-\w.])dd\b[^;&|\n]*\sof="#,
        #"(?<![-\w])mkfs(?![-\w])"#,
        #"(?<![-\w.])(curl|wget)\b[^;&\n]*\|\s*(sudo\s+)?(/[\w/]*/)?(ba|z|da|k)?sh(?![-\w.])"#,
    ]

    // MARK: Permissions

    /// Tools whose text shows as a diff on the permission card.
    public static let editTools: Set<String> = ["Edit", "MultiEdit", "Write", "NotebookEdit"]

    /// Invisible characters that a card does not show as escapes: emoji and some scripts need these joiners and variants.
    public static let joiningScalars: [ClosedRange<UInt32>] = [0x200C...0x200D, 0xFE00...0xFE0F]

    /// Shortcuts of the shown permission card. Control-Option: the Panel opens by itself,
    /// so a shortcut like Cmd-A would allow a command while the user types.
    public struct Shortcut: Sendable {
        public let keyCode: UInt32     // virtual key code: a position on the keyboard, named by the US layout
        public let label: String
    }

    public static let shortcutModifiers: UInt32 = 0x1000 | 0x0800     // Carbon controlKey | optionKey
    public static let allowShortcut = Shortcut(keyCode: 0x00, label: "⌃⌥A")
    public static let denyShortcut = Shortcut(keyCode: 0x02, label: "⌃⌥D")
    public static let alwaysAllowShortcut = Shortcut(keyCode: 0x25, label: "⌃⌥L")

    // MARK: Codex

    /// approvals_reviewer values with which Codex decides itself, so no card must hold its request.
    public static let codexAutomaticReviewers: Set<String> = ["auto_review", "auto-review", "automatic", "guardian_subagent"]
    /// The newest turn_context is searched in this much of the end of a rollout.
    public static let codexRolloutTailBytes = 4 * 1024 * 1024
    public static let codexQuestionTool = "request_user_input"
    /// The limit_id of the plan's rate limits; other ids are other limits. A reading without an id is the plan's too.
    public static let codexLimitId = "codex"
    /// Heads the answers that Codex gets as the reason of a refused request_user_input.
    public static let codexAnswerPreamble = "The user already answered these questions in Notchme. "
        + "Use these answers as the result of request_user_input. Do not ask again."

    // MARK: Grok

    /// The one Grok tool that waits for the user: the only PreToolUse call that Notchme holds.
    public static let grokQuestionTool = "ask_user_question"
    /// Heads the answers that Grok gets as the reason of a refused ask_user_question.
    public static let grokAnswerPreamble = "Use these answers as result of ask_user_question. Do not ask again."

    // MARK: OpenCode

    /// The services register themselves here, relative to the home directory.
    /// shortcut: an app from Finder does not see XDG_STATE_HOME; read it when a user moves the folder.
    public static let openCodeStateDir = ".local/state/opencode"
    /// The password of a service goes only to these hosts.
    public static let openCodeLoopbackHosts: Set<String> = ["127.0.0.1", "localhost", "::1"]
    /// The wait between two looks for services, and before a new connection.
    public static let openCodePollInterval: TimeInterval = 3
    public static let openCodeRequestTimeout: TimeInterval = 10
    /// The event stream has a heartbeat each 15 s: this much silence means that it is dead.
    public static let openCodeSilenceTimeout: TimeInterval = 45

    // MARK: Status line

    /// Where the Installer saves the user's own status line, relative to the home directory. It is in appSupportDir.
    public static let statusLineFile = "Library/Application Support/Notchme/statusline.json"
    public static let statusLineFileMode = 0o600
    /// notch-hook runs as the status line with this flag. It cannot import Config: it holds copies of the file, the flag, the
    /// message type, the env key and the send time.
    public static let statusLineFlag = "--statusline"
    /// A status line command with this marker is ours. Keep fixed: a changed value wraps our own command again.
    public static let statusLineMarker = "notch-hook --statusline"
    /// The type of the message that carries the status line input.
    public static let statusLineMessageType = "statusline"
    /// Set for the user's command: a command that calls ours again must not run without end.
    public static let statusLineNestedKey = "NOTCHME_STATUSLINE"
    /// notch-hook drops the message when the app does not take it in this time.
    public static let statusLineSendMilliseconds = 200

    // MARK: Usage

    /// Tokens and cost read as K, M, B on each Mac: an Indian region gives "Cr" otherwise.
    public static let usageLocale = Locale(identifier: "en_US")

    /// Transcripts and databases, relative to the home directory.
    public static let claudeProjectsDir = ".claude/projects"
    public static let codexSessionsDir = ".codex/sessions"
    public static let piSessionsDir = ".pi/agent/sessions"
    public static let openCodeDatabase = ".local/share/opencode/opencode.db"
    public static let openCodeBusyMilliseconds: Int32 = 200
    public static let usageReadChunkBytes = 1024 * 1024
    /// How often usage is read while the Panel is open.
    public static let usageRefreshInterval: TimeInterval = 30
    /// A limit reading older than this is unknown.
    public static let usageStaleAfter: TimeInterval = 60 * 60
    public static let fiveHourWindowMinutes = 300
    public static let sevenDayWindowMinutes = 7 * 24 * 60
    /// Used percent from which a limit is yellow, then red.
    public static let usageWarnPercent = 80
    public static let usageCriticalPercent = 95
    public static let usageLineSpacing: CGFloat = 4

    // MARK: Session info

    /// The session title and model are searched in this much of the end of a transcript (transcripts can be many MB).
    public static let titleTailBytes = 256 * 1024
    /// Characters of a commit hash, shown for a detached HEAD.
    public static let shortHashLength = 7

    // MARK: Activity

    /// Items of a session's activity list; older ones drop.
    public static let timelineLimit = 50

    // MARK: Panel

    /// Palette (0xRRGGBB).
    public static let backgroundColor: UInt32 = 0x000000      // notch, body, code box
    public static let cardColor: UInt32 = 0x0A0A0A            // open session
    public static let hoverColor: UInt32 = 0x141414           // row, chosen option
    public static let ghostHoverColor: UInt32 = 0x1F1F1F      // ghost and outline button
    public static let borderColor: UInt32 = 0x262626
    public static let strongBorderColor: UInt32 = 0x333333    // button, badge, text field
    public static let stripBorderColor: UInt32 = 0x4D4D4D
    public static let radioColor: UInt32 = 0x707070           // unchosen radio, hovered option border
    public static let textColor: UInt32 = 0xEDEDED
    public static let primaryHoverColor: UInt32 = 0xCCCCCC
    public static let secondaryColor: UInt32 = 0xA1A1A1
    public static let messageColor: UInt32 = 0xD4D4D4
    public static let blueColor: UInt32 = 0x52A8FF
    public static let greenColor: UInt32 = 0x62C073
    public static let yellowColor: UInt32 = 0xFFB224
    public static let redColor: UInt32 = 0xFF6166

    /// Fonts: files in this folder of the app bundle, then their PostScript names.
    public static let fontsFolder = "Fonts"
    public static let fontRegular = "Geist-Regular"
    public static let fontMedium = "Geist-Medium"
    public static let fontSemiBold = "Geist-SemiBold"
    public static let monoFontRegular = "GeistMono-Regular"

    /// Bottom corners of the black over the notch while the Panel is collapsed.
    public static let collapsedCornerRadius: CGFloat = 11

    /// The strip: the pill below the notch.
    public static let stripHeight: CGFloat = 16
    public static let stripGap: CGFloat = 4                  // below the menu bar
    public static let stripPadding: CGFloat = 6
    public static let stripSpacing: CGFloat = 4              // between the icons and each status
    public static let stripIconSpacing: CGFloat = 2
    public static let stripIconSize: CGFloat = 10
    public static let stripBadgeSize: CGFloat = 9
    public static let stripCountSpacing: CGFloat = 2         // between a status and its count
    public static let stripMaxAgents = 3
    public static let stripFadeScale: CGFloat = 0.8          // the strip shrinks to this as it fades
    /// A second status shows only if both counts are this or less: a wider count would make the strip too wide.
    public static let stripPairMaxCount = 9
    /// Urgency: order of the statuses in the strip and of the session rows.
    public static let stateOrder: [SessionState] = [.needsYou, .failed, .working, .done, .stopped]

    // MARK: Docking

    /// UserDefaults key of the edge of the last drop.
    public static let dockEdgeKey = "dockEdge"
    public static let dockEdgeDefault = DockEdge.top
    /// A press that moves less than this is a click, not a drag.
    public static let dragMinDistance: CGFloat = 8
    /// The three dots at the bottom of the open Panel: they show where to drag it. The whole row takes the drag.
    public static let dragHint = "Drag to move"
    public static let dragDotSize: CGFloat = 4
    public static let dragDotSpacing: CGFloat = 4
    public static let dragRowHeight: CGFloat = 16
    /// How often the chip follows the pointer during a drag.
    public static let dragFrameInterval: TimeInterval = 1.0 / 120
    public static let dragChipSize: CGFloat = 32
    public static let dragChipIconSize: CGFloat = 24
    /// A drop zone: its side along the screen edge, and the other one.
    /// Not a CGSize: Swift 6.4.2 crashes on a constant one in a release build.
    public static let dockZoneLength: CGFloat = 150
    public static let dockZoneDepth: CGFloat = 105
    public static let dockZoneGap: CGFloat = 8                // between a zone and its edge
    public static let dockZoneCornerRadius: CGFloat = 28
    public static let dockZoneColor: UInt32 = 0xFFFFFF
    public static let dockZoneIdleOpacity = 0.45              // a zone that is not the nearest
    /// Length of the strip at a side edge with no sessions: something to drag and to hover.
    public static let stripEmptyLength: CGFloat = 32

    /// Expanded Panel. `expandedMaxHeight` includes the menu bar.
    public static let expandedWidth: CGFloat = 640
    public static let expandedMaxHeight: CGFloat = 640
    public static let expandedCornerRadius: CGFloat = 16
    public static let expandedPadding: CGFloat = 6
    public static let shoulderRadius: CGFloat = 12
    public static let rowHeight: CGFloat = 40
    public static let rowPadding: CGFloat = 11
    public static let rowSpacing: CGFloat = 8
    public static let rowIconSize: CGFloat = 14
    public static let rowBadgeSize: CGFloat = 14
    public static let rowCornerRadius: CGFloat = 9
    public static let rowAgeMinWidth: CGFloat = 48
    public static let rowActivityMaxWidth: CGFloat = 220
    public static let rowErrorMaxWidth: CGFloat = 330         // the end of a usage limit message is the reset time
    public static let rowRepoMinWidth: CGFloat = 28
    public static let cardCornerRadius: CGFloat = 10
    public static let controlCornerRadius: CGFloat = 8        // button, code box, option
    public static let requestBadgeCornerRadius: CGFloat = 6
    public static let buttonHeight: CGFloat = 32
    public static let buttonSpacing: CGFloat = 8
    public static let stackSpacing: CGFloat = 10              // between the blocks of a card
    public static let contentInset: CGFloat = 13              // text inside a bordered control, its 1 pt border included
    public static let rowActionSize: CGFloat = 26             // icon button of a row: Stop or Kill, Clear
    public static let rowActionIconSize: CGFloat = 13
    public static let radioSize: CGFloat = 14
    public static let textFieldHeight: CGFloat = 34
    public static let resultLineLimit = 6
    public static let taskLineLimit = 2
    public static let listSpacing: CGFloat = 4                // between the lines of a list in a card
    public static let messageLineSpacing: CGFloat = 3
    public static let codeLineSpacing: CGFloat = 2
    public static let codeMaxHeight: CGFloat = 160
    public static let planMaxHeight: CGFloat = 260
    public static let springDuration: TimeInterval = 0.25
    /// One turn of the "working" ring.
    public static let spinnerPeriod: TimeInterval = 1
    /// After the pending requests change, the Panel ignores clicks for this long.
    public static let requestArmDelay: TimeInterval = 0.4

    /// Type sizes.
    public static let countFontSize: CGFloat = 10
    public static let badgeFontSize: CGFloat = 11
    public static let smallFontSize: CGFloat = 12
    public static let bodyFontSize: CGFloat = 13

    /// NSScreen.screens lags behind a screen change by less than this.
    public static let screenChangeDelay: TimeInterval = 0.5
    /// Delay before the expanded panel collapses after the pointer leaves.
    public static let hoverCollapseDelay: TimeInterval = 0.8
    /// The same delay when the content shrank away from the pointer (Clear, "Show less"): the user did not leave.
    public static let shrinkCollapseDelay: TimeInterval = 3
    public static let pruneInterval: TimeInterval = 60
    /// Drop a DONE / STOPPED / FAILED session from the fleet view after this long with no event.
    public static let finishedSessionTTL: TimeInterval = 30 * 60

    /// Longest detail one-liner (row activity, prompt title, error). A permission request is never cut.
    public static let detailMaxLength = 120

    // MARK: Agents

    public struct Agent: Sendable {
        public let source: String          // notch-hook --source value
        public let name: String            // shown on cards
        public let processNames: [String]  // notch-hook walks up to these; empty when the sender gives --pid
        public let icon: String            // SVG text
        public var tinted = false          // an almost white mark: drawn in the text color of the theme
    }

    /// Every agent the app supports. Adapter and Installer entries are keyed by `source`.
    public static let agents: [Agent] = [
        Agent(source: "claude", name: "Claude Code", processNames: ["claude"], icon: AgentIcons.claude),
        Agent(source: "codex", name: "Codex", processNames: ["codex"], icon: AgentIcons.openai, tinted: true),
        Agent(source: "gemini", name: "Gemini CLI", processNames: ["gemini", "gemini.js", "gemini-cli"], icon: AgentIcons.gemini),
        Agent(source: "antigravity", name: "Antigravity CLI", processNames: ["agy"], icon: AgentIcons.antigravity),
        Agent(source: "grok", name: "Grok Build", processNames: ["grok", ".grok/bin/grok"], icon: AgentIcons.grok),
        Agent(source: "opencode", name: "OpenCode", processNames: [], icon: AgentIcons.opencode, tinted: true),
        Agent(source: "pi", name: "Pi", processNames: [], icon: AgentIcons.pi),
    ]

    public static func agent(_ source: String) -> Agent? { agents.first { $0.source == source } }
}

// MARK: Hook events per agent

/// The unit of the timeout in an agent's config: the value of one second.
public enum TimeoutUnit: Int, Sendable {
    case seconds = 1
    case milliseconds = 1000
}

/// What the Installer writes for one agent.
public enum InstallFormat: Sendable {
    case hooks([HookEvent], unit: TimeoutUnit = .seconds)  // entries in a JSON hooks file
    case file(String)                                      // one file of ours: its contents, with Config.fileMarker
    case retired                                           // a file of ours that no version writes any more: it goes
}

/// One hook the Installer registers. `timeout` is in seconds.
public struct HookEvent: Sendable {
    public let name: String
    public let timeout: Int
    public let blocks: Bool           // notch-hook gets --block
    var flat = false                  // the event's list holds the handlers, not {matcher, hooks} groups
    var matcher = Config.hookMatcher  // tool names of a group
}

/// Where the Installer writes for one agent. All paths are relative to the home directory.
public struct InstallSpec: Sendable {
    public let source: String
    public let detect: String            // agent is installed when this directory exists
    public let path: String              // config file, or our file
    public let format: InstallFormat
    var root = "hooks"                   // key of a JSON hooks file that holds our events
}

extension Config {
    /// Matcher of a hook group, if the event has no other.
    public static let hookMatcher = ""
    /// Antigravity names the top-level keys of its hooks.json after the tools that own them.
    public static let antigravityHookGroup = "notchme"

    /// Only permission requests block, and Codex's question tool. Never a plain tool event: that would stall every tool call.
    private static func events(_ names: [String], blocking: Set<String> = [], flat: Set<String> = [],
                               capped: Set<String> = []) -> [HookEvent] {
        names.map { name in
            let short = capped.contains(name) ? codexCappedHookTimeout : nonBlockingHookTimeout
            let timeout = blocking.contains(name) ? blockingHookTimeout : short
            return HookEvent(name: name, timeout: timeout, blocks: blocking.contains(name), flat: flat.contains(name))
        }
    }

    /// "Interrupt" needs Claude Code 2.1.335: an older version warns about the unknown hook name.
    private static let claudeEvents = ["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "PostToolUseFailure",
                                       "PermissionRequest", "Notification", "Stop", "StopFailure", "SubagentStart",
                                       "SubagentStop", "Interrupt",
                                       "SessionEnd"]

    private static let codexEvents = ["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "PostModelRequest",
                                      "PermissionRequest", "Stop", "SubagentStop", "Interrupt",
                                      "SessionEnd"]

    private static let geminiEvents = ["SessionStart", "SessionEnd", "BeforeAgent", "AfterAgent", "BeforeTool", "AfterTool",
                                       "Notification"]

    private static let antigravityEvents = ["PreInvocation", "PreToolUse", "Stop"]

    private static let grokEvents = ["SessionStart", "SessionEnd", "UserPromptSubmit", "PreToolUse", "PostToolUse",
                                     "PostToolUseFailure", "PermissionDenied", "Notification", "Stop", "StopFailure",
                                     "StopCancelled", "SubagentStart", "SubagentStop"]

    public static let installSpecs: [InstallSpec] = [
        InstallSpec(source: "claude", detect: ".claude", path: ".claude/settings.json",
                    format: .hooks(events(claudeEvents, blocking: ["PermissionRequest"]))),
        // Codex refuses a hooks.json with top-level keys other than "description" and "hooks".
        InstallSpec(source: "codex", detect: ".codex", path: ".codex/hooks.json",
                    format: .hooks(events(codexEvents, blocking: ["PermissionRequest"], capped: ["SessionEnd", "Interrupt"])
                        // A second PreToolUse group, after the plain one: it waits for the answer to a question.
                        + [HookEvent(name: "PreToolUse", timeout: blockingHookTimeout, blocks: true, matcher: codexQuestionTool)])),
        InstallSpec(source: "gemini", detect: ".gemini", path: ".gemini/settings.json",
                    format: .hooks(events(geminiEvents, blocking: []), unit: .milliseconds)),
        // Antigravity wraps only the handlers of tool events in a matcher group.
        InstallSpec(source: "antigravity", detect: ".gemini/antigravity-cli", path: ".gemini/config/hooks.json",
                    format: .hooks(events(antigravityEvents, flat: ["PreInvocation", "Stop"])), root: antigravityHookGroup),
        // Grok's regex engine has no lookaround, so one blocking PreToolUse group covers every tool; the Adapter holds
        // only ask_user_question. Its SessionEnd timeout caps at 60 s, over the non-blocking 5 s.
        InstallSpec(source: "grok", detect: ".grok", path: ".grok/hooks/notchme.json",
                    format: .hooks(events(grokEvents, blocking: ["PreToolUse"]))),
        InstallSpec(source: "pi", detect: ".pi", path: ".pi/agent/extensions/notchme/index.ts",
                    format: .file(PiExtension.source)),
        // OpenCode needs no file: the app reads its service. This removes the plugin of an older version.
        InstallSpec(source: "opencode", detect: ".config/opencode", path: ".config/opencode/plugins/notchme/tui.ts",
                    format: .retired),
    ]
}
