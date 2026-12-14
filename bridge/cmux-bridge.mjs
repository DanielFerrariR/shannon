#!/usr/bin/env node
// cmux-bridge: exposes a small, allowlisted slice of the cmux control socket
// over HTTP so the Android app can reach it across a Tailscale tailnet.
//
// Security model:
//   * listens only on the Tailscale address (100.64.0.0/10 / fd7a:115c:a1e0::/48)
//   * rejects peers that are not tailnet addresses
//   * every request needs `Authorization: Bearer <token>`
//   * only allowlisted socket methods are forwarded; arbitrary JS / file reads are never exposed
//   * for the compose box it lists command names and a project's file names
//     (never contents), and keeps attachments from the phone in one uploads
//     folder, the only place it writes (see composer.mjs)
//
// No dependencies: Node >= 18.

import http from 'node:http';
import net from 'node:net';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { PhoneBrowser, parseClip } from './phone-browser.mjs';
import * as composer from './composer.mjs';
import { readAppearance } from './appearance.mjs';
import { readMacThemes } from './themes.mjs';
import { addAgentIcons, agentIcon } from './agent-icons.mjs';
import { SocketConnection, SocketPool } from './cmux-socket.mjs';
import * as socket from './cmux-socket.mjs';
import * as transcript from './transcript.mjs';
import { ALLOWED_METHODS } from './allowlist.mjs';
import { encodeJson } from './wire.mjs';
import { httpError, num } from './http-errors.mjs';
import { macBrowser } from './mac-browser.mjs';
import {
  findTailscaleIPv4,
  isTailnetAddress,
  parseArgs,
  resolveSocketPassword,
  resolveSocketPath,
  resolveToken,
} from './config.mjs';

// The release version, as in app/pubspec.yaml: the release check keeps
// them equal.
const VERSION = '1.0.39';
function log(...args) {
  console.log(new Date().toISOString(), ...args);
}

const args = parseArgs(process.argv.slice(2));

const SOCKET_PATH = resolveSocketPath(args);
const TOKEN = resolveToken();
const PORT = Number(args.port || process.env.CMUX_BRIDGE_PORT || 7799);
const ALLOW_NON_TAILNET =
  args['allow-non-tailnet'] === 'true' || process.env.CMUX_BRIDGE_ALLOW_NON_TAILNET === '1';

socket.configure({ socketPath: SOCKET_PATH, password: resolveSocketPassword, log });
const pool = new SocketPool(4);
const cmux = (method, params, timeoutMs) => pool.call(method, params, timeoutMs);

const macBrowserAction = macBrowser(cmux);
const phoneBrowser = new PhoneBrowser({
  macUrl: async (surfaceId) =>
    (await cmux('browser.url.get', { surface_id: surfaceId }))?.url ?? null,
  log,
});
for (const sig of ['SIGTERM', 'SIGINT']) {
  process.on(sig, () => {
    phoneBrowser.close();
    process.exit(0);
  });
}
process.on('exit', () => phoneBrowser.close());

// ---------------------------------------------------------------------------
// Theme cache: terminal.replay responses carry the live cmux terminal theme.
// ---------------------------------------------------------------------------

let theme = null; // { revision, theme }
const sseClients = new Set();

function noteTheme(result) {
  const grid = result && result.render_grid;
  if (!grid || !grid.terminal_theme) return;
  const t = grid.terminal_theme;
  const key = JSON.stringify([
    t.background,
    t.foreground,
    t.cursor,
    (t.palette || []).slice(0, 16),
  ]);
  if (!theme || theme.key !== key) {
    theme = {
      key,
      revision: grid.terminal_theme_revision ?? null,
      theme: t,
      updated_at: new Date().toISOString(),
    };
    broadcast('theme', { theme: t, revision: theme.revision });
  }
}

async function refreshThemeFromAnyTerminal() {
  try {
    const list = await cmux('mobile.workspace.list', {});
    for (const ws of list.workspaces || []) {
      for (const t of ws.terminals || []) {
        if (!t.is_ready) continue;
        const r = await cmux('terminal.replay', { surface_id: t.id }, 8000);
        noteTheme(r);
        return;
      }
    }
  } catch (e) {
    log('theme refresh failed:', e.message);
  }
}

