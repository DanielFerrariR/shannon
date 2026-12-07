# ADR-0012: A mock Mac for dev and the store images

- **Status:** Accepted
- **Date:** 2026-12-07

## Context

The store images were hand-made from real sessions: they showed real chats,
paths and themes, could not be made again, and fell behind the app. There
was also a demo video. Testing the app meant a real bridge, a scratch cmux
workspace and a throwaway token.

## Decision

- **`mock/`** is a mock Mac: a fake cmux socket (`fake-cmux.mjs`) answering
  from invented workspaces, Claude Code transcripts, screens and the
  Catppuccin themes (`world.mjs`, `transcripts.mjs`, `home/`), with the
  real, unchanged bridge in front of it on `127.0.0.1:7801` and a temporary
  home folder. The mock is mocked at the socket, so dev and the images go
  through the real bridge and app code.
- **dev and prod, no flavors.** `pnpm dev` builds the app with dart-defines
  from `app/env.dev.json` (`SHANNON_DEV_HOST/PORT/TOKEN`), and the app
  starts paired with the mock. Without them (every release build) it pairs
  with the user's Mac as before. The dev token only opens the local mock.
- **Web, for dev and images only.** The app has a web build that is never
  released. `pnpm mock:web` serves it from the same origin as the bridge's
  API, through a small proxy, so the bridge needs no CORS headers and its
  security boundary (ADR-0003) doesn't change. Plugins without web support
  are skipped with `kIsWeb`.
- **Store and README images** are made from the mock with Playwright:
  `store/capture.mjs` (8 scenes per store, at the Pixel 9 Pro XL and 6.9"
  iPhone sizes), `store/compose.mjs` (headline, drawn phone frame and
  status bar; with `--readme`, the README banner, the Play feature graphic
  and the README screenshots). `scripts/store-push.mjs` uploads them: Play
  through its API, the App Store through `asc`.
- **No video.** Clear screenshots are enough for the stores.
- **Credentials stay outside the repo**, which is public: the Play service
  account key is read from `SHANNON_PLAY_CREDENTIALS` (Liquify's by
  default); `asc` keeps its own. `credentials/` is gitignored.

## Consequences

- New screens can be shown in the images by adding to the mock and a scene;
  re-running gives the same images.
- Most app testing needs no cmux: `pnpm mock` and `pnpm dev`. Real terminal
  behaviour still needs a scratch cmux workspace.
- The mock must follow what the bridge reads from cmux; when the bridge
  starts calling a new socket method, the mock may need to answer it.
- Rejected: mocking inside the app (screens would skip the real bridge
  code), CORS in the bridge (more surface on the security boundary), and
  keeping the hand-made images.
