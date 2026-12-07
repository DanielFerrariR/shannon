# App Store listing

Source text for the App Store Connect listing of
[Shannon: Remote Terminal](https://apps.apple.com/us/app/shannon-remote-terminal/id6843808840).
Edit it here first, then paste it into App Store Connect. It follows the
[Google Play listing](play-listing.md), adapted for iPhone: keep the two in
step. What's new per version is in [`release-notes/`](release-notes/).

**Name** (30 max): Shannon: Remote Terminal

**Subtitle** (30 max): Your coding agents, on the go

**Promotional text** (170 max, changes without a new version):

> Follow and answer Claude Code in cmux on your Mac, from your iPhone. Everything stays between your phone and your Mac, over your own Tailscale network.

**Keywords** (100 max, comma-separated):

> terminal,ai,agent,coding,remote,mac,developer,cli,shell,console,prompt,llm,companion,chat,code

**Support URL:** https://github.com/DanielFerrariR/shannon
**Copyright:** 2026 Daniel Ferrari

**Screenshots:** 8 for the 6.9" iPhone (1320×2868), made from the mock Mac
(ADR-0012) with `pnpm store:screenshots` and uploaded with `pnpm store:push`.
No preview video.

## Description (4000 max)

> Shannon puts the cmux on your Mac in your pocket. Follow Claude Code's conversations as a native chat, answer its questions with a tap, and drive your terminals, markdown and browser tabs from your iPhone.
>
> WHAT YOU CAN DO
> • Read Claude Code sessions as a chat, and reply or send it new tasks.
> • Answer the agent's questions with quick-reply chips (1, 2, 3, y, n, Enter, Esc, ⇧Tab).
> • Type / to pick a slash command or skill, and @ to pick a file from the project, as on the Mac. Keep your own snippets in the / palette.
> • Attach photos from the camera or library, and files: they're saved on your Mac and Claude reads them from there.
> • Use your terminals with a full key row, and fit a terminal to the phone's screen when you need to.
> • Read markdown tabs, rendered natively and live-reloaded.
> • Browse a phone-sized copy of a browser tab, with taps, scrolling and typing. Localhost pages work too.
> • Get "Claude finished" and "Agent is asking a question" notifications; tapping one opens that tab. In the background, iOS lets Shannon check only every 15 minutes or so, so these can arrive late.
>
> PRIVATE BY DESIGN
> Shannon talks only to your own Mac, over your Tailscale network. There are no Shannon servers, no accounts, no analytics and no ads, and notifications don't go through any push service. A small bridge on the Mac exposes only an allowlisted part of cmux, behind a token.
>
> WHAT YOU NEED
> • A Mac running cmux (cmux.com), with Homebrew (brew.sh)
> • Tailscale (tailscale.com) on the Mac and the iPhone, signed in to the same account
> • For browser tabs: Chrome, Chromium, Edge or Brave on the Mac
> Shannon pairs with one Mac at a time. To switch Macs, pair again.
>
> SETUP IN THREE STEPS
> 1. Install Tailscale on the Mac and the iPhone, and sign in on both.
> 2. On the Mac, run: brew install danielferrarir/tap/shannon-bridge, then: shannon-bridge setup
> 3. Open Shannon and scan the QR code the Mac shows, or type the details it lists.
> The app walks you through these steps, and the full guide is on GitHub.
>
> OPEN SOURCE
> Shannon is open source under the MIT license.
>
> Shannon is an unofficial client. It isn't affiliated with or endorsed by Anthropic, manaflow or cmux. Claude and Claude Code are trademarks of Anthropic.
