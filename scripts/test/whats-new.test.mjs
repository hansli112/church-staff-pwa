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

import { PRIVACY_EFFECTIVE, PRIVACY_NEXT } from '../build-site.mjs';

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

/** The list's privacyChange, as app/lib/domain/whats_new_list.dart writes it; null: not filled in. */
function appPrivacyChange(source) {
  const [, value] = source.match(/^final [^;]*?\bprivacyChange\s*=\s*([^;]*);/m);
  if (value === 'null') return null;
  const day = (name) => {
    const [, y, m, d] = value.match(new RegExp(`${name}:\\s*Day\\((\\d+),\\s*(\\d+),\\s*(\\d+)\\)`));
    return `${y}-${m.padStart(2, '0')}-${d.padStart(2, '0')}`;
  };
  return { announced: day('announced'), effective: day('effective') };
}

const shipped = join(root, 'app/lib/domain/whats_new_list.dart');

test('the privacy policy item counts from the day it is announced', async (t) => {
  const { dir, list } = scratch(t, ['a']);
  const source = readFileSync(list, 'utf8');
  const published = async (change) => {
    writeFileSync(list, `final ({Day announced, Day effective})? privacyChange = ${change};\nconst privacyId = 'policy';\n${source}`);
    assert.equal((await run(['publish', list, dir])).status, 0);
    return JSON.parse(readFileSync(join(dir, 'whats-new.json'), 'utf8')).ids;
  };
  const days = (announced) => `(\n  announced: Day(${announced}),\n  effective: Day(2999, 1, 18),\n)`;
  assert.deepEqual(await published('null'), ['a']);
  assert.deepEqual(await published(days('2000, 1, 4')), ['a', 'policy']);
  // Filled in ahead: not listed in the app yet, so not said to be.
  assert.deepEqual(await published(days('2999, 1, 4')), ['a']);
  assert.deepEqual(appPrivacyChange(readFileSync(list, 'utf8')), { announced: '2999-01-04', effective: '2999-01-18' });
  // The day is Taipei's, from its midnight.
  writeFileSync(list, readFileSync(list, 'utf8').replace('2999, 1, 4', '2027, 1, 4'));
  const at = async (now) => {
    const clock = `import { mock } from 'node:test'; mock.timers.enable({ apis: ['Date'], now: ${Date.parse(now)} });`;
    assert.equal((await run(['publish', list, dir], { NODE_OPTIONS: `--import=data:text/javascript,${encodeURIComponent(clock)}`, TZ: 'UTC' })).status, 0);
    return JSON.parse(readFileSync(join(dir, 'whats-new.json'), 'utf8')).ids;
  };
  assert.deepEqual(await at('2027-01-03T15:59:00Z'), ['a']);
  assert.deepEqual(await at('2027-01-03T16:00:00Z'), ['a', 'policy']);
});

test("the app's days for the privacy policy are the website's", () => {
  const app = appPrivacyChange(readFileSync(shipped, 'utf8'));
  if (PRIVACY_NEXT.announced !== null || PRIVACY_NEXT.effective !== null) {
    assert.deepEqual(app, PRIVACY_NEXT, 'fill in privacyChange (app/lib/domain/whats_new_list.dart) with PRIVACY_NEXT’s days');
  } else if (app) {
    // In effect: the app keeps its item, the website has moved the day.
    assert.ok(app.effective <= PRIVACY_EFFECTIVE, 'privacyChange is filled in, PRIVACY_NEXT (scripts/build-site.mjs) is not');
  }
});

test('the shipped list publishes every item', async (t) => {
  const { dir } = scratch(t, []);
  assert.equal((await run(['publish', shipped, dir])).status, 0);
  const { ids } = JSON.parse(readFileSync(join(dir, 'whats-new.json'), 'utf8'));
  const source = readFileSync(shipped, 'utf8');
  const change = appPrivacyChange(source);
  const unlisted = change && change.announced <= new Date().toLocaleDateString('en-CA', { timeZone: 'Asia/Taipei' }) ? 0 : 1;
  assert.equal(ids.length, source.match(/WhatsNew\(\n/g).length - unlisted);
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
