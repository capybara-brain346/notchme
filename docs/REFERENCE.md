# Technical reference

How Notchme behaves in detail. For installation and an overview, read the [README](../README.md).

## Panel

- **Collapsed:** a small strip below the notch; the menu bar stays clear. It has one icon per agent (at most three, those with the latest activity) and the session counts per state. The counts include all sessions. At most the two most urgent states show (needs you, failed, working, done, stopped); the second one only if both counts are 9 or less. With no session only the notch shows.
- **Icons:** amber `!` needs you, red cross failed, turning blue ring working, green check done, gray square stopped. The ring does not turn with Reduce Motion.
- **Expanded** (hover or click): a body below the menu bar, 640 pt wide, with one row per session, the most urgent first. Their order does not change while the Panel is open. A row shows the session title, the repository, the pending request or the current activity, the session time and the state. The session time counts from the first event that Notchme received (`45s`, `1m 5s`, `1h 5m`). It holds when a turn ends and continues from the session start at the next prompt. At its right end are the icon buttons Stop (Kill once it is offered), Jump and Clear. Menu bar items on both sides stay clickable.
- Click a row to open its card: task progress and last message, or the pending request.
- The Panel collapses 0.8 s after the pointer leaves it. When its content shrank away from the pointer (Clear, "Show less"), it waits 3 s.
- The Panel opens and closes with a short animation. There is no animation with Reduce Motion.
- A new pending request opens the Panel on its session. Click that row again to put the request aside.
- A permission card shows the whole command. When it does not fit in its box, a line below says to scroll.
- When a request arrives or goes away, the list ignores clicks for a moment, so a double click cannot press the button that moved under the pointer.
- Text uses Geist from `Resources/Fonts/` (SIL Open Font License). `swift run` has no app bundle and uses the system font.

## Supported agents

Version 1 supports **Claude Code** only. You can allow, deny and always allow a tool call, answer questions, and approve a plan from the Panel.

## Hooks

On every start the app copies `notch-hook` to `~/Library/Application Support/Notchme/bin/notch-hook` (a stable path, so moving the app breaks nothing) and writes hook entries into `~/.claude/settings.json` if `~/.claude` exists. The menu bar item shows the install status and has **Reinstall hooks** and **Uninstall hooks**. Uninstall removes only entries whose command contains `notch-hook --source`.

Claude Code calls `notch-hook`, which sends one JSON line to the Socket and prints the reply. If the app is not running, `notch-hook` prints nothing and exits 0, so Claude Code works as before.

A usage limit or an API error shows the session as failed, with the message of Claude Code. Esc shows it as stopped. This needs Claude Code 2.1.335: an older version shows a warning about the unknown hook "Interrupt".

## Jump and Kill

- **Jump** brings the terminal of the session to the front: cmux, tmux, iTerm2, Terminal.app, WezTerm, kitty (needs `KITTY_LISTEN_ON` in the app's environment), Ghostty (app only), else the app named by `__CFBundleIdentifier` or `TERM_PROGRAM`. For a session of the Claude desktop app it opens that session with a `claude://` link. A pending request of the session is released first, so Claude Code shows its own prompt. macOS asks for Automation permission for iTerm2 and Terminal.
- **Stop** blocks the next tool call of the session and refuses a pending request. It holds until the next prompt. It cannot interrupt a command that runs or a reply that Claude Code writes. **Kill** shows only if Stop had no effect after 10 s. It asks for confirmation, checks that the pid still has the recorded start time, sends SIGTERM, then SIGKILL after 3 s.

## Security

- The Socket directory is mode 0700 and the socket file 0600.
- A request is answered only by a click on its own buttons.
- The app never runs a string from an agent payload as a command. Jump passes fixed argument lists to `osascript`, `tmux`, `cmux`, `wezterm` and `kitten`, and escapes values for AppleScript.
- Kill never signals a pid whose start time differs from the one recorded.
- The build is ad-hoc signed and not notarized by Apple. `curl` does not set the quarantine flag, so Gatekeeper does not block the first launch. A copy downloaded with a browser is blocked.
- The checksum finds a damaged download. It comes from the same release, so it does not protect against a compromised GitHub account.
