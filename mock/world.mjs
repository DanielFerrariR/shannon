// The mock Mac's cmux: invented workspaces, tabs, screens and Claude
// sessions about a made-up project. Everything lives in a temporary home, so
// the real bridge reads it as it would read the real ~/.claude and cmux files.

import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { readMacThemes } from '../bridge/themes.mjs';
import { plainText, replay } from './grid.mjs';
import { exchange, landingPage, offlineSync, pushAlerts, toJsonl } from './transcripts.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));

const id = (n) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
export const IDS = {
  groupTidepool: id(1),
  wsSync: id(10),
  wsPush: id(20),
  wsSite: id(30),
  wsDotfiles: id(40),
  claudeSync: id(11),
  planSync: id(12),
  testsSync: id(13),
  claudePush: id(21),
  claudeSite: id(31),
  devSite: id(32),
  shellDotfiles: id(41),
};

const RULE = '{dim}' + '─'.repeat(98) + '{/}';

/** The bottom of a Claude Code screen: spinner line, input box, status. */
const claudeIdle = (spinner) => [
  '',
  `{3}✻{/} {dim}${spinner}{/}`,
  '',
  RULE,
  '❯ ',
  RULE,
  '  {dim}⏵⏵ accept edits on (shift+tab to cycle){/}',
];

const SCREENS = {
  [IDS.claudeSync]: [
    '{dim}╭───────────────────────────────────────────────╮{/}',
    '{dim}│{/} {#D97757}✻{/} Welcome to {b}Claude Code{/}                      {dim}│{/}',
    '{dim}╰───────────────────────────────────────────────╯{/}',
    '',
    '{2}⏺{/} All 42 tests pass. The freshness label still needs translating.',
    ...claudeIdle('Worked for 6m 12s'),
  ],
  [IDS.claudePush]: [
    '{2}⏺{/} Nothing to reuse. One decision before I start:',
    '',
    RULE,
    ' {4}☐ Delivery{/}',
    '',
    'Which push service should send the high-tide alerts?',
    '',
    '{4}❯ 1. Firebase Cloud Messaging{/}',
    '     {dim}Free, works on Android and iOS{/}',
    '  2. OneSignal',
    '     {dim}Hosted dashboard, free tier{/}',
    '  3. Self-hosted ntfy',
    '     {dim}No third party, needs a server{/}',
    '  4. Type something.',
    '',
    '{dim}Enter to select · ↑/↓ to navigate · Esc to cancel{/}',
  ],
  [IDS.claudeSite]: [
    '{2}⏺{/} Adding the chart component to the hero, fed by the public forecast API.',
    '',
    '{2}⏺{/} {b}Update{/}(src/pages/index.astro)',
    '  {dim}⎿{/}  Added 14 lines',
    '',
    '{3}✶{/} {3}Wiring the chart…{/} {dim}(esc to interrupt · 1m 48s){/}',
    '',
    RULE,
    '❯ ',
    RULE,
    '  {dim}⏵⏵ accept edits on (shift+tab to cycle){/}',
  ],
  [IDS.testsSync]: [
    '{4}~/code/tidepool{/} {5}offline-sync*{/} {2}❯{/} git status --short',
    ' {3}M{/} src/sync/cache.ts',
    ' {3}M{/} src/ui/TideChart.tsx',
    '{1}??{/} src/sync/reconnect.ts',
    '{1}??{/} test/reconnect.test.ts',
    '{4}~/code/tidepool{/} {5}offline-sync*{/} {2}❯{/} pnpm lint',
    '',
    '{2}✓{/} Found 0 warnings and 0 errors in 38 files {dim}(84ms){/}',
    '',
    '{4}~/code/tidepool{/} {5}offline-sync*{/} {2}❯{/} pnpm build',
    '',
    '{6}vite v6.2.1{/} {2}building for production...{/}',
    '{2}✓{/} 214 modules transformed.',
    '{dim}dist/{/}index.html                 {dim}0.62 kB{/}',
    '{dim}dist/{/}{6}assets/index-Cq3x9.css{/}     {dim}8.41 kB{/}',
    '{dim}dist/{/}{6}assets/index-B7d2k.js{/}    {dim}148.90 kB{/}',
    '{2}✓ built in 1.82s{/}',
    '',
    '{4}~/code/tidepool{/} {5}offline-sync*{/} {2}❯{/} pnpm test',
    '',
    ' {2}✓{/} test/cache.test.ts {dim}(18 tests){/} {dim}212ms{/}',
    ' {2}✓{/} test/reconnect.test.ts {dim}(9 tests){/} {dim}1.4s{/}',
    ' {2}✓{/} test/harmonics.test.ts {dim}(11 tests){/} {dim}96ms{/}',
    ' {2}✓{/} test/chart.test.ts {dim}(4 tests){/} {dim}340ms{/}',
    '',
    ' {b}Test Files{/}  {2}4 passed{/} (4)',
    '      {b}Tests{/}  {2}42 passed{/} (42)',
    '   {dim}Duration  2.31s{/}',
    '',
    '{4}~/code/tidepool{/} {5}offline-sync*{/} {2}❯{/} ',
  ],
  [IDS.devSite]: [
    '{4}~/code/tidepool-site{/} {5}main{/} {2}❯{/} pnpm dev',
    '',
    '  {2}{b}astro{/}  {2}v5.4.0{/} {dim}ready in 412 ms{/}',
    '',
    '  {2}┃{/} Local    {6}http://localhost:4321/{/}',
    '  {2}┃{/} Network  {dim}use --host to expose{/}',
    '',
    '{dim}09:31:02{/} {2}[200]{/} / {dim}18ms{/}',
    '{dim}09:31:40{/} {6}[hmr]{/} src/components/TideChart.astro',
  ],
  [IDS.shellDotfiles]: [
    '{4}~/dotfiles{/} {5}main{/} {2}❯{/} git status --short',
    ' {3}M{/} zsh/aliases.zsh',
    '{4}~/dotfiles{/} {5}main{/} {2}❯{/} ',
  ],
};