// ---------------------------------------------------------------------------
// Events: subscribe to cmux notification events and fan out over SSE.
// ---------------------------------------------------------------------------

function broadcast(event, data) {
  const payload = `event: ${event}\ndata: ${JSON.stringify(data)}\n\n`;
  for (const res of sseClients) {
    try {
      res.write(payload);
    } catch {
      sseClients.delete(res);
    }
  }
}

let lastEventSeq = null;
let eventsConn = null;

async function startEventStream() {
  const conn = new SocketConnection('events');
  eventsConn = conn;
  const retry = 2000;
  const restart = () => {
    if (eventsConn !== conn) return;
    eventsConn = null;
    setTimeout(startEventStream, retry);
  };
  conn.onClose = restart;
  try {
    await conn.ensure();
  } catch (e) {
    log('events: connect failed:', e.message);
    restart();
    return;
  }
  conn.lineHandler = (line) => {
    let frame;
    try {
      frame = JSON.parse(line);
    } catch {
      return;
    }
    if (frame.ok === false) {
      log('events: stream refused:', JSON.stringify(frame.error || frame));
      return;
    }
    if (frame.type !== 'event') return;
    if (typeof frame.seq === 'number') lastEventSeq = frame.seq;
    handleEvent(frame).catch((e) => log('events: handler error', e.message));
  };
  const params = { include_heartbeats: false, categories: ['notification'] };
  if (lastEventSeq != null) params.after_seq = lastEventSeq;
  conn.sock.write(JSON.stringify({ id: 'events-1', method: 'events.stream', params }) + '\n');
  log('events: subscribed to notification events');
}

const recentNotificationIds = new Set();

async function handleEvent(frame) {
  const name = frame.name || '';
  if (name === 'notification.created') {
    const id = frame.payload && frame.payload.notification_id;
    if (!id || recentNotificationIds.has(id)) return;
    recentNotificationIds.add(id);
    if (recentNotificationIds.size > 500)
      recentNotificationIds.delete(recentNotificationIds.values().next().value);
    // The event stream redacts title/body; fetch the full record.
    let n = null;
    try {
      const list = await cmux('notification.list', {});
      n = (list.notifications || []).find((x) => x.id === id) || null;
    } catch {
      /* fall through with partial info */
    }
    broadcast('notification', {
      id,
      title: n?.title ?? null,
      subtitle: n?.subtitle ?? null,
      body: n?.body ?? null,
      tab_title: n?.tab_title ?? null,
      workspace_id: n?.workspace_id ?? frame.workspace_id ?? null,
      surface_id: n?.surface_id ?? frame.surface_id ?? null,
      created_at: n?.created_at ?? frame.occurred_at,
    });
  } else if (name.startsWith('notification.')) {
    broadcast('notification_state', {
      name,
      workspace_id: frame.workspace_id ?? null,
      surface_id: frame.surface_id ?? null,
    });
  }
}

// ---------------------------------------------------------------------------
// Helpers for markdown & browser tabs
// ---------------------------------------------------------------------------

/**
 * The folder a terminal works in: its Claude session's cwd when one is
 * running there, else its workspace's directory.
 */
async function readTranscript(surfaceId, since, agent) {
  const found = await findSurface(surfaceId);
  if (!found || found.surface.kind !== 'terminal') throw httpError(404, 'terminal not found');
  return transcript.read(found.surface.surface_id || surfaceId, since, agent);
}

