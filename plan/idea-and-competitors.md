# Idea and competitors

## The problem

The user runs many coding agents at the same time. To check on them, the user must leave the browser, go to the terminal (cmux), read everything, decide, then go back. Each switch breaks context.

Two kinds of work:
- **Deep work** (many decisions, long discussion with one agent): the user wants the full terminal. The notch does not replace it.
- **Workers** (5–10 agents doing parts of a task the user does not need to follow closely): the user needs **visibility** and quick **decisions**, without a context switch.

The idea: a control panel built around the MacBook notch, with animations, for all agents on the laptop.

## Verdict

- The problem is real.
- "Agents in the notch" with status + approve/deny is **already a crowded space**. Those features are expected now, not a difference.
- A launch with only those features would be product #8 or more. The product needs one clear difference (see Positioning).

## Competitor landscape (checked 2026-12-10)

### Product Hunt

| Product | What it does | Notes |
|---|---|---|
| AgentPeek (agentpeek.app) | "Your coding agents, in the Mac notch" | 2 launches (May, Jun 2026), ~160 pts, freemium, bootstrapped |
| CrewTower (crewtower.app) | "Control your agents from the notch"; also a Claude Code mod to talk to Claude from the notch | Paid; launches Aug + Oct 2026 |
| Pushary (pushary.com) | Approve AI requests from the lock screen; "Every agent accessible via your Mac's notch"; team plan | ~320 pts; iOS + Android; has an MCP server |
| NotchOne (notchone.app) | "Claude Code and Codex, living in your notch" | Launched 2026-12-04, 73 pts |
| Redlight Greenlight | Accept or reject Claude Code permissions from anywhere on the Mac | Jan 2026, 124 pts |
| Agent Bar | Run Claude Code from the menu bar | Paid (Gumroad), Feb 2026 |
| Harness by Autonomous | "Every coding agent, every machine, one command center" | Open source, mobile apps, seed-funded, Oct 2026 |
| Gnista | "Run more coding agents, watch none of them" | Freemium, Nov 2026 |

### Open source (GitHub)

| Repo | What it does | License | Stars |
|---|---|---|---|
| wxtsky/CodeIsland | 30+ agents, status, approvals, replies, iPhone + Apple Watch | MIT | ~2.6k |
| Octane0411/open-vibe-island | 16 agents, monitor, approve, jump back | GPL-3.0 | ~2.1k |
| Tiwari1999/Agent-Island | Claude Code, Codex, Cursor, Gemini CLI, OpenCode; fully local | MIT | ~1 |
| nevinchanyi/clisland | Claude Code, Codex, Gemini CLI status + approvals | MIT | 0 |
| JNLW-code/cove | Claude Code sessions, Allow/Deny, launchpad (macOS 26) | — | 0 |
| thecharydev/catnotch | Claude Code, Codex, Antigravity + music, calendar | — | ~2 |
| adxd-og/usage-checker | AI usage limits, agents, pixel pet in the notch | — | ~23 |
| 0x-Crisbanks/Caspr | Claude Code, Cursor, Codex, approvals, music | not open source (README + images only) | ~3 |
| MioMioOS/MioIsland | Claude Code + Codex | — | — |

Also seen: Gauge (AI usage beside the notch), productive-island, cookinn.notch (Homebrew tap).

## Positioning

- Positioning in the first discussion: **summary + reply box** ("never open the terminal to find out why it stopped"). This was **dropped** when the user decided: no prompting from the notch.
- Current positioning: **"Manage a fleet of workers, not a list of chats."** Progress, results and attention rules that scale to 10 agents. Most competitors focus on one session at a time with approvals.
- Landing page message: "I run 8 agents and only look when they need me."
- Option considered: full local + open source, for developer trust. Several free MIT apps exist, so a paid closed app has a weak position.
- If CodeIsland already does what we want, think about contributing to it instead of a competing launch.

## Not verified

- Competitor features come from taglines and READMEs. No competitor was installed or tested. Test the top 2–3 for 10 minutes before you fix the positioning.
