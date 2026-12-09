#!/usr/bin/env node
// The mock Mac (ADR-0012): a fake cmux socket with invented workspaces, the
// real bridge in front of it, and with --web the app's web build served from
// the same origin. The bridge is the one Homebrew installs, unchanged: only
// its home folder and socket are the mock's.
//
//   pnpm mock            bridge on 127.0.0.1:7801, for `pnpm dev`
//   pnpm mock --web      also the web build on 127.0.0.1:8090, proxying the API,
//                        an unpaired build under /unpaired/, and
//                        POST /__mock/select?ws=…&surface=… to pick what the
//                        Mac has open (the store captures use it)
//
// Runs until stopped; the temporary home is deleted on exit.

import { spawn } from 'node:child_process';
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { startFakeCmux } from './fake-cmux.mjs';
import { createWorld } from './world.mjs';

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const dev = JSON.parse(fs.readFileSync(path.join(root, 'app', 'env.dev.json'), 'utf8'));
const BRIDGE_PORT = Number(dev.SHANNON_DEV_PORT);
const WEB_PORT = 8090;
const web = process.argv.includes('--web');

const world = createWorld();
const socketPath = path.join(world.home, 'cmux.sock');
const fake = await startFakeCmux(socketPath, world);

const bridge = spawn(
  process.execPath,
  [
    path.join(root, 'bridge', 'cmux-bridge.mjs'),
    '--host',
    '127.0.0.1',
    '--port',
    String(BRIDGE_PORT),
    '--allow-non-tailnet',
  ],
  {
    env: {
      PATH: process.env.PATH,
      HOME: world.home,
      CMUX_SOCKET_PATH: socketPath,
      CMUX_BRIDGE_TOKEN: dev.SHANNON_DEV_TOKEN,
      CMUX_BRIDGE_CONFIG_DIR: path.join(world.home, '.config', 'cmux-bridge'),
      SHANNON_UPLOADS_DIR: path.join(world.home, 'uploads'),
      // Not this Mac's cmux and macOS colors: the defaults (cmux blue).
      SHANNON_DEFAULTS_DIR: path.join(world.home, 'Library', 'Preferences'),
    },
    stdio: ['ignore', 'pipe', 'pipe'],
  },
);
await new Promise((resolve, reject) => {
  let out = '';
  const onData = (d) => {
    out += d;
    if (out.includes('listening on')) resolve();
  };
  bridge.stdout.on('data', onData);
  bridge.stderr.on('data', onData);
  bridge.on('exit', (code) => reject(new Error(`bridge exited (${code}): ${out}`)));
});

let webServer = null;
if (web) webServer = serveWeb(path.join(root, 'app', 'build'));

console.log(
  `Mock Mac ready: bridge on http://127.0.0.1:${BRIDGE_PORT}${web ? `, web app on http://127.0.0.1:${WEB_PORT}` : ''}`,
);
console.log('Stop with Ctrl+C.');

let stopping = false;
function stop() {
  if (stopping) return;
  stopping = true;
  bridge.kill();
  fake.close();
  webServer?.close();
  fs.rmSync(world.home, { recursive: true, force: true });
  process.exit(0);
}
process.on('SIGINT', stop);
process.on('SIGTERM', stop);
bridge.on('exit', stop);

/** The web build, with the bridge's API on the same origin: no CORS needed. */
function serveWeb(buildDir) {
  const API =
    /^\/(health|rpc|state|theme|markdown|transcript|complete|events|upload|agent-icon|browser|phone-browser|window)(\/|$)/;
  const TYPES = {
    '.html': 'text/html',
    '.js': 'text/javascript',
    '.mjs': 'text/javascript',
    '.json': 'application/json',
    '.wasm': 'application/wasm',
    '.png': 'image/png',
    '.ttf': 'font/ttf',
    '.otf': 'font/otf',
    '.css': 'text/css',
    '.ico': 'image/x-icon',
  };
  const server = http.createServer((req, res) => {
    const url = new URL(req.url, 'http://x');
    if (url.pathname === '/__mock/select' && req.method === 'POST') {
      world.select(url.searchParams.get('ws'), url.searchParams.get('surface'));
      return res.writeHead(204).end();
    }
    if (API.test(url.pathname)) {
      const proxied = http.request(
        {
          host: '127.0.0.1',
          port: BRIDGE_PORT,
          path: req.url,
          method: req.method,
          headers: req.headers,
        },
        (r) => {
          res.writeHead(r.statusCode, r.headers);
          r.pipe(res);
        },
      );
      proxied.on('error', () => res.writeHead(502).end());
      req.pipe(proxied);
      return;
    }
    const unpaired = url.pathname.startsWith('/unpaired/');
    const dir = path.join(buildDir, unpaired ? 'web-unpaired' : 'web');
    const rel = unpaired ? url.pathname.slice('/unpaired'.length) : url.pathname;
    let file = path.normalize(path.join(dir, decodeURIComponent(rel)));
    if (!file.startsWith(dir)) return res.writeHead(403).end();
    if (!fs.existsSync(file) || fs.statSync(file).isDirectory())
      file = path.join(dir, 'index.html');
    if (!fs.existsSync(file))
      return res.writeHead(404).end('Build the web app first: pnpm web:build');
    res.writeHead(200, {
      'content-type': TYPES[path.extname(file)] ?? 'application/octet-stream',
      'cache-control': 'no-store',
    });
    fs.createReadStream(file).pipe(res);
  });
  server.listen(WEB_PORT, '127.0.0.1');
  return server;
}
