import assert from 'node:assert/strict';
import { execFile } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const sha = (body) => createHash('sha256').update(body).digest('hex');

/** A site serving one release, as Hosting does; the app page for anything else. */
async function site(t, { corrupt } = {}) {
  const id = 'a'.repeat(20);
  const files = {
    [`/releases/${id}/app.html`]: `<html>${id}</html>`,
    [`/releases/${id}/flutter_bootstrap.js`]: 'boot',
    '/main.dart.0123456789.js': 'entry',
    '/asset-bundles/abcdef0123/assets/AssetManifest.bin.json': '"bWFuaWZlc3Q="',
  };
  const manifest = JSON.stringify({ schema: 1, project: 'demo-martha', id, files: Object.entries(files).map(([url, body]) => ({ url, sha256: sha(body), size: body.length, optional: false })) });
  const pointer = JSON.stringify({ schema: 1, project: 'demo-martha', id, metadata: `/releases/${id}/release.json`, manifest: `/releases/${id}/release-manifest.json`, manifestSha256: sha(manifest) });
  const routes = { ...files, '/release.json': pointer, [`/releases/${id}/release.json`]: pointer, [`/releases/${id}/release-manifest.json`]: manifest };
  if (corrupt) routes[corrupt] = '<!DOCTYPE html><html>app</html>';
  const server = createServer((request, response) => {
    const body = routes[new URL(request.url, 'http://x').pathname] ?? '<!DOCTYPE html><html>app</html>';
    response.writeHead(200, { 'content-type': /\.json$/.test(request.url) && !body.startsWith('<') ? 'application/json' : 'text/plain' });
    response.end(body);
  });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  t.after(() => server.close());
  return { origin: `http://127.0.0.1:${server.address().port}`, id, files, manifest, pointer };
}

function run(script, ...args) {
  return new Promise((resolve) => {
    execFile(process.execPath, [join(root, 'scripts', script), ...args], (error, stdout, stderr) => {
      resolve({ status: error ? (typeof error.code === 'number' ? error.code : 1) : 0, stdout, stderr });
    });
  });
}

function archive(t) {
  const dir = mkdtempSync(join(tmpdir(), 'martha-restore-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  return dir;
}

test('puts the release live on the site back in the archive, so the deploy can go on', async (t) => {
  const live = await site(t);
  const dir = archive(t);
  const result = await run('restore-web-archive.mjs', dir, '--project', 'demo-martha', '--origin', live.origin);
  assert.equal(result.status, 0, result.stderr);
  const history = join(dir, 'demo-martha');
  for (const [url, body] of Object.entries(live.files)) assert.equal(readFileSync(join(history, url), 'utf8'), body, url);
  assert.equal(readFileSync(join(history, `releases/${live.id}/release-manifest.json`), 'utf8'), live.manifest);
  assert.equal(readFileSync(join(history, `releases/${live.id}/release.json`), 'utf8'), live.pointer);
  const prune = await run('prune-web-archive.mjs', dir, '--project', 'demo-martha', '--live', live.origin);
  assert.equal(prune.status, 0, prune.stderr);
});

test('a file the site does not serve as published leaves nothing in the archive', async (t) => {
  // A release no longer on the site: Hosting answers its files with the app page.
  const live = await site(t, { corrupt: '/main.dart.0123456789.js' });
  const dir = archive(t);
  const result = await run('restore-web-archive.mjs', dir, '--project', 'demo-martha', '--origin', live.origin);
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /main\.dart\.0123456789\.js/);
  assert.equal(existsSync(join(dir, 'demo-martha', 'releases', live.id)), false);
  assert.equal(existsSync(join(dir, 'demo-martha', 'main.dart.0123456789.js')), false);
});
