import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';

const script = join(dirname(fileURLToPath(import.meta.url)), '../../app/ios/scripts/crashlytics-symbols.sh');
const appId = '1:123:ios:abc';
const spm = 'SourcePackages/checkouts/firebase-ios-sdk/Crashlytics';
const archive = 'DerivedData/Runner-abc/Build/Intermediates.noindex/ArchiveIntermediates/Runner/BuildProductsPath';
const products = 'DerivedData/Runner-abc/Build/Products';

/**
 * Runs the build phase on a made-up build folder, where each folder in `runs`
 * holds a `run` that only records how it was called. The temp folder has a
 * space in its name, as a project path may.
 */
function buildPhase(t, { buildDir, runs = [], defines = [`FIREBASE_IOS_APP_ID=${appId}`] }) {
  const dir = mkdtempSync(join(tmpdir(), 'martha symbols-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const calls = join(dir, 'calls');
  for (const folder of runs) {
    mkdirSync(join(dir, folder), { recursive: true });
    writeFileSync(join(dir, folder, 'run'), `#!/bin/sh\necho "${folder} $*" >> "${calls}"\n`);
    chmodSync(join(dir, folder, 'run'), 0o755);
  }
  const phase = spawnSync('/bin/sh', [script], {
    env: {
      PATH: process.env.PATH,
      BUILD_DIR: join(dir, buildDir),
      PODS_ROOT: join(dir, 'app/ios/Pods'),
      FLUTTER_APPLICATION_PATH: join(dir, 'app'),
      FLUTTER_BUILD_DIR: 'build',
      DART_DEFINES: defines.map((define) => Buffer.from(define).toString('base64')).join(','),
    },
    encoding: 'utf8',
  });
  return {
    status: phase.status,
    output: phase.stdout + phase.stderr,
    calls: existsSync(calls) ? readFileSync(calls, 'utf8') : '',
    dir,
  };
}

function uploadsWith(t, buildDir, folder, runs = [folder]) {
  const phase = buildPhase(t, { buildDir, runs });
  assert.equal(phase.status, 0, phase.output);
  assert.equal(phase.calls, `${folder} -ai ${appId}\n`);
}

// `flutter build` sets BUILD_DIR to app/build/ios, but not when it archives
// (`flutter build ipa`, `shorebird release`). Its Swift packages are under
// app/build/ios either way.
test('flutter build: the Swift package under app/build/ios', (t) => {
  uploadsWith(t, 'app/build/ios', `app/build/ios/${spm}`);
});

test('flutter archive: BUILD_DIR is in DerivedData, the Swift package still under app/build/ios', (t) => {
  uploadsWith(t, archive, `app/build/ios/${spm}`);
});

test('Xcode build: the Swift package in DerivedData', (t) => {
  uploadsWith(t, products, `DerivedData/Runner-abc/${spm}`);
});

test('Xcode archive: the Swift package in DerivedData', (t) => {
  uploadsWith(t, archive, `DerivedData/Runner-abc/${spm}`);
});

test('without a Swift package, the copy in Pods', (t) => {
  uploadsWith(t, archive, 'app/ios/Pods/FirebaseCrashlytics');
});

test('the Swift package wins over an old copy in Pods', (t) => {
  const folder = `app/build/ios/${spm}`;
  uploadsWith(t, archive, folder, [folder, 'app/ios/Pods/FirebaseCrashlytics']);
});

test('no upload tool anywhere: the build fails and says where it looked', (t) => {
  const phase = buildPhase(t, { buildDir: archive });
  assert.notEqual(phase.status, 0, phase.output);
  assert.match(phase.output, /^error: /m);
  for (const folder of [`DerivedData/Runner-abc/${spm}`, `app/build/ios/${spm}`, 'app/ios/Pods/FirebaseCrashlytics']) {
    assert.ok(phase.output.includes(join(phase.dir, folder, 'run')), phase.output);
  }
});

test('no Firebase app ID (emulator or demo build): nothing is uploaded and the build goes on', (t) => {
  const phase = buildPhase(t, { buildDir: products, defines: ['DEMO_MODE=true'] });
  assert.equal(phase.status, 0, phase.output);
  assert.equal(phase.calls, '');
});
