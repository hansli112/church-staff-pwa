import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';

import { withRegion } from '../region-url.mjs';
import { directives, header, hosting } from './hosting.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');

// Where the consent question is asked: the EU, Iceland, Liechtenstein,
// Norway, the United Kingdom and Switzerland; the parts of the EU with a
// code of their own; Svalbard and Jan Mayen (Norway's law applies the
// GDPR there); Gibraltar and the Crown Dependencies.
const ASK = ('AT BE BG HR CY CZ DK EE FI FR DE GR HU IE IT LV LT LU MT NL PL PT RO SK SI ES SE ' +
  'IS LI NO SJ GB CH AX GF GP MQ MF RE YT GI JE GG IM').split(' ');
// ISO 3166-1 alpha-2, from the time zone database's copy of the list.
const ISO = readFileSync('/usr/share/zoneinfo/iso3166.tab', 'utf8')
  .split('\n').filter((line) => /^[A-Z]{2}\t/.test(line)).map((line) => line.slice(0, 2));
const ORIGINS = { 'marthasit-dev': 'https://marthasit-region-dev.web.app', marthasit: 'https://marthasit-region.web.app' };

const regions = (...args) => execFileSync(process.execPath, [join(root, 'scripts/regions.mjs'), ...args], { encoding: 'utf8', stdio: 'pipe' });

