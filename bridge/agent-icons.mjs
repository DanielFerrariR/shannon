// Agent logos for the phone's tabs, read from the cmux app installed on this
// Mac: the same images cmux shows on its own tabs, so Shannon keeps none.
//
// cmux keeps them in its asset catalog as AgentIcons/<Name>. The names come
// from `assetutil`, and an image is drawn by macOS's own JavaScript
// (osascript), in light or dark, at the size the phone asks for. Only names
// in that catalog are drawn, and nothing else of the app is read.

import { execFile } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { CLAUDE_SESSIONS_FILE } from './transcript.mjs';

const PREFIX = 'AgentIcons/';
const MIN_PX = 16;
const MAX_PX = 192;

function cmuxApp() {
  const candidates = process.env.SHANNON_CMUX_APP
    ? [process.env.SHANNON_CMUX_APP]
    : ['/Applications/cmux.app', path.join(os.homedir(), 'Applications/cmux.app')];
  return candidates.find((app) => fs.existsSync(catalogOf(app))) ?? null;
}

const catalogOf = (app) => path.join(app, 'Contents/Resources/Assets.car');

function run(cmd, args) {
  return new Promise((resolve) => {
    execFile(cmd, args, { maxBuffer: 64 * 1024 * 1024, timeout: 15000 }, (err, out) =>
      resolve(err ? null : out),
    );
  });
}

// The catalog's names, read again when cmux is updated.
let names = { key: null, list: Promise.resolve([]) };

/** The agent icons cmux has, by name (`Claude`, `OpenCode`, ...). */
function agentIconNames() {
  const app = cmuxApp();
  let key = null;
  try {
    if (app) key = `${app}:${fs.statSync(catalogOf(app)).mtimeMs}`;
  } catch {
    key = null;
  }
  if (key !== names.key) {
    names = {
      key,
      list: key
        ? run('assetutil', ['--info', catalogOf(app)]).then(parseCatalog)
        : Promise.resolve([]),
    };
    rendered.clear();
  }
  return names.list;
}

/** The AgentIcons names in `assetutil --info` output. */
export function parseCatalog(json) {
  let entries;
  try {
    entries = JSON.parse(json ?? '');
  } catch {
    return [];
  }
  if (!Array.isArray(entries)) return [];
  const out = new Set();
  for (const e of entries) {
    const name = typeof e?.Name === 'string' ? e.Name : '';
    if (name.startsWith(PREFIX) && /^[A-Za-z0-9]+$/.test(name.slice(PREFIX.length))) {
      out.add(name.slice(PREFIX.length));
    }
  }
  return [...out].sort();
}

const squash = (s) => s.toLowerCase().replace(/[^a-z0-9]/g, '');

/**
 * The icon for a terminal's agent, as cmux reports it in `agent_source`
 * (`claude`, `codex`, `claude-code`, `hermes`), or null when cmux has none.
 */
export function iconFor(agentSource, available) {
  const src = squash(agentSource ?? '');
  if (!src) return null;
  const byName = available.map((n) => [squash(n), n]);
  return (
    byName.find(([k]) => k === src)?.[1] ??
    // `hermes` for HermesAgent, `claudecode` for Claude: the longest match.
    byName
      .filter(([k]) => k.startsWith(src) || src.startsWith(k))
      .sort((a, b) => b[0].length - a[0].length)[0]?.[1] ??
    null
  );
}

const alive = (pid) => {
  if (!Number.isInteger(pid) || pid <= 0) return false;
  try {
    process.kill(pid, 0);
    return true;
  } catch (e) {
    return e.code === 'EPERM';
  }
};

/**
 * The terminals (upper-case surface ids) where Claude is still open, from
 * cmux's Claude hook file: the surface's active session, its process alive.
 * cmux clears `agent_source` once Claude goes idle, though Claude still runs.
 */
export function liveClaudeSurfaces(data, isAlive = alive) {
  const out = new Set();
  for (const [surface, active] of Object.entries(data?.activeSessionsBySurface ?? {})) {
    const sessionId = typeof active === 'string' ? active : active?.sessionId;
    const rec = sessionId ? data.sessions?.[sessionId] : null;
    if (rec && isAlive(rec.pid)) out.add(surface.toUpperCase());
  }
  return out;
}

function readLiveClaudeSurfaces() {
  try {
    return liveClaudeSurfaces(JSON.parse(fs.readFileSync(CLAUDE_SESSIONS_FILE, 'utf8')));
  } catch {
    return new Set();
  }
}

/**
 * Adds `agent_icon` to each terminal of a `mobile.workspace.list` reply, and
 * `agent_source` to one where cmux dropped it but Claude still runs.
 */
export async function addAgentIcons(list) {
  const claude = readLiveClaudeSurfaces();
  const available = await agentIconNames();
  for (const ws of list?.workspaces ?? []) {
    for (const t of ws?.terminals ?? []) {
      if (!t) continue;
      if (!t.agent_source && claude.has(String(t.id ?? '').toUpperCase())) {
        t.agent_source = 'claude_code';
      }
      const icon = t.agent_source ? iconFor(String(t.agent_source), available) : null;
      if (icon) t.agent_icon = icon;
    }
  }
  return list;
}

// Draws one image of the catalog into a square PNG, as base64.
const DRAW = `
ObjC.import('AppKit');
function run(argv) {
  const [app, name, dark, px] = [argv[0], argv[1], argv[2] === '1', Number(argv[3])];
  const img = $.NSBundle.bundleWithPath(app).imageForResource('${PREFIX}' + name);
  if (!img || img.isNil()) return '';
  $.NSAppearance.setCurrentAppearance($.NSAppearance.appearanceNamed(
    dark ? 'NSAppearanceNameDarkAqua' : 'NSAppearanceNameAqua'));
  const rep = $.NSBitmapImageRep.alloc
    .initWithBitmapDataPlanesPixelsWidePixelsHighBitsPerSampleSamplesPerPixelHasAlphaIsPlanarColorSpaceNameBytesPerRowBitsPerPixel(
      null, px, px, 8, 4, true, false, 'NSDeviceRGBColorSpace', 0, 0);
  const ctx = $.NSGraphicsContext.graphicsContextWithBitmapImageRep(rep);
  $.NSGraphicsContext.saveGraphicsState;
  $.NSGraphicsContext.setCurrentContext(ctx);
  img.drawInRectFromRectOperationFractionRespectFlippedHints(
    $.NSMakeRect(0, 0, px, px), $.NSZeroRect, 2, 1, false, $());
  ctx.flushGraphics;
  $.NSGraphicsContext.restoreGraphicsState;
  return rep.representationUsingTypeProperties(4, $()).base64EncodedStringWithOptions(0).js;
}`;

const rendered = new Map();

/** A PNG of agent icon [name], [px] square, or null when cmux has none. */
export async function agentIcon(name, { dark = false, px = 48 } = {}) {
  const available = await agentIconNames();
  if (!available.includes(name)) return null;
  const size = Math.min(MAX_PX, Math.max(MIN_PX, Math.round(Number(px) || 48)));
  const key = `${name}:${dark ? 1 : 0}:${size}`;
  if (!rendered.has(key)) {
    const app = cmuxApp();
    rendered.set(
      key,
      run('osascript', ['-l', 'JavaScript', '-e', DRAW, app, name, dark ? '1' : '0', String(size)])
        .then((b64) => (b64?.trim() ? Buffer.from(b64.trim(), 'base64') : null))
        .then((png) => {
          if (!png) rendered.delete(key);
          return png;
        }),
    );
  }
  return rendered.get(key);
}
