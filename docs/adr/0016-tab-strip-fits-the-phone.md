# ADR-0016: The tab strip fits the phone instead of scrolling

- **Status:** Accepted
- **Date:** 2026-12-08

## Context

The phone's tab strip copied cmux's tab bar: tabs up to the Mac's width,
scrolling sideways. A Mac shows half a dozen whole titles; a phone fit about
two, Claude Code's sentence-long titles were cut to a few words, and a tab
waiting for you was easy to miss once it scrolled out of sight.

## Decision

- **No scrolling.** The strip shows as many tabs as fit, from the start
  of the phone's order (ADR-0015). They keep their whole title when
  everything fits; otherwise the selected tab keeps up to 40% of the width
  and the others shrink alike, down to about an icon and a few letters.
- **"+N" for the rest.** Tabs that still don't fit go behind a count chip at
  the end of the strip. It carries cmux's accent dot when one of them waits
  for input, or the unread dot. Tapping it opens a sheet of every tab:
  whole titles, status, the phone's order to drag (ADR-0015), tap to show,
  hold for the tab menu (ADR-0014), x to close.
- **The selected tab stays where it is in the order,** and never moves
  other tabs behind the chip: how many fit leaves room for a selected tab
  at its widest (40%), whichever tab is selected. Selecting a tab can shift
  widths, never which tabs show. When the selected tab is behind the chip, the chip is drawn as the selected tab (accent strip, open
  background), the shown tabs share the strip alike, and the sheet opens
  scrolled to it, its row highlighted. (First version: a selected tab from
  past the run took the strip's last slot, as in browsers; tabs then came
  and went as you switched.)
- **The Mac's look stays:** flat tabs, hairlines, the accent strip on the
  selected tab, the x only on the selected tab, titles ending in "…".
  Changes: the hairlines are as faint as cmux draws them (the app's divider
  made short tabs look like a grid); as on the Mac, a
  sliver of background separates the strip from the content, so the
  selected tab, open below, never runs into a grey prompt box or header;
  and a tab waiting for input shows cmux's bell in its accent, as the
  sidebar does.

## Consequences

The strip no longer matches the Mac tab for tab when there are many; the
sheet is where every tab is. Dragging in the strip reorders only the tabs
shown; the sheet reorders all of them. A tab opened from the app bar goes
last, so on a full strip it opens behind the chip, which then shows as
selected.
