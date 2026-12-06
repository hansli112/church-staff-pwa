import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { sendHeldNotifications } from '../src/nightHold.js';
import { notifyMembers } from '../src/push.js';
import { clearFirestore, db, deps, fakePush, seedChurch, setNow } from './support.js';

const appUrl = 'https://app.example';

beforeEach(async () => {
  await clearFirestore();
  await seedChurch('C1', { alice: 'staff', bob: 'staff' });
  await db.doc('users/alice').set({ name: 'alice', fcm: { phone: 'tok-alice' } });
  await db.doc('users/bob').set({ name: 'bob', appLocale: 'en', fcm: { phone: 'tok-bob' } });
});

const pushDeps = () => {
  const push = fakePush();
  return { ...push, deps: { ...deps, messaging: push.messaging, appUrl } };
};
const hello = (w: { shortDate(k: string): string }) => ({ title: 'C1', body: w.shortDate('2026-12-20'), link: '/home' });
const listOf = async (uid: string) => (await db.collection(`users/${uid}/notifications`).get()).docs;

describe('night hold (晚上 10 點到早上 7 點)', () => {
  test('a push at night waits and goes out at 7:00, in each one\'s language', async () => {
    const { deps: d, sent } = pushDeps();
    setNow(new Date('2026-12-05T23:30:00+08:00'));
    assert.equal(await notifyMembers(d, 'C1', ['alice', 'bob'], 'joinRequest', hello), 0);
    assert.equal(sent.length, 0);
    assert.equal((await listOf('alice')).length, 0);

    setNow(new Date('2026-12-06T06:50:00+08:00'));
    assert.equal(await sendHeldNotifications({ ...d, now: () => new Date('2026-12-06T06:50:00+08:00') }), 0);
    assert.equal(sent.length, 0, 'not yet');

    setNow(new Date('2026-12-06T07:00:00+08:00'));
    const n = await sendHeldNotifications({ ...d, now: () => new Date('2026-12-06T07:00:00+08:00') });
    assert.equal(n, 2);
    assert.deepEqual(sent.map((s) => [s.tokens[0], s.body]).sort(), [
      ['tok-alice', '12/20'],
      ['tok-bob', 'Dec 20'],
    ].sort());
    assert.equal((await listOf('alice')).length, 1);

    // Sent once.
    assert.equal(await sendHeldNotifications({ ...d, now: () => new Date('2026-12-06T07:15:00+08:00') }), 0);
    assert.equal(sent.length, 2);
  });

  test('before 7:00 the same morning waits for 7:00; in the day it goes at once', async () => {
    const { deps: d, sent } = pushDeps();
    setNow(new Date('2026-12-06T03:00:00+08:00'));
    await notifyMembers(d, 'C1', ['alice'], 'identity', hello);
    assert.equal(sent.length, 0);
    setNow(new Date('2026-12-06T07:00:00+08:00'));
    assert.equal(await notifyMembers(d, 'C1', ['alice'], 'identity', hello), 1);
  });

  test('服事提醒 and 回報人數 keep their own times: never held', async () => {
    const { deps: d, sent } = pushDeps();
    setNow(new Date('2026-12-05T22:00:00+08:00'));
    await notifyMembers(d, 'C1', ['alice'], 'reminder', hello);
    await notifyMembers(d, 'C1', ['alice'], 'attendance', hello);
    assert.equal(sent.length, 2);
  });

  test('someone who left in the meantime hears nothing; a muted kind is in the list only', async () => {
    await db.doc('churches/C1/members/bob').update({ 'notificationPrefs.muted': ['event'] });
    const { deps: d, sent } = pushDeps();
    setNow(new Date('2026-12-05T23:30:00+08:00'));
    await notifyMembers(d, 'C1', ['alice', 'bob'], 'event', hello);
    await db.doc('churches/C1/members/alice').delete();
    setNow(new Date('2026-12-06T07:00:00+08:00'));
    await sendHeldNotifications({ ...d, now: () => new Date('2026-12-06T07:00:00+08:00') });
    assert.equal(sent.length, 0);
    assert.equal((await listOf('bob')).length, 1);
    assert.equal((await listOf('alice')).length, 0);
  });
});
