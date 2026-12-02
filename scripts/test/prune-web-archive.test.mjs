import assert from 'node:assert/strict';
import { execFile, spawnSync } from 'node:child_process';
import { createServer } from 'node:http';
import { existsSync, mkdirSync, mkdtempSync, readdirSync, rmSync, utimesSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const now = new Date('2026-11-26T12:00:00Z');
const daysAgo = (days) => new Date(now.getTime() - days * 86400000);

function archive(t) {
  const dir = mkdtempSync(join(tmpdir(), 'martha-prune-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const history = join(dir, 'demo-martha');
  mkdirSync(join(history, 'releases'), { recursive: true });
  return { dir, history };
}

let n = 0;
/** A release packaged [age] days ago, using [files] outside its own folder. */
function release(history, age, files) {
  const id = (++n).toString(16).padStart(20, '0');
  const folder = join(history, 'releases', id);
  mkdirSync(join(folder, 'canvaskit'), { recursive: true });
  writeFileSync(join(folder, 'canvaskit/canvaskit.wasm'), 'engine');
  for (const url of files) {
    mkdirSync(dirname(join(history, url)), { recursive: true });
    writeFileSync(join(history, url), url);
  }
  const urls = [...files, `/releases/${id}/app.html`];
  writeFileSync(join(folder, 'release-manifest.json'), JSON.stringify({ schema: 1, id, files: urls.map((url) => ({ url })) }));
  const when = daysAgo(age);
  utimesSync(join(folder, 'release-manifest.json'), when, when);
  return id;
}

function prune(dir, ...args) {
  return spawnSync(process.execPath, [join(root, 'scripts/prune-web-archive.mjs'), dir, '--project', 'demo-martha', '--now', now.toISOString(), ...args], { encoding: 'utf8' });
}

test('keeps the releases of the last 14 days, and what they use', (t) => {
  const { dir, history } = archive(t);
  const old = release(history, 30, ['/main.dart.aaaaaaaaaa.js', '/main.dart.js_1.part.bbbbbbbbbb.js', '/asset-bundles/cccccccccc/assets/a.png', '/main.dart.shared0000.js']);
  const recent = release(history, 3, ['/main.dart.dddddddddd.js', '/main.dart.eeeeeeeeee.wasm', '/asset-bundles/ffffffffff/assets/a.png', '/main.dart.shared0000.js']);
  const result = prune(dir, '--keep-days', '14', '--keep', '1');
  assert.equal(result.status, 0, result.stderr);
  assert.deepEqual(readdirSync(join(history, 'releases')), [recent]);
  assert.equal(existsSync(join(history, 'releases', old)), false);
  assert.equal(existsSync(join(history, 'main.dart.aaaaaaaaaa.js')), false);
  assert.equal(existsSync(join(history, 'main.dart.js_1.part.bbbbbbbbbb.js')), false);
  assert.equal(existsSync(join(history, 'asset-bundles/cccccccccc')), false);
  for (const kept of ['main.dart.dddddddddd.js', 'main.dart.eeeeeeeeee.wasm', 'asset-bundles/ffffffffff/assets/a.png', 'main.dart.shared0000.js']) {
    assert.equal(existsSync(join(history, kept)), true, kept);
  }
});

test('always keeps the newest few, however old', (t) => {
  const { dir, history } = archive(t);
  const oldest = release(history, 90, ['/main.dart.1111111111.js']);
  const older = release(history, 60, ['/main.dart.2222222222.js']);
  const newest = release(history, 40, ['/main.dart.3333333333.js']);
  const result = prune(dir, '--keep-days', '14', '--keep', '2');
  assert.equal(result.status, 0, result.stderr);
  assert.deepEqual(readdirSync(join(history, 'releases')).sort(), [older, newest].sort());
  assert.equal(existsSync(join(history, 'main.dart.1111111111.js')), false);
  assert.equal(existsSync(join(history, 'main.dart.2222222222.js')), true);
  assert.equal(existsSync(join(history, 'releases', oldest)), false);
});

test('leaves the loose fonts and other files alone', (t) => {
  const { dir, history } = archive(t);
  release(history, 1, ['/main.dart.1111111111.js']);
  mkdirSync(join(history, 'assets/fonts'), { recursive: true });
  writeFileSync(join(history, 'assets/fonts/Icons.0123456789.otf'), 'font');
  const result = prune(dir, '--keep-days', '14', '--keep', '1');
  assert.equal(result.status, 0, result.stderr);
  assert.equal(existsSync(join(history, 'assets/fonts/Icons.0123456789.otf')), true);
});

test('deletes nothing when a release cannot be read', (t) => {
  const { dir, history } = archive(t);
  const old = release(history, 30, ['/main.dart.1111111111.js']);
  const broken = release(history, 1, []);
  writeFileSync(join(history, 'releases', broken, 'release-manifest.json'), 'not json');
  const result = prune(dir, '--keep-days', '14', '--keep', '1');
  assert.notEqual(result.status, 0);
  assert.equal(existsSync(join(history, 'releases', old)), true);
  assert.equal(existsSync(join(history, 'main.dart.1111111111.js')), true);
});

test('a project with no archive yet is fine', (t) => {
  const dir = mkdtempSync(join(tmpdir(), 'martha-prune-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const result = prune(dir);
  assert.equal(result.status, 0, result.stderr);
});

/** A Hosting site answering [routes] (path → body), and the app page for anything else. */
async function site(t, routes) {
  const server = createServer((request, response) => {
    const body = routes[new URL(request.url, 'http://x').pathname];
    if (body == null) {
      response.writeHead(200, { 'content-type': 'text/html; charset=utf-8' });
      return response.end('<!DOCTYPE html><html>app</html>');
    }
    response.writeHead(200, { 'content-type': typeof body === 'string' ? 'application/json' : 'application/octet-stream' });
    response.end(body);
  });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  t.after(() => server.close());
  return `http://127.0.0.1:${server.address().port}`;
}

/** As [prune], with the event loop free for [site] to answer. */
function pruneLive(dir, ...args) {
  return new Promise((resolve) => {
    execFile(process.execPath, [join(root, 'scripts/prune-web-archive.mjs'), dir, '--project', 'demo-martha', '--now', now.toISOString(), ...args], (error, stdout, stderr) => {
      resolve({ status: error ? (typeof error.code === 'number' ? error.code : 1) : 0, stdout, stderr });
    });
  });
}

const pointer = (id, project = 'demo-martha') => JSON.stringify({ schema: 1, project, id, metadata: `/releases/${id}/release.json`, manifest: `/releases/${id}/release-manifest.json`, manifestSha256: '0'.repeat(64) });

test('stops when the release live on Hosting is not in the archive, before deleting anything', async (t) => {
  // The archive had been made again from nothing: the next deploy took every
  // older release off Hosting, and tabs still running one were answered the
  // app page for its files.
  const { dir, history } = archive(t);
  const old = release(history, 30, ['/main.dart.2222222222.js']);
  const recent = release(history, 1, ['/main.dart.3333333333.js']);
  const live = await site(t, { '/release.json': pointer('f'.repeat(20)) });
  const result = await pruneLive(dir, '--keep', '1', '--live', live);
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /ffffffffffffffffffff/);
  assert.match(result.stderr, /restore-web-archive\.mjs/);
  assert.deepEqual(readdirSync(join(history, 'releases')).sort(), [old, recent].sort());
});

test('an empty archive with a release live on Hosting stops too', async (t) => {
  const dir = mkdtempSync(join(tmpdir(), 'martha-prune-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const live = await site(t, { '/release.json': pointer('f'.repeat(20)) });
  const result = await pruneLive(dir, '--live', live);
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /not in the archive/);
});

test('the release live on Hosting stays, however old', async (t) => {
  const { dir, history } = archive(t);
  const live = release(history, 60, ['/main.dart.4444444444.js']);
  const newer = release(history, 20, ['/main.dart.5555555555.js']);
  const newest = release(history, 1, ['/main.dart.6666666666.js']);
  const origin = await site(t, { '/release.json': pointer(live) });
  const result = await pruneLive(dir, '--keep', '1', '--live', origin);
  assert.equal(result.status, 0, result.stderr);
  assert.deepEqual(readdirSync(join(history, 'releases')).sort(), [live, newest].sort());
  assert.equal(existsSync(join(history, 'releases', newer)), false);
  assert.equal(existsSync(join(history, 'main.dart.4444444444.js')), true);
});

test('a site with nothing published yet (no release.json, the app page instead) is fine', async (t) => {
  const { dir, history } = archive(t);
  release(history, 1, ['/main.dart.7777777777.js']);
  const origin = await site(t, {});
  const result = await pruneLive(dir, '--live', origin);
  assert.equal(result.status, 0, result.stderr);
});

test('a live release of another project stops, and an unreachable site is not taken for an empty one', async (t) => {
  const { dir, history } = archive(t);
  release(history, 1, ['/main.dart.8888888888.js']);
  const other = await site(t, { '/release.json': pointer('e'.repeat(20), 'other-project') });
  const wrong = await pruneLive(dir, '--live', other);
  assert.notEqual(wrong.status, 0);
  assert.match(wrong.stderr, /other-project/);
  const offline = await pruneLive(dir, '--live', 'http://127.0.0.1:9');
  assert.notEqual(offline.status, 0);
  assert.match(offline.stderr, /cannot read/);
});
