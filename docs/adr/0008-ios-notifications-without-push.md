# ADR-0008: iOS notifications without push

- **Status:** Accepted
- **Date:** 2026-12-06

## Context

On Android, a foreground service keeps the `/events` stream to the bridge
open, so notifications arrive at once ([ADR-0004](0004-no-servers-no-google-push.md)).
iOS has no foreground services: it suspends an app's sockets soon after the
app leaves the screen. Instant background alerts on iOS need Apple Push
(APNs), which needs a sender holding the developer's APNs key: a relay server,
or that key shipped to every user's Mac. Both break ADR-0004.

## Decision

iOS uses the same notification task (`flutter_foreground_task`), with no
APNs:

- While Shannon is open or just backgrounded, the task's stream alerts at
  once, as on Android.
- In the background, iOS wakes the app for Background App Refresh (about 25
  seconds, every 15 minutes or more, when iOS chooses). The task sees its
  timer tick far later than due, reconnects, and the catch-up
  (`notification.list`) alerts what it missed.
- Coming back to the app does the same catch-up.

## Consequences

- iOS alerts can arrive many minutes late, or not until the app is opened
  (Low Power Mode, Background App Refresh off, or the app swiped away). The
  Settings screen and the README say so.
- No persistent notification and no battery-optimization prompt on iOS; the
  battery tile is hidden there.
- `PRIVACY.md` and the App Store privacy label state "no push service" for
  iOS too.
- Rejected: APNs through a relay (a server that sees notification metadata,
  and must be run and paid for); APNs sent from the Mac (every bridge would
  hold the developer's push key); `workmanager` (a second background
  mechanism next to the task we already have).