async function surfaceCwd(surfaceId) {
  const found = await findSurface(surfaceId);
  if (!found || found.surface.kind !== 'terminal') throw httpError(404, 'terminal not found');
  try {
    const data = JSON.parse(fs.readFileSync(transcript.CLAUDE_SESSIONS_FILE, 'utf8'));
    const want = String(found.surface.surface_id || surfaceId).toUpperCase();
    const active = Object.entries(data.activeSessionsBySurface || {}).find(
      ([k]) => k.toUpperCase() === want,
    )?.[1];
    const sessionId = typeof active === 'string' ? active : active?.sessionId;
    const cwd = sessionId ? data.sessions?.[sessionId]?.cwd : null;
    if (typeof cwd === 'string' && path.isAbsolute(cwd)) return cwd;
  } catch {
    /* fall back to the terminal's directory */
  }
  // Only workspaces report a directory: the focused terminal's.
  const cwd = found.surface.current_directory || found.ws.current_directory;
  return typeof cwd === 'string' && path.isAbsolute(cwd) ? cwd : null;
}

// Lists change rarely and the phone asks each time a picker opens.
const completionCache = new Map();

async function completions(surfaceId, kind) {
  const cwd = await surfaceCwd(surfaceId);
  const key = `${kind}:${cwd}`;
  const hit = completionCache.get(key);
  if (hit && Date.now() - hit.at < 15000) return hit.value;
  let value;
  if (kind === 'commands') value = { cwd, commands: composer.listCommands(cwd) };
  else if (kind === 'files') value = { cwd, ...composer.listFiles(cwd) };
  else throw httpError(400, 'kind must be commands or files');
  completionCache.set(key, { at: Date.now(), value });
  return value;
}

function readRaw(req, limit) {
  return new Promise((resolve, reject) => {
    let size = 0;
    const chunks = [];
    req.on('data', (c) => {
      size += c.length;
      if (size > limit) {
        reject(httpError(413, `file too large (limit ${Math.round(limit / 1048576)} MB)`));
        req.destroy();
        return;
      }
      chunks.push(c);
    });
    req.on('end', () => resolve(Buffer.concat(chunks)));
    req.on('error', reject);
  });
}

async function findSurface(surfaceId) {
  const list = await cmux('mobile.workspace.list', {});
  for (const ws of list.workspaces || []) {
    for (const s of ws.surfaces || []) {
      if (s.surface_id === surfaceId) return { ws, surface: s };
    }
  }
  return null;
}

const MARKDOWN_EXT = new Set(['.md', '.markdown', '.mdx', '.mdown', '.txt']);

async function readMarkdown(surfaceId) {
  const found = await findSurface(surfaceId);
  if (!found) throw httpError(404, 'surface not found');
  const p = found.surface.file_path;
  if (!p) throw httpError(404, 'surface has no file');
  if (!MARKDOWN_EXT.has(path.extname(p).toLowerCase())) throw httpError(403, 'not a markdown file');
  const st = fs.statSync(p);
  if (st.size > 2 * 1024 * 1024) throw httpError(413, 'file too large');
  return {
    path: homeShort(p),
    title: found.surface.title,
    mtime_ms: st.mtimeMs,
    content: fs.readFileSync(p, 'utf8'),
  };
}

/** A path under the home folder as ~/…, the way the phone shows it. */
function homeShort(p) {
  const home = os.homedir();
  return p === home || p.startsWith(home + path.sep) ? '~' + p.slice(home.length) : p;
}

// ---------------------------------------------------------------------------
// HTTP server
// ---------------------------------------------------------------------------

function sendJson(res, status, obj) {
  const out = encodeJson(res.req, status, obj);
  res.writeHead(out.status, out.headers);
  res.end(out.body);
}

function readBody(req, limit = 1024 * 1024) {
  return new Promise((resolve, reject) => {
    let size = 0;
    const chunks = [];
    req.on('data', (c) => {
      size += c.length;
      if (size > limit) {
        reject(httpError(413, 'body too large'));
        req.destroy();
        return;
      }
      chunks.push(c);
    });
    req.on('end', () => {
      if (!chunks.length) return resolve({});
      try {
        resolve(JSON.parse(Buffer.concat(chunks).toString('utf8')));
      } catch {
        reject(httpError(400, 'invalid JSON body'));
      }
    });
    req.on('error', reject);
  });
}

function authorized(req) {
  const h = req.headers.authorization || '';
  const m = /^Bearer\s+(.+)$/i.exec(h);
  if (!m) return false;
  const a = Buffer.from(m[1].trim());
  const b = Buffer.from(TOKEN);
  return a.length === b.length && crypto.timingSafeEqual(a, b);
}

