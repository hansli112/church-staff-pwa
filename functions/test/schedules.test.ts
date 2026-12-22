import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { rmSync, writeFileSync } from 'node:fs';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

/**
 * The scheduled functions the deploy would find: a fresh process imports the
 * entry point as `firebase deploy` does, with the project in GCLOUD_PROJECT.
 */
function schedules(env: Record<string, string>): string[] {
  const child = spawnSync(process.execPath, ['--import', 'tsx', '--input-type=module', '--eval', `
    const functions = await import('./src/index.ts');
    console.log(JSON.stringify(Object.entries(functions).filter(([, f]) => f?.__endpoint?.scheduleTrigger).map(([name]) => name)));
  `], {
    cwd: fileURLToPath(new URL('..', import.meta.url)),
    env: {
      PATH: process.env.PATH,
      TMPDIR: process.env.TMPDIR,
      // The storage trigger needs a bucket to load.
      FIREBASE_CONFIG: JSON.stringify({ storageBucket: 'x.appspot.com' }),
      ...env,
    },
    encoding: 'utf8',
    timeout: 60_000,
  });
  assert.equal(child.status, 0, child.stderr);
  return (JSON.parse(child.stdout.trim().split('\n').at(-1)!) as string[]).sort();
}

const ALL = [
  'dailyStats',
  'fetchChurchLinks',
  'fundingDaily',
  'purgeDeletedChurches',
  'sendHeldNotifications',
  'sendHeldRosterPushes',
  'sendJoinedPushes',
  'sendReminders',
  'sendRosterChanges',
  'sendWebhookDigests',
  'sendWeeklyRosters',
  'syncEventRosters',
  'weeklyReport',
];

test('the production project deploys every scheduled function', () => {
  assert.deepEqual(schedules({ GCLOUD_PROJECT: 'marthasit' }), ALL);
});

test('the test project deploys no scheduled function', () => {
  assert.deepEqual(schedules({ GCLOUD_PROJECT: 'marthasit-dev' }), []);
});

test('the emulator keeps them, whatever the project, as does an unknown or missing one', () => {
  assert.deepEqual(schedules({ GCLOUD_PROJECT: 'marthasit-dev', FUNCTIONS_EMULATOR: 'true' }), ALL);
  assert.deepEqual(schedules({ GCLOUD_PROJECT: 'demo-martha' }), ALL);
  assert.deepEqual(schedules({}), ALL);
});

test('dev-schedules.on puts them back on the test project, to try one there', () => {
  const marker = new URL('../dev-schedules.on', import.meta.url);
  writeFileSync(marker, '', { flag: 'wx' });
  try {
    assert.deepEqual(schedules({ GCLOUD_PROJECT: 'marthasit-dev' }), ALL);
  } finally {
    rmSync(marker);
  }
});