function scratch(t) {
  const dir = mkdtempSync(join(tmpdir(), 'martha-regions-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  return dir;
}

function build(t, project = 'marthasit-dev') {
  const dir = scratch(t);
  regions('build', project, dir);
  return {
    dir,
    files: join(dir, 'public'),
    json: (path) => JSON.parse(readFileSync(join(dir, 'public', path), 'utf8')),
    hosting: JSON.parse(readFileSync(join(dir, 'firebase.json'), 'utf8')).hosting,
  };
}

test('an unknown country is asked', (t) => {
  assert.deepEqual(build(t).json('region.json'), { ask: true });
});

test('every country but the European list has its own answer: not asked', (t) => {
  const { files, json } = build(t);
  assert.equal(ISO.length, 249);
  assert.equal(ASK.length, 44);
  const expected = ISO.filter((code) => !ASK.includes(code)).map((code) => `ALL_${code.toLowerCase()}`).sort();
  assert.deepEqual(readdirSync(join(files, 'i18n')).sort(), expected);
  for (const folder of expected) {
    assert.deepEqual(readdirSync(join(files, 'i18n', folder)), ['region.json'], folder);
    assert.deepEqual(json(`i18n/${folder}/region.json`), { ask: false }, folder);
  }
});

test('the site has nothing else, and anything else is a 404', (t) => {
  const { files, hosting: site } = build(t);
  assert.deepEqual(readdirSync(files).sort(), ['i18n', 'region.json']);
  assert.equal(site.rewrites, undefined);
  assert.equal(site.redirects, undefined);
});

test('a build run again keeps no folder from before', (t) => {
  const { dir, files } = build(t);
  mkdirSync(join(files, 'i18n/ALL_de'), { recursive: true });
  writeFileSync(join(files, 'i18n/ALL_de/region.json'), '{"ask":false}');
  regions('build', 'marthasit-dev', dir);
  assert.ok(!readdirSync(join(files, 'i18n')).includes('ALL_de'));
});

test('Hosting picks by country from i18n/, any page may read it, nobody keeps it, no search engine lists it', (t) => {
  const { hosting: site } = build(t);
  assert.equal(site.public, 'public');
  assert.deepEqual(site.i18n, { root: '/i18n' });
  for (const path of ['/region.json', '/i18n/ALL_tw/region.json']) {
    assert.equal(header(path, 'cache-control', site.headers), 'no-store', path);
    assert.equal(header(path, 'access-control-allow-origin', site.headers), '*', path);
    assert.equal(header(path, 'x-robots-tag', site.headers), 'noindex', path);
    assert.equal(header(path, 'x-content-type-options', site.headers), 'nosniff', path);
  }
});

test('each project has its own site; another project has none', (t) => {
  for (const [project, origin] of Object.entries(ORIGINS)) {
    assert.equal(`https://${build(t, project).hosting.site}.web.app`, origin);
    assert.equal(regions('url', project), `${origin}/region.json\n`);
  }
  assert.throws(() => regions('url', 'demo-martha'), /demo-martha/);
  assert.throws(() => regions('build', 'demo-martha', scratch(t)), /demo-martha/);
});

// i18n on the main site splits its whole CDN cache by language and country.
test('the main site has no i18n and no region.json', () => {
  assert.equal(hosting.i18n, undefined);
  assert.ok(!JSON.stringify(hosting).includes('region.json'));
  assert.doesNotMatch(readFileSync(join(root, 'scripts/hosting-predeploy.sh'), 'utf8'), /regions\.mjs" build/);
});

/** deploy.sh in a scratch repository, the build and Firebase replaced by scripts that note what they are given. */
function deploy(t, environment, only, extra = {}) {
  const dir = scratch(t);
  for (const path of ['scripts', 'app/config', 'bin']) mkdirSync(join(dir, path), { recursive: true });
  for (const script of ['deploy.sh', 'regions.mjs', 'region-url.mjs']) copyFileSync(join(root, 'scripts', script), join(dir, 'scripts', script));
  writeFileSync(join(dir, 'scripts/whats-new.mjs'), '');
  copyFileSync(join(root, 'firebase.json'), join(dir, 'firebase.json'));
  writeFileSync(join(dir, 'app/config/dev.json'), '{"FIREBASE_PROJECT_ID":"marthasit-dev"}');
  writeFileSync(join(dir, 'app/config/prod.json'), '{"FIREBASE_PROJECT_ID":"marthasit"}');
  writeFileSync(join(dir, 'scripts/wasm-names.mjs'), '');
  writeFileSync(join(dir, 'scripts/log-exclusions.mjs'), '');
  // What prod asks of the privacy policy's dates (deploy.test.mjs): nothing against it.
  writeFileSync(join(dir, 'scripts/build-site.mjs'), '');
  mkdirSync(join(dir, 'landing/node_modules'), { recursive: true });
  writeFileSync(join(dir, 'scripts/storage-cors.sh'), '#!/usr/bin/env bash\n', { mode: 0o755 });
  writeFileSync(join(dir, 'bin/flutter'), '#!/usr/bin/env bash\ntouch ../built\n', { mode: 0o755 });
  // The region site's answer: FAKE_REGION is the body, a space and the status.
  writeFileSync(join(dir, 'bin/curl'), `#!/usr/bin/env bash
printf '%s' "\${@: -1}" > "${dir}/fetched"
[ "\${FAKE_REGION-}" != unreachable ] || { echo 'curl: (6) no host' >&2; printf ' 000'; exit 6; }
printf '%s' "\${FAKE_REGION-}"
`, { mode: 0o755 });
  writeFileSync(join(dir, 'scripts/firebase.sh'), `#!/usr/bin/env bash
cd "$(dirname "$0")/.."
printf '%s' "$*" > args
printf '%s' "\${REGION_URL:-}" > region-url
while [ $# -gt 0 ]; do if [ "$1" = --config ]; then cp "$2" config; ls "$(dirname "$2")/public" > public 2>/dev/null; fi; shift; done
echo "Deploy complete!"
`, { mode: 0o755 });
  // Not set, rather than set to nothing: bash would export a value given to a
  // variable that came from the environment, and hide a missing export.
  const { REGION_SITE, REGION_URL, ANALYTICS_CONSENT, ...inherited } = process.env;
  const env = { ...inherited, PATH: `${join(dir, 'bin')}:${process.env.PATH}`, FAKE_REGION: '{"ask":true} 200', ...extra };
  const result = spawnSync('bash', [join(dir, 'scripts/deploy.sh'), environment, ...(only ? ['--only', only] : [])], { encoding: 'utf8', env });
  const read = (file) => (existsSync(join(dir, file)) ? readFileSync(join(dir, file), 'utf8') : null);
  return { ...result, dir, read, config: JSON.parse(read('config')) };
}

test('--only region deploys that site and builds no app', (t) => {
  for (const [environment, site] of [['dev', 'marthasit-region-dev'], ['prod', 'marthasit-region']]) {
    const result = deploy(t, environment, 'region');
    assert.equal(result.status, 0, result.stderr);
    assert.match(result.read('args'), /^marthasit(-dev)? deploy --only hosting /);
    assert.equal(result.config.hosting.site, site);
    assert.equal(result.read('public'), 'i18n\nregion.json\n');
    assert.equal(result.read('built'), null);
  }
});

test('region with anything else is refused before anything is deployed', (t) => {
  const result = deploy(t, 'dev', 'hosting,region');
  assert.equal(result.status, 1);
  assert.match(result.stderr, /on its own/);
  assert.equal(result.read('args'), null);
  assert.equal(result.read('built'), null);
});

test("without REGION_SITE=on the main site deploys as before, whether the region site exists or not", (t) => {
  for (const only of ['hosting', undefined]) {
    const result = deploy(t, 'prod', only);
    assert.equal(result.status, 0, result.stderr);
    assert.doesNotMatch(result.read('args'), /--config/);
    assert.equal(result.read('region-url'), '');
  }
});

test("REGION_SITE=on gives the main site that environment's address and lets its pages fetch from that domain only", (t) => {
  const policies = (config) => config.headers.flatMap((r) => r.headers).filter((h) => h.key === 'Content-Security-Policy').map((h) => directives(h.value));
  for (const [environment, project, other] of [['dev', 'marthasit-dev', 'marthasit'], ['prod', 'marthasit', 'marthasit-dev']]) {
    const result = deploy(t, environment, 'hosting', { REGION_SITE: 'on' });
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.read('region-url'), `${ORIGINS[project]}/region.json`);
    const before = policies(hosting);
    policies(result.config.hosting).forEach((policy, i) => {
      assert.deepEqual(policy, { ...before[i], 'connect-src': [...before[i]['connect-src'], ORIGINS[project]] });
    });
    assert.ok(!JSON.stringify(result.config).includes(ORIGINS[other]));
    assert.deepEqual(result.config, withRegion(JSON.parse(readFileSync(join(root, 'firebase.json'), 'utf8')), `${ORIGINS[project]}/region.json`));
    assert.equal(existsSync(join(result.dir, 'firebase.region.json')), false, 'the copy is gone');
  }
});

/** Stopped before the build, with [message]. */
function refused(result, message) {
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, message);
  assert.equal(result.read('built'), null, 'nothing built');
  assert.equal(result.read('args'), null, 'nothing deployed');
}

test("REGION_URL left over from the other project stops the deploy, REGION_SITE on or not", (t) => {
  for (const [environment, other] of [['prod', 'marthasit-region-dev'], ['dev', 'marthasit-region']]) {
    for (const host of [`${other}.web.app`, `${other}.firebaseapp.com`, `${other}--preview-1a2b.web.app`]) {
      for (const extra of [{}, { REGION_SITE: 'on' }]) {
        refused(deploy(t, environment, 'hosting', { REGION_URL: `https://${host}/region.json`, ...extra }), /REGION_URL .*another project/);
      }
    }
  }
});

test('REGION_URL that is no address stops the deploy; this project\'s own, or a domain of no project, does not', (t) => {
  refused(deploy(t, 'dev', 'hosting', { REGION_URL: 'http://marthasit-region-dev.web.app/region.json' }), /REGION_URL/);
  for (const url of ['https://marthasit-region-dev.web.app/region.json', 'https://region.marthasit.com/region.json']) {
    const result = deploy(t, 'dev', 'hosting', { REGION_URL: url });
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.read('region-url'), url);
  }
});

