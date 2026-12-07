# ADR-0014: The Mac's tab and workspace menus on the phone

- **Status:** Accepted
- **Date:** 2026-12-07

## Context

cmux's right-click menus on a tab and on a workspace hold most of what you
do with them: close the ones around it, move it, pin it, color it, mark it
read. The phone had a few of these items. It shows one tab at a time, has no
Mac windows and no Finder, and runs only what the bridge allows (ADR-0003),
so not every Mac item makes sense there. The Mac's notifications panel (the
bell) had no phone counterpart either: once a system alert was gone, only a
dot was left.

## Decision

- **Same menus, same order, same groups.** A long press opens a bottom
  sheet with the Mac's items, split by dividers where the Mac splits them.
  Tapping the selected tab does nothing, as on the Mac. Items that can't
  apply right now are dimmed, not hidden, as on the Mac. Submenus (Move tab, Move to group, Workspace
  color, Notifications) open a second sheet.
- **Through cmux's own menu actions.** `tab.action` and `workspace.action`
  do what the Mac's menus do; `surface.move` moves a tab to another
  workspace; `notification.dismiss` clears one notification. The bridge
  allows these four. None runs code or reads files.
- **Tab menu on the phone:** Rename; Close, Close to the left, Close to the
  right, Close others, Move tab (new workspace or any other); New terminal
  or browser tab to the right; Mark as read or unread; Copy IDs. Plus the phone's own Fit to phone.
- **Workspace menu on the phone:** Pin or Unpin; New group from workspace;
  Move to group; Remove from group (the phone's own); Rename; Edit
  description; Workspace color (clear, a custom `#RRGGBB`, or cmux's 16
  named colors); Move up, down, to top; Close, Close others, below, above; Mark as read or unread;
  Clear latest notification; Notifications; Copy workspace ID; Show on Mac.
- **A bell at the top of the sidebar** (where the Mac has it, over its
  sidebar) opens the notifications, newest first, like the Mac's panel:
  Jump to latest, Clear all, tap to open the tab, swipe to clear one. The
  bell and the menu button both carry the unread dot.
- **Not on the phone:**
  - *Move to left or right pane, Full width tab, Fork conversation to the
    right or to…*: they arrange panes side by side, and the phone shows one
    tab at a time. Fork could come back as "fork to a new tab" one day.
  - *Pin tab*: cmux doesn't report which tabs are pinned, so the phone
    could neither show the pin nor say "Pin" or "Unpin" right. Workspaces
    keep Pin: cmux reports theirs.
  - *Move workspace to window, Show in Finder*: no Mac windows or Finder on
    the phone.
  - *Mute workspace notifications*: cmux has no socket method for it.
  - *Copy workspace link*: the link opens only on the Mac.
  - From the Mac's **+** menu over the sidebar, *Save workspace as layout*
    and *Actions · cmux.json*: they write or open cmux's config, which the
    bridge never touches (ADR-0003). Its New workspace and New tab items
    are on the phone already (the sidebar's New workspace, the app bar's
    new tab buttons).
  - The Mac's *back and forward* arrows, through the workspaces and tabs
    you visited: the phone's back gesture closes sheets and the sidebar,
    and a second history would compete with it.
  - *Forward notifications to my iPhone*: the phone is where they go
    already; turning them on or off is in Settings, next to the bell.

## Consequences

- cmux doesn't report which tabs are marked unread by hand, so the tab
  menu offers "Mark as read" or "unread" by the tab's notifications.
- "To the left" and "to the right" follow cmux, within the tab's pane. The
  phone's strip lists panes one after another, so a tab with nothing beside
  it on the phone has nothing beside it on the Mac either.
- An older bridge refuses the new methods with 403; the app then asks for a
  bridge update instead of showing the error.
