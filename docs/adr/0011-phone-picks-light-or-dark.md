# ADR-0011: The phone may show cmux's light or dark theme

- **Status:** Accepted
- **Date:** 2026-12-07

## Context

The app showed only the theme the Mac shows right now. People asked for a
light or dark choice on the phone, for example a light app outdoors while
the Mac stays dark. cmux already keeps a light and a dark theme
(`cmux themes set --light … --dark …`), but the terminal snapshots the
bridge forwards are drawn in the Mac's current one.

## Decision

- The bridge reads cmux's theme setting from the Ghostty config files and
  sends both themes' colors in `/state` as `mac_themes`. It looks theme
  files up by name in Ghostty's theme folders (yours, then cmux's bundled
  ones), reads at most 64 KB each, and refuses a name that is a path, so
  it still never reads arbitrary files (ADR-0003). Nothing is written.
- The app offers **Mac** (the default: the Mac's live theme, as before),
  **System** (light or dark following the phone), **Light** and **Dark**.
- Other than Mac, the app recolors each terminal snapshot: a cell's
  default colors and palette entries come from the chosen theme; exact RGB
  colors stay. Snapshots say which kind each color is, so this needs no
  change to what the phone may ask of cmux.
- An older bridge sends no themes: the app keeps Mac and says to update the
  bridge.

## Consequences

- Programs that pick exact RGB colors keep them. Claude Code does for some
  of its UI, so with Claude Code set to dark on the Mac a few of its colors
  can be low contrast on a light phone theme (mostly diff backgrounds in
  the terminal view; the chat is drawn by the app).
- If cmux uses one theme for both appearances, Light and Dark look the
  same; the setting suggests `cmux themes set --light`.
- The phone never changes the Mac's theme. Rejected: having the phone set
  the Mac's appearance, which would affect the person at the Mac.
