import assert from 'node:assert/strict';
import { spawn, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { copyFileSync, cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';

const attempts = (dir) => readFileSync(join(dir, 'deploy-attempts'), 'utf8').trim().split('\n').length;
const root = join(dirname(fileURLToPath(import.meta.url)), '../..');

function deployment(t) {
  const dir = mkdtempSync(join(tmpdir(), 'martha-deploy-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  for (const path of ['scripts', 'app/config', 'app/web', 'bin']) mkdirSync(join(dir, path), { recursive: true });
  // A Flutter build copies app/web, the app shell's runtime scripts included.
  for (const file of ['martha_app.js', 'martha_app_sw.js', 'favicon.png', 'manifest.json']) copyFileSync(join(root, 'app/web', file), join(dir, 'app/web', file));
  cpSync(join(root, 'app/web/icons'), join(dir, 'app/web/icons'), { recursive: true });
  for (const script of ['deploy.sh', 'hosting-predeploy.sh', 'firebase-preload.mjs', 'fingerprint-fonts.mjs', 'fingerprint-web.mjs', 'build-site.mjs', 'release-web.mjs', 'wasm-names.mjs', 'prune-web-archive.mjs', 'web-archive.mjs', 'csp.mjs', 'whats-new.mjs', 'region-url.mjs', 'site-analytics.mjs']) {
    copyFileSync(join(root, 'scripts', script), join(dir, 'scripts', script));
  }
  assert.ok(existsSync(join(root, 'landing/node_modules/marked')), 'use existing website dependencies; do not install in tests');
  copyFileSync(join(root, 'firebase.json'), join(dir, 'firebase.json'));
  // For a deploy given REGION_URL.
  copyFileSync(join(root, 'scripts/regions.mjs'), join(dir, 'scripts/regions.mjs'));
  cpSync(join(root, 'landing'), join(dir, 'landing'), { recursive: true });
  mkdirSync(join(dir, 'app/lib/domain'), { recursive: true });
  copyFileSync(join(root, 'app/lib/domain/whats_new_list.dart'), join(dir, 'app/lib/domain/whats_new_list.dart'));
  writeFileSync(join(dir, 'app/config/dev.json'), '{"FIREBASE_PROJECT_ID":"test-dev"}');
  writeFileSync(join(dir, 'app/config/prod.json'), '{"FIREBASE_PROJECT_ID":"test-prod"}');
  // Only external commands are substituted. The real deploy and predeploy
  // CLIs run on scratch artifacts, with no Flutter build or Firebase access.
  writeFileSync(join(dir, 'bin/flutter'), `#!/usr/bin/env bash
set -euo pipefail
[ "\${FAKE_FLUTTER_FAIL:-}" != 1 ] || exit 1
[ -z "\${FAKE_FLUTTER_ARGS:-}" ] || printf '%s' "$*" > "$FAKE_FLUTTER_ARGS"
mkdir -p build/web/assets/fonts
printf '%s' '<html><head><base href="/"></head><body><script src="martha_app.js"></script><script src="flutter_bootstrap.js" async></script></body></html>' > build/web/index.html
cp -R web/martha_app.js web/martha_app_sw.js web/favicon.png web/manifest.json web/icons build/web/
mkdir -p build/web/canvaskit
printf '%s' 'engine' > build/web/canvaskit/canvaskit.wasm
if [[ " $* " == *" --wasm "* ]]; then
  printf '%s' '_flutter.buildConfig = {"builds":[{"compileTarget":"dart2wasm","renderer":"skwasm","mainWasmPath":"main.dart.wasm","jsSupportRuntimePath":"main.dart.mjs"},{"compileTarget":"dart2js","mainJsPath":"main.dart.js"}]}; _flutter.loader.load({});' > build/web/flutter_bootstrap.js
  # A wasm with a custom section "entry" and, kept by --no-strip-wasm, the
  # functions' names (function 0: main).
  printf '\\0asm\\1\\0\\0\\0\\0\\6\\5entry\\0\\16\\4name\\1\\7\\1\\0\\4main' > build/web/main.dart.wasm
  printf '%s' 'module entry' > build/web/main.dart.mjs
else
  printf '%s' '_flutter.buildConfig = {"builds":[{"compileTarget":"dart2js","mainJsPath":"main.dart.js"},{}]}; _flutter.loader.load({});' > build/web/flutter_bootstrap.js
fi
printf '%s\\n' "$FAKE_MAIN" > build/web/main.dart.js
printf '%s' 'icons A' > build/web/assets/fonts/Icons.otf
printf '%s' '[{"family":"Icons","fonts":[{"asset":"fonts/Icons.otf"}]}]' > build/web/assets/FontManifest.json
`, { mode: 0o755 });
  writeFileSync(join(dir, 'scripts/firebase.sh'), `#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
GCLOUD_PROJECT="$1" bash "$root/scripts/hosting-predeploy.sh"
if [ -n "\${FAKE_FIREBASE_ARGS:-}" ]; then
  printf '%s' "$*" > "$FAKE_FIREBASE_ARGS"
  while [ $# -gt 0 ]; do if [ "$1" = --config ]; then cp "$2" "$FAKE_FIREBASE_ARGS.config"; fi; shift; done
fi
# FAKE_DEPLOY_OUTCOMES: one word per attempt (ok, incomplete, fail); the last
# repeats. Real firebase can quit 0 after Quota Exceeded without finishing.
echo x >> "$root/deploy-attempts"
n="$(wc -l < "$root/deploy-attempts" | tr -d ' ')"
read -r -a outcomes <<< "\${FAKE_DEPLOY_OUTCOMES:-ok}"
i=$((n - 1)); [ "$i" -lt "\${#outcomes[@]}" ] || i=$((\${#outcomes[@]} - 1))
case "\${outcomes[$i]}" in
  ok) echo "Deploy complete!" ;;
  incomplete) echo "Error: Quota Exceeded" >&2 ;;
  done2) echo "Deploy complete!"; exit 2 ;;
  fail2) echo "Error: boom" >&2; exit 2 ;;
  hang) echo started > "$root/hung"; exec npx --prefix "$root/functions" fakefb ;;
  fail) echo "Error: boom" >&2; exit 1 ;;
esac
`, { mode: 0o755 });
  // Setting the bucket's CORS takes gcloud and the network.
  writeFileSync(join(dir, 'scripts/storage-cors.sh'), '#!/usr/bin/env bash\nexit 0\n', { mode: 0o755 });
  // So do the log exclusions (log-exclusions.test.mjs): note who asked.
  writeFileSync(join(dir, 'scripts/log-exclusions.mjs'), `import { appendFileSync } from 'node:fs';
appendFileSync(${JSON.stringify(join(dir, 'log-exclusions'))}, process.argv.slice(2).join(' ') + '\\n');
process.exit(process.env.FAKE_LOG_EXCLUSIONS_FAIL ? 1 : 0);
`);
  // deploy.sh retries failed Firebase attempts; skip its wait in this isolated
  // harness, never invoke the real sleep or any deployment CLI.
  // A real npx running a fake firebase that waits, as scripts/firebase.sh does.
  mkdirSync(join(dir, 'functions/node_modules/.bin'), { recursive: true });
  writeFileSync(join(dir, 'functions/package.json'), '{"name":"fake","private":true}');
  writeFileSync(join(dir, 'functions/node_modules/.bin/fakefb'), '#!/usr/bin/env node\nsetTimeout(() => {}, 60000);\n', { mode: 0o755 });
  // macOS mktemp ignores TMPDIR: record each temp file so tests can look.
  mkdirSync(join(dir, 'tmp'));
  writeFileSync(join(dir, 'bin/mktemp'), `#!/usr/bin/env bash
f="${join(dir, 'tmp')}/log.$$.$RANDOM"
: > "$f"
echo "$f"
`, { mode: 0o755 });
  writeFileSync(join(dir, 'bin/sleep'), '#!/usr/bin/env bash\nexit 0\n', { mode: 0o755 });
  return dir;
}

function deploy(dir, environment, main, extra = {}, only = 'hosting') {
  return spawnSync('bash', [join(dir, 'scripts/deploy.sh'), environment, '--only', only], {
    encoding: 'utf8',
    env: { ...process.env, PATH: `${join(dir, 'bin')}:${process.env.PATH}`, FAKE_MAIN: main, SUPPORT_PAYMENTS: 'off', WEB_LIVE_ORIGIN: '', ...extra },
  });
}

test('deploy CLI builds a clean output on dev-to-prod switches without deleting project archives', (t) => {
  const dir = deployment(t);
  const dev = deploy(dir, 'dev', 'console.log("martha");');
  assert.equal(dev.status, 0, dev.stderr);
  const prod = deploy(dir, 'prod', 'console.log("changed");');
  assert.equal(prod.status, 0, prod.stderr);
  const archive = join(dir, '.firebase/web-assets');
  assert.equal(readFileSync(join(archive, 'test-dev/main.dart.d3e18322f0.js'), 'utf8'), 'console.log("martha");\n');
  assert.equal(readFileSync(join(archive, 'test-prod/main.dart.c8606d046a.js'), 'utf8'), 'console.log("changed");\n');
  assert.equal(existsSync(join(archive, 'test-prod/main.dart.d3e18322f0.js')), false);
  assert.equal(existsSync(join(dir, 'app/build/web/main.dart.d3e18322f0.js')), false);
  assert.equal(readFileSync(join(dir, 'app/build/web/.web-assets-project'), 'utf8'), 'test-prod');
  assert.deepEqual(readdirSync(archive).sort(), ['test-dev', 'test-prod']);
  // Chrome and Android run the wasm build; Safari and Firefox the JS one.
  // Without the functions' names, which stay in .firebase/wasm-names.
  const stripped = Buffer.from('\0asm\x01\0\0\0\0\x06\x05entry', 'latin1');
  const hash = createHash('sha256').update(stripped).digest('hex').slice(0, 10);
  assert.deepEqual(readFileSync(join(archive, `test-prod/main.dart.${hash}.wasm`)), stripped);
  assert.ok(existsSync(join(dir, `.firebase/wasm-names/test-prod/main.dart.${hash}.names`)));
});

test("the web app's support entry takes the website's payments switch", (t) => {
  const dir = deployment(t);
  const args = join(dir, 'flutter-args');
  for (const payments of ['on', 'off']) {
    const result = deploy(dir, 'dev', 'console.log("martha");', { SUPPORT_PAYMENTS: payments, FAKE_FLUTTER_ARGS: args });
    assert.equal(result.status, 0, result.stderr);
    assert.match(readFileSync(args, 'utf8'), new RegExp(`--dart-define=SUPPORT_PAYMENTS=${payments}( |$)`));
  }
});

test("the web app counts by consent only when the deploy asks for it, as the website", (t) => {
  const dir = deployment(t);
  const args = join(dir, 'flutter-args');
  for (const consent of ['on', 'off']) {
    const result = deploy(dir, 'dev', 'console.log("martha");', { ANALYTICS_CONSENT: consent, FAKE_FLUTTER_ARGS: args });
    assert.equal(result.status, 0, result.stderr);
    assert.match(readFileSync(args, 'utf8'), new RegExp(`--dart-define=ANALYTICS_CONSENT=${consent}( |$)`));
  }
});

test('REGION_URL on another domain deploys with a config whose policies allow it, and leaves none behind', (t) => {
  const dir = deployment(t);
  const args = join(dir, 'firebase-args');
  const result = deploy(dir, 'dev', 'console.log("martha");', { REGION_URL: 'https://region.marthasit.com/region.json', FAKE_FIREBASE_ARGS: args });
  assert.equal(result.status, 0, result.stderr);
  const [, used] = /--config (\S+)/.exec(readFileSync(args, 'utf8'));
  assert.match(readFileSync(`${args}.config`, 'utf8'), /connect-src [^;]*https:\/\/region\.marthasit\.com/);
  assert.equal(existsSync(used), false);
});

/** A deployment whose dev project has an ID to count under, and the app's page the masking is taken from. */
function counted(t) {
  const dir = deployment(t);
  writeFileSync(join(dir, 'app/config/dev.json'), '{"FIREBASE_PROJECT_ID":"test-dev","FIREBASE_MEASUREMENT_ID":"G-DEV1"}');
  copyFileSync(join(root, 'app/web/index.html'), join(dir, 'app/web/index.html'));
  return dir;
}

test('SITE_ANALYTICS=on: the website counts, and the config deployed lets it, with a region site or without', (t) => {
  for (const extra of [{}, { REGION_URL: 'https://region.marthasit.com/region.json' }]) {
    const dir = counted(t);
    const args = join(dir, 'firebase-args');
    const result = deploy(dir, 'dev', 'console.log("martha");', { ANALYTICS_CONSENT: 'on', SITE_ANALYTICS: 'on', FAKE_FIREBASE_ARGS: args, ...extra });
    assert.equal(result.status, 0, result.stderr);
    assert.match(readFileSync(join(dir, 'app/build/web/index.html'), 'utf8'), /martha-site-analytics[\s\S]*G-DEV1/);
    const [, used] = /--config (\S+)/.exec(readFileSync(args, 'utf8'));
    const deployed = readFileSync(`${args}.config`, 'utf8');
    assert.equal(JSON.parse(deployed).hosting.headers.length, JSON.parse(readFileSync(join(root, 'firebase.json'), 'utf8')).hosting.headers.length + 1);
    assert.equal(deployed.includes('https://region.marthasit.com'), 'REGION_URL' in extra);
    assert.equal(existsSync(used), false);
  }
});

test('SITE_ANALYTICS=on stops before anything is built without the consent box, or an ID; so does a word it does not know', (t) => {
  for (const [make, extra, why] of [
    [counted, { SITE_ANALYTICS: 'on' }, /ANALYTICS_CONSENT=on/],
    [counted, { SITE_ANALYTICS: 'on', ANALYTICS_CONSENT: 'off' }, /ANALYTICS_CONSENT=on/],
    [deployment, { SITE_ANALYTICS: 'on', ANALYTICS_CONSENT: 'on' }, /FIREBASE_MEASUREMENT_ID/],
    [counted, { SITE_ANALYTICS: 'yes', ANALYTICS_CONSENT: 'on' }, /SITE_ANALYTICS/],
  ]) {
    const dir = make(t);
    const args = join(dir, 'flutter-args');
    const result = deploy(dir, 'dev', 'console.log("martha");', { ANALYTICS_CONSENT: '', FAKE_FLUTTER_ARGS: args, ...extra });
    assert.notEqual(result.status, 0);
    assert.match(result.stderr, why);
    assert.equal(existsSync(args), false);
  }
});

// scripts/build-site.mjs's two dates as given, whatever they are by now.
const dated = (source, now, next) => source.replace(/const PRIVACY_EFFECTIVE = .*;/, `const PRIVACY_EFFECTIVE = '${now}';`).replace(/const PRIVACY_NEXT = .*;/, `const PRIVACY_NEXT = ${next};`);

test('on prod, once the privacy policy that says Europe is asked is in effect, a deploy of the website without the question stops before the build', (t) => {
  const dir = deployment(t);
  writeFileSync(join(dir, 'app/config/prod.json'), '{"FIREBASE_PROJECT_ID":"marthasit"}');
  const site = join(dir, 'scripts/build-site.mjs');
  const source = readFileSync(site, 'utf8');
  const args = join(dir, 'flutter-args');
  const REGION_URL = 'https://region.marthasit.com/region.json';
  const none = '{ announced: null, effective: null }';
  const inEffect = "{ announced: '2026-01-01', effective: '2026-01-10' }";
  for (const [environment, now, next, extra, built] of [
    ['prod', '2026-12-25', none, {}, true],
    ['prod', '2026-12-25', "{ announced: '2026-01-01', effective: '2999-01-01' }", {}, true],
    ['prod', '2026-12-25', inEffect, {}, false],
    ['prod', '2026-12-25', inEffect, { ANALYTICS_CONSENT: 'on' }, false],
    ['prod', '2026-12-25', inEffect, { REGION_URL }, false],
    ['prod', '2026-12-25', inEffect, { ANALYTICS_CONSENT: 'on', REGION_URL }, true],
    ['prod', '2026-12-26', none, {}, false],
    ['dev', '2026-12-25', inEffect, {}, true],
  ]) {
    writeFileSync(site, dated(source, now, next));
    rmSync(args, { force: true });
    // Stopped at the build when it gets there.
    const result = deploy(dir, environment, 'console.log("martha");', { ANALYTICS_CONSENT: '', REGION_SITE: '', REGION_URL: '', SITE_ANALYTICS: '', FAKE_FLUTTER_ARGS: args, ...extra });
    const what = `${environment} ${now} ${next} ${JSON.stringify(extra)}: ${result.stderr}`;
    assert.equal(existsSync(args), built, what);
    if (built) assert.doesNotMatch(result.stderr, /privacy policy/, what);
    else {
      assert.match(result.stderr, /REGION_SITE=on ANALYTICS_CONSENT=on/, what);
      assert.notEqual(result.status, 0);
    }
  }
});

test('once that policy is in effect, a deploy of only the functions goes on without the question', (t) => {
  const dir = deployment(t);
  writeFileSync(join(dir, 'app/config/prod.json'), '{"FIREBASE_PROJECT_ID":"marthasit"}');
  const site = join(dir, 'scripts/build-site.mjs');
  writeFileSync(site, dated(readFileSync(site, 'utf8'), '2026-12-25', "{ announced: '2026-01-01', effective: '2026-01-10' }"));
  // Firebase runs the hosting hook only when it deploys the website.
  writeFileSync(join(dir, 'scripts/firebase.sh'), '#!/usr/bin/env bash\nprintf "%s" "$*" > "$FAKE_FIREBASE_ARGS"\necho "Deploy complete!"\n', { mode: 0o755 });
  const args = join(dir, 'firebase-args');
  const result = deploy(dir, 'prod', 'console.log("martha");', { ANALYTICS_CONSENT: '', REGION_SITE: '', REGION_URL: '', SITE_ANALYTICS: '', SKIP_LOG_EXCLUSIONS: '1', FAKE_FIREBASE_ARGS: args }, 'functions');
  assert.equal(result.status, 0, result.stderr);
  assert.match(readFileSync(args, 'utf8'), /--only functions/);
});

test('SITE_ANALYTICS=on on prod stops before the build until the privacy policy that says so is in effect', (t) => {
  const dir = counted(t);
  writeFileSync(join(dir, 'app/config/prod.json'), '{"FIREBASE_PROJECT_ID":"marthasit","FIREBASE_MEASUREMENT_ID":"G-PROD1"}');
  const site = join(dir, 'scripts/build-site.mjs');
  const source = readFileSync(site, 'utf8');
  const args = join(dir, 'flutter-args');
  // The dates as they were; then the ways the new policy is in effect: its
  // day has come, or it is the one in force.
  for (const [now, next, built] of [
    ['2026-12-25', '{ announced: null, effective: null }', false],
    ['2026-12-25', "{ announced: '2026-01-01', effective: '2999-01-01' }", false],
    ['2026-12-25', "{ announced: '2026-01-01', effective: '2026-01-10' }", true],
    ['2026-12-26', '{ announced: null, effective: null }', true],
  ]) {
    writeFileSync(site, dated(source, now, next));
    rmSync(args, { force: true });
    // Stopped at the build when it gets there.
    const result = deploy(dir, 'prod', 'console.log("martha");', { ANALYTICS_CONSENT: 'on', SITE_ANALYTICS: 'on', REGION_URL: 'https://region.marthasit.com/region.json', FAKE_FLUTTER_ARGS: args });
    assert.equal(existsSync(args), built, `${now} ${next}: ${result.stderr}`);
    if (!built) assert.match(result.stderr, /privacy policy/);
    if (!built) assert.notEqual(result.status, 0);
  }
});

test('the web app is told the last commit that changed app/, so its errors say which build they came from', (t) => {
  const dir = deployment(t);
  const args = join(dir, 'flutter-args');
  const git = (...a) => spawnSync('git', ['-C', dir, ...a], { encoding: 'utf8' }).stdout.trim();
  const built = () => {
    const result = deploy(dir, 'dev', 'console.log("martha");', { FAKE_FLUTTER_ARGS: args });
    assert.equal(result.status, 0, result.stderr);
    return readFileSync(args, 'utf8').match(/--dart-define=APP_COMMIT=(\S*)/)[1];
  };
  // Outside a repository there is none to tell.
  assert.equal(built(), '');
  git('init', '-q');
  // What the build leaves (app/build, config) is ignored, as in the repo.
  copyFileSync(join(root, 'app/.gitignore'), join(dir, 'app/.gitignore'));
  git('-c', 'user.name=t', '-c', 'user.email=t@t', 'add', 'app');
  git('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-qm', 'app');
  const app = git('log', '-1', '--format=%h', '--abbrev=7');
  writeFileSync(join(dir, 'elsewhere.txt'), 'x');
  git('-c', 'user.name=t', '-c', 'user.email=t@t', 'add', 'elsewhere.txt');
  git('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-qm', 'not the app');
  assert.equal(built(), app, 'a commit outside app/ is not a new build of it');
  writeFileSync(join(dir, 'app/web/new.js'), 'not added yet');
  assert.equal(built(), `${app}-dirty`, 'a new file is built in too');
  rmSync(join(dir, 'app/web/new.js'));
  writeFileSync(join(dir, 'app/web/favicon.png'), 'changed');
  assert.equal(built(), `${app}-dirty`);
});

test('the web app is told when that commit was made, which platform/app minBuild.web compares', (t) => {
  const dir = deployment(t);
  const args = join(dir, 'flutter-args');
  const git = (env, ...a) => spawnSync('git', ['-C', dir, '-c', 'user.name=t', '-c', 'user.email=t@t', ...a], { encoding: 'utf8', env: { ...process.env, ...env } });
  const built = () => {
    const result = deploy(dir, 'dev', 'console.log("martha");', { FAKE_FLUTTER_ARGS: args });
    assert.equal(result.status, 0, result.stderr);
    return readFileSync(args, 'utf8').match(/--dart-define=APP_BUILT=(\S*)/)[1];
  };
  assert.equal(built(), '0', 'outside a repository nothing holds it back');
  git({}, 'init', '-q');
  copyFileSync(join(root, 'app/.gitignore'), join(dir, 'app/.gitignore'));
  git({}, 'add', 'app');
  git({ GIT_COMMITTER_DATE: '2026-11-29T02:30:00Z' }, 'commit', '-qm', 'app');
  writeFileSync(join(dir, 'elsewhere.txt'), 'x');
  git({}, 'add', 'elsewhere.txt');
  git({ GIT_COMMITTER_DATE: '2026-11-30T02:30:00Z' }, 'commit', '-qm', 'not the app');
  assert.equal(built(), '202611291030', 'the app commit, in UTC+8');
});

test('deploy CLI never builds on generated code a previous build left behind', (t) => {
  // Flutter kept a web plugin registrant from before a plugin was swapped,
  // and the deploy shipped the old plugin.
  const dir = deployment(t);
  const stale = join(dir, 'app/.dart_tool/flutter_build/0123456789abcdef/web_plugin_registrant.dart');
  mkdirSync(dirname(stale), { recursive: true });
  writeFileSync(stale, "import 'package:google_sign_in_web/google_sign_in_web.dart';");
  const result = deploy(dir, 'dev', 'console.log("martha");');
  assert.equal(result.status, 0, result.stderr);
  assert.equal(existsSync(stale), false);
});

test('failed build keeps the last prepared project assets available for the next attempt', (t) => {
  const dir = deployment(t);
  const initial = deploy(dir, 'dev', 'console.log("martha");');
  assert.equal(initial.status, 0, initial.stderr);
  const failed = deploy(dir, 'dev', 'console.log("changed");', { FAKE_FLUTTER_FAIL: '1' });
  assert.equal(failed.status, 1);
  const history = join(dir, '.firebase/web-assets/test-dev');
  assert.equal(readFileSync(join(history, 'main.dart.d3e18322f0.js'), 'utf8'), 'console.log("martha");\n');
  assert.equal(readFileSync(join(history, 'assets/fonts/Icons.a2f6674ce7.otf'), 'utf8'), 'icons A');
  assert.equal(existsSync(join(history, 'main.dart.c8606d046a.js')), false);
  const retry = deploy(dir, 'dev', 'console.log("changed");');
  assert.equal(retry.status, 0, retry.stderr);
  assert.equal(readFileSync(join(dir, 'app/build/web/main.dart.d3e18322f0.js'), 'utf8'), 'console.log("martha");\n');
  assert.equal(readFileSync(join(dir, 'app/build/web/main.dart.c8606d046a.js'), 'utf8'), 'console.log("changed");\n');
});

test('deploy retries when firebase exits 0 without finishing, and succeeds when the retry completes', (t) => {
  const dir = deployment(t);
  const result = deploy(dir, 'dev', 'console.log("martha");', { FAKE_DEPLOY_OUTCOMES: 'incomplete ok' });
  assert.equal(result.status, 0, result.stderr);
  assert.equal(attempts(dir), 2);
  assert.match(result.stdout, /Deploy complete!/);
  assert.match(result.stdout + result.stderr, /Quota Exceeded/, 'output still shows live');
});

test('deploy fails when firebase exits 0 twice without "Deploy complete!"', (t) => {
  const dir = deployment(t);
  const result = deploy(dir, 'dev', 'console.log("martha");', { FAKE_DEPLOY_OUTCOMES: 'incomplete' });
  assert.notEqual(result.status, 0);
  assert.equal(attempts(dir), 2);
  assert.match(result.stderr, /Deploy complete!/);
});

test('deploy still retries a non-zero firebase exit and fails if it keeps failing', (t) => {
  const dir = deployment(t);
  const result = deploy(dir, 'dev', 'console.log("martha");', { FAKE_DEPLOY_OUTCOMES: 'fail' });
  assert.notEqual(result.status, 0);
  assert.equal(attempts(dir), 2);
});

test('a deploy that completes runs firebase once', (t) => {
  const dir = deployment(t);
  const result = deploy(dir, 'dev', 'console.log("martha");');
  assert.equal(result.status, 0, result.stderr);
  assert.equal(attempts(dir), 1);
});

test('the log exclusions go to the project deployed to, and nothing is built or published without them', (t) => {
  const dir = deployment(t);
  const asked = () => readFileSync(join(dir, 'log-exclusions'), 'utf8');
  assert.equal(deploy(dir, 'dev', 'console.log("martha");').status, 0);
  assert.equal(asked(), 'test-dev\n');
  const args = join(dir, 'flutter-args');
  const failed = deploy(dir, 'prod', 'console.log("martha");', { FAKE_LOG_EXCLUSIONS_FAIL: '1', FAKE_FLUTTER_ARGS: args });
  assert.notEqual(failed.status, 0);
  assert.equal(asked(), 'test-dev\ntest-prod\n');
  assert.equal(attempts(dir), 1, 'only the first deploy');
  assert.equal(existsSync(args), false);
});

test('the log exclusions are for functions, one of them too, and hosting, not for rules alone', (t) => {
  const dir = deployment(t);
  // Nothing of the website here, so no predeploy.
  writeFileSync(join(dir, 'scripts/firebase.sh'), '#!/usr/bin/env bash\necho "Deploy complete!"\n', { mode: 0o755 });
  const run = (only) => assert.equal(deploy(dir, 'dev', '', {}, only).status, 0, only);
  run('firestore,storage');
  assert.equal(existsSync(join(dir, 'log-exclusions')), false);
  run('functions:churchPage');
  assert.equal(readFileSync(join(dir, 'log-exclusions'), 'utf8'), 'test-dev\n');
});

test('firebase exit code survives the retry', (t) => {
  const dir = deployment(t);
  const result = deploy(dir, 'dev', 'console.log("martha");', { FAKE_DEPLOY_OUTCOMES: 'fail2' });
  assert.equal(result.status, 2);
  assert.equal(attempts(dir), 2);
});

test('a non-zero exit is a failure even when "Deploy complete!" was printed', (t) => {
  const dir = deployment(t);
  const result = deploy(dir, 'dev', 'console.log("martha");', { FAKE_DEPLOY_OUTCOMES: 'done2' });
  assert.equal(result.status, 2);
});

test('deploy leaves no temp file behind, on success or failure', (t) => {
  const dir = deployment(t);
  for (const outcome of ['ok', 'incomplete ok', 'fail']) {
    deploy(dir, 'dev', 'console.log("martha");', { FAKE_DEPLOY_OUTCOMES: outcome });
    assert.deepEqual(readdirSync(join(dir, 'tmp')), [], outcome);
  }
});

test('Ctrl-C during a deploy stops it: no retry, no temp file', async (t) => {
  const dir = deployment(t);
  const child = spawn('bash', [join(dir, 'scripts/deploy.sh'), 'dev', '--only', 'hosting'], {
    detached: true,
    stdio: 'ignore',
    env: { ...process.env, PATH: `${join(dir, 'bin')}:${process.env.PATH}`, FAKE_MAIN: 'console.log("martha");', SUPPORT_PAYMENTS: 'off', WEB_LIVE_ORIGIN: '', FAKE_DEPLOY_OUTCOMES: 'hang' },
  });
  const exited = new Promise((resolve) => child.on('exit', (code, signal) => resolve({ code, signal })));
  for (let i = 0; i < 300 && !existsSync(join(dir, 'hung')); i++) await new Promise((r) => setTimeout(r, 100));
  assert.ok(existsSync(join(dir, 'hung')), 'firebase started');
  process.kill(-child.pid, 'SIGINT'); // what the terminal sends on Ctrl-C
  const result = await Promise.race([exited, new Promise((r) => setTimeout(() => r('timeout'), 15000))]);
  if (result === 'timeout') process.kill(-child.pid, 'SIGKILL');
  assert.notEqual(result, 'timeout', 'stops');
  assert.notEqual(result.code, 0);
  assert.equal(attempts(dir), 1, 'does not deploy again');
  assert.deepEqual(readdirSync(join(dir, 'tmp')), []);
});

test('a prod deploy that adds nothing to 新功能 stops before building; dev does not', async (t) => {
  const dir = deployment(t);
  const first = deploy(dir, 'dev', 'console.log("martha");');
  assert.equal(first.status, 0, first.stderr);
  // The site serves what the last deploy published.
  const published = readFileSync(join(dir, 'app/build/web/whats-new.json'));
  const server = createServer((request, response) => response.end(published));
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  t.after(() => server.close());
  const run = (environment, extra = {}) => {
    const child = spawn('bash', [join(dir, 'scripts/deploy.sh'), environment, '--only', 'hosting'], {
      env: {
        ...process.env, PATH: `${join(dir, 'bin')}:${process.env.PATH}`, FAKE_MAIN: 'console.log("martha");', SUPPORT_PAYMENTS: 'off', WHATS_NEW: '',
        WEB_LIVE_ORIGIN: `http://127.0.0.1:${server.address().port}`, FAKE_FLUTTER_ARGS: join(dir, 'flutter-args'), ...extra,
      },
    });
    let stderr = '';
    child.stderr.on('data', (d) => (stderr += d));
    child.stdout.resume();
    return new Promise((r) => child.on('exit', (status) => r({ status, stderr })));
  };
  rmSync(join(dir, 'flutter-args'), { force: true });
  const stopped = await run('prod');
  assert.equal(stopped.status, 1, stopped.stderr);
  assert.match(stopped.stderr, /WHATS_NEW=none/);
  assert.equal(existsSync(join(dir, 'flutter-args')), false, 'stopped before the build');
});