test('REGION_URL does not matter to a deploy without the main site', (t) => {
  for (const only of ['functions', 'region']) {
    const result = deploy(t, 'prod', only, { REGION_URL: 'https://marthasit-region-dev.web.app/region.json' });
    assert.equal(result.status, 0, result.stderr);
  }
});

test('REGION_SITE is on, off or empty', (t) => {
  for (const value of ['ON', 'yes', '1', 'true']) refused(deploy(t, 'dev', 'hosting', { REGION_SITE: value }), /REGION_SITE/);
  for (const value of ['off', '']) {
    const result = deploy(t, 'dev', 'hosting', { REGION_SITE: value });
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.read('fetched'), null);
    assert.equal(result.read('config'), null);
  }
});

test('ANALYTICS_CONSENT=on with no region site is deployed, with a warning', (t) => {
  const warning = /Warning: .*REGION_SITE=on/;
  for (const extra of [{}, { REGION_SITE: 'off' }, { REGION_URL: '/region.json' }]) {
    const result = deploy(t, 'dev', 'hosting', { ANALYTICS_CONSENT: 'on', ...extra });
    assert.equal(result.status, 0, result.stderr);
    assert.match(result.stderr, warning);
  }
  assert.doesNotMatch(deploy(t, 'dev', 'hosting', { ANALYTICS_CONSENT: 'on', REGION_SITE: 'on' }).stderr, warning);
  assert.doesNotMatch(deploy(t, 'dev', 'hosting').stderr, warning);
  assert.doesNotMatch(deploy(t, 'dev', 'functions', { ANALYTICS_CONSENT: 'on' }).stderr, warning);
});

test('REGION_SITE=on asks the region site first, and stops unless it answers', (t) => {
  for (const answer of ['{"ask":true} 200', '{"ask":false} 200']) {
    const result = deploy(t, 'dev', 'hosting', { REGION_SITE: 'on', FAKE_REGION: answer });
    assert.equal(result.status, 0, result.stderr);
    assert.equal(result.read('fetched'), `${ORIGINS['marthasit-dev']}/region.json`);
  }
  for (const answer of ['unreachable', '{"ask":true} 404', '<html> 200', '{"ask":"no"} 200', '{} 200', ' 200']) {
    refused(deploy(t, 'dev', 'hosting', { REGION_SITE: 'on', FAKE_REGION: answer }), /--only region/);
  }
});
