// A fake cmux control socket for the mock Mac: answers the socket methods
// the bridge forwards from [world], in cmux's newline-delimited JSON, plus
// the `list_status` text command. Anything else gets an empty result.

import fs from 'node:fs';
import net from 'node:net';

export function startFakeCmux(socketPath, world) {
  const handlers = {
    'system.ping': () => ({ pong: true }),
    'mobile.workspace.list': () => world.listWorkspaces(),
    'workspace.list': () => world.listWorkspaces(),
    'extension.sidebar.snapshot': () => world.sidebar(),
    'notification.list': () => ({ notifications: world.notifications() }),
    'terminal.replay': (p) => world.replay(p.surface_id) ?? { error: 'unknown surface' },
    'surface.input_state': (p) => world.inputState(p.surface_id),
    'surface.send_text': (p) => (world.typeText(p.surface_id, String(p.text ?? '')), {}),
    'terminal.paste': (p) => (world.typeText(p.surface_id, String(p.text ?? '')), {}),
    // Like cmux, Pin answers with the tab's new state.
    'tab.action': (p) =>
      p.action === 'pin' || p.action === 'unpin' ? { pinned: p.action === 'pin' } : {},
    'surface.send_key': (p) => (world.pressKey(p.surface_id, String(p.key ?? '')), {}),
  };

  fs.rmSync(socketPath, { force: true });
  const server = net.createServer((sock) => {
    let buf = '';
    sock.setEncoding('utf8');
    sock.on('error', () => {});
    sock.on('data', (chunk) => {
      buf += chunk;
      let nl;
      while ((nl = buf.indexOf('\n')) >= 0) {
        const line = buf.slice(0, nl);
        buf = buf.slice(nl + 1);
        if (line.startsWith('auth ')) {
          sock.write('OK\n');
          continue;
        }
        const status = /^list_status --tab=(\S+)/.exec(line);
        if (status) {
          const lines = world.statusLines(status[1]);
          sock.write((lines.length ? lines.join('\n') : 'No status entries') + '\n');
          continue;
        }
        let req;
        try {
          req = JSON.parse(line);
        } catch {
          continue;
        }
        // Notification events: accept the stream and never send any.
        if (req.method === 'events.stream') {
          sock.write(JSON.stringify({ id: req.id, ok: true, result: { streaming: true } }) + '\n');
          continue;
        }
        const result = handlers[req.method]?.(req.params ?? {}) ?? {};
        sock.write(JSON.stringify({ id: req.id, ok: true, result }) + '\n');
      }
    });
  });
  return new Promise((resolve) => server.listen(socketPath, () => resolve(server)));
}
