<div align="center">
<img src="web/src/app/icon.svg" alt="Notchme logo" width="64" height="64">
<h1>Notchme</h1>
<p><strong>Answer your coding agents from the notch of your Mac.</strong></p>
<p>
<a href="https://github.com/capybara-brain346/notchme/releases"><img alt="Latest release" src="https://img.shields.io/github/v/release/capybara-brain346/notchme?include_prereleases"></a>
<a href="#install"><img alt="macOS 14 or later" src="https://img.shields.io/badge/macOS-14%2B-0a66ff"></a>
<a href="Package.swift"><img alt="Native Swift" src="https://img.shields.io/badge/Swift-native-f05138"></a>
<a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/github/license/capybara-brain346/notchme"></a>
<a href="https://github.com/capybara-brain346/notchme/stargazers"><img alt="GitHub stars" src="https://img.shields.io/github/stars/capybara-brain346/notchme"></a>
</p>
<p>A notch control panel for Claude Code, Codex, Gemini CLI, Antigravity CLI, OpenCode and Pi. See every running session, approve permissions and plans, and answer questions without the terminal.</p>
<p><a href="https://notchme.xyz">notchme.xyz</a> has a live demo of the notch that you can try in your browser.</p>
<p><a href="https://notchme.xyz">Website</a> · <a href="#install">Install</a> · <a href="#themes">Themes</a> · <a href="https://notchme.xyz/privacy">Privacy policy</a> · <a href="LICENSE">MIT license</a></p>
</div>

## What is Notchme?

Notchme is a free, open source (MIT) macOS app that shows the sessions of your coding agents in the notch. When an agent asks for a permission, asks a question or proposes a plan, the panel opens. You answer there, or in the terminal if the agent takes answers only there. On a Mac without a notch, it sits at the top center of the screen.

| You want to | Use |
| --- | --- |
| See which session needs you | The icons and counts in the notch |
| Approve or refuse a command or a file change | Allow, Deny (with a reason if you want) or Always allow |
| Answer a question from an agent | Pick one option or several, or type your own answer |
| Review a plan | Approve or Keep planning |
| See what a session did | Its open card: model, branch, files, lines, commands, tasks, subagents and activity |
| See your limits and tokens | The usage lines below the sessions |
| End a session that runs too long | Stop, then Kill if Stop has no effect |

<img src="docs/readme/overview.png" alt="Six sample sessions below a Mac menu bar. The notch shows the count of sessions that need you, work, are done, failed or stopped" width="100%">

## Install

Notchme needs macOS 14 or later and Apple Silicon. Install it with one command:

```sh
curl -fsSL https://notchme.xyz/install.sh | sh
```

The command downloads the latest release, checks its SHA-256, puts `Notchme.app` in `/Applications` and opens it. If you cannot write to `/Applications`, it uses `~/Applications`. Run it again to update.

To install a beta, give its tag:

```sh
curl -fsSL https://notchme.xyz/install.sh | sh -s v0.1.0-beta.1
```

On each start, Notchme adds its hooks to the agents that it finds on your Mac, and the theme skill to Claude Code. While it runs, it checks them each minute. It adds the hooks of a new agent, and puts back a hook that another program removed. **Uninstall hooks** stops this. Start a new session, and it shows in the notch.

Claude Code gives its limits only to a status line. Notchme puts `notch-hook` in front of yours in `~/.claude/settings.json`: it reads the limits, then runs your command, so your status line looks the same. Your original is saved in `~/Library/Application Support/Notchme/statusline.json`, and **Uninstall hooks** puts it back.

### What the install puts on your Mac

At the end, the install command lists what it finds on your disk.

