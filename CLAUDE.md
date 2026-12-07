# Shannon

Claude Code on a phone (Android and iOS), built around cmux: a
Flutter app talks over Tailscale to a Node bridge on the user's Mac. Public
repo, MIT, unofficial.

This file is how to work in the repo. For how Shannon works (architecture,
data flows, where each part's code is), use the `project-context` skill. For
why (lasting decisions), see `docs/adr/`.

## Checks

- `scripts/check.sh` runs everything CI runs: bridge syntax, Python and node
  tests, oxlint; app format, `flutter analyze` (strict, infos fail),
  `shannon_lints`, `dependency_validator`, `undead` (dead code),
  `flutter test`; the lints package's tests; knip on the JS (bridge,
  `mock/`, `store/`, `scripts/`).
- The JS (bridge, `mock/`, `store/`, `scripts/`) is formatted with oxfmt
  (`.oxfmtrc.json`): `pnpm format:js`.
- Git hooks (`lefthook.yml`, installed by `pnpm install`): pre-commit
  formats staged Dart and JS and `oxlint --fix`es staged bridge files;
  pre-push runs the same pnpm scripts as `scripts/check.sh`, in parallel.
- Size limits (Dart and the bridge): files 800 lines, functions 120, Flutter
  `build` 150. Split by feature rather than raising them.
- Scoped: `cd app && flutter analyze && flutter test test/<file>`;
  `cd bridge && pnpm -s check`.

## Rules

Before changing how the phone treats the Mac terminal, what the bridge
exposes, where data goes, pairing, releases or the Material setup, read the
matching ADR in `docs/adr/` (index in its README). A new lasting decision gets
a new ADR.

- **The bridge has no runtime dependencies.** `bridge/package.json` holds dev
  tools only. Use Node's standard library.
- **The bridge is the security boundary.** It listens only on the tailnet
  address, needs the bearer token, forwards only allowlisted socket methods,
  never reads arbitrary files or runs arbitrary JS, and writes only to the
  uploads folder. Keep it that way; say so in the README when it changes.
- **Homebrew installs `bridge/*.mjs`** (not `*.test.mjs`), `shannon-bridge`
  and `cmux_json.py` (formula in `DanielFerrariR/homebrew-tap`). A new
  bridge file of another kind must be added to the formula, or the installed
  bridge won't start.
- **An older bridge may meet a newer app.** New endpoints need a clear
  "update the bridge" message in the app, not a raw error.
- **Material:** import `package:material_ui/material_ui.dart`, never the
  deprecated `package:flutter/material.dart`. `flutter_markdown_plus` still
  uses the old library; `lib/widgets/legacy_material_bridge.dart` feeds it
  our theme and is the only file allowed to silence `deprecated_member_use`
  (`shannon_lints` enforces it). Build Markdown style sheets with
  `MarkdownStyleSheet(...)`, not `.fromTheme`. Delete the bridge once the
  package moves to `material_ui`.
- **Privacy:** no servers, accounts, analytics or ads, no Google or Apple
  push. Data goes only between the phone and the user's Mac. Update
  `PRIVACY.md`, the Play Data safety form and the App Store privacy label
  when that changes.

## Releases

Push to `origin main` right after each commit, without being asked: a push
only runs the checks, and nothing ships without a version bump. This
overrides the global "never push unless I ask" for this repo; releasing
(bumping the version) still waits for the user.

A release is a bump of `version:` in `app/pubspec.yaml` (`1.0.24+24`, the
build number always up) plus its notes in `docs/release-notes/{version}.txt`
(ADR-0010), and the same version in `VERSION` in `bridge/cmux-bridge.mjs`
(the release-notes check fails otherwise). Every push to `main` runs the checks; one with an untagged
version also builds a signed APK (GitHub release). The Play bundle is built
locally with `pnpm release:android` into `dist/aab/` and uploaded by hand
(ADR-0013). iOS builds are archived in
Xcode and uploaded by hand, after `pnpm sync:ios` (ADR-0009).
A release that changes `bridge/` also needs the tap formula bumped to the
new tag.

Store images come from the mock Mac (ADR-0012): `pnpm store:screenshots`
writes them to `store/out/`, `pnpm store:readme` the README banner, feature
graphic and screenshots in `docs/`. `pnpm store:push:dry-run` checks them;
`pnpm store:push` uploads to both stores, only when the user asks.

## Testing on a device

Use an emulator, not the user's phone. For most app work, run the mock Mac
(ADR-0012): `pnpm mock`, then `pnpm dev` (Android emulator, with
`adb reverse`, or iOS Simulator), or `pnpm dev:web` in Chrome. The app
starts paired with invented workspaces; nothing touches cmux. In VS Code,
`.vscode/launch.json` has the same as "Shannon (Dev, mock Mac)" (it starts
the mock and `adb reverse` itself) and "Shannon (Prod)", which pairs like a
store build.

For real terminal behaviour, never type into, resize or focus the user's
own cmux terminals: create a scratch workspace
(`cmux new-workspace --focus false`) and close it afterwards, and run a
test bridge from the repo on `127.0.0.1:7801` with
`--allow-non-tailnet` and a throwaway `CMUX_BRIDGE_TOKEN`, forwarded with
`adb reverse tcp:7801 tcp:7801`. Never use the user's real bridge token.

On iOS, use your own Simulator, which reaches `127.0.0.1:7801` directly. The
user may have their own Simulator booted, so always pass an explicit device
UDID to `xcrun simctl` (install, launch, screenshot, pbcopy), never
`booted`, and shut yours down afterwards.
