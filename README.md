# Notchme

A macOS notch control panel for Claude Code. Notchme sits at the notch (at the top center on Macs without one) and shows every running Claude Code session. When Claude asks for a permission, asks a question or proposes a plan, the Panel expands and you answer from the notch. You can also Stop, Kill and Jump to the terminal or Claude desktop session of any session.

Sessions are not stored on disk: they live in memory only.

## Panel

- **Collapsed:** a small strip below the notch; the menu bar stays clear. It has one icon per agent (at most three, those with the latest activity) and the session counts per state. The counts include all sessions. At most the two most urgent states show (needs you, working, done, failed, stopped); the second one only if both counts are 9 or less. With no session only the notch shows.
- **Icons:** amber `!` needs you, turning blue ring working, green check done, red cross failed, gray square stopped. The ring does not turn with Reduce Motion.
- **Expanded** (hover or click): a body below the menu bar with one row per session, the most urgent first. Their order does not change while the Panel is open. A row shows the session title, the repository, the pending request or the current activity, the age and the state. Menu bar items on both sides stay clickable.
- Click a row to open its card: task progress, last message and the Jump and Stop or Clear buttons, or the pending request. Kill shows as a third button when it is offered.
- A new pending request opens the Panel on its session. Click that row again to put the request aside.
- A permission card shows the whole command. When it does not fit in its box, a line below says to scroll.
- When a request arrives or goes away, the list ignores clicks for a moment, so a double click cannot press the button that moved under the pointer.
- Text uses Geist from `Resources/Fonts/` (SIL Open Font License). `swift run` has no app bundle and uses the system font.

## Supported agents

Version 1 supports **Claude Code** only. You can allow, deny and always allow a tool call, answer questions, and approve a plan from the Panel.

## Install

```
curl -fsSL https://notchme.xyz/install.sh | sh
```

This is the only install path. `web/public/install.sh` downloads the latest GitHub release, checks its SHA-256, puts `Notchme.app` in `/Applications` (in `~/Applications` if you cannot write there) and opens it. Run it again to update. For a beta, give the tag: `curl -fsSL https://notchme.xyz/install.sh | sh -s v0.1.0-beta.1`.

## Build, run, test

```
swift build                 # debug build
swift test                  # unit tests (swift-testing, no Xcode needed)
scripts/build-app.sh        # release build: dist/Notchme.app (ad-hoc signed), Notchme.zip and its checksum
open dist/Notchme.app       # run; quit with the menu bar item or: pkill -x Notchme
```

Needs the Swift toolchain (Command Line Tools). No Xcode. SwiftUI `@State` is a macro that needs Xcode, so the views use the `LocalState` alias (`Sources/Notchme/LocalState.swift`).

## PostHog

The app sends analytics to PostHog. The SDK keeps its ID and unsent events on disk.

`POSTHOG_PROJECT_TOKEN` and `POSTHOG_HOST` are set in `Resources/Info.plist`; an environment variable of the same name wins. `swift run` has no app bundle, so export both first (see `.env.example`). Without them a debug build stops with an error, and a release build sends nothing.

## Release

The installer needs a public repository and the asset names `Notchme.zip` and `Notchme.zip.sha256`.

1. Increase `CFBundleVersion` in `Resources/Info.plist`, and `CFBundleShortVersionString` for a new version.
2. Run `swift test` and `scripts/build-app.sh`.
3. Publish the two files. Remove `--prerelease` for a stable release.

```
gh release create v0.1.0-beta.1 --prerelease --generate-notes dist/Notchme.zip dist/Notchme.zip.sha256
```

GitHub never uses a pre-release as the latest release, so the plain install command gives stable versions only. It fails until the first stable release exists.

## Hooks

On every start the app copies `notch-hook` to `~/Library/Application Support/Notchme/bin/notch-hook` (a stable path, so moving the app breaks nothing) and writes hook entries into `~/.claude/settings.json` if `~/.claude` exists. The menu bar item shows the install status and has **Reinstall hooks** and **Uninstall hooks**. Uninstall removes only entries whose command contains `notch-hook --source`.