// Sidebar status entries ("claude-code · Reading …", "Running", "Idle") only
// come from the socket's text command `list_status`, which answers in lines:
// `key=value icon=… color=… priority=…`, or "No status entries".
function listStatus(workspaceId) {
  return new Promise((resolve) => {
    const s = net.createConnection(SOCKET_PATH);
    const password = resolveSocketPassword();
    let buf = '';
    let sent = false;
    let idle = null;
    const finish = () => {
      s.destroy();
      resolve(parseStatusLines(buf));
    };
    const send = () => {
      sent = true;
      buf = '';
      s.write(`list_status --tab=${workspaceId}\n`);
    };
    s.setEncoding('utf8');
    s.on('error', () => resolve([]));
    s.on('connect', () => (password ? s.write(`auth ${password}\n`) : send()));
    s.on('data', (chunk) => {
      if (!sent) {
        if (chunk.includes('\n')) send();
        return;
      }
      buf += chunk;
      clearTimeout(idle);
      idle = setTimeout(finish, 60);
    });
    setTimeout(finish, 3000).unref();
  });
}

const STATUS_ATTRS = /\s(icon|color|priority|work|url|format)=(\S+)/g;

function parseStatusLines(text) {
  const out = [];
  for (const raw of text.split('\n')) {
    const line = raw.trimEnd();
    const eq = line.indexOf('=');
    if (eq <= 0 || line.startsWith('ERROR') || line.startsWith('No status')) continue;
    const key = line.slice(0, eq);
    let rest = line.slice(eq + 1);
    const attrs = {};
    // Attributes trail the value; peel them off from the end.
    let m;
    const found = [...rest.matchAll(STATUS_ATTRS)];
    if (found.length) {
      const first = found[0].index;
      for (m of found) attrs[m[1]] = m[2];
      rest = rest.slice(0, first);
    }
    out.push({
      key,
      value: rest.trim(),
      icon: attrs.icon ?? null,
      color: attrs.color ?? null,
      // An agent's state (running, idle…); cmux draws running in its accent.
      work: attrs.work ?? null,
      priority: attrs.priority ? Number(attrs.priority) : 0,
    });
  }
  return out.sort((a, b) => b.priority - a.priority);
}

/** Everything the phone's home screen shows, in one round trip. */
async function readState() {
  const [workspaces, sidebar, notifications] = await Promise.all([
    cmux('mobile.workspace.list', {}),
    cmux('extension.sidebar.snapshot', {}).catch(() => null),
    cmux('notification.list', {}).catch(() => ({ notifications: [] })),
  ]);
  if (!theme) await refreshThemeFromAnyTerminal();
  const ids = (workspaces?.workspaces || []).map((w) => w.id).filter(Boolean);
  const statuses = Object.fromEntries(
    await Promise.all(ids.map(async (id) => [id, await listStatus(id)])),
  );
  return {
    workspaces: await addAgentIcons(workspaces),
    sidebar,
    statuses,
    notifications: notifications.notifications || [],
    theme: theme?.theme ?? null,
    appearance: readAppearance(),
    mac_themes: readMacThemes(),
  };
}

/** GET /agent-icon: a tab's agent logo, from the cmux app on this Mac. */
async function sendAgentIcon(res, q) {
  const png = await agentIcon(q.get('name') ?? '', {
    dark: q.get('dark') === '1',
    px: q.get('px'),
  });
  if (!png) throw httpError(404, 'no such agent icon');
  res.writeHead(200, { 'content-type': 'image/png', 'cache-control': 'private, max-age=86400' });
  res.end(png);
}

/** POST /browser/*: drives the Mac's own browser tab (see mac-browser.mjs). */
async function browserAction(p, body) {
  const sid = body.surface_id;
  if (typeof sid !== 'string' || !sid) throw httpError(400, 'surface_id required');
  const found = await findSurface(sid);
  if (!found || found.surface.kind !== 'browser') throw httpError(404, 'browser surface not found');
  return macBrowserAction(p, sid, body);
}

