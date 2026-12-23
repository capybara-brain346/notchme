<div align="center">
<img src="web/src/app/icon.svg" alt="Notchme logo" width="64" height="64">
<h1>Notchme</h1>
<p><strong>Answer Claude Code from the notch of your Mac. Notchme sends your data nowhere.</strong></p>
<p>
<a href="https://github.com/capybara-brain346/notchme/releases"><img alt="Latest release" src="https://img.shields.io/github/v/release/capybara-brain346/notchme?include_prereleases"></a>
<a href="#install"><img alt="macOS 14 or later" src="https://img.shields.io/badge/macOS-14%2B-0a66ff"></a>
<a href="Package.swift"><img alt="Native Swift" src="https://img.shields.io/badge/Swift-native-f05138"></a>
<a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/github/license/capybara-brain346/notchme"></a>
<a href="https://github.com/capybara-brain346/notchme/stargazers"><img alt="GitHub stars" src="https://img.shields.io/github/stars/capybara-brain346/notchme"></a>
</p>
<p>A notch control panel for Claude Code. See every running session, approve permissions and plans, and answer questions without the terminal.</p>
<p><a href="https://notchme.xyz">notchme.xyz</a> has a live demo of the notch that you can try in your browser.</p>
<p><a href="https://notchme.xyz">Website</a> · <a href="#install">Install</a> · <a href="docs/REFERENCE.md">Technical reference</a> · <a href="docs/DEVELOPMENT.md">Development guide</a> · <a href="LICENSE">MIT license</a></p>
</div>

## What is Notchme?

Notchme is a free, open source (MIT) macOS app that shows your Claude Code sessions in the notch. When Claude asks for a permission, asks a question or proposes a plan, the panel opens and you answer there. On a Mac without a notch, it sits at the top center of the screen. Sessions live in memory only, and nothing is stored on disk.

| You want to | Use |
| --- | --- |
| See which session needs you | The icons and counts in the notch |
| Approve or refuse a command | Allow, Deny or Always allow |
| Answer a question from Claude | Pick one option or several, or type your own answer |
| Review a plan | Approve or Keep planning |
| Go to the terminal of a session | Jump |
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

On the first start, Notchme adds its hooks to `~/.claude/settings.json`. Start a Claude Code session, and it shows in the notch.

## Answer from the notch

Hover over the notch or click it to open the panel. A new request opens the panel on its session.

<p>
<img src="docs/readme/permissions.png" alt="A permission request that shows the command pnpm test, with the buttons Deny, Always allow and Allow" width="57%">
<img src="docs/readme/questions.png" alt="A question with several options, two of them selected, and a Submit button" width="40%">
</p>
<p>
<img src="docs/readme/plans.png" alt="A plan with three steps and the buttons Keep planning and Approve" width="40%">
<img src="docs/readme/control.png" alt="A working session with its task progress and the buttons Jump and Stop" width="57%">
</p>

The images show sample sessions from the demo on [notchme.xyz](https://notchme.xyz).

| Icon | State |
| --- | --- |
| Amber `!` | Needs you |
| Blue ring | Working |
| Green check | Done |
| Red cross | Failed |
| Gray square | Stopped |

## Jump, Stop and Kill

- **Jump** brings the terminal of the session to the front. It supports cmux, tmux, iTerm2, Terminal, WezTerm, kitty and Ghostty, and sessions of the Claude desktop app.
- **Stop** ends the session at its next event.
- **Kill** shows only if Stop had no effect after 10 seconds. It ends the process after you confirm.

[Terminal support and limits](docs/REFERENCE.md#jump-and-kill)

## Architecture

```mermaid
flowchart LR
  Claude["Claude Code"]
  Hook["notch-hook"]

  subgraph App["Notchme.app"]
    Socket["Socket"] --> Adapter["Adapter"] --> Store["Store<br/>memory only"] --> Panel["Panel"]
  end

  You["You"]

  Claude -- "hook event, JSON on stdin" --> Hook
  Hook -- "one JSON line" --> Socket
  You -- "click" --> Panel
  Panel -- "answer" --> Socket
  Socket -- "reply" --> Hook
  Hook -- "decision on stdout" --> Claude

  classDef agent fill:#ffe8cc,stroke:#e8590c,color:#7a2e06
  classDef app fill:#dbe4ff,stroke:#4263eb,color:#1c2a6b
  classDef user fill:#d3f9d8,stroke:#2f9e44,color:#1b5e2b
  class Claude,Hook agent
  class Socket,Adapter,Store,Panel app
  class You user
```

- Claude Code calls `notch-hook` for each event. For a permission request, `notch-hook` waits for your answer.
- The socket is local, and only your macOS user can open it.
- Only a click on the buttons of a request answers it.
- If Notchme is not running, `notch-hook` prints nothing and Claude Code works as before.

Notchme is ad-hoc signed and not notarized by Apple. [Security details](docs/REFERENCE.md#security)

## Development and documentation

You need the Swift toolchain (Command Line Tools). You do not need Xcode.

```sh
git clone https://github.com/capybara-brain346/notchme.git
cd notchme
swift test
scripts/build-app.sh
open dist/Notchme.app
```

- For panel behavior, hooks, terminals and security, read the [technical reference](docs/REFERENCE.md).
- For builds, releases, the repository layout and the landing page, read the [development guide](docs/DEVELOPMENT.md).

## FAQ

### Which agents does Notchme support?

Version 1 supports Claude Code only.

### Does it work on a Mac without a notch?

Yes. Notchme shows at the top center of the screen and opens the same way.

### Does it send data anywhere?

No. Claude Code and Notchme talk through a local socket on your Mac. Sessions are gone when you quit the app.

### How do I uninstall it?

Choose **Uninstall hooks** in the menu bar item, quit Notchme, then move the app to the Trash. Uninstall hooks removes only the Notchme entries from your Claude Code settings.

### Is it free?

Yes. It is MIT licensed and needs no account.

## License

Notchme is free and open source under the [MIT license](LICENSE). The Geist fonts in `Resources/Fonts/` use the [SIL Open Font License](Resources/Fonts/OFL.txt).