Claude Code calls `notch-hook`, which sends one JSON line to the Socket and prints the reply. If the app is not running, `notch-hook` prints nothing and exits 0, so Claude Code works as before.

## Jump and Kill

- **Jump** brings the terminal of the session to the front: cmux, tmux, iTerm2, Terminal.app, WezTerm, kitty (needs `KITTY_LISTEN_ON` in the app's environment), Ghostty (app only), else the app named by `__CFBundleIdentifier` or `TERM_PROGRAM`. For a session of the Claude desktop app it opens that session with a `claude://` link. A pending request of the session is released first, so Claude Code shows its own prompt. macOS asks for Automation permission for iTerm2 and Terminal.
- **Stop** makes the next event of the session answer `continue:false`. **Kill** shows only if Stop had no effect after 10 s. It asks for confirmation, checks that the pid still has the recorded start time, sends SIGTERM, then SIGKILL after 3 s.

## Security

- The Socket directory is mode 0700 and the socket file 0600.
- A request is answered only by a click on its own buttons.
- The app never runs a string from an agent payload as a command. Jump passes fixed argument lists to `osascript`, `tmux`, `cmux`, `wezterm` and `kitten`, and escapes values for AppleScript.
- Kill never signals a pid whose start time differs from the one recorded.
- The build is ad-hoc signed and not notarized by Apple. `curl` does not set the quarantine flag, so Gatekeeper does not block the first launch. A copy downloaded with a browser is blocked.
- The checksum finds a damaged download. It comes from the same release, so it does not protect against a compromised GitHub account.

## Layout

| Path | Purpose |
|---|---|
| `Sources/NotchmeCore/` | Shared event model, Adapters, Config, Store, Installer |
| `Sources/notch-hook/` | The small program Claude Code calls |
| `Sources/Notchme/` | The app: Socket, Panel, Jump, Kill, menu bar item |
| `Tests/NotchmeCoreTests/` | Unit tests |
| `Resources/Info.plist` | App bundle plist (LSUIElement, Apple Events text) |
| `Resources/Fonts/` | Geist and Geist Mono, with their license |
| `scripts/build-app.sh` | Builds `dist/Notchme.app` and the release files |
| `web/public/install.sh` | The installer |
| `web/` | Landing page (Next.js); run `pnpm install` and `pnpm dev` from there |

## Landing page

`web/` is one static page. Its header holds a simulated notch, and the sections send their sample requests to it.

- Deploy: `pnpm build` writes a static export to `out/`, then `npx wrangler deploy --profile personal` uploads it to the Cloudflare Worker `notchme`. `wrangler.jsonc` holds the account. The domains are set in the Cloudflare dashboard.
- `src/config/site.ts`: links, requirements, SEO text and the FAQ. The domain and `releasesUrl` must be live before the first deploy. `public/install.sh` repeats the repository URL and the domain: change both files together.
- `src/app/opengraph-image.png` (1200x630): the link preview, a screenshot of the hero with only the headline and the logo. Take it again when either changes, and update `opengraph-image.alt.txt`.
- `src/app/page.tsx` holds the structured data. Google and AI search read the page itself, so keep the facts in visible text. There is no `llms.txt`: Google ignores it.
- `src/config/demo.ts`: sample sessions, requests and timing of the simulated notch.
- `src/components/notch/`: the simulated notch. Keep it in step with the views in `Sources/Notchme/`.
- `src/components/landing/`: one file per section.
- `src/components/notch/demo-store.ts`: the one state of the demo. The notch, the session list, the logo and the `Try it` buttons all read it.
- `src/app/landing.css`: the shared colors, sizes and keyframes. `--page-scale` sizes the whole page: 0.8 from 768px, full size on phones. Every animation is off when the visitor asks for reduced motion.
- The page is light, with a white pixel laptop on blue as the logo. `src/components/landing/logo.tsx` draws it; `src/app/icon.svg`, `favicon.ico` (16/32/48) and `apple-icon.png` (180x180) use the same drawing, and `src/app/manifest.ts` lists the SVG and the 180x180 PNG. The brand files in `public/` still show the older black logo.
- A request waits in the notch at page load, and the panel is closed. `Play the notch demo` under the logo starts the loop. A click by the visitor stops it.
