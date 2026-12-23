# Notchme

A macOS notch control panel for coding agents. Notchme sits in the notch (a pill at the top center on Macs without one) and shows every running agent session. When an agent asks for a permission, asks a question or proposes a plan, the Panel expands and you answer from the notch. You can also Stop, Kill and Jump to the terminal of any session.

Nothing is stored on disk: sessions live in memory only.

## Supported agents

"Approve / answer" says whether the Panel can answer a request for that agent. Only Claude Code is planned to be verified live; every other row is inferred from the reference research and is **unverified**.

| Agent | Source | Approve / answer |
|---|---|---|
| Claude Code | `claude` | approve, answer, plan (verify live) |
| Codex | `codex` | approve (unverified) |
| Gemini CLI | `gemini` | approve (unverified) |
| Cursor | `cursor` | observe only |
| Grok Build | `grok` | observe only |
| Copilot CLI | `copilot` | observe only (permission card is display-only) |
| Factory Droid | `droid` | approve (unverified) |
| Qwen Code | `qwen` | approve (unverified) |
| Qoder | `qoder` | approve (unverified) |
| CodeBuddy | `codebuddy` | approve (unverified) |
| Kimi Code | `kimi` | observe only (display-only card) |
| Kiro | `kiro` | approve (unverified) |
| Antigravity | `antigravity` | observe only |
| Cline | `cline` | observe only |
| OpenCode | `opencode` | approve, answer (unverified) |

The list lives in `Config.agents`. When an agent cannot take an answer, its card shows "Answer in terminal" and a Jump button.

## Build, run, test

```
swift build                 # debug build
swift test                  # unit tests (swift-testing, no Xcode needed)
scripts/build-app.sh        # release build, assemble dist/Notchme.app, ad-hoc codesign
open dist/Notchme.app       # run; quit with the menu bar item or: pkill -x Notchme
```

Needs the Swift toolchain (Command Line Tools). No Xcode. SwiftUI `@State` is a macro that needs Xcode, so the views use the `LocalState` alias (`Sources/Notchme/LocalState.swift`).

## Hooks

On every start the app copies `notch-hook` to `~/Library/Application Support/Notchme/bin/notch-hook` (a stable path, so moving the app breaks nothing) and writes hook entries into the config of each agent found on the Mac. The menu bar item shows the install status per agent and has **Reinstall hooks** and **Uninstall hooks**. Uninstall removes only entries whose command contains `notch-hook --source`.

An agent calls `notch-hook`, which sends one JSON line to the Socket and prints the reply. If the app is not running, `notch-hook` prints nothing and exits 0, so the agent works as before.

## Jump and Kill

- **Jump** brings the terminal of the session to the front: cmux, tmux, iTerm2, Terminal.app, WezTerm, kitty (needs `KITTY_LISTEN_ON` in the app's environment), Ghostty (app only), else the app named by `__CFBundleIdentifier` or `TERM_PROGRAM`. A pending request of the session is released first, so the agent shows its own prompt. macOS asks for Automation permission for iTerm2 and Terminal.
- **Stop** makes the next event of the session answer `continue:false`. **Kill** shows only if Stop had no effect after 10 s. It asks for confirmation, checks that the pid still has the recorded start time, sends SIGTERM, then SIGKILL after 3 s.

## Security

- The Socket directory is mode 0700 and the socket file 0600.
- A request is answered only by a click on its own card.
- The app never runs a string from an agent payload as a command. Jump passes fixed argument lists to `osascript`, `tmux`, `cmux`, `wezterm` and `kitten`, and escapes values for AppleScript.
- Kill never signals a pid whose start time differs from the one recorded.
- The build is ad-hoc signed: Gatekeeper may ask you to allow it on first launch.

## Layout

| Path | Purpose |
|---|---|
| `Sources/NotchmeCore/` | Shared event model, Adapters, Config, Store, Installer |
| `Sources/notch-hook/` | The small program agents call |
| `Sources/Notchme/` | The app: Socket, Panel, cards, Jump, Kill, menu bar item |
| `Tests/NotchmeCoreTests/` | Unit tests |
| `Resources/Info.plist` | App bundle plist (LSUIElement, Apple Events text) |
| `scripts/build-app.sh` | Builds `dist/Notchme.app` |
| `web/` | Landing page (Next.js), see `web/README.md` |
| `plan/` | Product scope and technical spec |