/** Builds the temporary home and the in-memory state the fake socket serves. */
export function createWorld() {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'shannon-mock-'));
  fs.cpSync(path.join(here, 'home'), home, { recursive: true });
  const project = path.join(home, 'code', 'tidepool');
  const site = path.join(home, 'code', 'tidepool-site');
  const dotfiles = path.join(home, 'dotfiles');
  fs.mkdirSync(path.join(site, 'src', 'pages'), { recursive: true });
  fs.writeFileSync(path.join(site, 'src', 'pages', 'index.astro'), '---\n---\n');
  fs.mkdirSync(path.join(dotfiles, 'zsh'), { recursive: true });
  fs.writeFileSync(path.join(dotfiles, 'zsh', 'aliases.zsh'), '');

  // Claude Code transcripts and cmux's record of which session runs where.
  const projects = path.join(home, '.claude', 'projects');
  const sessions = {};
  const active = {};
  const transcriptFile = {};
  for (const [surface, session, cwd, entries] of [
    [IDS.claudeSync, 'mock-session-sync', project, offlineSync()],
    [IDS.claudePush, 'mock-session-push', project, pushAlerts()],
    [IDS.claudeSite, 'mock-session-site', site, landingPage()],
  ]) {
    const dir = path.join(projects, cwd.replaceAll('/', '-'));
    fs.mkdirSync(dir, { recursive: true });
    const file = path.join(dir, `${session}.jsonl`);
    fs.writeFileSync(file, toJsonl(entries));
    sessions[session] = { sessionId: session, transcriptPath: file, cwd };
    active[surface] = session;
    transcriptFile[surface] = file;
  }
  fs.mkdirSync(path.join(home, '.cmuxterm'), { recursive: true });
  fs.writeFileSync(
    path.join(home, '.cmuxterm', 'claude-hook-sessions.json'),
    JSON.stringify({ activeSessionsBySurface: active, sessions }, null, 2),
  );

  const themes = readMacThemes(home);
  if (!themes) throw new Error('mock themes missing');
  const screens = structuredClone(SCREENS);
  const drafts = {};
  const asking = new Set([IDS.claudePush]);
  let revision = 1;

  // What the sidebar shows (it shortens /Users/<name> to ~); the files live in
  // the temporary home, which Claude sessions and tabs point at.
  const shown = (dir) => '/Users/you' + dir.slice(home.length);
  const terminal = (sid, state) => ({
    id: sid,
    agent_source: 'claude',
    agent_state: state,
    is_ready: true,
  });
  // What the Mac has open; the app starts there. Scenes change it.
  const selected = { ws: IDS.wsSync, surface: { [IDS.wsSync]: IDS.claudeSync } };
  const mark = (ws) => ({
    ...ws,
    is_selected: ws.id === selected.ws,
    surfaces: ws.surfaces.map((x) => ({
      ...x,
      is_focused: x.surface_id === (selected.surface[ws.id] ?? ws.surfaces[0].surface_id),
    })),
  });
  // The sidebar's order and groups, which the phone can rearrange.
  const order = [IDS.wsSync, IDS.wsPush, IDS.wsSite, IDS.wsDotfiles];
  const groupOf = { [IDS.wsSync]: IDS.groupTidepool, [IDS.wsPush]: IDS.groupTidepool };
  const members = (g) => order.filter((w) => groupOf[w] === g);
  const place = (wsId, at) => {
    order.splice(order.indexOf(wsId), 1);
    order.splice(Math.max(0, at), 0, wsId);
  };
  const workspaces = () => {
    const byId = Object.fromEntries(allWorkspaces().map((w) => [w.id, w]));
    return order.map((w) => ({ ...byId[w], group_id: groupOf[w] }));
  };
  const allWorkspaces = () => [
    {
      id: IDS.wsSync,
      title: 'Offline sync',
      current_directory: shown(project),
      group_id: IDS.groupTidepool,
      surfaces: [
        { surface_id: IDS.claudeSync, kind: 'terminal', title: 'Offline sync' },
        {
          surface_id: IDS.planSync,
          kind: 'markdown',
          title: 'PLAN.md',
          file_path: path.join(project, 'docs', 'PLAN.md'),
        },
        { surface_id: IDS.testsSync, kind: 'terminal', title: 'pnpm test' },
      ],
      terminals: [terminal(IDS.claudeSync, 'idle'), { id: IDS.testsSync, is_ready: true }],
    },
    {
      id: IDS.wsPush,
      title: 'Push alerts',
      current_directory: shown(project),
      group_id: IDS.groupTidepool,
      unread_count: asking.has(IDS.claudePush) ? 1 : 0,
      surfaces: [{ surface_id: IDS.claudePush, kind: 'terminal', title: 'Push alerts' }],
      terminals: [terminal(IDS.claudePush, asking.has(IDS.claudePush) ? 'needsInput' : 'idle')],
    },
    {
      id: IDS.wsSite,
      title: 'Landing page',
      current_directory: shown(site),
      surfaces: [
        { surface_id: IDS.claudeSite, kind: 'terminal', title: 'Landing page' },
        { surface_id: IDS.devSite, kind: 'terminal', title: 'pnpm dev' },
      ],
      terminals: [terminal(IDS.claudeSite, 'running'), { id: IDS.devSite, is_ready: true }],
    },
    {
      id: IDS.wsDotfiles,
      title: 'dotfiles',
      current_directory: shown(dotfiles),
      surfaces: [{ surface_id: IDS.shellDotfiles, kind: 'terminal', title: 'zsh' }],
      terminals: [{ id: IDS.shellDotfiles, is_ready: true }],
    },
  ];

  const statuses = {
    [IDS.wsSync]: ['claude-code=Idle icon=pause.circle.fill work=idle priority=5'],
    [IDS.wsPush]: [
      'claude-code=Needs input icon=bell.fill color=#4C8DFF work=needsInput priority=5',
    ],
    [IDS.wsSite]: ['claude-code=Running icon=bolt.fill color=#4C8DFF work=running priority=5'],
    [IDS.wsDotfiles]: [],
  };

  return {
    home,
    select: (wsId, surfaceId) => {
      selected.ws = wsId;
      if (surfaceId) selected.surface[wsId] = surfaceId;
    },
    listWorkspaces: () => ({
      workspaces: workspaces().map(mark),
      groups: [
        {
          id: IDS.groupTidepool,
          name: 'tidepool',
          anchor_workspace_id: IDS.wsSync,
          member_workspace_ids: members(IDS.groupTidepool),
          is_collapsed: false,
        },
      ],
    }),
    // Like cmux: a workspace moves before or after another, and one that
    // joins or leaves a group lands after the group's last member.
    reorder: ({ workspace_id: w, before_workspace_id: b, after_workspace_id: a }) => {
      if (!order.includes(w)) return;
      order.splice(order.indexOf(w), 1);
      const at = b ? order.indexOf(b) : a ? order.indexOf(a) + 1 : order.length;
      order.splice(at, 0, w);
    },
    addToGroup: ({ group_id: g, workspace_id: w }) => {
      const last = members(g)
        .filter((m) => m !== w)
        .at(-1);
      groupOf[w] = g;
      if (last) place(w, order.indexOf(last) + (order.indexOf(w) > order.indexOf(last) ? 1 : 0));
    },
    removeFromGroup: ({ workspace_id: w }) => {
      const g = groupOf[w];
      if (!g || w === IDS.wsSync) return;
      const last = members(g)
        .filter((m) => m !== w)
        .at(-1);
      delete groupOf[w];
      if (last) place(w, order.indexOf(last) + (order.indexOf(w) > order.indexOf(last) ? 1 : 0));
    },
    // Its index follows the order, as cmux's does.
    sidebar: () => ({
      workspaces: [
        {
          id: IDS.wsSync,
          index: 0,
          git_branches: [{ branch: 'offline-sync', dirty: true }],
          latest_submitted_message: 'Make the tide chart work offline',
        },
        {
          id: IDS.wsPush,
          index: 1,
          git_branches: [{ branch: 'push-alerts', dirty: false }],
          latest_notification_text: 'Claude is asking which push service to use',
        },
        {
          id: IDS.wsSite,
          index: 2,
          git_branches: [{ branch: 'main', dirty: true }],
          listening_ports: [4321],
        },
        { id: IDS.wsDotfiles, index: 3, git_branches: [{ branch: 'main', dirty: true }] },
      ]
        .map((w) => ({ ...w, index: order.indexOf(w.id) }))
        .sort((a, b) => a.index - b.index),
    }),
    statusLines: (wsId) => statuses[wsId] ?? [],
    // An older one, read, so the phone's notification list has history.
    notifications: () => [
      ...(asking.has(IDS.claudePush)
        ? [
            {
              id: id(900),
              title: 'Claude Code',
              subtitle: 'Push alerts',
              body: 'Claude needs your input',
              tab_title: 'Push alerts',
              workspace_id: IDS.wsPush,
              surface_id: IDS.claudePush,
              is_read: false,
              created_at: new Date(Date.UTC(2026, 11, 7, 9, 22)).toISOString(),
            },
          ]
        : []),
      {
        id: id(901),
        title: 'Claude Code',
        subtitle: 'Landing page',
        body: 'Done: the hero section now uses the new tide chart.',
        tab_title: 'Landing page',
        workspace_id: IDS.wsSite,
        surface_id: IDS.claudeSite,
        is_read: true,
        created_at: new Date(Date.UTC(2026, 11, 7, 8, 47)).toISOString(),
      },
    ],
    replay: (sid) =>
      screens[sid]
        ? {
            surface_id: sid,
            ...gridFor(sid),
          }
        : null,
    inputState: (sid) =>
      asking.has(sid)
        ? { state: 'dialog', waiting_on_human: true }
        : { state: 'idle', waiting_on_human: false },
    typeText: (sid, text) => {
      if (!screens[sid]) return;
      // A digit answers the question on screen, as on the Mac.
      if (asking.has(sid) && /^[1-4]$/.test(text)) return answer(sid);
      drafts[sid] = (drafts[sid] ?? '') + text;
    },
    pressKey: (sid, key) => {
      if (!screens[sid]) return;
      if (asking.has(sid) && key === 'enter' && !drafts[sid]) return answer(sid);
      if (key !== 'enter' || !drafts[sid]) return;
      const message = drafts[sid];
      drafts[sid] = '';
      revision++;
      if (transcriptFile[sid]) {
        fs.appendFileSync(transcriptFile[sid], toJsonl(exchange(message)));
        screens[sid] = [
          ...screens[sid].slice(0, -7),
          `{dim}❯ ${message}{/}`,
          '',
          '{2}⏺{/} This is the mock Mac: nothing runs here.',
          ...claudeIdle('Worked for 1s'),
        ];
      } else {
        const prompt = screens[sid].at(-1);
        screens[sid] = [
          ...screens[sid].slice(0, -1),
          prompt + message,
          `{dim}mock: ${message.split(' ')[0]} did not run{/}`,
          prompt,
        ];
      }
    },
  };

  function answer(sid) {
    asking.delete(sid);
    revision++;
    fs.appendFileSync(transcriptFile[sid], toJsonl(exchange('1. Firebase Cloud Messaging')));
    screens[sid] = [
      '{2}⏺{/} Using Firebase Cloud Messaging for the alerts.',
      ...claudeIdle('Worked for 2s'),
    ];
    statuses[IDS.wsPush] = ['claude-code=Idle icon=pause.circle.fill work=idle priority=5'];
  }

  function gridFor(sid) {
    const lines = screens[sid];
    const last = lines.length - 1;
    const prompt = [...lines].reverse().findIndex((l) => l.startsWith('❯') || /❯\{\/\} $/.test(l));
    return replayFor(sid, lines, themes.dark.theme, prompt < 0 ? null : last - prompt, revision);
  }
}

function replayFor(sid, lines, theme, cursorLine, revision) {
  const rows = 40;
  const top = Math.max(0, lines.length - rows);
  const cursor =
    cursorLine == null
      ? null
      : { row: cursorLine - top, column: [...plainText(lines[cursorLine])].length };
  return replay(sid, lines, theme, {
    columns: 100,
    rows: Math.min(rows, lines.length),
    cursor,
    revision,
  });
}
