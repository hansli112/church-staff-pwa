import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { chmodSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const topic = 'projects/marthasit/topics/cloud-budget';

/** A dry run with a gcloud that only answers: what it would do, and what it ran. */
function dryRun(t, env, project, { budgets = '', hasTopic = true } = {}) {
  const dir = mkdtempSync(join(tmpdir(), 'martha-project-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  writeFileSync(join(dir, 'gcloud'), `#!/usr/bin/env bash
printf '%s\\n' "$*" >> "${dir}/calls"
case "$*" in
  "config get-value account") echo owner@example.com ;;
  "billing budgets list "*) printf '%s' "$FAKE_BUDGETS" ;;
  "pubsub topics describe "*) [ "$FAKE_TOPIC" = yes ] ;;
esac
`);
  chmodSync(join(dir, 'gcloud'), 0o755);
  const run = spawnSync('bash', [join(root, 'scripts/firebase-project.sh'), env, project, 'BILLING', '--dry-run'], {
    env: { PATH: `${dir}:${process.env.PATH}`, FAKE_BUDGETS: budgets, FAKE_TOPIC: hasTopic ? 'yes' : 'no' },
    encoding: 'utf8',
  });
  assert.equal(run.status, 0, run.stderr);
  const calls = readFileSync(join(dir, 'calls'), 'utf8');
  assert.doesNotMatch(calls, /budgets (create|update)|topics create/, 'a dry run changes nothing');
  return run.stdout.split('\n').filter((line) => /^\+ gcloud (billing budgets|pubsub topics)/.test(line));
}

test('a new budget is created connected to the cloud-budget topic in prod, dev too', (t) => {
  for (const [env, project] of [['prod', 'marthasit'], ['dev', 'marthasit-dev']]) {
    const lines = dryRun(t, env, project);
    assert.equal(lines.length, 1, lines.join('\n'));
    assert.match(lines[0], new RegExp(`budgets create .*--display-name=martha-${env} .*--notifications-rule-pubsub-topic=${topic}`));
  }
});

test('an existing budget without notices is connected, not made again', (t) => {
  const name = 'billingAccounts/BILLING/budgets/abc';
  const lines = dryRun(t, 'dev', 'marthasit-dev', { budgets: `martha-prod,billingAccounts/BILLING/budgets/p,\nmartha-dev,${name},\n` });
  assert.deepEqual(lines, [`+ gcloud billing budgets update ${name} --billing-project=marthasit-dev --notifications-rule-pubsub-topic=${topic}`]);
});

test('a connected budget is left alone', (t) => {
  assert.deepEqual(dryRun(t, 'prod', 'marthasit', { budgets: `martha-prod,billingAccounts/BILLING/budgets/p,${topic}\n` }), []);
});

test('the topic is made first when prod has none yet', (t) => {
  const lines = dryRun(t, 'prod', 'marthasit', { hasTopic: false });
  assert.equal(lines[0], '+ gcloud pubsub topics create cloud-budget --project=marthasit');
  assert.match(lines[1], /budgets create/);
});
