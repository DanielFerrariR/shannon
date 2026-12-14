# ADR-0015: Tab order lives on the phone only

- **Status:** Accepted
- **Date:** 2026-12-08

## Context

In cmux you hold a tab and drag it to reorder. The phone had no way to
reorder tabs, while its sidebar already reorders workspaces by dragging. But
cmux orders tabs only within a pane (`reorder-surface`); `surface.move` into
another pane changes the Mac's split layout, and a pane left empty closes.
The phone's strip lists every pane's tabs one after another without showing
where one pane ends, and cmux's workspace list doesn't say which pane a tab
is in.

## Decision

- **Hold a tab, like the sidebar:** move to drag it, or let go without
  moving for its menu.
- **The order is the phone's own,** saved on the phone per workspace. The
  Mac is never touched. The strip and swiping between tabs follow it.
- A tab the phone hasn't placed yet (opened on the Mac) goes right after
  the tab before it on the Mac; closed tabs drop out.
- A tab opened from the phone's app bar (new terminal, new browser) goes
  last in the strip, selected, whichever pane cmux put it in. The tab
  menu's "to the right" entries stay next to their tab.

## Consequences

- The phone and the Mac can show tabs in different orders.
- The menu's "Close tabs to the left / right" and "Close other tabs" go
  by the phone's strip, so they close the tabs the user sees: the phone
  closes them one by one. If one fails, the ones before it stay closed.
- Rejected: reordering on the Mac within a pane (needs the bridge to report
  panes, and a drop across a pane would be refused for no visible reason),
  and across panes (it would rearrange the Mac's splits from a phone drag).
