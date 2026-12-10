# Technical spec

Date: 2026-12-10. Status: planning. Reference: wxtsky/CodeIsland (MIT), for architecture and test payloads only. We write our own code.

## 1. What the app does

A macOS app in the notch. It shows every coding agent that runs on the Mac. From the notch, the user can approve or deny a tool call, answer a choice question, stop an agent, and jump to its terminal. Agent coverage: as many agents as possible. Claude Code is the first.

## 2. Parts

Each part has one name. This document uses only these names.

| # | Part | What it is | Runs where |
|---|---|---|---|
| 1 | **notch-hook** | Small CLI program. The agent starts it once per event. | Child process of the agent |
| 2 | **Socket** | Unix socket that the app listens on | App |
| 3 | **Adapter** | One per agent. Maps agent JSON to an Event, and a Decision back to agent JSON. | App |
| 4 | **Store** | All sessions and pending requests, in memory | App |
| 5 | **Panel** | The notch UI (NSPanel + SwiftUI) | App |
| 6 | **Installer** | Writes the notch-hook entries into each agent's config file | App |
| 7 | **Config** | `Config.swift`: every configurable value, including the event list per agent | App source |

## 3. Data flow: event in

```
 Agent                notch-hook                    App
 ┌────────────┐ stdin ┌──────────────────┐ 1 line  ┌────────┐   ┌─────────┐   ┌───────┐   ┌───────┐
 │ event fires├──────►│ read stdin       ├────────►│ Socket ├──►│ Adapter ├──►│ Store ├──►│ Panel │
 │            │ JSON  │ + pid, tty, env  │         └────────┘   └─────────┘   └───────┘   └───────┘
 └────────────┘       └──────────────────┘
```

1. The agent fires an event (for example `PreToolUse`). It starts `notch-hook --source claude` and writes the event JSON to its stdin.
2. notch-hook reads stdin and adds the facts that only a child process can see: the agent pid, the tty, the terminal env.
3. notch-hook sends one JSON line to the Socket.
4. The Adapter for `source` maps the payload to an Event.
5. The Store updates the session. The Panel redraws.

## 4. Data flow: decision out

```
Agent           notch-hook          Socket/Adapter        Store/Panel          User
  │ PermissionRequest │                   │                     │                 │
  ├──────────────────►│ 1 line            │                     │                 │
  │                   ├──────────────────►│ Event + open conn.  │                 │
  │                   │   (waits)         ├────────────────────►│ card            │
  │                   │                   │                     ├────────────────►│
  │                   │                   │                     │◄──── Allow ─────┤
  │                   │                   │◄──── Decision ──────┤                 │
  │                   │◄── agent JSON ────┤ Adapter builds it   │                 │
  │◄──── stdout ──────┤ exit 0            │                     │                 │
```

The connection stays open while the user decides. The reply travels back on the same connection.

## 5. notch-hook

| Item | Value |
|---|---|
| Language | Swift, single file, no dependencies |
| Install path | `~/Library/Application Support/Notchme/bin/notch-hook` (stable; moving the app does not break hooks) |
| Arguments | `--source <agent>`; `--event <Name>` only for agents whose payload has no event name |
| Input | Event JSON on stdin; env vars and pid inherited from the agent |
| Output to Socket | One JSON line (section 6) |
| Output to agent | The reply on stdout, or nothing |
| Exit code | Always 0 |

Steps:

1. Read stdin to EOF. Do not parse more than needed.
2. Walk up from `getppid()` to the agent process (agents often run hooks through `sh -c`). Record pid and process start time.
3. Read the tty and a fixed list of env keys: `TERM_PROGRAM`, `__CFBundleIdentifier`, `ITERM_SESSION_ID`, `TMUX`, `TMUX_PANE`, `CMUX_SURFACE_ID`, `CMUX_WORKSPACE_ID`, `KITTY_WINDOW_ID`, `WEZTERM_PANE`, `ZELLIJ_SESSION_NAME`.
4. Connect to the Socket. Before connect: the path must be a socket owned by the same uid. If not, exit 0.
5. Send the line. Wait for the reply: up to (event timeout − 10 s) for blocking events, 2 s for others.
6. Print the reply if it is not `null`. Exit 0.

Any failure (no app, timeout, bad JSON) gives exit 0 with no output. The agent then continues as if no hook existed, and shows its own prompt.

## 6. Socket

| Item | Value |
|---|---|
| Path | `~/Library/Application Support/Notchme/notch.sock` |
| Permissions | Directory 0700, socket 0600 |
| Framing | One connection per event. notch-hook sends one line, then closes its write side. The app replies with one line, then closes. |
| Listener | POSIX `AF_UNIX` accept loop on a background queue. Parse off the main thread. |
| Limits | 10 MiB per message; drop a connection that sends nothing for 120 s |

