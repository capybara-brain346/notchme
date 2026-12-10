# Plan

Planning docs for the macOS notch control panel for coding agents. Date: 2026-12-10.

| Doc | Content |
|---|---|
| [idea-and-competitors.md](idea-and-competitors.md) | The problem, the verdict on the idea, the competitor landscape, positioning |
| [product-scope.md](product-scope.md) | Agreed v1 scope: fleet view, approve/deny, choice questions, stop, jump |
| [agent-bridge-research.md](agent-bridge-research.md) | How to get events from all agents: hooks, per-agent details, reference app internals |
| [technical-spec.md](technical-spec.md) | Technical spec: parts, data flow, notch-hook, Socket, Adapter, Store, Panel, Installer, Config |
| [tech-stack-and-launch.md](tech-stack-and-launch.md) | Tech stack, distribution, launch timeline, risks |

## Decisions so far

1. The notch is a **control panel for workers**, not a chat client. No prompting from the notch.
2. In scope: fleet view, approve / deny / always allow, choice questions (single + multi-select), stop (soft + kill), jump to terminal.
3. Agent events come from **hooks** (de-facto standard), not ACP, OTel or screen scraping.
4. Do not rebuild the bridge from zero. Fork or study **wxtsky/CodeIsland** (MIT). Do not copy open-vibe-island code (GPL-3.0).
5. Native **Swift + SwiftUI + AppKit NSPanel**. Distribute a signed, notarized DMG outside the App Store.
6. Positioning: **"Manage a fleet of workers, not a list of chats."**

## Open questions

- Fork CodeIsland, contribute to it, or write our own bridge? Try CodeIsland first.
- Live tests still needed: Claude `AskUserQuestion` answer format, `continue: false` on agents other than Claude Code, the Cursor / Grok link.
