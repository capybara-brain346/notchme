# AGENTS.md

## Repository Map

- `Sources/NotchmeCore/` — shared event model, Adapters, Config, Store, Installer
- `Sources/notch-hook/` — program the agents call; talks to the Socket
- `Sources/Notchme/` — AppKit/SwiftUI app: Socket, Panel, cards, Jump, Kill, menu bar item
- `Tests/NotchmeCoreTests/` — swift-testing unit tests
- `Resources/`, `scripts/` — Info.plist and `build-app.sh`
- `web/` — Next.js landing page; run `pnpm dev`, `pnpm lint`, `pnpm typecheck` and `pnpm build` from there
- `web/video/` — Remotion demo video; run `pnpm video` and `pnpm video:render` from `web/`

## Commands

Run from the repository root:

- `swift build` — build all targets
- `swift test` — run unit tests (rerun once if it reports "plugin for module 'TestingMacros' not found")
- `swift test --filter <Name>` — one test
- `scripts/build-app.sh` — release build and ad-hoc signed `dist/Notchme.app`
- `open dist/Notchme.app` / `pkill -x Notchme` — run and quit the app
- No linter. No Xcode: SwiftUI `@State` is a macro this toolchain lacks, so use `LocalState`.

Do not report a command as passing unless it actually completed successfully. If a command is known to be unavailable, flaky, environment-dependent, or currently empty, state that clearly.

## Ponytail

Use the `ponytail` skill at its default `full` level for implementation, fixes, refactors, and reviews. Prefer the smallest correct change and do not add speculative abstractions or dependencies.

## Configuration

Define every configurable variable, constant, and default value inside the codebases' config file. Import these values where needed. Do not define configurable values elsewhere in the codebase.

## Code Spacing

Use consistent blank lines to make code easy to read. Put one blank line between functions and between groups of statements that do different tasks. Keep related statements together. Avoid large blocks with no blank lines, inconsistent spacing, and repeated blank lines.

## File Organization

When you write or change code, prefer focused files to one long file.

- Keep code concise and readable. Do not compress code or remove useful spacing to reduce the line count.
- Split files by purpose before they grow to hundreds of lines, such as 500 LOC. Use clear responsibilities to select file boundaries.


## Testing Philosophy

Write the minimum number of tests needed to protect meaningful behavior and prevent realistic regressions. Before adding tests, inspect existing coverage and avoid duplication. Prioritize observable behavior, critical paths, important edge cases, and regression tests for bugs. Do not test trivial logic, implementation details, framework behavior, or every possible input variation. Avoid excessive mocking, exhaustive test matrices, and tests written solely to increase coverage. Keep testing effort proportional to the risk and complexity of the change. Every new test should catch a distinct potential failure; stop adding tests once meaningful risks are covered. Small, low-risk changes do not automatically require new tests. Never remove valuable existing tests merely to reduce test count.

## Architecture Boundaries

Do not introduce new architecture without explicitly explaining why and asking first. Implement only the architecture requested.

## Documentation

Update the applicable README, service guide, or module documentation in the same change when modifying behavior, APIs, lifecycle, configuration, operations, or structure.

Keep durable architecture notes, workflows, and project-specific conventions in the appropriate documentation instead of growing this file unnecessarily.

## Commits

Commit messages must be specific, detailed, and production-level.

Use a precise Conventional Commit subject. Add a body when the change needs context, including the intent, affected behavior or scope, important implementation decisions, and verification.

Avoid generic messages such as `update docs`, `fix stuff`, or `misc changes`.