Message from notch-hook:

```json
{"v":1, "source":"claude", "event":"PreToolUse",
 "pid":4812, "pid_start":1765360000, "tty":"/dev/ttys004",
 "term":{"TERM_PROGRAM":"ghostty","CMUX_SURFACE_ID":"s7"},
 "payload":{ ...agent JSON, unchanged... }}
```

Reply from the app:

```json
{"stdout": { ...agent-specific JSON... }}   // print this
{"stdout": null}                            // print nothing
```

If notch-hook disconnects before the reply (timeout, or the user answered in the terminal), the app drops the pending request and closes its card.

## 7. Adapter

One Adapter per agent. It is the only agent-specific code.

```swift
protocol Adapter {
    var source: String { get }                          // "claude"
    func event(from msg: HookMessage) -> Event?         // nil = ignore
    func reply(_ d: Decision, to r: Request) -> Data?   // agent JSON, nil = no opinion
}
```

The shared Event:

```swift
struct Event {
    let session: String          // namespaced: "claude:<session_id>"
    let source: String
    let kind: Kind               // sessionStart, prompt, toolStart, toolEnd, permission,
                                 // question, plan, idle, turnEnd, sessionEnd, error
    let tool: String?            // "Bash"
    let detail: String?          // "npm test", "auth.ts"
    let cwd: String?
    let process: ProcessInfo     // pid, pidStart, tty, term
}
```

Adapter order (capability from agent-bridge-research.md):

| # | Agent | Transport | Observe | Approve | Answer questions |
|---|---|---|---|---|---|
| 1 | Claude Code | hooks | yes | yes | yes |
| 2 | Codex CLI | hooks | yes | yes (plain allow only) | no (app-server only) |
| 3 | Gemini CLI | hooks | yes | deny only | no |
| 4 | Cursor / Grok Build | hooks | yes | shell + MCP | no |
| 5 | Copilot CLI | hooks | yes | yes | no |
| 6 | Factory Droid | Claude-style hooks | yes | yes | unverified |
| 7 | OpenCode | JS plugin → Socket | yes | yes | yes |
| 8+ | Qwen, Qoder, CodeBuddy, Kiro, Kimi, Trae, Cline, Amp, Antigravity | hooks or plugin | yes | per agent | per agent |

Where an agent cannot answer from the notch, the card shows the request with **Answer in terminal** (jump) only.

## 8. Store

In memory only. On app quit, every open connection closes, each notch-hook exits 0, and each agent shows its own prompt. No data is lost, so nothing is saved to disk.

```swift
struct Session {
    let id: String; let source: String; let cwd: String
    var process: ProcessInfo        // for Stop/Kill and Jump
    var state: State                // working, needsYou, done, failed, stopped
    var nowDoing: String?           // "Running npm test"
    var tasks: (done: Int, total: Int)?
    var result: String?             // last assistant message
    var stopFlag: Bool
    var updatedAt: Date
}

struct Request {                    // one open notch-hook connection
    let id: UUID; let session: String
    let kind: Kind                  // permission, question, plan
    let tool: String; let input: JSON
    let connection: Connection
}
```

State changes:

```
 sessionStart ──► WORKING ── permission / question / plan / idle ──► NEEDS YOU
                    │  ▲                                                │
                    │  └──────────── decision sent / connection closed ◄┘
                    ├── turnEnd ──► DONE
                    ├── error ────► FAILED
                    └── turnEnd with stopFlag ──► STOPPED
 sessionEnd ──► remove
```

## 9. Panel

| Item | Value |
|---|---|
| Window | `NSPanel`, `.borderless + .nonactivatingPanel` (a click does not take focus from the current app) |
| Level | Above the menu bar; `.canJoinAllSpaces, .fullScreenAuxiliary` |
| Screen | Built-in display with a notch (`safeAreaInsets.top > 0`); else a pill at top center of the main screen |

Attention rules, first match wins:

| Condition | Panel |
|---|---|
| Any request pending | Expand. Show requests one by one, oldest first |
| A session just became DONE | One pulse + count badge. Do not expand |
| Any session FAILED | Red dot |
| Else | Collapsed: one dot per session, no motion |

## 10. Decisions

| Request | Card | Buttons |
|---|---|---|
| Permission | Tool, full command, cwd | Allow, Deny, Always allow |
| Question | 1–4 questions, radio or checkbox, "Other" text | Submit, Answer in terminal |
| Plan (`ExitPlanMode`) | Plan text | Approve, Keep planning |

Claude Code output (built by its Adapter):

