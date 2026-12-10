# Product scope

Date: 2026-12-10. Status: agreed scope for v1.

## Why this scope

The user's own words, in short:
- Deep conversations, many decisions, deep work: the user wants the full terminal and a lot of back-and-forth with one agent.
- 5–10 agents doing parts of a task the user does not need to be involved in: they are **workers**, and the user needs good visibility into them.
- **No prompting from the notch.** It would be too big to build and strange to use. If the user wants to send an instruction, they go to the terminal.
- Approve / deny commands and stop agents must be in scope. Choice questions (single and multi-select) must be in scope, for as many agents as possible.

The research supports this: most agents accept an outside instruction only when they stop (`Stop` hook), so a reply box would be fragile and different per agent.

## Principle

The notch is a **control panel for workers**, not a chat client.
Shallow work (glance, decide, stop) happens in the notch. Deep work (prompting, discussion) happens in the terminal. **Jump to terminal** connects the two.

```
 depth of work ──────────────────────────────────────────────►
 ┌─────────────── NOTCH ───────────────┐   ┌──── TERMINAL ────┐
 │ glance  →  decide  →  stop  →  jump ┼──►│ prompt, discuss, │
 │ (state)   (allow/deny)              │   │ deep work        │
 └─────────────────────────────────────┘   └──────────────────┘
```

Positioning: **"Manage a fleet of workers, not a list of chats."** Lead with: "I run 8 agents and only look when they need me."

## In scope (v1)

1. **Fleet view**: one card per worker.
2. **Approve / deny / always allow** commands and tool calls. The card shows the full command and its working directory.
3. **Answer choice questions** from agents: single-select and multi-select, up to 4 questions per card, plus plan approval. This is a decision, not prompting. See "Choice questions".
4. **Stop an agent**: soft stop and hard kill (see below).
5. **Jump to terminal**.

## Out of scope

- Reply box or any instruction input.
- Deny with a reason text (it is a small prompt).
- Starting new agents from the notch.

## Worker card

| Question | Shown as | Data source |
|---|---|---|
| Does it need me? | state: needs you / working / done / failed / stopped | `PermissionRequest`, `Notification`, `Stop`, `SessionEnd` |
| What is it doing now? | one line: "Editing `auth.ts`", "Running `npm test`" | `PreToolUse` tool name + input |
| How far along is it? | "3 / 7 tasks" | Claude `TodoWrite` input, Codex `update_plan` (unverified) |
| What did it do? | 1–2 line result + files changed | last assistant message from `transcript_path`, `PostToolUse` edits |

## Worker states

```
            SessionStart
                 │
                 ▼
  ┌────────► WORKING ──── PermissionRequest / question ───► NEEDS YOU
  │              │                                              │
  │              ├──── Stop event ──► DONE (pulse once)         │
  │              ├──── error ───────► FAILED                    │
  │              └──── user stop ───► STOPPED                   │
  └──────────── user allows / denies in notch ◄─────────────────┘
```

## Attention rules

| Event | Notch behavior |
|---|---|
| Needs you | Expand. Queue requests; handle them one by one |
| Done | One short pulse + count badge. Do not expand |
| Failed | Red dot. Do not expand |
| Working | Collapsed, one dot per agent. No motion |

## Approve / deny

- Only commands the agent asks permission for come to the notch (`PermissionRequest`). Commands the agent's own rules already allow do not. Do not gate every `PreToolUse`: that would make the user approve everything.
- **Always allow**: Claude Code takes `updatedPermissions`. Do not send it to Codex (Codex fails closed).
- Hook timeout: long (minutes). If the hook fails or times out, it exits 0 with no output, and the agent shows its own prompt.

## Choice questions

One shared model in the app. Each agent adapter maps its question format to it, and maps the answer back.

```swift
struct Question { id: String; text: String; header: String?
                  options: [Option]; multiSelect: Bool; allowsOther: Bool }
struct Option   { label: String; description: String? }
// one card = 1-4 questions; answer = [questionID: [label]] (+ optional free text for "Other")
```

```
 agent question ──► adapter ──► Question model ──► notch card (radio / checkbox)
                                                         │ user picks
 agent ◄── agent-specific answer JSON ◄── adapter ◄──────┘
```

### Support per agent

Only 2 agents let a hook answer a question today. For the others, the card shows the question and options, with **Answer in terminal** (jump), and no answer buttons.

| Agent | Question tool | Multi-select | Answer from notch | Answer format | Confidence |
|---|---|---|---|---|---|
| Claude Code | `AskUserQuestion`, `ExitPlanMode` | yes | **yes** (hook) | see below | high |
| OpenCode | `question` | yes (`multiple`) | **yes** (plugin + `POST /question/{id}/reply`) | `{"answers":[["label"]]}`, one array per question | medium |
| Codex CLI | `request_user_input` | yes | no for terminal sessions; only through app-server, which the app does not own | — | medium |
| Gemini / Antigravity | `ask_user`, `ask_question` | yes | no. Workaround: deny with the answer in the reason. Do not use: the agent records a failed tool call | — | medium |
| Copilot CLI | `ask_user` | unverified | no | — | low |
| Cursor / Grok Build | none found | — | no | — | low |
| Droid, Amp, Kiro | unverified | — | unverified | — | low |

