# ADR-0017: Agent logos come from the Mac's cmux

- **Status:** Accepted
- **Date:** 2026-12-09

## Context

cmux marks a tab running a coding agent with that agent's logo (Claude,
Codex, OpenCode and about fifteen more). The phone showed Claude's only, drawn
from a public-domain outline, and the plain terminal icon for every other
agent.

Shipping the logos in the app is a poor fit: cmux's images are GPL and the
logos belong to their companies, while Shannon is MIT. Public-domain outlines
exist for fewer than half of them, in one color, and some differ from the
icons cmux uses.

## Decision

The bridge serves the logos from the cmux app installed on the Mac
(`bridge/agent-icons.mjs`):

- It reads the names of cmux's `AgentIcons/<Name>` images with `assetutil`,
  and adds `agent_icon` to each terminal in `/state` whose `agent_source`
  matches one.
- `GET /agent-icon?name=&dark=&px=` draws that image, in light or dark, at
  the size asked for, with macOS's own JavaScript (`osascript`). Only names
  from the catalog are drawn, and nothing else of the app is read.
- The app shows it on the tab. It keeps its drawn Claude logo, and the
  terminal icon for other agents, for an older bridge, an agent cmux has no
  logo for, or an image that fails to load.

## Consequences

- The phone shows exactly what cmux shows, including new agents and new
  logos after a cmux update, with no Shannon release and no logos in the
  repository.
- `AgentIcons/` is cmux's internal naming, not an interface: if cmux renames
  it, tabs quietly fall back as above.
- No "update the bridge" message for the missing endpoint, unlike other new
  endpoints: an older bridge sends no `agent_icon`, so the app never asks it.
- The bridge still needs no runtime dependencies; `assetutil` and `osascript`
  come with macOS.
