// Invented Claude Code conversations for the mock Mac, written as Claude
// Code's own transcript lines so the real bridge parses them.

let n = 0;
const at = (min) => new Date(Date.UTC(2026, 11, 7, 9, min)).toISOString();
const user = (min, content) => ({
  type: 'user',
  timestamp: at(min),
  message: { role: 'user', content },
});
const assistant = (min, ...content) => ({
  type: 'assistant',
  timestamp: at(min),
  message: { role: 'assistant', content },
});
const text = (t) => ({ type: 'text', text: t });
const tool = (name, input) => ({ type: 'tool_use', id: `toolu_mock_${++n}`, name, input });
const done = (min, ...uses) =>
  user(
    min,
    uses.map((u) => ({ type: 'tool_result', tool_use_id: u.id, content: 'ok' })),
  );

/** Offline sync: a finished task. */
export function offlineSync() {
  const read = tool('Read', { file_path: 'src/sync/cache.ts' });
  const edit = tool('Edit', { file_path: 'src/ui/TideChart.tsx' });
  const test = tool('Bash', { command: 'pnpm test', description: 'Run the test suite' });
  const why = tool('Grep', { pattern: 'fetchForecast', description: 'Find forecast fetches' });
  return [
    user(0, 'Why does the tide chart go blank at the beach?'),
    assistant(0, why),
    done(1, why),
    assistant(
      1,
      text(
        'The chart fetches the forecast every time it opens, and shows nothing when that fails. With no signal on the beach, the fetch times out after 10 s and the chart stays empty.',
      ),
    ),
    user(
      2,
      'Make the tide chart work offline. Beaches often have no signal, so cache the next 7 days of forecasts and refresh them when the phone is back online.',
    ),
    assistant(
      2,
      text(
        "I'll cache forecasts per saved beach and refresh stale ones on reconnect. First, the current cache.",
      ),
      read,
    ),
    done(3, read),
    assistant(4, edit),
    done(5, edit),
    assistant(6, test),
    done(8, test),
    assistant(
      9,
      text(
        [
          'The tide chart now works offline.',
          '',
          '- **Cache:** the next 7 days per saved beach, kept in IndexedDB.',
          '- **Reconnect:** stale beaches refresh within 5 s of coming back online.',
          '- **Freshness:** the chart says *Updated 2 h ago* while offline.',
          '',
          'All 42 tests pass. The freshness label still needs translating; it is in `docs/PLAN.md`.',
        ].join('\n'),
      ),
    ),
  ];
}

/** Push alerts: Claude is asking which service to use. */
export function pushAlerts() {
  const grep = tool('Grep', { pattern: 'notification', description: 'Find notification code' });
  const ask = tool('AskUserQuestion', {
    questions: [
      {
        header: 'Delivery',
        question: 'Which push service should send the high-tide alerts?',
        options: [
          { label: 'Firebase Cloud Messaging', description: 'Free, works on Android and iOS' },
          { label: 'OneSignal', description: 'Hosted dashboard, free tier' },
          { label: 'Self-hosted ntfy', description: 'No third party, needs a server' },
        ],
      },
    ],
  });
  return [
    user(20, 'Add an alert for high tides above 2 m at saved beaches, sent the evening before.'),
    assistant(
      20,
      text(
        'There is no push setup yet, so this needs a delivery service. Checking what exists first.',
      ),
      grep,
    ),
    done(21, grep),
    assistant(22, text('Nothing to reuse. One decision before I start:'), ask),
  ];
}

/** Landing page: Claude is still working. */
export function landingPage() {
  const edit = tool('Edit', { file_path: 'src/pages/index.astro' });
  const look = tool('Read', { file_path: 'src/pages/index.astro' });
  return [
    user(26, 'What does the landing page hero show today?'),
    assistant(26, look),
    done(27, look),
    assistant(
      28,
      text(
        [
          'A static photo of Bondi with the tagline **"Know the tide before you go"** and two buttons:',
          '',
          '1. **Open the app**, which links to the web app.',
          '2. **Get it on your phone**, which scrolls to the store badges.',
          '',
          'Nothing on it is live yet.',
        ].join('\n'),
      ),
    ),
    user(30, 'Put a live tide chart for Bondi on the landing page hero.'),
    assistant(
      31,
      text('Adding the chart component to the hero, fed by the public forecast API.'),
      edit,
    ),
  ];
}

export const toJsonl = (entries) => entries.map((e) => JSON.stringify(e)).join('\n') + '\n';

/** Transcript lines for a message typed on the phone, and the mock's reply. */
export function exchange(message) {
  const now = new Date().toISOString();
  return [
    { type: 'user', timestamp: now, message: { role: 'user', content: message } },
    {
      type: 'assistant',
      timestamp: now,
      message: {
        role: 'assistant',
        content: [text('This is the mock Mac: nothing runs here, but your message arrived.')],
      },
    },
  ];
}
