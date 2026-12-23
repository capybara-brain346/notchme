# Development guide

How to build, test and release Notchme, and how the repository is organized.

## Build, run, test

```
swift build                 # debug build
swift test                  # unit tests (swift-testing, no Xcode needed)
scripts/build-app.sh        # release build: dist/Notchme.app (ad-hoc signed), Notchme.zip and its checksum
open dist/Notchme.app       # run; quit with the menu bar item or: pkill -x Notchme
```

Needs the Swift toolchain (Command Line Tools). No Xcode. SwiftUI `@State` is a macro that needs Xcode, so the views use the `LocalState` alias ([`LocalState.swift`](../Sources/Notchme/LocalState.swift)).

## Release

The installer needs a public repository and the asset names `Notchme.zip` and `Notchme.zip.sha256`.

1. Increase `CFBundleVersion` in `Resources/Info.plist`, and `CFBundleShortVersionString` for a new version.
2. Merge to `main` and wait for CI to pass.
3. Push a tag that starts with `v` and the `CFBundleShortVersionString`. A suffix such as `-beta.1` makes a pre-release.

```
git tag v0.1.0
git push origin v0.1.0
```

`.github/workflows/release.yml` compares the tag with `Info.plist`, runs the Swift tests, builds the app and publishes the two files. It uses one job, because each macOS job waits in the runner queue. `.github/workflows/ci.yml` runs the Swift tests, the build and the web checks for each pull request and each push to `main`. A tag does not run the web checks, so tag a commit that passed CI. The website deploy is manual.

GitHub never uses a pre-release as the latest release, so the plain install command gives stable versions only. It fails until the first stable release exists.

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
| `.github/workflows/` | CI and the release on a version tag |
| `web/public/install.sh` | The installer |
| `web/` | Landing page (Next.js); run `pnpm install` and `pnpm dev` from there |

## Landing page

`web/` is one static page. Its header holds a simulated notch, and the sections send their sample requests to it.

- Deploy: `pnpm build` writes a static export to `out/`, then `npx wrangler deploy --profile personal` uploads it to the Cloudflare Worker `notchme`. `wrangler.jsonc` holds the account. The domains are set in the Cloudflare dashboard.
- `src/config/site.ts`: links, requirements, SEO text and the FAQ. The domain and `releasesUrl` must be live before the first deploy. `public/install.sh` repeats the repository URL and the domain: change both files together.
- `src/instrumentation-client.ts`: PostHog web analytics, in production builds only. It sets no cookies, so each page load counts as a new visitor, and it records no sessions. `postHogConfig` in `src/config/site.ts` holds the settings. The `Copy` button sends `install_command_copied`. The app itself has no analytics: keep it so, and keep the FAQ answer in `src/config/site.ts` true.
- `src/app/opengraph-image.png` (1200x630): the link preview, a screenshot of the hero with only the headline and the logo. Take it again when either changes, and update `opengraph-image.alt.txt`.
- `src/app/page.tsx` holds the structured data. Google and AI search read the page itself, so keep the facts in visible text. There is no `llms.txt`: Google ignores it.
- `src/config/demo.ts`: sample sessions, requests and timing of the simulated notch.
- `src/components/notch/`: the simulated notch. Keep it in step with the views in `Sources/Notchme/`.
- `src/components/landing/`: one file per section.
- `src/components/notch/demo-store.ts`: the one state of the demo. The notch, the session list, the logo and the `Try it` buttons all read it.
- `src/app/landing.css`: the shared colors, sizes and keyframes. `--page-scale` sizes the whole page: 0.8 from 768px, full size on phones. Every animation is off when the visitor asks for reduced motion.
- The page is light, with a white pixel laptop on blue as the logo. `src/components/landing/logo.tsx` draws it; `src/app/icon.svg`, `favicon.ico` (16/32/48) and `apple-icon.png` (180x180) use the same drawing, and `src/app/manifest.ts` lists the SVG and the 180x180 PNG. The brand files in `public/` still show the older black logo.
- A request waits in the notch at page load, and the panel is closed. `Play the notch demo` under the logo starts the loop. A click by the visitor stops it.

## README images

The images in `docs/readme/` are 2x screenshots of the simulated notch on [notchme.xyz](https://notchme.xyz), so they show sample sessions only. Take them again when the Panel changes. `overview.png` is the session list of the `#fleet` section. The others are the four cards of the `#answers` section, with the `Try it` buttons hidden.