```json
// allow / deny
{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}

// always allow: add updatedPermissions (Claude only; Codex fails closed on it)

// question: allow + updatedInput; echo the original questions (Claude crashes without them);
// answers keyed by question text; multi-select labels joined with ", "
{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow",
  "updatedInput":{"questions":[...original...],"answers":{"Which DB?":"Postgres"}}}}}
```

Register `AskUserQuestion` on `PermissionRequest` only. `PreToolUse` also fires for it, so two hooks show the card twice.

## 11. Stop and kill

CodeIsland has no stop or kill. This is our own design.

| Action | How | Takes effect |
|---|---|---|
| **Stop** | Set `stopFlag`. The next event from that session gets `{"continue":false,"stopReason":"Stopped from notch"}`. A pending request gets deny + the same fields at once. | At the next tool call |
| **Kill** | Confirm. Check that pid and pid start time still match. `SIGTERM`, then `SIGKILL` after 3 s. | At once |

Show Kill only when Stop has no effect after 10 s. Never signal a pid whose start time does not match: the pid may belong to a new process.

## 12. Jump

First match wins. Before the jump, release any pending request of the session (reply `null`), so the agent shows its own prompt in the terminal.

| Condition | Action |
|---|---|
| `CMUX_SURFACE_ID` set | `cmux focus-panel --panel <id>` |
| `TMUX_PANE` set | `tmux select-window` + `select-pane`, then bring the host terminal to front |
| iTerm2 | AppleScript, match `ITERM_SESSION_ID` or tty |
| Terminal.app | AppleScript, match tty |
| Else | Bring the app to front by bundle id |

## 13. Installer and Config

The event list per agent lives in `Config.swift`. The Installer reads it and writes entries into each agent's config file.

```swift
struct HookEvent { let name: String; let timeout: Int; let blocks: Bool }

static let hookEvents: [String: [HookEvent]] = [
  "claude": [
    HookEvent(name: "SessionStart",      timeout: 5,     blocks: false),
    HookEvent(name: "UserPromptSubmit",  timeout: 5,     blocks: false),
    HookEvent(name: "PreToolUse",        timeout: 5,     blocks: false),
    HookEvent(name: "PostToolUse",       timeout: 5,     blocks: false),
    HookEvent(name: "PermissionRequest", timeout: 86400, blocks: true),
    HookEvent(name: "Notification",      timeout: 5,     blocks: false),
    HookEvent(name: "Stop",              timeout: 5,     blocks: false),
    HookEvent(name: "SessionEnd",        timeout: 5,     blocks: false),
  ],
]
```

Entry written to `~/.claude/settings.json`:

```json
"PermissionRequest": [{"matcher":"*","hooks":[
  {"type":"command","command":""~/Library/Application Support/Notchme/bin/notch-hook" --source claude","timeout":86400}]}]
```

Install rules:

| Rule | Why |
|---|---|
| Refuse to edit invalid JSON | A merge into broken JSON can destroy the user's settings |
| Change only our own entries; keep key order and comments | The user's other hooks and settings stay as they are |
| Our entries are the ones whose command contains `notch-hook --source` | Uninstall removes only those |
| Write at the symlink target, temp file + rename | A linked config stays linked; a crash never leaves half a file |
| Skip the write if nothing changed | The Installer runs at every app start |
| Keep the command string fixed | Codex trusts a hook by the hash of its command |
| Agents that load a whole folder (Grok `~/.grok/hooks/`): write our own file | Uninstall deletes that file only |

## 14. Security

| Rule | Stops |
|---|---|
| Socket directory 0700, socket 0600 | Other users on the Mac |
| notch-hook checks socket owner uid before connect, and peer uid after | A fake socket at the same path |
| The app never runs a string from a payload as a command | Command injection through `tool_input` |
| A request is answered only by a user click on its own card | One session's events approving another session's request |

## 15. Tests

| Test | Input | Checks |
|---|---|---|
| Adapter fixtures | Recorded agent payloads (JSON files; CodeIsland's golden fixtures as a source) | Event fields; reply JSON per Decision |
| notch-hook | Fixture on stdin, fake Socket | Line sent; stdout; exit 0 when no app |
| Installer | Sample config files | Our entries added; user entries unchanged; uninstall clean; invalid JSON refused |
| Live, Claude Code | Real session | Allow, deny, always allow, question (single, multi, Other), plan, stop, kill, jump, app quit during a request |

## 16. Open items

| Item | Part |
|---|---|
| `PermissionRequest` timeout: 86400 s (default here) or 600 s | Config |
| Does Claude Code hide its own picker while the hook waits? Jump release depends on it | Jump |
| `continue:false` on `PermissionRequest`: not tested | Stop |
| Does the `Stop` payload carry the last assistant message, or must we read `transcript_path`? | Adapter |
| notch-hook start time per event (runs on every tool call): target under 30 ms | notch-hook |