### Other agents' question formats (for later adapters)

- **Codex** `request_user_input` (app-server only): questions have `id`, `question`, `options`, `isOther`, `isSecret`, `multiSelect`. Reply: `{"answers":{"<questionId>":{"answers":["label"]}}}` (CodeIsland). `PreToolUse` fires for it; whether `updatedInput` can carry answers is unverified.
- **Gemini** `ask_user`: `questions[1-4]` with `question`, `header`, `type` (choice / text / yesno), `options`, `multiSelect`. Output keyed by position: `{"answers":{"0":"Option A"}}`.
- **Antigravity** `ask_question`: options are plain strings, `is_multi_select`. catnotch returns `{"decision":"deny","reason":"User answered in CatNotch:\n<q>: <a>"}` (workaround, not used).
- **OpenCode** `question`: header, prompt, choices, `multiple`; free text always available. The plugin sees `question.asked` (`id`, `sessionID`, `questions`).
- **Copilot** `ask_user`: hooks have no field for answers.

### Claude Code answer

Return `allow` and `updatedInput` together. `allow` alone does not answer the question.

- `answers` is keyed by the question text. The value is the chosen label.
- **Multi-select: join the labels with ", "** (documented). Do not send an array.
- "Other": put the free text as the value.
- **Echo the original `questions` array** in `updatedInput`. Claude Code crashes if it is missing (found by CodeIsland).

```json
{"hookSpecificOutput":{"hookEventName":"PermissionRequest",
  "decision":{"behavior":"allow","updatedInput":{
    "questions":[ ...original... ],
    "answers":{"Which DB?":"Postgres","Which checks?":"Lint, Tests"}}}}}
```

- Register the hook on `PermissionRequest` only, not also on `PreToolUse`. Both events fire for `AskUserQuestion`, so two hooks would show the card twice.
- Other fields seen: `response` (a free reply, no per-question answer, SDK docs); `annotations` (open-vibe-island). Not needed for v1.
- The apps disagree on multi-select: catnotch uses `"X, Y"` (with a test); Agent-Island sends an array. Follow the docs (comma string) and test.
- **Plan approval (`ExitPlanMode`)**: `PermissionRequest`, `allow`, with the original input echoed as `updatedInput`. Deny keeps the agent in plan mode.
- While the hook waits, the terminal picker does not show. On timeout the hook's output is dropped and the terminal picker shows. Set the timeout to a few minutes, and close the card when it times out.

## Stop an agent

Two actions, because no agent has an official "interrupt from outside" API.

| Action | Mechanism | Effect | When it takes effect |
|---|---|---|---|
| **Stop** (soft) | The app marks the session. The next hook event from that session returns `{"continue": false, "stopReason": "Stopped from notch"}` (Claude Code). For agents without `continue`, deny the next tool call. | Turn ends. Session stays open in the terminal. | At the next tool call or permission request |
| **Kill** (hard) | `SIGTERM` to the agent pid, then `SIGKILL` after a few seconds | Process ends. Claude Code can resume with `claude --resume` | Immediately |

```
User          Notch app             hook helper           Agent
 │  Stop          │                      │                   │
 ├───────────────►│ mark session         │                   │
 │                │                      │◄── PreToolUse ────┤
 │                │◄── event ────────────┤                   │
 │                ├── continue:false ───►│                   │
 │                │                      ├── stdout JSON ───►│ turn ends
 │                │◄── Stop event ───────┼───────────────────┤
 │  state=STOPPED │                      │                   │
```

Rules:
- Show **Kill** only after a soft stop does not work in ~10 s, or when the agent runs one long command (a soft stop waits for the command to end).
- Confirm before a kill.
- **Check the pid before you send a signal.** The pid comes from the hook (`$PPID` and the parent chain). Before the kill, check that the process start time and executable still match what was recorded, so a reused pid never kills the wrong process.
- Do not send `SIGINT` to emulate Ctrl-C. TUI agents read Ctrl-C as a key in raw mode, so `SIGINT` from outside can end the whole process, or do nothing (unverified).

## Not verified

- Claude Code `AskUserQuestion` answer shapes: from docs and 4 apps' code, not tested live. The first Claude Code version that accepts `updatedInput` there is unknown.
- Codex `PreToolUse` `updatedInput` for `request_user_input`.
- Question tools in Cursor, Copilot (schema), Droid, Amp and Kiro.

- `continue: false` support in Codex, Cursor/Grok, Copilot and Droid. Claude Code documents it.
- Codex `update_plan` in hook payloads.
- Whether Claude's `Stop` payload includes the last assistant message, or it must be read from `transcript_path`.
- Agent behavior on external `SIGINT`.