/** POST /phone-browser/*: the phone's own phone-sized copy of a browser tab (see phone-browser.mjs). */
async function phoneBrowserAction(p, body) {
  const sid = body.surface_id;
  if (typeof sid !== 'string' || !sid) throw httpError(400, 'surface_id required');
  const found = await findSurface(sid);
  if (!found || found.surface.kind !== 'browser') throw httpError(404, 'browser surface not found');
  switch (p) {
    case '/phone-browser/shot':
      return phoneBrowser.shot(sid, {
        width: num(body.width, 'width'),
        height: num(body.height, 'height'),
        dpr: body.dpr,
      });
    case '/phone-browser/capture': {
      // Saved with the phone's attachments, the only folder the bridge
      // writes to; the phone copies the path, to paste into a message.
      let clip;
      try {
        clip = parseClip(body.clip);
      } catch (e) {
        throw httpError(400, e.message);
      }
      const png = await phoneBrowser.capture(sid, clip);
      const saved = composer.saveUpload(clip ? 'section.png' : 'page.png', png);
      log(`browser screenshot: ${saved.name} (${saved.size} bytes)`);
      return { path: saved.path };
    }
    case '/phone-browser/touch':
      return phoneBrowser.touch(sid, body.type, num(body.x ?? 0, 'x'), num(body.y ?? 0, 'y'));
    case '/phone-browser/tap':
      return phoneBrowser.tap(sid, num(body.x, 'x'), num(body.y, 'y'));
    case '/phone-browser/scroll':
      return phoneBrowser.scroll(sid, num(body.dx ?? 0, 'dx'), num(body.dy ?? 0, 'dy'));
    case '/phone-browser/type':
      return phoneBrowser.type(sid, body.text);
    case '/phone-browser/key':
      return phoneBrowser.key(sid, body.key);
    case '/phone-browser/nav':
      return phoneBrowser.nav(sid, body.action, body.url);
    default:
      throw httpError(404, 'unknown phone browser action');
  }
}

/**
 * GET /phone-browser/stream: the copy's frames as server-sent events
 * ("frame", and "info" with its URL, title and focus), until the phone goes
 * away. Each frame waits for the last one to be sent.
 */
async function openBrowserStream(req, res, q) {
  const sid = q.get('surface_id');
  if (!sid) throw httpError(400, 'surface_id required');
  const found = await findSurface(sid);
  if (!found || found.surface.kind !== 'browser') throw httpError(404, 'browser surface not found');
  const size = {
    width: num(q.get('width'), 'width'),
    height: num(q.get('height'), 'height'),
    dpr: Number(q.get('dpr')) || 2,
  };
  let closed = false;
  const send = (event, data) =>
    new Promise((resolve) => {
      if (closed) return resolve();
      if (res.write(`event: ${event}\ndata: ${JSON.stringify(data)}\n\n`)) resolve();
      else res.once('drain', resolve);
    });
  res.writeHead(200, {
    'content-type': 'text/event-stream',
    'cache-control': 'no-store',
    connection: 'keep-alive',
    'x-accel-buffering': 'no',
  });
  let stop = null;
  const ping = setInterval(() => send('ping', {}), 20000);
  req.on('close', () => {
    closed = true;
    clearInterval(ping);
    stop?.();
    res.emit('drain'); // release a frame waiting on a dead connection
  });
  try {
    stop = await phoneBrowser.stream(sid, size, {
      onFrame: (frame) => send('frame', frame),
      onInfo: (info) => send('info', info),
    });
    if (closed) stop();
  } catch (e) {
    await send('error', { message: e.message });
    res.end();
  }
}

/** GET /health: whether cmux answers, and this Mac's name. */
async function health() {
  let cmuxOk = false;
  try {
    cmuxOk = !!(await cmux('system.ping', {}, 3000))?.pong;
  } catch {
    /* report below */
  }
  return { cmux: cmuxOk, host: os.hostname() };
}

