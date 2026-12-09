import fs from 'node:fs';
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { agentIcon, iconFor, parseCatalog } from './agent-icons.mjs';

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
