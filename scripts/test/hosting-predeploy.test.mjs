import assert from 'node:assert/strict';
import { execFile, execFileSync, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { createServer } from 'node:http';
import { copyFileSync, cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');

function deployment(t) {
  // The public predeploy CLI finds its build relative to its own script.
  // Copy only deployment packaging inputs: never write to the real build,
  // read app/config, invoke Flutter/Firebase, or install dependencies.
  const dir = mkdtempSync(join(tmpdir(), 'martha-hosting-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  mkdirSync(join(dir, 'scripts'));
  for (const script of ['hosting-predeploy.sh', 'firebase-preload.mjs', 'prune-web-archive.mjs', 'fingerprint-fonts.mjs', 'fingerprint-web.mjs', 'release-web.mjs', 'build-site.mjs', 'web-archive.mjs', 'csp.mjs', 'whats-new.mjs', 'region-url.mjs']) {
    copyFileSync(join(root, 'scripts', script), join(dir, 'scripts', script));
  }
  assert.ok(existsSync(join(root, 'landing/node_modules/marked')), 'use existing website dependencies; do not install in tests');
  copyFileSync(join(root, 'firebase.json'), join(dir, 'firebase.json'));
  mkdirSync(join(dir, 'app/lib/domain'), { recursive: true });
  copyFileSync(join(root, 'app/lib/domain/whats_new_list.dart'), join(dir, 'app/lib/domain/whats_new_list.dart'));
  cpSync(join(root, 'landing'), join(dir, 'landing'), { recursive: true });
  const web = join(dir, 'app/build/web');
  mkdirSync(join(web, 'assets/fonts'), { recursive: true });
  mkdirSync(join(web, 'canvaskit'));
  mkdirSync(join(web, 'icons'));
  writeFileSync(join(web, 'canvaskit/canvaskit.js'), 'engine');
  writeFileSync(join(web, 'canvaskit/canvaskit.wasm'), 'engine wasm');
  writeFileSync(join(web, 'icons/Icon-192.png'), 'icon');
  writeFileSync(join(web, 'favicon.png'), 'favicon');
  writeFileSync(join(web, 'manifest.json'), '{}');
  for (const script of ['martha_app.js', 'martha_app_sw.js']) copyFileSync(join(root, 'app/web', script), join(web, script));
  writeFileSync(join(web, 'index.html'), '<html><head><base href="/"></head><body><script src="martha_app.js"></script><script src="flutter_bootstrap.js" async></script></body></html>');
  writeFileSync(join(web, 'main.dart.js'), 'console.log("martha");\n');
  writeFileSync(join(web, 'flutter_bootstrap.js'), '_flutter.buildConfig = {"builds":[{"compileTarget":"dart2js","renderer":"canvaskit","mainJsPath":"main.dart.js"},{}]};\n_flutter.loader.load({});');
  writeFileSync(join(web, 'assets/fonts/Icons.otf'), 'icons A');
  writeFileSync(join(web, 'assets/FontManifest.json'), '[{"family":"Icons","fonts":[{"asset":"fonts/Icons.otf"}]}]');
  writeFileSync(join(web, 'flutter_service_worker.js'), 'self.addEventListener("activate", () => self.registration.unregister());');
  return { dir, web };
}

function predeploy(dir, extra = {}) {
  return execFileSync('bash', [join(dir, 'scripts/hosting-predeploy.sh')], {
    encoding: 'utf8',
    env: { ...process.env, GCLOUD_PROJECT: 'test-martha-dev', SUPPORT_PAYMENTS: 'off', WEB_LIVE_ORIGIN: '', ...extra },
  });
}

test('Hosting CLI packages stable HTML/bootstrap with versioned JS and fonts, including on rerun', (t) => {
  const { dir, web } = deployment(t);
  const html = readFileSync(join(web, 'index.html'), 'utf8');
  const worker = readFileSync(join(web, 'flutter_service_worker.js'), 'utf8');
  predeploy(dir);
  assert.match(readFileSync(join(web, 'flutter_bootstrap.js'), 'utf8'), /"mainJsPath":"main\.dart\.d3e18322f0\.js"/);
  assert.equal(readFileSync(join(web, 'main.dart.d3e18322f0.js'), 'utf8'), 'console.log("martha");\n');
  const packagedHtml = readFileSync(join(web, 'app.html'), 'utf8');
  assert.match(packagedHtml, /martha-boot/);
  assert.match(packagedHtml, /\/releases\/[0-9a-f]{20}\/flutter_bootstrap\.js/);
  assert.notEqual(packagedHtml, html);
  assert.doesNotMatch(readFileSync(join(web, 'index.html'), 'utf8'), /flutter_bootstrap/);
  assert.equal(readFileSync(join(web, 'flutter_service_worker.js'), 'utf8'), worker);
  assert.match(readFileSync(join(web, 'assets/FontManifest.json'), 'utf8'), /Icons\.a2f6674ce7\.otf/);
  assert.equal(readFileSync(join(dir, '.firebase/web-assets/test-martha-dev/assets/fonts/Icons.a2f6674ce7.otf'), 'utf8'), 'icons A');
  const bootstrap = readFileSync(join(web, 'flutter_bootstrap.js'), 'utf8');
  predeploy(dir);
  assert.equal(readFileSync(join(web, 'app.html'), 'utf8'), packagedHtml);
  assert.equal(readFileSync(join(web, 'flutter_bootstrap.js'), 'utf8'), bootstrap);
});

test('SITE_ANALYTICS=on without the consent box stops before the build is changed', (t) => {
  const { dir, web } = deployment(t);
  const html = readFileSync(join(web, 'index.html'), 'utf8');
  for (const extra of [{ SITE_ANALYTICS: 'on', ANALYTICS_CONSENT: '' }, { SITE_ANALYTICS: 'yes', ANALYTICS_CONSENT: 'on' }]) {
    assert.throws(() => predeploy(dir, extra), /SITE_ANALYTICS/);
    assert.equal(readFileSync(join(web, 'index.html'), 'utf8'), html);
    assert.equal(existsSync(join(web, 'app.html')), false);
  }
});

test('on prod, a deploy by the Firebase CLI alone stops too without the question the privacy policy in effect speaks of', (t) => {
  const { dir, web } = deployment(t);
  const html = readFileSync(join(web, 'index.html'), 'utf8');
  const site = join(dir, 'scripts/build-site.mjs');
  const source = readFileSync(site, 'utf8');
  const policy = (next) => writeFileSync(site, source.replace(/const PRIVACY_NEXT = .*;/, `const PRIVACY_NEXT = ${next};`));
  const prod = { GCLOUD_PROJECT: 'marthasit', SITE_ANALYTICS: '', ANALYTICS_CONSENT: '', REGION_URL: '' };
  policy("{ announced: '2026-01-01', effective: '2026-01-10' }");
  for (const extra of [{}, { ANALYTICS_CONSENT: 'on' }, { REGION_URL: 'https://region.marthasit.com/region.json' }]) {
    assert.throws(() => predeploy(dir, { ...prod, ...extra }), /REGION_SITE=on ANALYTICS_CONSENT=on/);
    assert.equal(readFileSync(join(web, 'index.html'), 'utf8'), html);
  }
  policy('{ announced: null, effective: null }');
  predeploy(dir, prod);
  assert.ok(existsSync(join(web, 'app.html')), 'as before while it has no dates');
});

test("the app's page has a policy for its scripts, the same page in the release's shell, and so has Google Calendar's last page", (t) => {
  const { dir, web } = deployment(t);
  copyFileSync(join(root, 'app/web/calendar-done.html'), join(web, 'calendar-done.html'));
  predeploy(dir);
  const allowed = (html) => /<head><meta http-equiv="Content-Security-Policy" content="script-src ([^"]*)">/.exec(html)?.[1] ?? '';
  const sha = (text) => `'sha256-${createHash('sha256').update(text).digest('base64')}'`;
  const inline = (html) => [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((m) => m[1]);
  const app = readFileSync(join(web, 'app.html'), 'utf8');
  assert.ok(inline(app).some((script) => script.includes('marthaBootRelease')));
  for (const script of inline(app)) assert.ok(allowed(app).includes(sha(script)), script);
  assert.match(allowed(app), /https:\/\/apis\.google\.com/);
  const { id } = JSON.parse(readFileSync(join(web, 'release.json'), 'utf8'));
  assert.equal(readFileSync(join(web, `releases/${id}/app.html`), 'utf8'), app);
  const done = readFileSync(join(web, 'calendar-done.html'), 'utf8');
  for (const script of inline(done)) assert.ok(allowed(done).includes(sha(script)));
  predeploy(dir);
  assert.equal(readFileSync(join(web, 'calendar-done.html'), 'utf8'), done, 'a predeploy run again');
});

test("the region site's domain, which only the pages' policy names, makes another release; without one the release is as before", (t) => {
  const release = (REGION_URL) => {
    const { dir, web } = deployment(t);
    for (const script of ['regions.mjs', 'region-url.mjs']) copyFileSync(join(root, 'scripts', script), join(dir, 'scripts', script));
    const pack = () => {
      predeploy(dir, { REGION_URL });
      return { id: JSON.parse(readFileSync(join(web, 'release.json'), 'utf8')).id, html: readFileSync(join(web, 'app.html'), 'utf8') };
    };
    const first = pack();
    assert.deepEqual(pack(), first, 'a predeploy run again');
    return first;
  };
  const none = release('');
  assert.doesNotMatch(none.html, /region/);
  assert.equal(release('/region.json').id, none.id, 'this site, which the policy allows already');
  const ids = ['https://marthasit-region-dev.web.app/region.json', 'https://region.marthasit.com/region.json'].map((url) => release(url).id);
  assert.equal(new Set([none.id, ...ids]).size, 3);
});

test('security.txt says whom to tell, for less than a year from the deploy', (t) => {
  const { dir, web } = deployment(t);
  predeploy(dir);
  const text = readFileSync(join(web, '.well-known/security.txt'), 'utf8');
  assert.match(text, /^Contact: mailto:support@marthasit\.com$/m);
  assert.match(text, /^Canonical: https:\/\/test-martha-dev\.web\.app\/\.well-known\/security\.txt$/m);
  const expires = Date.parse(/^Expires: (\S+)$/m.exec(text)[1]);
  const days = (expires - Date.now()) / 86400e3;
  assert.ok(days > 300 && days < 365, String(days));
});

test('Hosting CLI without a Firebase project fails before altering the build', (t) => {
  const { dir, web } = deployment(t);
  const env = { ...process.env };
  delete env.GCLOUD_PROJECT;
  const result = spawnSync('bash', [join(dir, 'scripts/hosting-predeploy.sh')], { encoding: 'utf8', env });
  assert.equal(result.status, 1);
  assert.match(result.stderr, /Firebase project id is required/);
  assert.equal(existsSync(join(web, 'index.html')), true);
  assert.equal(existsSync(join(web, 'app.html')), false);
  assert.equal(existsSync(join(web, 'assets/fonts/Icons.otf')), true);
  assert.equal(existsSync(join(web, 'main.dart.d3e18322f0.js')), false);
  assert.equal(existsSync(join(dir, '.firebase/web-assets')), false);
});

test('Hosting CLI for production stops at a post dated in the future, before altering the build', (t) => {
  const { dir, web } = deployment(t);
  writeFileSync(join(dir, 'landing/blog/not-yet.md'), '---\ntitle: T\ndate: 2999-01-01\ndescription: D\n---\nBody\n');
  const result = spawnSync('bash', [join(dir, 'scripts/hosting-predeploy.sh')], {
    encoding: 'utf8',
    env: { ...process.env, GCLOUD_PROJECT: 'marthasit', WEB_LIVE_ORIGIN: '' },
  });
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /blog\/not-yet\.md: 2999-01-01/);
  assert.equal(existsSync(join(web, 'app.html')), false);
  assert.equal(existsSync(join(web, 'main.dart.d3e18322f0.js')), false);
  assert.equal(existsSync(join(dir, '.firebase/web-assets')), false);
});

test('font processing must succeed before any JS hash is published or archived', (t) => {
  const { dir, web } = deployment(t);
  writeFileSync(join(web, 'assets/FontManifest.json'), '{malformed');
  const result = spawnSync('bash', [join(dir, 'scripts/hosting-predeploy.sh')], {
    encoding: 'utf8',
    env: { ...process.env, GCLOUD_PROJECT: 'test-martha-dev', WEB_LIVE_ORIGIN: '' },
  });
  assert.notEqual(result.status, 0);
  assert.equal(existsSync(join(web, 'main.dart.d3e18322f0.js')), false);
  assert.equal(existsSync(join(dir, '.firebase/web-assets')), false);
  assert.match(readFileSync(join(web, 'flutter_bootstrap.js'), 'utf8'), /"mainJsPath":"main\.dart\.js"/);
});

test('Hosting CLI packages a wasm build with versioned wasm and module entries', (t) => {
  const { dir, web } = deployment(t);
  writeFileSync(join(web, 'flutter_bootstrap.js'), '_flutter.buildConfig = {"builds":[{"compileTarget":"dart2wasm","renderer":"skwasm","mainWasmPath":"main.dart.wasm","jsSupportRuntimePath":"main.dart.mjs"},{"compileTarget":"dart2js","mainJsPath":"main.dart.js"},{}]}; _flutter.loader.load({});');
  writeFileSync(join(web, 'main.dart.wasm'), 'wasm entry');
  writeFileSync(join(web, 'main.dart.mjs'), 'module entry');
  predeploy(dir);
  const bootstrap = readFileSync(join(web, 'flutter_bootstrap.js'), 'utf8');
  assert.match(bootstrap, /"mainWasmPath":"main\.dart\.ad50759298\.wasm","jsSupportRuntimePath":"main\.dart\.b108204f3a\.mjs"/);
  assert.equal(readFileSync(join(dir, '.firebase/web-assets/test-martha-dev/main.dart.ad50759298.wasm'), 'utf8'), 'wasm entry');
  const release = JSON.parse(readFileSync(join(web, 'release.json'), 'utf8'));
  const manifest = JSON.parse(readFileSync(join(web, release.manifest.slice(1)), 'utf8'));
  assert.ok(manifest.files.some((f) => f.url === '/main.dart.b108204f3a.mjs'));
});

test('a release live on the site but not in the archive stops the deploy before the build is changed', async (t) => {
  // #170: the archive had been made again from nothing, and a deploy took
  // every older release off Hosting.
  const { dir, web } = deployment(t);
  const id = 'f'.repeat(20);
  const server = createServer((request, response) => {
    response.writeHead(200, { 'content-type': 'application/json' });
    response.end(JSON.stringify({ schema: 1, project: 'test-martha-dev', id, metadata: `/releases/${id}/release.json`, manifest: `/releases/${id}/release-manifest.json`, manifestSha256: '0'.repeat(64) }));
  });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  t.after(() => server.close());
  const result = await new Promise((resolve) => {
    execFile('bash', [join(dir, 'scripts/hosting-predeploy.sh')], {
      encoding: 'utf8',
      env: { ...process.env, GCLOUD_PROJECT: 'test-martha-dev', SUPPORT_PAYMENTS: 'off', WEB_LIVE_ORIGIN: `http://127.0.0.1:${server.address().port}` },
    }, (error, stdout, stderr) => resolve({ status: error ? error.code : 0, stderr }));
  });
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, new RegExp(`release ${id}, live on`));
  assert.match(result.stderr, /restore-web-archive\.mjs/);
  assert.match(readFileSync(join(web, 'index.html'), 'utf8'), /flutter_bootstrap/);
  assert.equal(existsSync(join(web, 'app.html')), false);
  assert.equal(existsSync(join(web, 'release.json')), false);
});

test('rerun succeeds when the archive put an old release\'s Material Symbols Outlined font back into the build', (t) => {
  const { dir, web } = deployment(t);
  const bytes = 'old outlined font';
  const hash = createHash('sha256').update(bytes).digest('hex').slice(0, 10);
  const old = join(dir, `.firebase/web-assets/test-martha-dev/assets/fonts/MaterialSymbolsOutlined.${hash}.ttf`);
  mkdirSync(dirname(old), { recursive: true });
  writeFileSync(old, bytes);
  predeploy(dir);
  // The first run restored the old font next to the build's own; a deploy
  // retry runs the predeploy again over that same build.
  assert.equal(readFileSync(join(web, `assets/fonts/MaterialSymbolsOutlined.${hash}.ttf`), 'utf8'), bytes);
  predeploy(dir);
});

test('fingerprint-fonts still rejects an unfingerprinted Outlined font left in the build', (t) => {
  const { dir, web } = deployment(t);
  writeFileSync(join(web, 'assets/fonts/MaterialSymbolsOutlined.ttf'), 'fresh outlined');
  const result = spawnSync('node', [join(dir, 'scripts/fingerprint-fonts.mjs'), web], { encoding: 'utf8' });
  assert.equal(result.status, 1);
  assert.match(result.stderr, /unused Material Symbols font still in the build/);
});

test("ANALYTICS_CONSENT=on puts the consent script in the app's page, which its policy allows", (t) => {
  const { dir, web } = deployment(t);
  const placeholder = '<!--analytics-consent-->';
  writeFileSync(join(web, 'index.html'), `<html><head><base href="/">${placeholder}</head><body><script src="martha_app.js"></script><script src="flutter_bootstrap.js" async></script></body></html>`);
  predeploy(dir, { ANALYTICS_CONSENT: 'on' });
  const app = readFileSync(join(web, 'app.html'), 'utf8');
  const script = /<script>(\/\*martha-consent\*\/[\s\S]*?)<\/script>/.exec(app)?.[1];
  assert.ok(script);
  assert.ok(app.includes(`'sha256-${createHash('sha256').update(script).digest('base64')}'`));
  predeploy(dir, { ANALYTICS_CONSENT: 'on' });
  assert.equal(readFileSync(join(web, 'app.html'), 'utf8'), app);
});
