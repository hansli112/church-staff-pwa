import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { test } from 'node:test';

import { modules, sdkVersion } from '../firebase-preload.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const script = join(root, 'scripts/firebase-preload.mjs');

function fixture(t, { version = '12.19.0', html = '<head>\n  <!--firebase-preload-->\n</head>' } = {}) {
  const dir = mkdtempSync(join(tmpdir(), 'martha-preload-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const pkg = join(dir, 'pub/firebase_core_web-3.12.0');
  mkdirSync(join(pkg, 'lib/src'), { recursive: true });
  writeFileSync(join(pkg, 'lib/src/firebase_sdk_version.dart'), `const String supportedFirebaseJsSdkVersion = '${version}';\n`);
  mkdirSync(join(dir, 'app/.dart_tool'), { recursive: true });
  const config = join(dir, 'app/.dart_tool/package_config.json');
  writeFileSync(config, JSON.stringify({ packages: [{ name: 'firebase_core_web', rootUri: pathToFileURL(pkg).href }] }));
  mkdirSync(join(dir, 'web'));
  writeFileSync(join(dir, 'web/app.html'), html);
  return { web: join(dir, 'web'), config };
}

test('the shell preloads the Firebase modules of the version firebase_core_web imports', (t) => {
  const { web, config } = fixture(t, { version: '12.34.5' });
  execFileSync(process.execPath, [script, web, config]);
  const html = readFileSync(join(web, 'app.html'), 'utf8');
  assert.match(html, /<link rel="preconnect" href="https:\/\/www\.gstatic\.com" crossorigin>/);
  const preloaded = [...html.matchAll(/rel="modulepreload" href="([^"]+)"/g)].map((m) => m[1]);
  assert.deepEqual(preloaded, modules.map((m) => `https://www.gstatic.com/firebasejs/12.34.5/firebase-${m}.js`));
  assert.equal(preloaded[0], 'https://www.gstatic.com/firebasejs/12.34.5/firebase-app.js');
  assert.doesNotMatch(html, /firebase-preload/);
  // Run again (a predeploy cut short): nothing changes.
  execFileSync(process.execPath, [script, web, config]);
  assert.equal(readFileSync(join(web, 'app.html'), 'utf8'), html);
});

test('without the version, the build fails and the shell is left as it was', (t) => {
  const { web, config } = fixture(t, { version: 'next' });
  const before = readFileSync(join(web, 'app.html'), 'utf8');
  const result = spawnSync(process.execPath, [script, web, config], { encoding: 'utf8' });
  assert.equal(result.status, 1);
  assert.match(result.stderr, /firebase-preload: no supportedFirebaseJsSdkVersion/);
  assert.equal(readFileSync(join(web, 'app.html'), 'utf8'), before);
});

test('the app\'s own firebase_core_web names a version', () => {
  const config = join(root, 'app/.dart_tool/package_config.json');
  assert.match(sdkVersion(config), /^\d+\.\d+\.\d+$/);
});

test('the app shell has the place for the preloads', () => {
  assert.match(readFileSync(join(root, 'app/web/index.html'), 'utf8'), /<!--firebase-preload-->/);
});
