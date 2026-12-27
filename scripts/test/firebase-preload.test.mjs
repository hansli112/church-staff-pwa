import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { test } from 'node:test';

import { modules, scriptHashes, sdkVersion } from '../firebase-preload.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const script = join(root, 'scripts/firebase-preload.mjs');

// How firebase_core_web 3.12.0 imports a module: a script of its own, written
// one way where the browser has Trusted Types and another where not.
const INJECT = `
        final trustedScript = policy.createScript(
          '''
            window.ff_trigger_$windowVar = async (callback) => {
              callback(await import("$stringUrl"));
            };
          ''',
          null,
        );
      script.text = '''
      window.ff_trigger_$windowVar = async (callback) => {
        callback(await import("$stringUrl"));
      };
    ''';
`;

function fixture(t, { version = '12.19.0', html = '<head>\n  <!--firebase-preload-->\n</head>', inject = INJECT } = {}) {
  const dir = mkdtempSync(join(tmpdir(), 'martha-preload-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const pkg = join(dir, 'pub/firebase_core_web-3.12.0');
  mkdirSync(join(pkg, 'lib/src'), { recursive: true });
  writeFileSync(join(pkg, 'lib/src/firebase_sdk_version.dart'), `const String supportedFirebaseJsSdkVersion = '${version}';\n`);
  writeFileSync(join(pkg, 'lib/src/firebase_core_web.dart'), inject);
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

test('the shell lists the scripts firebase_core_web writes into the page, for its policy', (t) => {
  const { web, config } = fixture(t, { version: '12.34.5' });
  execFileSync(process.execPath, [script, web, config]);
  const listed = /<meta name="martha-script-hashes" content="([^"]*)">/.exec(readFileSync(join(web, 'app.html'), 'utf8'))[1].split(' ');
  const sha = (text) => `'sha256-${createHash('sha256').update(text).digest('base64')}'`;
  const url = (m) => `https://www.gstatic.com/firebasejs/12.34.5/firebase-${m}.js`;
  assert.equal(listed.length, 14, 'seven modules, two ways');
  assert.ok(listed.includes(sha(`            window.ff_trigger_firebase_core = async (callback) => {\n              callback(await import("${url('app')}"));\n            };\n          `)));
  assert.ok(listed.includes(sha(`      window.ff_trigger_firebase_firestore = async (callback) => {\n        callback(await import("${url('firestore-pipelines')}"));\n      };\n    `)));
});

test('a firebase_core_web that imports them another way stops the build, not the app', (t) => {
  const { web, config } = fixture(t, { inject: 'script.src = url;' });
  const result = spawnSync(process.execPath, [script, web, config], { encoding: 'utf8' });
  assert.equal(result.status, 1);
  assert.match(result.stderr, /firebase_core_web writes its scripts another way/);
});

test("the app's own firebase_core_web is read", () => {
  assert.equal(scriptHashes(join(root, 'app/.dart_tool/package_config.json')).length, 14);
});

test('every Firebase package the app has on the web is among the modules: one left out is refused by the page\'s policy, and does not load', () => {
  const lock = readFileSync(join(root, 'app/pubspec.lock'), 'utf8');
  const packages = [...lock.matchAll(/^  ((?:firebase_\w+|cloud_\w+))_web:$/gm)].map((m) => m[1]);
  assert.ok(packages.includes('firebase_core') && packages.includes('cloud_firestore'), 'the lock file was read');
  const named = { firebase_core: 'app', cloud_firestore: 'firestore-pipelines' };
  const needed = packages.map((p) => named[p] ?? p.replace(/^(?:firebase|cloud)_/, '').replaceAll('_', '-'));
  assert.deepEqual([...modules].sort(), needed.sort(), 'modules in scripts/firebase-preload.mjs does not match app/pubspec.lock: add or remove the module there (its name is the one in firebase-<name>.js; if the package names it otherwise, say so in `named` here)');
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