/** POST /window/shot: the whole cmux window, as a JPEG. */
async function windowShot() {
  const r = await cmux(
    'window.screenshot',
    { format: 'jpg', quality: 0.7, max_width: 1600 },
    15000,
  );
  let b64 = r?.png_base64 || r?.jpg_base64 || r?.image_base64 || r?.base64 || null;
  const file = r?.path || r?.out || null;
  if (!b64 && file && fs.existsSync(file)) {
    b64 = fs.readFileSync(file).toString('base64');
  }
  if (file && file.startsWith(os.tmpdir())) fs.rm(file, { force: true }, () => {});
  return { image_base64: b64 };
}

/** GET /events: the server-sent event stream, until the phone goes away. */
function openEvents(req, res) {
  res.writeHead(200, {
    'content-type': 'text/event-stream',
    'cache-control': 'no-store',
    connection: 'keep-alive',
    'x-accel-buffering': 'no',
  });
  res.write(
    `event: hello\ndata: ${JSON.stringify({ version: VERSION, theme: theme?.theme ?? null })}\n\n`,
  );
  sseClients.add(res);
  const ping = setInterval(() => res.write(`event: ping\ndata: {}\n\n`), 20000);
  req.on('close', () => {
    clearInterval(ping);
    sseClients.delete(res);
  });
}

async function route(req, res) {
  const url = new URL(req.url, 'http://bridge');
  const p = url.pathname;

  if (p === '/health' && req.method === 'GET') {
    return sendJson(res, 200, { ok: true, version: VERSION, ...(await health()) });
  }

  if (p === '/rpc' && req.method === 'POST') {
    const body = await readBody(req);
    const method = body.method;
    if (typeof method !== 'string' || !ALLOWED_METHODS.has(method)) {
      return sendJson(res, 403, {
        ok: false,
        error: { code: 'forbidden', message: `method not allowed: ${method}` },
      });
    }
    const params = body.params && typeof body.params === 'object' ? body.params : {};
    const result = await cmux(method, params, method === 'terminal.replay' ? 10000 : 15000);
    if (method === 'terminal.replay') noteTheme(result);
    return sendJson(res, 200, { ok: true, result });
  }

  if (p === '/state' && req.method === 'GET') {
    return sendJson(res, 200, { ok: true, result: await readState() });
  }

  if (p === '/theme' && req.method === 'GET') {
    if (!theme || url.searchParams.get('refresh') === '1') await refreshThemeFromAnyTerminal();
    return sendJson(res, 200, {
      ok: true,
      result: { theme: theme?.theme ?? null, revision: theme?.revision ?? null },
    });
  }

  if (p === '/markdown' && req.method === 'GET') {
    const sid = url.searchParams.get('surface_id');
    if (!sid) throw httpError(400, 'surface_id required');
    return sendJson(res, 200, { ok: true, result: await readMarkdown(sid) });
  }

  if (p === '/transcript' && req.method === 'GET') {
    const sid = url.searchParams.get('surface_id');
    if (!sid) throw httpError(400, 'surface_id required');
    return sendJson(res, 200, {
      ok: true,
      result: await readTranscript(
        sid,
        url.searchParams.get('since'),
        url.searchParams.get('agent'),
      ),
    });
  }

  if (p === '/complete' && req.method === 'GET') {
    const sid = url.searchParams.get('surface_id');
    if (!sid) throw httpError(400, 'surface_id required');
    return sendJson(res, 200, {
      ok: true,
      result: await completions(sid, url.searchParams.get('kind')),
    });
  }

  // Attachments from the phone: the body is the file itself.
  if (p === '/upload' && req.method === 'POST') {
    const data = await readRaw(req, composer.UPLOAD_LIMIT);
    if (!data.length) throw httpError(400, 'empty file');
    const saved = composer.saveUpload(url.searchParams.get('name'), data);
    log(`upload: ${saved.name} (${saved.size} bytes)`);
    return sendJson(res, 200, { ok: true, result: saved });
  }

  if (p === '/upload/delete' && req.method === 'POST') {
    const body = await readBody(req);
    return sendJson(res, 200, { ok: true, result: { deleted: composer.deleteUpload(body.path) } });
  }

  // Thumbnails in the chat: only images, only from the uploads folder.
  if (p === '/upload/file' && req.method === 'GET') {
    const file = composer.uploadPath(url.searchParams.get('path'));
    const type = file && composer.IMAGE_TYPES[path.extname(file).toLowerCase()];
    if (!type) throw httpError(404, 'not an uploaded image');
    res.writeHead(200, { 'content-type': type, 'cache-control': 'private, max-age=86400' });
    fs.createReadStream(file).pipe(res);
    return;
  }

  if (p === '/agent-icon' && req.method === 'GET') return sendAgentIcon(res, url.searchParams);

  if (p.startsWith('/browser/') && req.method === 'POST') {
    return sendJson(res, 200, { ok: true, result: await browserAction(p, await readBody(req)) });
  }

  if (p === '/phone-browser/stream' && req.method === 'GET') {
    return openBrowserStream(req, res, url.searchParams);
  }

  if (p.startsWith('/phone-browser/') && req.method === 'POST') {
    return sendJson(res, 200, {
      ok: true,
      result: await phoneBrowserAction(p, await readBody(req)),
    });
  }

  if (p === '/window/shot' && req.method === 'POST') {
    return sendJson(res, 200, { ok: true, result: await windowShot() });
  }

  if (p === '/events' && req.method === 'GET') return openEvents(req, res);

  throw httpError(404, 'not found');
}

