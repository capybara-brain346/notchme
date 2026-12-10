# Agent bridge research

Date: 2026-12-10. Status: research done, no code yet.

## Summary

- No single interface exists for all coding agents.
- **Hooks are the de-facto standard.** Most agents copy Claude Code's hook format: the agent runs a command on an event and sends JSON on stdin.
- You do not need access to an agent to support it. An adapter needs only the agent's config file path and its payload shape. Test it with recorded payloads.
- The bridge is already built as open source. **wxtsky/CodeIsland** (MIT, ~2.6k stars) supports 30+ agents.

## Architecture used by every multi-agent app

```
 Claude Code ─┐ hooks (JSON on stdin)
 Codex ───────┤
 Gemini CLI ──┤                ┌──────────────┐  Unix socket (0600)  ┌───────────────────┐
 Cursor/Grok ─┼──────────────► │ tiny helper  ├────────────────────► │ Normalizer        │
 Copilot CLI ─┤                │ (blocks for  │◄──── decision ────── │ agent adapter →   │
 Droid ───────┘                │  a decision) │                      │ Session + Event   │
                               └──────┬───────┘                      └────────┬──────────┘
 OpenCode ── JS plugin / HTTP API ────┼──────────────────────────────────────►│
 Aider etc. ── tail transcript files ─┼──────────────────────────────────────►│
 any agent ── ps / libproc (pid, tty, cwd) ──────────────────────────────────►│
                                      │                                       ▼
              decision JSON on stdout ◄──────────────────────────── Notch UI (one store)
```

- **Adapter**: the config file to write, the events to register, and how to map the payload to the shared `Session` / `Event`.
- **Jump to terminal**: uses only pid, tty and env vars (`TERM_PROGRAM`, `TERM_SESSION_ID`, `CMUX_SURFACE_ID`, `WARP_FOCUS_URL`, tmux pane). It is the same for all agents.
  - iTerm2 / Terminal: AppleScript, match on tty.
  - tmux: `select-window` / `select-pane`.
  - cmux: its Unix socket API.
  - Warp: `warp://session/<uuid>`.
  - kitty / WezTerm: their CLIs.
  - IDEs: the app comes to the front, not the tab, unless you ship an editor extension.
- **Fallback**: scan transcripts or the process list to find sessions that started before the app.
- **Hook failure rule**: on any error, exit 0 with no output, so the agent shows its own prompt.

### Approve a permission

```
Agent              hook helper         Notch app            User
  │ PermissionRequest │                   │                  │
  ├──────────────────►│ connect + send    │                  │
  │                   ├──────────────────►│ expand notch     │
  │                   │   (blocks)        ├─────────────────►│
  │                   │                   │◄──── Allow ──────┤
  │                   │◄── {allow} ───────┤                  │
  │◄── stdout JSON ───┤                   │                  │
```

Claude Code / Codex allow output:
`{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}`.
Do not send `interrupt`, `updatedInput` or `updatedPermissions` to Codex: it fails closed on them.

## Capabilities per agent