| Path | What it is |
| --- | --- |
| `/Applications/Notchme.app` (or `~/Applications`) | The app |
| `~/Library/Application Support/Notchme/` | `notch-hook`, its socket `notch.sock` and `statusline.json` (your own Claude Code status line) |
| `~/.claude/settings.json` | Claude Code hooks and status line |
| `~/.claude/skills/notchme-theme/SKILL.md` | Claude Code skill for [themes](#themes) |
| `~/.codex/hooks.json` | Codex hooks |
| `~/.gemini/settings.json` | Gemini CLI hooks |
| `~/.gemini/config/hooks.json` | Antigravity CLI hooks |
| `~/.pi/agent/extensions/notchme/index.ts` | Pi extension |
| `~/Library/Preferences/dev.notchme.app.plist` | Your choices: the edge of the panel and Pi approvals |
| `~/.config/notchme/` | `theme.json` and `theme-status.txt`, if you make a theme |
| `<file>.notchme-backup` | A copy of a settings file from before the first change |

Notchme writes agent files only for the agents on your Mac, and no file for OpenCode. It removes the plugin file that an old version wrote for OpenCode. There is no login item, no background service and no `sudo`.

## Themes

Tell your Claude to restyle your Notchme. Start a new Claude Code session and ask, for example:

- `make my Notchme look like Gruvbox`
- `make the Notchme panel wider and the text larger`
- `use Menlo as the Notchme code font and make the corners square`

Claude Code uses the skill `~/.claude/skills/notchme-theme/SKILL.md`. The skill lists every key.

The theme is the file `~/.config/notchme/theme.json`. It holds only the values that you change:

```json
{
  "backgroundColor": "#282828",
  "cardColor": "#32302F",
  "textColor": "#EBDBB2",
  "blueColor": "#83A598",
  "monoFont": "Menlo",
  "expandedCornerRadius": 10
}
```

- Notchme reads the file each second and redraws at once.
- Colors are `"#RRGGBB"`. Fonts (`font`, `monoFont`) are names of installed text font families. Sizes are numbers, each in a range.
- Text and state colors must have enough contrast, so that you can read a command before you allow it.
- A theme changes style only, not layout.
- The black cover over the notch stays black.
- One unknown key or bad value rejects the whole file, and the last good theme stays. `~/.config/notchme/theme-status.txt` shows `OK` or one error per line.
- To go back to the default look, delete `theme.json`.

With an agent other than Claude Code, use this prompt:

> Restyle my Notchme to look like Gruvbox. Edit `~/.config/notchme/theme.json`, a flat JSON object that holds only the values to change. Read the keys in `~/.claude/skills/notchme-theme/SKILL.md`, or in `Sources/NotchmeCore/Config.swift` of https://github.com/capybara-brain346/notchme if that file is not there. Then check that `~/.config/notchme/theme-status.txt` says `OK`.

## Agents

| | Claude Code | Codex | Gemini CLI | Antigravity CLI | OpenCode 2.x | Pi |
| --- | --- | --- | --- | --- | --- | --- |
| Session states, last message | Yes | Yes | Yes | Yes, but no last message | Yes | Yes |
| Allow and Deny | Yes | Yes | In the terminal | In the terminal | Yes | Yes, if you turn it on |
| Always allow | Yes | No | In the terminal | In the terminal | Yes | Until Pi quits |
| Answer questions | Yes | Yes | In the terminal | In the terminal | Yes | In the terminal |
| Approve plans | Yes | In the terminal | In the terminal | In the terminal | No plan request | No plan request |
| Task progress | Yes | Yes | Yes | No | Yes, if its todo tool is on | No |
| Limits (5 hours, 7 days) | Yes, in terminal sessions | Yes | No | No | No | No |
| Tokens | Yes | Yes | No | No | Yes | Yes |
| Stop | At the next event | Refuses the next tools | At the next tool | At the next tool or model call | At once | At once |
| Kill | Yes | Not with the shared Codex service | Yes | Not with the shared Antigravity server | No: one service runs all sessions | Yes |
| Notchme writes to | `~/.claude/settings.json`, `~/.claude/skills/notchme-theme/` | `~/.codex/hooks.json` | `~/.gemini/settings.json` | `~/.gemini/config/hooks.json` | Nothing: it uses the local service | `~/.pi/agent/extensions/notchme/` |

"In the terminal" means that the agent takes the answer only there. The panel then shows what the agent waits for.

- **Codex** runs new hooks only after you trust them. Start Codex and trust the Notchme hooks in the prompt, or run `/hooks`. The menu bar item and the panel show a reminder until you do. After an update that changes the hooks, you must trust them again. While a permission request or a question waits in the panel, Codex shows no prompt in its terminal. **Clear** moves the prompt there. When Codex reviews approvals automatically, Notchme does not hold them, except for MCP tools. Codex does not tell Notchme about its plan prompt.
- **Gemini CLI** runs hooks only in folders that you trust. It sends no event when you press Esc, so the session stays "Working" until your next prompt.
- **Antigravity CLI** sends no event for a permission prompt, so the panel cannot show that one waits: the session stays "Working". A session shows after its first prompt. Sessions on the shared server (`agy --server`) have no Kill.
- **OpenCode**: Notchme talks to the local OpenCode service. Sessions of `opencode serve` and `opencode --standalone` do not show.
- **Pi** has no permission prompts. To get them, choose **Pi approvals** in the menu bar item: dangerous commands, all commands and file changes, or all tools. The default is off. Until you make a choice, the panel shows a reminder. While Notchme is not running, Pi runs these tools without a question.

## Answer from the notch

Hover over the notch or click it to open the panel. A new request opens the panel on its session.

To move the panel, drag the three dots at its bottom to the top, left or right edge of the screen. You can also drag the notch or the strip. You can release anywhere: the panel goes to the nearest of the three edges. At a side edge, the strip is vertical and stays visible while the panel is open.

<p>
<img src="docs/readme/permissions.png" alt="A permission request that shows the command pnpm test, with the buttons Deny, Always allow and Allow" width="57%">
<img src="docs/readme/questions.png" alt="A question with several options, two of them selected, and a Submit button" width="40%">
</p>
<p>
<img src="docs/readme/plans.png" alt="A plan with three steps and the buttons Keep planning and Approve" width="40%">
<img src="docs/readme/control.png" alt="A working session with its task progress and the button Stop" width="57%">
</p>

The images show sample sessions from the demo on [notchme.xyz](https://notchme.xyz).

A request to change a file shows the removed and added text, if the agent sends it (OpenCode does not). Characters that are invisible or change the text direction show as codes, such as `\u{202E}`.

While a permission request is open in the panel, these shortcuts work in every app. They are off while VoiceOver is on, because VoiceOver uses the same keys.

| Shortcut | Answer |
| --- | --- |
| `⌃⌥A` | Allow |
| `⌃⌥D` | Deny |
| `⌃⌥L` | Always allow |

| Icon | State |
| --- | --- |
| Amber `!` | Needs you |
| Blue ring | Working |
| Green check | Done |
| Red cross | Failed |
| Gray square | Stopped |

## Activity and usage

- **Activity**: the counts of files, lines and commands start when Notchme first sees the session. Antigravity CLI has no counts.
- **Limits** show the percent used. A reading older than one hour shows as unknown.
- **Tokens** are the total of today, cached tokens included. Cost shows only if the agent reports it.
- Notchme reads the session files of your agents on this Mac for this. It makes no network request, reads no login data, and keeps the results in memory only.

## Stop and Kill

- **Stop** ends the turn, or refuses each next tool until the agent ends it. See [Agents](#agents) for how fast each agent stops.
- **Kill** shows only if Stop had no effect after 10 seconds. It ends the process after you confirm.

## Architecture

```mermaid
flowchart LR
  Hooks["Claude Code, Codex,<br/>Gemini CLI, Antigravity CLI"]
  Ext["Pi extension"]
  Service["OpenCode service"]
  Hook["notch-hook"]

  subgraph App["Notchme.app"]
    Socket["Socket"] --> Adapter["Adapter<br/>one per agent"]
    Client["OpenCodeClient"] --> Adapter
    Adapter --> Store["Store<br/>memory only"] --> Panel["Panel"]
  end

  You["You"]

  Hooks -- "hook event, JSON on stdin" --> Hook
  Ext -- "event, JSON on stdin" --> Hook
  Hook -- "one JSON line" --> Socket
  Service -- "event stream" --> Client
  You -- "click" --> Panel
  Panel -- "answer" --> Adapter
  Socket -- "reply" --> Hook
  Hook -- "decision on stdout" --> Hooks
  Hook -- "decision on stdout" --> Ext
  Client -- "HTTP reply" --> Service

  classDef agent fill:#ffe8cc,stroke:#e8590c,color:#7a2e06
  classDef app fill:#dbe4ff,stroke:#4263eb,color:#1c2a6b
  classDef user fill:#d3f9d8,stroke:#2f9e44,color:#1b5e2b
  class Hooks,Ext,Service,Hook agent
  class Socket,Client,Adapter,Store,Panel app
  class You user
```

- An agent calls `notch-hook` for each event. For a permission request or a Codex question, `notch-hook` waits for your answer.
- The socket is local, and only your macOS user can open it. OpenCodeClient connects only to a service on this Mac.
- Only you answer a request: with a click on its buttons, or with a shortcut while it is open.
- If Notchme is not running, `notch-hook` prints nothing and the agents work as before.
- To add an agent, add an Adapter, an icon, and its entries in `Config.agents` and `Config.installSpecs`.

Notchme is ad-hoc signed and not notarized by Apple.

## Development

You need the Swift toolchain (Command Line Tools). You do not need Xcode.

```sh
git clone https://github.com/capybara-brain346/notchme.git
cd notchme
swift test
scripts/build-app.sh
open dist/Notchme.app
```

### Live test

`swift test` does not cover the panel. To test it, open Notchme, start `claude --permission-mode default` in this repository and run `/test-notchme`. It triggers approvals, questions, plans, tasks and session states, tells you what to click, and checks the result. The steps are in `.claude/skills/test-notchme/SKILL.md`.

To try OpenCode without a model, run `python3 scripts/fake-opencode.py <home>` with an empty folder as `<home>`. It plays each card type. Then start the app with `CFFIXED_USER_HOME=<home>`. `scripts/test-pi-extension.mjs` checks the Pi extension with a fake Pi.

### Demo video

`web/video/` holds the demo video, made with [Remotion](https://www.remotion.dev). It uses the panel parts of the landing page. All times are in beats of the music, in `web/video/config.ts`. Run these from `web/`:

```sh
pnpm video         # preview in Remotion Studio
pnpm video:render  # write video/out/notchme-demo.mp4
```

## FAQ

### Which agents does Notchme support?

Claude Code, Codex, Gemini CLI, Antigravity CLI, OpenCode 2.x and Pi. See [Agents](#agents) for what each one can do.

### Does it work on a Mac without a notch?

Yes. Notchme shows at the top center of the screen and opens the same way.

### How do I uninstall it?

Choose **Uninstall hooks** in the menu bar item, quit Notchme, then move the app to the Trash. Uninstall hooks removes only the Notchme entries and files from your agents, the theme skill included, and puts your Claude Code status line back.

It keeps these. Delete them if you want:

- `~/Library/Application Support/Notchme/`
- `~/.config/notchme/`
- `~/Library/Preferences/dev.notchme.app.plist`
- each `*.notchme-backup` file next to your agent settings

A settings file that Notchme created stays, with no Notchme entries.

### Is it free?

Yes. It is MIT licensed and needs no account.

## License

Notchme is free and open source under the [MIT license](LICENSE). The Geist fonts in `Resources/Fonts/` use the [SIL Open Font License](Resources/Fonts/OFL.txt).
