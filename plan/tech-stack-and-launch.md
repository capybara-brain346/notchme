# Tech stack and launch

## Stack

| Layer | Choice | Why |
|---|---|---|
| App | **Swift + SwiftUI, AppKit `NSPanel`** | A notch overlay needs a borderless panel above the menu bar, and `NSScreen.safeAreaInsets` / `auxiliaryTopLeftArea` to find the notch. Electron and Tauri fight this. SwiftUI gives spring animations for free. |
| No-notch Macs | Top-center pill | Same panel, fixed size |
| Agent link | Hooks → small helper (or HTTP hook) → Unix socket → app | The only supported way to block and decide. See [agent-bridge-research.md](agent-bridge-research.md) |
| Updates | Sparkle | Standard for apps outside the App Store |
| Distribution | DMG, Developer ID signed + notarized, on GitHub Releases | The app is **not sandboxed**: it writes agent config files (`~/.claude/settings.json` etc.) and opens a socket. This rules out the App Store. |
| Landing page | One static page (Astro or plain HTML) on Vercel, on the bought domain | Hours of work. Do not over-build |

### Data flow

```
 Claude Code session(s)                        Notch app (Swift)
 ┌────────────────────┐   hook event (JSON)    ┌──────────────────────────┐
 │ PermissionRequest ─┼──► notch-hook CLI ────►│ Unix socket listener     │
 │ Notification      ─┼──►  (small binary,     │   │                      │
 │ Stop              ─┼──►   blocks on socket) │   ▼                      │
 │ SessionStart/End  ─┼──►                     │ Session store (memory)   │
 └────────▲───────────┘                        │   │                      │
          │   decision JSON (stdout)           │   ▼                      │
          └────────────── notch-hook ◄─────────┤ NSPanel UI              │
                                               └──────────────────────────┘
```

## Hook installer

- Merge the app's hooks into each agent's config. **Back up the file first.** Rules: see "Hook install rules" in [agent-bridge-research.md](agent-bridge-research.md).
- Set a long `timeout` on blocking hooks (`PermissionRequest`). A slow click must not make the agent fall back to its own prompt.

## Launch timeline (goal: product on Monday)

| Day | Deliverable |
|---|---|
| Thu 2026-12-10 | **Enroll in the Apple Developer Program now** ($99; approval can take 24–48 h). Panel, socket, hook helper, hook installer |
| Fri 2026-12-11 | Approve/deny, fleet view, choice questions, stop. Sign, notarize, DMG. Landing page with a 20-second screen recording |
| Weekend | The difference (fleet progress, results, attention rules), Sparkle, test on a Mac without a notch |
| Mon 2026-12-14 | Launch |

v1 agent coverage: start with **Claude Code** (most complete hooks, most users). Then Codex and Cursor/Grok. Leave out: phone approvals, teams, settings screens.

## Speed options

- **wxtsky/CodeIsland** (MIT): fork for the adapter layer (30+ agents). Keep the license notice.
- **Tiwari1999/Agent-Island** (MIT): read its notch-panel and hook installer code.
- **Do not copy** open-vibe-island code: GPL-3.0 makes the app GPL too. Reading it for ideas is fine.

## Risks

- **Developer ID approval time**: without it, users see "app is damaged / can't be opened" on download.
- **Hook timeouts**: too short, and the agent shows its own prompt and the notch decision is lost.
- **Agent config formats change every few weeks**: keep adapters small.
- **Codex hook trust**: new hooks are ignored until the user approves them with `/hooks`; the approval is tied to the hook's hash. Keep the hook command fixed.