| Agent | Observe | Approve / deny | Send instruction | Config | Confidence |
|---|---|---|---|---|---|
| Claude Code | hooks (34 events) | Yes, `PermissionRequest` | `Stop` hook returns block + reason; Channels (MCP, preview) | `~/.claude/settings.json` | high |
| Codex | hooks | Yes, `PermissionRequest` | `Stop` block; app-server only if the app starts it | `~/.codex/hooks.json` | medium |
| Gemini CLI | hooks + OTel | Deny only (`BeforeTool`) | not found | `~/.gemini/settings.json` | high |
| Cursor / Grok Build | hooks | Yes on shell + MCP; Grok observe only | `followup_message` on `stop` | `~/.cursor/hooks.json`, `~/.grok/hooks/*.json` | medium |
| Copilot CLI | hooks (also reads Claude's) | Yes, `permissionRequest` | not found | `~/.copilot/hooks/*.json` | medium |
| OpenCode | JS plugin + HTTP server | Yes, HTTP reply | Yes, `POST /session/{id}/prompt` | `~/.config/opencode/plugins/` | medium-high |
| Factory Droid | Claude-style hooks | Yes, `PreToolUse` | `Stop` block | `~/.factory/hooks.json` | medium |
| Amp, Cline, Kiro | in-process plugins / hooks | partly | plugin only | various | low |
| Aider | notify command only | No | No | CLI flags | medium |

## Limits that shape the product

1. **Instructions work only when the agent stops** (`Stop` hook block). Mid-run injection has no official path. The only fallback is terminal control (tmux `send-keys`, cmux socket).
2. **ACP (Zed's Agent Client Protocol) does not attach to running sessions.** The client must spawn the agent over stdio.
3. **OpenTelemetry** export (Claude Code, Gemini) can only observe. It cannot approve.
4. **Trust prompts**: Codex ignores new hooks until the user approves them with `/hooks`, and the approval is tied to the hook's hash. Keep the hook command fixed.
5. **Formats change every few weeks.** Keep each adapter small and tolerant of new versions.
6. **Hook timeouts**: set a long timeout on blocking hooks, or the agent falls back to its own prompt.

## Hook install rules (from existing apps)

- Back up the config. Write to a temp file, then rename it. Refuse to edit invalid JSON.
- Tag your own entries (marker or manifest), so uninstall removes only those.
- When the agent loads a whole directory (Grok `~/.grok/hooks/`), write a separate file. Uninstall then deletes only that file.
- Socket: user-only path, mode 0600. Do not use a shared `/tmp` path without owner checks.

## Reference repos

| Repo | Agents | License | Notes |
|---|---|---|---|
| wxtsky/CodeIsland | 30+, including Grok Build | **MIT** | approvals, replies, iPhone + Watch; socket `/tmp/codeisland-<uid>.sock` |
| Octane0411/open-vibe-island | 16 | **GPL-3.0** | if you copy its code, the app must be GPL too; cleanest `AgentEvent` / `JumpTarget` schema |
| Tiwari1999/Agent-Island | 5 | MIT | Python hook installer with backups |
| nevinchanyi/clisland | 3 | MIT | small `Event` / `TermInfo` schema |

## Recommendation

1. Fork **CodeIsland** (MIT, keep the license notice) for the adapter layer. Do not rebuild the bridge.
2. Spend the build time on the difference: fleet visibility for 5–10 workers (progress, results, attention rules). The reply box idea was dropped; see [product-scope.md](product-scope.md).
3. If you write your own bridge, start with Claude Code + Codex + Cursor/Grok.
4. Before you fork, try CodeIsland yourself. If it already does what you want, think about contributing to it instead.

## Tech stack

See [tech-stack-and-launch.md](tech-stack-and-launch.md).

## Not verified

- CodeIsland was not built or run.
- Antigravity hook format, Codex OTel and `notify`, Copilot session paths.
- `cursor.com/docs/hooks` redirects to `docs.grok.com`. The Cursor and Grok link is not confirmed, so test the Cursor adapter on a real install.
- Competitor features come from their taglines and READMEs only.

- Codex `notify` and OTel export. Codex says its `transcript_path` format is "not a stable interface".
- Grok hook file format: from open-vibe-island code only; xAI doc URLs gave a redirect or 404 in one check.

## Appendix A: per-agent details

### Claude Code
- Docs: https://code.claude.com/docs/en/hooks
- Hook types: `command`, `http`, `mcp_tool`, `prompt`, `agent`.
- Config: `~/.claude/settings.json`, `.claude/settings.json`, `.claude/settings.local.json`, managed policy, plugin `hooks/hooks.json`.
- 34 events, including `SessionStart`, `UserPromptSubmit`, `PreToolUse`, `PermissionRequest`, `PostToolUse`, `Notification`, `Stop`, `SubagentStop`, `SessionEnd`, `PreCompact`, `StopFailure`.
- `Notification` matchers: `permission_prompt`, `idle_prompt`, `agent_needs_input`, `agent_completed`.
- `PermissionRequest` ignores exit 2; deny through the `decision` object. `onFailure:"block"` denies on hook failure or timeout.
- Payload fields: `session_id`, `transcript_path`, `cwd`.
- Common output field `continue: false` + `stopReason` stops the agent (used for soft stop).
- Default hook timeout: 600 s for command and http hooks. On timeout the output is dropped.
- Send input into a session: Channels (research preview, MCP-based push), Remote Control (tied to claude.ai), `claude -p` / Agent SDK with resume.
- OTel: `CLAUDE_CODE_ENABLE_TELEMETRY=1`; events `claude_code.user_prompt`, `tool_result`, `api_request`; metric `code_edit_tool.decision` (https://code.claude.com/docs/en/monitoring-usage).
- Transcripts: `~/.claude/projects/`.

### Codex CLI and app
- Docs: https://learn.chatgpt.com/docs/hooks (redirect from developers.openai.com/codex/hooks).
- Events: `PreToolUse`, `PermissionRequest`, `PostToolUse`, `UserPromptSubmit`, `Stop`, `SubagentStop`, `PreCompact`, `PostCompact`, `SessionStart`, `SubagentStart`, `PreModelRequest`, `PostModelRequest`, `Interrupt`, `SessionEnd`.
- `PermissionRequest` covers Bash, `apply_patch` and MCP tools only. `decision.behavior` allow/deny.
- Config: `~/.codex/hooks.json` (`$CODEX_HOME`), `.codex/hooks.json`, `/etc/codex/hooks.json`, `[hooks]` in `config.toml`.
- Older `notify = [...]` in `config.toml` reports only turn completion.
- Default hook timeout 600 s. `PreToolUse` errors and timeouts fail open.
- `Stop` hook with `decision:"block"` starts a new turn.
- app-server (JSON-RPC over stdio, https://raw.githubusercontent.com/openai/codex/main/codex-rs/app-server/README.md): `item/commandExecution/requestApproval` (accept / decline / cancel), `thread/read`, `item/tool/requestUserInput`. Only if the app starts the server.
- Disk: `~/.codex/sessions/**/rollout-*.jsonl`, `~/.codex/state_5.sqlite`.
- Desktop app deep link: `codex://threads/<id>`.

### Gemini CLI
- Docs: https://raw.githubusercontent.com/google-gemini/gemini-cli/main/docs/hooks/index.md
- Events: `SessionStart`, `SessionEnd`, `BeforeAgent`, `AfterAgent`, `BeforeModel`, `AfterModel`, `BeforeToolSelection`, `BeforeTool`, `AfterTool`, `PreCompress`, `Notification`.
- `BeforeTool` can deny (`{"decision":"deny"}` or exit 2) or merge `tool_input`. It cannot grant. `Notification` is advisory.
- Config: `.gemini/settings.json`, `~/.gemini/settings.json`, `/etc/gemini-cli/settings.json`. Hook default timeout 60 s.
- Transcripts: `~/.gemini/tmp/<project_hash>/chats/` (`session-*.jsonl`).
- OTel: `telemetry` key, OTLP gRPC/HTTP; events `gemini_cli.tool_call`, `gen_ai.client.inference.operation.details`.
- ACP: `gemini --acp`.
- One source says Gemini CLI was replaced by Antigravity CLI on 2026-06-18 (unverified).

### Google Antigravity
- Hooks page exists at https://antigravity.google/docs (`/docs/hooks/`); format not fetched.
- From catnotch code: hooks in `~/.gemini/config/hooks.json`; `PreToolUse` returns `{"decision":"allow"|"deny"}`; sessions in `~/.gemini/antigravity/conversation_summaries.db`.
- `agy` CLI has `-p` and `-i`. Python SDK `google-antigravity` has a policy approval handler.

### Cursor / Grok Build
- `cursor.com/docs/hooks` and `cursor.com/docs/cli/overview` redirect to `docs.grok.com/build/...`. Relationship not confirmed.
- Docs: https://docs.grok.com/build/agents-window/hooks
- Events: `sessionStart`, `sessionEnd`, `preToolUse`, `postToolUse`, `beforeShellExecution`, `afterShellExecution`, `beforeMCPExecution`, `beforeReadFile`, `afterFileEdit`, `beforeSubmitPrompt`, `stop`, `afterAgentResponse`, `afterAgentThought`, `subagentStart`, `subagentStop`, `preCompact`.
- Output `permission: allow|deny|ask` (`ask` only on shell and MCP hooks), or exit 2. Grok ignores `updated_input` on `preToolUse` and does not enforce `ask`.
- Config: `~/.cursor/hooks.json`, `<project>/.cursor/hooks.json`; Grok also loads every `~/.grok/hooks/*.json` and reads Claude hook files, but does not map `Notification` or `PermissionRequest`.
- `followup_message` on `stop`. Payload has `transcript_path`.
- Cursor disk: `~/.cursor/chats`, `~/.cursor/projects/*/agent-transcripts/*.jsonl`, `~/.cursor/acp-sessions`. Grok: `~/.grok/sessions/session_search.sqlite`.
- Grok CLI: `grok -p`, `--output-format streaming-json`. ACP: `grok agent stdio`.

### GitHub Copilot CLI
- Docs: https://docs.github.com/en/copilot/reference/hooks-configuration
- Events: `sessionStart`, `sessionEnd`, `userPromptSubmitted`, `preToolUse`, `permissionRequest`, `postToolUse`, `agentStop`, `notification`, `subagentStart`, `subagentStop`, `preCompact`, `errorOccurred`.
- `permissionRequest` → `behavior` allow/deny; `preToolUse` → `permissionDecision` allow/deny/ask.
- HTTP hooks: https only, except localhost with `COPILOT_HOOK_ALLOW_LOCALHOST=1`.
- Config: `.github/hooks/*.json`, `~/.copilot/hooks/*.json`; also reads `.claude/settings.json`.
- Command hook timeouts fail open; a crash or non-zero exit on `preToolUse` denies.
- ACP: `copilot --acp --stdio`.

### OpenCode
- Plugins: in-process JS/TS in `.opencode/plugins/<name>/index.ts`, `~/.config/opencode/plugins/`, `opencode.jsonc` (https://opencode.ai/docs/build/plugins/server).
- Hooks: `permission` `evaluate` (allow / ask / deny), `tool` `execute.before` / `execute.after`, `session` `prompt`. API: `ctx.permission.reply`, `ctx.session.prompt`.
- HTTP server (https://opencode.ai/docs/server/): `POST /api/session/{id}/prompt`, `POST .../permission/{requestID}/reply` (`once` / `reject`), `POST /question/{id}/reply`. Needs `opencode serve` or the TUI's server (unverified).
- Disk: `~/.local/share/opencode/opencode.db` (SQLite).
- ACP: `opencode acp`.

### Amp
- Plugins: TypeScript on Bun, `.amp/plugins/`, `~/.config/amp/plugins/` (https://ampcode.com/docs/plugin-api).
- Events: `session.start`, `tool.call`, `tool.result`, `agent.start`, `agent.end`. `tool.call` returns `{action:'allow'}` or `{action:'reject-and-continue'}`.
- `ctx.thread.append` / `appendUserMessage` (in-process only). `amp -x --stream-json` headless (exits 1 when approval is needed). `--remote-control-terminal`.

### Cline
- `AgentPlugin` hooks: `beforeRun`, `afterRun`, `beforeModel`, `afterModel`, `beforeTool`, `afterTool`, `onEvent` (https://docs.cline.bot/sdk/plugins.md). `beforeTool` can return `skip` or `policy:{autoApprove:false}`.

### Kiro
- Hooks: `PostFileSave`, `PreToolUse`, `PostToolUse`, `Stop` in `.kiro/hooks/<id>.json` (`~/.kiro/hooks/` CLI V3 only) (https://kiro.dev/docs/hooks/). Decision format not stated. ACP: `kiro-cli acp`.

### Factory Droid
- Claude-style hooks: `PreToolUse` (allow/deny/ask, `updatedInput`), `PostToolUse`, `UserPromptSubmit`, `Notification`, `Stop`, `SubagentStop`, `PreCompact`, `SessionStart`, `SessionEnd` (https://docs.factory.com/cli/configuration/hooks-guide).
- Config: `~/.factory/hooks.json`, `~/.factory/settings.json`, `.factory/hooks.json`. Default timeout 60 s; `onFailure:"block"`.
- `Stop` block supplies the next instruction. Payload has `transcript_path`.

### Aider
- No hooks. `--notifications-command` (fire-and-forget, undocumented payload). History: `.aider.chat.history.md`, `--llm-history-file`.

### Cross-agent standards
- **ACP** (https://agentclientprotocol.com): JSON-RPC over stdio; streamable HTTP is still an RFD. Methods `session/prompt`, `session/cancel`, `session/update`, `session/request_permission`. The client spawns the agent, so it cannot attach to a running terminal session. Adapters: `claude-agent-acp`, `codex-acp`, `pi-acp`.
- **OTel GenAI semantic conventions**: moved to https://github.com/open-telemetry/semantic-conventions-genai. Observe only.
- **MCP**: Claude Code Channels only. No cross-agent observe standard.
- **Hooks**: no formal standard body. Claude Code's format is the de-facto standard; Copilot, Droid and Grok read Claude-style config.

## Appendix B: reference app internals

Cloned to the scratchpad on 2026-12-10 (not built or run).

### Transport per app

| App | Transport |
|---|---|
| Agent-Island | Hook script appends JSON lines to `/tmp/agentisland-events.jsonl`; app tails it. Several hardening fixes (owner check, mode 0600) |
| clisland | Unix socket `~/.clisland/clisland.sock` |
| cove | Unix socket `~/Library/Application Support/Cove/cove.sock` |
| usage-checker | Unix socket `~/Library/Application Support/UsageTracker/agent.sock` |
| catnotch | HTTP `127.0.0.1:<port>/desknotch/{permission,question,event,codex,antigravity}` + bearer token; Claude hooks of `"type":"http"` (no helper binary) |
| open-vibe-island | Unix socket `~/Library/Application Support/OpenIsland/bridge.sock` |
| CodeIsland | Unix socket `/tmp/codeisland-<uid>.sock` |

### Capture techniques
- Hooks for every agent that has them (events listed in Appendix A).
- File scans: Claude `~/.claude/projects`, Codex rollout JSONL + `state_5.sqlite`, Gemini chats, Cursor transcripts, OpenCode SQLite, Antigravity summaries DB, Grok sessions SQLite.
- Process scan: `proc_pidinfo` + `sysctl` + `p_comm` with argv[0] fallback (versioned installs report the version as the name), or `ps -Ao pid=,ppid=,tty=,command=` + `lsof` for cwd.
- Desktop apps with no tty (Codex.app, Claude Desktop): `NSWorkspace` running state.
- Not used by any app: OTel receiver, accessibility scraping.

### Normalized schemas

clisland (`CLIslandCore/Event.swift`):
```swift
struct Event { agent:String; kind:EventKind; session:String; cwd:String?
  term:TermInfo?; data:JSON; wantsReply:Bool; time:Date }
// kinds: session_start/end, turn_start, activity, tasks, turn_done, attention, permission, usage, error
struct TermInfo { tty, program, bundleId, sessionId, tmuxPane: String?; agentPid: Int32? }
```

open-vibe-island (`AgentEvent.swift`, `AgentSession.swift`):
```swift
enum AgentEvent { sessionStarted, activityUpdated, permissionRequested, questionAsked,
  sessionCompleted, jumpTargetUpdated, sessionHeartbeat, actionableStateResolved }
enum SessionPhase { running, waitingForApproval, waitingForAnswer, completed }
struct JumpTarget { terminalApp, workspaceName, paneTitle, workingDirectory,
  terminalSessionID, terminalTTY, tmuxTarget, tmuxSocketPath, warpPaneUUID, codexThreadID }
```

usage-checker: `AgentEvent` + `AgentHostInfo` (pid, bundleID, tty, cmux ids, tmux socket, pane, binary); states `needsYou / working / done / idle`.

### Approval timeouts in the apps
Agent-Island 20 s (5 min once the user touches the card); usage-checker 140 s; cove 60 s; catnotch 65 s; open-vibe-island 1 h (Codex), 24 h (Claude).

### Install details
- Agent-Island: Python installer, backups, matches its own entries by script name.
- clisland: keeps a marker; saves and restores the original Codex `notify` and `statusLine`.
- open-vibe-island: manifest file next to the config; separate file for Grok.
- catnotch: Codex entry points at a fixed script so the hook hash does not change when the port changes.
- Gemini folder trust can also disable hooks (from Agent-Island, unverified).

### Jump to terminal details
- The hook records `$PPID` / agent pid; the app walks up the parent chain.
- kitty needs `allow_remote_control socket-only` in `kitty.conf`.
- Ghostty: AppleScript, only builds that expose a tty.
- Zellij and Rex: their CLIs.
- Agent-Island ships an editor extension for tab-level focus in VS Code / Cursor / Windsurf.

### Reliability
- Reliable: blocking hooks on Claude Code and Codex; hook-based lifecycle; tmux and cmux focus; iTerm2 / Terminal focus by tty.
- Fragile: other vendors' SQLite / JSONL (undocumented, changes; Codex renamed its hooks feature key); process-name matching; trust prompts that disable hooks silently; observe-only hooks (Gemini, Cursor, Grok); tab focus in Ghostty, Warp, IDEs; fixed `/tmp` paths.
