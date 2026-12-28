// The release check: a prod deploy that adds nothing to the app's 新功能
// stops (scripts/whats-new.mjs).
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const script = join(root, 'scripts/whats-new.mjs');

const item = (id) => `  WhatsNew(\n    id: '${id}',\n    date: Day(2026, 12, 27),\n  ),\n`;

function scratch(t, ids) {
  const dir = mkdtempSync(join(tmpdir(), 'martha-whats-new-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const list = join(dir, 'list.dart');
  writeFileSync(list, `final whatsNewItems = <WhatsNew>[\n${ids.map(item).join('')}];\n`);
  return { dir, list };
}

/** A site answering /whats-new.json with [status] and [body]. */
async function site(t, status, body = '') {
  const server = createServer((request, response) => {
    response.writeHead(request.url === '/whats-new.json' ? status : 404);
    response.end(body);
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  t.after(() => server.close());
  return `http://127.0.0.1:${server.address().port}`;
}

// Not spawnSync: the site answers from this process.
function run(args, env = {}) {
  const child = spawn('node', [script, ...args], { env: { ...process.env, WHATS_NEW: '', ...env } });
  let output = '';
  for (const stream of [child.stdout, child.stderr]) stream.on('data', (d) => (output += d));
  return new Promise((r) => child.on('exit', (status) => r({ status, output })));
}

test('publish writes the IDs the site then answers with', async (t) => {
  const { dir, list } = scratch(t, ['b', 'a']);
  assert.equal((await run(['publish', list, dir])).status, 0);
  assert.deepEqual(JSON.parse(readFileSync(join(dir, 'whats-new.json'), 'utf8')), { ids: ['b', 'a'] });
});

test('the shipped list publishes every item', async (t) => {
  const { dir } = scratch(t, []);
  const list = join(root, 'app/lib/domain/whats_new_list.dart');
  assert.equal((await run(['publish', list, dir])).status, 0);
  const { ids } = JSON.parse(readFileSync(join(dir, 'whats-new.json'), 'utf8'));
  assert.equal(ids.length, readFileSync(list, 'utf8').match(/WhatsNew\(\n/g).length);
});

test('an item the site does not list passes', async (t) => {
  const { list } = scratch(t, ['new', 'old']);
  const result = await run(['check', await site(t, 200, '{"ids":["old"]}'), list]);
  assert.equal(result.status, 0, result.output);
});

test('nothing added stops, and says how to go on', async (t) => {
  const { list } = scratch(t, ['old']);
  const result = await run(['check', await site(t, 200, '{"ids":["old","older"]}'), list]);
  assert.equal(result.status, 1, result.output);
  assert.match(result.output, /whats_new_list\.dart/);
  assert.match(result.output, /WHATS_NEW=none/);
});

test('WHATS_NEW=none says this release has nothing to write', async (t) => {
  const { list } = scratch(t, ['old']);
  const result = await run(['check', await site(t, 200, '{"ids":["old"]}'), list], { WHATS_NEW: 'none' });
  assert.equal(result.status, 0, result.output);
});

test('a site that never published a list passes: the first release with it', async (t) => {
  const { list } = scratch(t, ['old']);
  const result = await run(['check', await site(t, 404), list]);
  assert.equal(result.status, 0, result.output);
});

test('a site that cannot be read stops', async (t) => {
  const { list } = scratch(t, ['old']);
  for (const origin of [await site(t, 500), await site(t, 200, '<html>'), 'http://127.0.0.1:9']) {
    const result = await run(['check', origin, list]);
    assert.equal(result.status, 1, result.output);
    assert.match(result.output, /WHATS_NEW=none/);
  }
});
