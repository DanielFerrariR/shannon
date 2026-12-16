import fs from 'node:fs';
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { agentIcon, iconFor, liveClaudeSurfaces, parseCatalog } from './agent-icons.mjs';

const NAMES = ['Claude', 'Codex', 'CodeBuddy', 'HermesAgent', 'OpenCode', 'Pi'];

test('the catalog: AgentIcons names only, once each, plain names only', () => {
  const json = JSON.stringify([
    { AssetStorageVersion: 'x' },
    { Name: 'AgentIcons/Claude' },
    { Name: 'AgentIcons/Claude' },
    { Name: 'AgentIcons/OpenCode' },
    { Name: 'AppIcon' },
    { Name: 'AgentIcons/../Secrets' },
  ]);
  assert.deepEqual(parseCatalog(json), ['Claude', 'OpenCode']);
  assert.deepEqual(parseCatalog('not json'), []);
  assert.deepEqual(parseCatalog('{}'), []);
});

test("an agent's icon, by the name cmux reports", () => {
  assert.equal(iconFor('claude', NAMES), 'Claude');
  assert.equal(iconFor('codex', NAMES), 'Codex');
  assert.equal(iconFor('opencode', NAMES), 'OpenCode');
  assert.equal(iconFor('code-buddy', NAMES), 'CodeBuddy');
  assert.equal(iconFor('hermes', NAMES), 'HermesAgent');
  assert.equal(iconFor('claude-code', NAMES), 'Claude');
  assert.equal(iconFor('pi', NAMES), 'Pi');
});

test('no icon for an agent cmux has none for', () => {
  assert.equal(iconFor('aider', NAMES), null);
  assert.equal(iconFor('', NAMES), null);
  assert.equal(iconFor('claude', []), null);
});

test('Claude stays on a terminal while its process lives, idle or not', () => {
  const data = {
    activeSessionsBySurface: {
      'aaaa-1': { sessionId: 's1' },
      'BBBB-2': 's2',
      'CCCC-3': { sessionId: 's3' },
      'DDDD-4': { sessionId: 'missing' },
    },
    sessions: {
      s1: { pid: 10, agentLifecycle: 'idle' },
      s2: { pid: 20, agentLifecycle: 'running' },
      s3: { pid: 30, agentLifecycle: 'idle' },
    },
  };
  const live = liveClaudeSurfaces(data, (pid) => pid !== 30);
  assert.deepEqual([...live].sort(), ['AAAA-1', 'BBBB-2']);
  assert.equal(liveClaudeSurfaces(null).size, 0);
  assert.equal(liveClaudeSurfaces({}).size, 0);
});

const cmux = '/Applications/cmux.app/Contents/Resources/Assets.car';
test(
  'draws an icon from the installed cmux',
  { skip: !fs.existsSync(cmux) && 'no cmux.app' },
  async () => {
    const png = await agentIcon('Claude', { px: 42 });
    assert.ok(png, 'Claude is in the catalog');
    assert.deepEqual([...png.subarray(1, 4)], [...Buffer.from('PNG')]);
    assert.equal(png.readUInt32BE(16), 42); // width
    assert.equal(await agentIcon('../Claude'), null);
    assert.equal(await agentIcon('NoSuchAgent'), null);
  },
);