const server = http.createServer(async (req, res) => {
  const peer = req.socket.remoteAddress;
  if (!ALLOW_NON_TAILNET && !isTailnetAddress(peer)) {
    req.socket.destroy();
    return;
  }
  if (!authorized(req)) {
    return sendJson(res, 401, {
      ok: false,
      error: { code: 'unauthorized', message: 'missing or invalid token' },
    });
  }
  try {
    await route(req, res);
  } catch (e) {
    const status = e.status || (e.code === 'timeout' ? 504 : 502);
    if (!res.headersSent) {
      sendJson(res, status, {
        ok: false,
        error: { code: e.code || 'error', message: e.message, data: e.data ?? null },
      });
    } else {
      res.end();
    }
  }
});

// Keep idle connections longer than the phone does (Dart drops them after
// 15s). With Node's 5s, a phone on a slow link could reuse a connection the
// bridge was just closing, and the request failed with "Connection closed
// before full header was received".
server.keepAliveTimeout = 20000;

// ---------------------------------------------------------------------------
// Start
// ---------------------------------------------------------------------------

let host = args.host || process.env.CMUX_BRIDGE_HOST || null;
if (!host) {
  // Tailscale may still be starting at login; retry for a while.
  for (let i = 0; i < 30 && !host; i++) {
    host = findTailscaleIPv4();
    if (!host) await new Promise((r) => setTimeout(r, 2000));
  }
}
if (!host) {
  console.error(
    'Could not find a Tailscale IPv4 address. Is Tailscale connected? (or pass --host)',
  );
  process.exit(3);
}
if (!ALLOW_NON_TAILNET && !isTailnetAddress(host)) {
  console.error(
    `Refusing to listen on non-tailnet address ${host} (pass --allow-non-tailnet to override).`,
  );
  process.exit(3);
}

server.listen(PORT, host, () => {
  log(`cmux-bridge ${VERSION} listening on http://${host}:${PORT} (socket ${SOCKET_PATH})`);
});
server.on('error', (e) => {
  console.error('server error:', e.message);
  process.exit(4);
});

startEventStream();
refreshThemeFromAnyTerminal();
composer.pruneUploads();
setInterval(() => composer.pruneUploads(), 6 * 3600 * 1000).unref();
// Keep the theme fresh even when nobody is viewing a terminal (theme changes on the Mac).
setInterval(() => {
  if (sseClients.size > 0) refreshThemeFromAnyTerminal();
}, 5000).unref();

for (const sig of ['SIGINT', 'SIGTERM']) {
  process.on(sig, () => {
    log(`received ${sig}, exiting`);
    process.exit(0);
  });
}
