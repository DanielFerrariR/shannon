<img src="docs/banner.png" alt="Shannon: Claude Code on your phone, through cmux on your Mac. Three phones show a question from Claude with reply chips, a finished task as a chat, and a terminal.">

# Shannon

**Claude Code on your Android phone or iPhone, built around [cmux](https://cmux.com).** Shannon connects to the cmux on your Mac **over Tailscale only**. You follow Claude's conversations as a native chat, answer its questions with a tap, and drive your terminals, markdown and browser tabs from your phone.

The name nods to Claude Shannon, the father of information theory, who also designed relay circuits.

**[Get Shannon on Google Play](https://play.google.com/store/apps/details?id=io.github.danielferrarir.shannon)** or **[on the App Store](https://apps.apple.com/us/app/shannon-remote-terminal/id6843808840)**, or install the free Android APK from [Releases](https://github.com/DanielFerrariR/shannon/releases). Then set up your Mac: see [Setup](#setup).

> Shannon is an independent, unofficial project. It is not affiliated with or endorsed by Anthropic or manaflow (cmux). "Claude", "Claude Code" and "cmux" are used here only to describe what it works with.

| **Claude Code as a chat** | **Claude asks, you tap** | **Slash commands<br>and @ files** | **Workspaces like cmux** |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/01-chat.png" width="200" alt="A finished Claude Code task shown as a native chat"> | <img src="docs/screenshots/02-question.png" width="200" alt="Claude Code asking which push service to use, with numbered reply chips"> | <img src="docs/screenshots/03-commands.png" width="200" alt="The compose box listing slash commands"> | <img src="docs/screenshots/04-sidebar.png" width="200" alt="The sidebar with a group, agent statuses, branches and ports"> |
| **Terminals, re-wrapped** | **Markdown tabs** | **Your cmux theme,<br>light or dark** | **Pairing with your Mac** |
| <img src="docs/screenshots/05-terminal.png" width="200" alt="A terminal tab after git status, lint, build and test runs"> | <img src="docs/screenshots/06-markdown.png" width="200" alt="A plan in a markdown tab, rendered for the phone"> | <img src="docs/screenshots/07-light.png" width="200" alt="Claude Code working, in the light Catppuccin Latte theme"> | <img src="docs/screenshots/08-pairing.png" width="200" alt="The setup screen: Tailscale, the bridge on the Mac, then pairing"> |

Screens from a mock Mac with an invented project (see `mock/`), not real sessions.

## What it does

- **Sidebar like cmux's.** Workspace cards show the title, color, agent status ("Claude · Running", "Needs input"), git branch with a dirty marker, PR, ports and the latest message. They also show unread badges and a small monitor icon on the workspace open on the Mac. Groups show as folders with their workspaces indented under them. Like cmux, only the selected workspace is filled.
- **Tabs, one at a time.** Every tab of a workspace sits in one strip, whatever the split layout on the Mac: as many as fit the screen, the selected one with the most room, the rest behind a "+N" that lists every tab with its whole title ([ADR-0016](docs/adr/0016-tab-strip-fits-the-phone.md)). The selected tab is shown full screen, and you swipe between tabs. Hold a tab and drag it to reorder the strip; the order is kept on the phone, and the Mac's layout doesn't change ([ADR-0015](docs/adr/0015-tab-order-on-the-phone-only.md)).
- **Laid out for the phone, without touching the Mac.** Your Mac terminals keep their size and formatting:
  - **Claude Code tabs** show the conversation as a native chat built from the session transcript. Markdown is laid out for the phone's width, tables are stacked like Claude does on a narrow terminal, and tool calls are compact one-liners. Under the conversation, the live part of Claude's screen (spinner, tips, context left, mode line) is shown; when Claude asks something (a permission or a menu), the live prompt appears there with quick-reply chips. While Claude runs subagents in the background, chips above the chat (`main`, `build-qa`…) switch to a subagent's own conversation, without changing what the Mac shows.
  - **Other terminals** show cmux's own render grid (exact colors, bold/italic/underline, cursor, scrollback) re-wrapped to the phone: paragraphs are re-joined and wrapped at word boundaries, and rule lines are cut to fit. Pinch to change the font size.
  - **Agent conversations** (Settings, on by default) turns the chat view of Claude Code tabs on or off. Off, they show the terminal itself, like any other tab.
  - **Fit to phone** (long-press a terminal tab) sizes the Mac terminal to the phone while you view that tab, so the shell and programs such as vim or htop lay themselves out for the phone. The terminal is narrow on the Mac meanwhile, and gets its size back when you leave the tab, background the app, or turn it off. Off by default.
- **The app follows your cmux theme live.** Change the theme on the Mac and the phone re-themes within a second. Or pick cmux's light or dark theme in Settings, or let the phone's appearance choose between them.
- **Typing on a phone keyboard.**
  - A compose box sends a message plus Enter; long-press Send to send it without Enter. Multi-line text is pasted.
  - An extra-keys bar has `Esc`, `Tab`, `⇧Tab`, sticky `Ctrl`/`Alt`, arrows, `^C`, `^D`, `^Z`, `^L`, `^R`, `Home`/`End`, `PgUp`/`PgDn`, `⌫` and `Del`.
  - Type `/` at the start of a message to pick a command or skill, like on the Mac. The list comes from the Mac: Claude Code's commands, plus your personal, project and plugin skills and commands. The `/` button opens the same list with your own snippets.
  - Type `@` to pick a file or folder of the project, like on the Mac.
  - Attach photos (camera or gallery) and files with the 📎 button. Each one shows as a chip like `[Image 1: shot.jpg]`, and one backspace removes it. It goes to your Mac right away, and the message gets its path there, so Claude can open it. Sent photos show as thumbnails in the chat.
  - Quick-reply chips (`1`, `2`, `3`, `y`, `n`, `Esc`, `⇧Tab`) appear when an agent is asking something.
- **Markdown tabs** are rendered natively, and they live-reload.
- **Browser tabs** show a phone-sized copy of the page, run by the bridge in a hidden headless Chrome on the Mac (needs Google Chrome, Chromium, Edge or Brave installed). It opens the Mac tab's page and follows it when the Mac tab moves. Frames stream in as the page changes, and you use it like a phone browser: your finger scrolls and taps the copy, and tapping a text field opens the phone's keyboard to type into it. The Mac's tab never changes. It's a separate browser: it doesn't share the Mac tab's logins or state, but it runs on the Mac, so localhost pages work. You can also open the page on the phone. ⋮ → **Screenshot page** or **Screenshot section** (drag a box) copies a screenshot, like cmux: paste it into a message and it becomes an image chip.
- **Notifications.** "Claude finished" and "Agent is asking a question" arrive as phone notifications, and tapping one opens that tab. There's no Google or Apple push: on Android a small foreground service keeps a stream open over your tailnet. On iPhone the stream runs while Shannon is open; in the background iOS only lets it check every 15 minutes or more, so alerts can arrive late.
- **Create workspaces and terminals**, and rename or close them.
- **The Mac's tab and workspace menus.** Long-press a tab or a workspace (let go without moving) for the same menu as a right-click on the Mac: close the tabs or workspaces around it (for tabs, as the phone's strip orders them), move a tab to another workspace, pin, color, describe or reorder a workspace, mark read or unread, copy IDs. Items about panes side by side, Mac windows or Finder, and pinning a tab, are left out ([ADR-0014](docs/adr/0014-tab-and-workspace-menus-on-the-phone.md)).
- **A notifications list.** The bell at the top of the sidebar shows every notification, newest first, like the Mac's panel: tap one to open its tab, swipe to clear it.

## How it works

```
Phone app   ──HTTP + SSE, bearer token──▶ cmux-bridge (Node, on the Mac) ──▶ cmux control socket
             (Tailscale tailnet only)       listens on the Tailscale IP only
```

`bridge/cmux-bridge.mjs` is a small Node server with no dependencies. It exposes an **allowlisted** subset of the cmux socket API (the list is `bridge/allowlist.mjs`):
- tree and state, terminal replay/input, workspaces and tabs (including the actions of cmux's tab and workspace menus, and moving a tab to another workspace), notifications;
- frames of the phone-sized browser copy (streamed while its tab is open on the phone), plus touches, scrolls and typing on it (web pages only: `http` and `https`, never `file:`), and screenshots of it, saved with the attachments below;
- markdown files that are already open in a tab;
- the transcript of the Claude Code session cmux reports in a terminal (only files under `~/.claude/projects`);
- for the compose box, the names and descriptions of commands and skills, and the names (never the contents) of the files in the session's project folder;
- cmux's light and dark terminal themes: the names in its Ghostty config and those theme files' colors, looked up by name in Ghostty's theme folders (a name that is a path is refused);
- the agent logos cmux shows on its tabs, drawn from the `AgentIcons` images in the installed cmux app (`cmux.app/Contents/Resources/Assets.car`; only names listed there, nothing else of the app);
- attachments from the phone and browser screenshots, saved in `~/.local/share/shannon/uploads`, the only folder the bridge writes to. Photos there can be read back for chat thumbnails. Files older than 30 days are deleted.

Arbitrary socket methods, arbitrary file reads and arbitrary browser JavaScript are never exposed.

Security model:
- The bridge binds only to the Mac's Tailscale address (`100.64.0.0/10` / `fd7a:115c:a1e0::/48`).
- It drops connections from any non-tailnet peer.
- Every request needs a 192-bit bearer token.
- Tailscale (WireGuard) encrypts the traffic, so the app speaks plain HTTP to the bridge. Android's cleartext setting can't be scoped to an IP range, so the Android app allows cleartext; on iPhone it's allowed only for `*.ts.net` names and local addresses. The app only ever connects to the bridge address you configure.

## Setup

You need a Mac with [cmux](https://cmux.com) and [Homebrew](https://brew.sh), an Android phone or iPhone, and a free [Tailscale](https://tailscale.com/download) account. No Homebrew yet? Install it with the one command on [brew.sh](https://brew.sh), or see [From a clone, without Homebrew](#from-a-clone-without-homebrew).

### 1. Tailscale on both devices

Install Tailscale on the Mac and on the phone, and sign in to the **same account** on both. The phone reaches the Mac only through this private network: nothing is opened to the internet.

### 2. The bridge on the Mac

In a terminal on the Mac:

```sh
brew install danielferrarir/tap/shannon-bridge
shannon-bridge setup
```

Homebrew also installs Node and `qrencode`. `shannon-bridge setup`:
- creates a bridge token in `~/.config/cmux-bridge/` (mode 600);
- reuses cmux's socket password (`~/.local/state/cmux/socket-control-password`), or creates one if you don't have it yet;
- switches cmux's socket access to **password** mode by adding one line to `~/.config/cmux/cmux.json`. It backs the file up first, keeps its comments, and never writes the password into it;
- installs a LaunchAgent (`io.github.danielferrarir.cmux-bridge`), so the bridge is always on and starts again at login;
- shows a QR code, plus the Mac's name, the port and the token to type in by hand.

Why password mode: by default cmux only lets processes it started use its socket (`cmuxOnly`). A LaunchAgent isn't one of those, so it needs the password.

### 3. Pair the phone

1. Install Shannon from [Google Play](https://play.google.com/store/apps/details?id=io.github.danielferrarir.shannon) or the [App Store](https://apps.apple.com/us/app/shannon-remote-terminal/id6843808840), or the Android APK from [Releases](https://github.com/DanielFerrariR/shannon/releases).
2. Tap **Scan setup QR** and scan the code in the Mac's terminal, or type the Mac, port and token it shows.
3. Allow notifications. On Android, also exempt Shannon from battery optimization so alerts keep arriving.

### Other commands

```sh
shannon-bridge pair       # show the QR code and the details again
shannon-bridge status     # is the bridge running, and can it reach cmux?
shannon-bridge rotate     # new token (pair the phone again)
shannon-bridge restart    # restart the service
shannon-bridge uninstall  # remove the LaunchAgent; explains how to restore cmuxOnly
brew upgrade shannon-bridge && shannon-bridge restart   # update
```

Logs are in `~/Library/Logs/cmux-bridge/bridge.log`.

### Troubleshooting

- **"Cannot reach" in the app:** check that Tailscale is connected on both devices, then run `shannon-bridge status` on the Mac.
- **"Bridge is up but cannot reach cmux":** open cmux on the Mac. If it's running, run `shannon-bridge setup` again.
- **Lost the QR code:** run `shannon-bridge pair`.

### From a clone, without Homebrew

`bridge/shannon-bridge setup` from a clone of this repo does the same, using the Node on your `PATH` (18 or newer, 22 or newer for browser tabs). `brew install qrencode` adds the QR code. (`bridge/install.sh` still works too.) To try the bridge without changing anything, run it from a cmux terminal instead:

```sh
CMUX_BRIDGE_TOKEN=$(openssl rand -hex 24) node bridge/cmux-bridge.mjs
```

## Build the APK

Requirements: Flutter (stable), the Android SDK, and Android Studio's JDK.

```sh
cd app
flutter test
flutter build apk --release --target-platform android-arm64
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

Before pushing, run every check CI runs: `scripts/check.sh`. It covers the bridge (syntax, oxlint, unit tests, and an end-to-end test that runs the bridge against a fake cmux socket) and the app (format, strict analysis, unused dependencies, dead code, tests). `packages/shannon_lints` adds Shannon's own checks: files in `lib/` stay under 800 lines and functions under 120 (`build` 150), and only `lib/widgets/legacy_material_bridge.dart` may use Flutter's deprecated Material library. Dev tools come from the pnpm workspace at the root; run `pnpm install` once.

Release signing uses `app/android/key.properties` if it exists, and falls back to the debug key otherwise. That file is **never committed**. To create your own:

```sh
keytool -genkeypair -keystore ~/.android/cmux-release.jks -alias cmux -keyalg RSA -keysize 4096 -validity 10000
cat > app/android/key.properties <<EOF
storeFile=$HOME/.android/cmux-release.jks
storePassword=…
keyAlias=cmux
keyPassword=…
EOF
```

## Build for iPhone

Requirements: a Mac with Xcode and Flutter (stable). From `app/`:

```sh
flutter run            # on a connected iPhone or a booted Simulator
```

A Simulator can reach a bridge on the same Mac: run one on `127.0.0.1` with `--allow-non-tailnet` and enter `127.0.0.1` as the Mac. On an iPhone, sign with your own team in Xcode (`ios/Runner.xcworkspace`, Signing & Capabilities).

## Releases

Every push to `main` (unless it only changes Markdown files or `docs/`) runs `.github/workflows/release.yml`, which checks the bridge and the app and runs the tests.

To release, bump `version:` in `app/pubspec.yaml` (for example `1.0.23+23` to `1.0.24+24`; the number after `+` must always go up, so each release installs over the previous one) and write what's new in `docs/release-notes/1.0.24.txt`. When the pushed version has no `v1.0.24` tag yet, the workflow also:

1. Builds a signed APK and an app bundle for Google Play (a workflow artifact).
2. Publishes the APK as a GitHub release, with the release notes and the commits since the previous release.

The workflow signs with your own release key, stored as repository secrets. Android only updates an installed app from an APK signed with the same key, so use the keystore you already sign with. From the repo folder, with `key.properties` filled in:

```sh
get() { sed -n "s/^$1=//p" app/android/key.properties; }
base64 -i "$(get storeFile)" | gh secret set ANDROID_KEYSTORE_BASE64
get storePassword | gh secret set ANDROID_KEYSTORE_PASSWORD
get keyAlias      | gh secret set ANDROID_KEY_ALIAS
get keyPassword   | gh secret set ANDROID_KEY_PASSWORD
```

Without these secrets the workflow fails instead of publishing an APK that can't update your installed app.

**iPhone.** iOS releases aren't built by CI. Archive them in Xcode; the version comes from `app/pubspec.yaml`, as on Android:

```sh
pnpm sync:ios                     # writes pubspec's version for Xcode, and checks it
open app/ios/Runner.xcworkspace   # Product › Archive, then Distribute App › App Store Connect
```

Then, in App Store Connect, add the build to the new App Store version and submit it for review.

## Notes and limits

- **One Mac at a time.**
- **Browser tabs show a separate copy of the page**, not the Mac's tab itself, streamed as JPEG frames (up to about 15 a second), so video and fast animation are choppy. With an older bridge, or in the web build, frames come about once a second and typing into the page needs the bridge updated.
- **Tabs that are neither terminals, markdown nor browsers** (diff, file preview…) show a snapshot of the cmux window.
- **The bridge relies on cmux socket methods** that cmux's own mobile app uses (`mobile.workspace.list`, `terminal.replay` and its viewport reports). A cmux update could change them.

## Support Shannon

Shannon is free and open source: build it yourself or install the APK from [Releases](https://github.com/DanielFerrariR/shannon/releases). If it's useful to you, **buying it on [Google Play](https://play.google.com/store/apps/details?id=io.github.danielferrarir.shannon) or the [App Store](https://apps.apple.com/us/app/shannon-remote-terminal/id6843808840)** is the way to support it. You also get automatic updates through the store.

Bug reports and ideas are welcome in [Issues](https://github.com/DanielFerrariR/shannon/issues).

## License

MIT. See [LICENSE](LICENSE). JetBrains Mono is bundled under the SIL Open Font License (`app/assets/fonts/OFL.txt`), and so are subsets of Noto Sans Symbols and Noto Sans Symbols 2 (`app/assets/fonts/Noto-OFL.txt`), which draw the symbols JetBrains Mono lacks, as macOS's system fonts do on the Mac.

The license covers the code, not the name or the logo. "Shannon" and the Shannon logo identify this project: you're welcome to fork it, but please give a published fork, or an app built from it, its own name and icon.
