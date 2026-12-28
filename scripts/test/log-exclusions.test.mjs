import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');

/** What was set by hand in both projects on 2026-12-21, as gcloud prints it. */
const calendarFeed = {
  description: 'calendarFeed URLs carry a private token (#195b)',
  filter: 'resource.type="cloud_run_revision" AND resource.labels.service_name="calendarfeed" AND log_id("run.googleapis.com/requests")',
  name: 'calendarfeed-requests',
};
const someoneElses = { name: 'noisy-health-checks', filter: 'httpRequest.userAgent:"GoogleHC"', disabled: true };

/**
 * A project whose _Default sink has [exclusions], and a gcloud that reads and
 * changes only that, the way the real one does (`sinks update`: --add-exclusion
 * and --update-exclusion, each name=…,filter=…; updating a missing one is an
 * error). [fail] is the subcommand that fails.
 */
function project(t, exclusions, { fail = '' } = {}) {
  const dir = mkdtempSync(join(tmpdir(), 'martha-log-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const sink = { name: '_Default', destination: 'logging.googleapis.com/projects/test-dev/locations/global/buckets/_Default', filter: 'NOT LOG_ID("cloudaudit.googleapis.com/activity")', ...(exclusions && { exclusions }) };
  writeFileSync(join(dir, 'sink.json'), JSON.stringify(sink));
  writeFileSync(join(dir, 'gcloud'), `#!/usr/bin/env node
const { appendFileSync, readFileSync, writeFileSync } = require('node:fs');
const args = process.argv.slice(2);
appendFileSync(${JSON.stringify(join(dir, 'calls'))}, JSON.stringify({ config: process.env.CLOUDSDK_ACTIVE_CONFIG_NAME, args }) + '\\n');
const [group, noun, verb, name] = args;
const die = (message) => { console.error('ERROR: (gcloud.logging.sinks.' + verb + ') ' + message); process.exit(1); };
if (group !== 'logging' || noun !== 'sinks' || name !== '_Default' || !args.includes('--project=test-dev')) die('unexpected: ' + args.join(' '));
if (verb === ${JSON.stringify(fail)}) die('PERMISSION_DENIED: Permission denied');
const file = ${JSON.stringify(join(dir, 'sink.json'))};
const sink = JSON.parse(readFileSync(file, 'utf8'));
if (verb === 'describe') { console.log(JSON.stringify(sink)); process.exit(0); }
if (verb !== 'update') die('unexpected');
const list = sink.exclusions ??= [];
for (const arg of args.slice(4)) {
  if (arg === '--project=test-dev' || arg === '--quiet') continue;
  const [, flag, value] = /^--(add|update)-exclusion=(.*)$/s.exec(arg) ?? die('unexpected ' + arg);
  const given = Object.fromEntries(value.split(',').map((pair) => [pair.slice(0, pair.indexOf('=')), pair.slice(pair.indexOf('=') + 1)]));
  if ('disabled' in given) given.disabled = given.disabled !== '';
  const existing = list.find((e) => e.name === given.name);
  if (flag === 'add') { if (existing) die('duplicate ' + given.name); list.push(given); } else if (existing) Object.assign(existing, given); else die('Exclusions ' + given.name + ' do not exist');
}
writeFileSync(file, JSON.stringify(sink));
`, { mode: 0o755 });
  return {
    run: (env = {}) => spawnSync(process.execPath, [join(root, 'scripts/log-exclusions.mjs'), 'test-dev'], {
      encoding: 'utf8',
      env: { PATH: `${dir}:${process.env.PATH}`, ...env },
    }),
    before: sink,
    sink: () => JSON.parse(readFileSync(join(dir, 'sink.json'), 'utf8')),
    calls: () => (existsSync(join(dir, 'calls')) ? readFileSync(join(dir, 'calls'), 'utf8').trim().split('\n').map((l) => JSON.parse(l)) : []),
  };
}

const named = (sink, name) => sink.exclusions.find((e) => e.name === name);
const updates = (p) => p.calls().filter((c) => c.args[2] === 'update');

test('a project without exclusions gets both', (t) => {
  const p = project(t, undefined);
  const run = p.run();
  assert.equal(run.status, 0, run.stderr);
  assert.deepEqual(p.sink().exclusions.map((e) => e.name).sort(), ['calendarfeed-requests', 'invite-link-requests']);
  assert.deepEqual(named(p.sink(), 'calendarfeed-requests'), calendarFeed);
});

test('the rule set by hand stays as it is; the missing one is added, and a second run changes nothing', (t) => {
  const p = project(t, [calendarFeed]);
  assert.equal(p.run().status, 0);
  assert.deepEqual(named(p.sink(), 'calendarfeed-requests'), calendarFeed);
  assert.ok(named(p.sink(), 'invite-link-requests'));
  assert.equal(updates(p).length, 1);
  assert.doesNotMatch(updates(p)[0].args.join(' '), /calendarfeed-requests/);
  const again = p.run();
  assert.equal(again.status, 0, again.stderr);
  assert.equal(updates(p).length, 1);
});

test('a rule that differs, or was turned off, is put back', (t) => {
  const p = project(t, [{ ...calendarFeed, disabled: true }, { name: 'invite-link-requests', filter: 'severity=DEBUG' }]);
  const run = p.run();
  assert.equal(run.status, 0, run.stderr);
  assert.ok(!named(p.sink(), 'calendarfeed-requests').disabled);
  assert.match(named(p.sink(), 'invite-link-requests').filter, /httpRequest\.requestUrl/);
  assert.equal(p.sink().exclusions.length, 2);
});

test("other exclusions and the sink's own filter and destination are left alone", (t) => {
  const p = project(t, [someoneElses, { ...calendarFeed, filter: 'severity=DEBUG' }]);
  assert.equal(p.run().status, 0);
  assert.deepEqual(named(p.sink(), someoneElses.name), someoneElses);
  assert.equal(p.sink().filter, p.before.filter);
  assert.equal(p.sink().destination, p.before.destination);
  for (const { args } of updates(p)) assert.doesNotMatch(args.join(' '), /noisy-health-checks|--log-filter|--clear-exclusions|--remove-exclusions/);
});

for (const fail of ['describe', 'update']) {
  test(`a failed ${fail} fails the run, says what is exposed and shows gcloud's reason`, (t) => {
    const p = project(t, [someoneElses], { fail });
    const run = p.run();
    assert.equal(run.status, 1);
    assert.match(run.stderr, /PERMISSION_DENIED/);
    assert.match(run.stderr, /test-dev.*invite codes/s);
    assert.match(run.stderr, /logging\.sinks\.update/);
    assert.deepEqual(p.sink(), p.before);
  });
}

test('SKIP_LOG_EXCLUSIONS=1 skips them with a warning, for an urgent deploy; any other value does not', (t) => {
  const p = project(t, undefined, { fail: 'describe' });
  const skipped = p.run({ SKIP_LOG_EXCLUSIONS: '1' });
  assert.equal(skipped.status, 0, skipped.stderr);
  assert.deepEqual(p.calls(), []);
  assert.match(skipped.stderr, /WARNING.*SKIP_LOG_EXCLUSIONS=1.*test-dev/s);
  assert.match(skipped.stderr, /node scripts\/log-exclusions\.mjs test-dev/);
  for (const value of ['', '0', 'true']) assert.equal(p.run({ SKIP_LOG_EXCLUSIONS: value }).status, 1, value);
});

test('gcloud runs as the martha configuration, or the one asked for', (t) => {
  const p = project(t, [calendarFeed]);
  p.run();
  p.run({ MARTHA_GCLOUD_CONFIG: 'other' });
  assert.deepEqual([...new Set(p.calls().map((c) => c.config))], ['martha', 'other']);
});

test('the invite rule takes request logs of any service whose address or referer has an invite link', (t) => {
  const p = project(t, undefined);
  p.run();
  const { filter } = named(p.sink(), 'invite-link-requests');
  assert.doesNotMatch(filter, /service_name|status/);
  const shape = /^resource\.type="cloud_run_revision" AND log_id\("run\.googleapis\.com\/requests"\) AND \(httpRequest\.requestUrl=~"\(\?i\)(.+?)" OR httpRequest\.referer=~"\(\?i\)(.+?)"\)$/.exec(filter);
  assert.ok(shape, filter);
  for (const source of shape.slice(1)) {
    const pattern = new RegExp(source, 'i');
    for (const secret of [
      'https://marthasit.com/c/abc/join/K7Q2M9XA',
      'https://marthasit.com/welcome/join/K7Q2M9XA',
      'https://marthasit.com/login?from=%2Fc%2Fabc%2Fjoin%2FK7Q2M9XA',
      'https://marthasit.com/login?from=%2fc%2fabc%2fjoin%2fK7Q2M9XA',
      'https://marthasit.com/login?from=%252Fc%252Fabc%252Fjoin%252FK7Q2M9XA',
    ]) assert.match(secret, pattern);
    for (const plain of ['https://marthasit.com/c/abc', 'https://marthasit.com/join', 'https://marthasit.com/client-error', 'https://marthasit.com/c/joinus/events', ''])
      assert.doesNotMatch(plain, pattern);
  }
});
