import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { notificationsOff } from '../src/notificationsOff.js';
import { caller, clearFirestore, db, deps, seedChurch, setNow } from './support.js';

// Who of those 通知同工 is about to tell has no 服事表異動 notification on
// (#341). The church: 王牧師 (pastor, admin), 行政 (office), 主日崇拜's
// 負責人 (lead), 投影's 負責人 (slides), and the 同工.

const off = async (uid: string | null, ids: string[], more: Record<string, unknown> = {}) =>
  (await notificationsOff(deps, uid === null ? null : caller(uid), { churchId: 'C1', serviceIds: ['sunday'], ids, ...more })).off;

const turnOn = (on: unknown = true) => db.doc('platform/app').set({ showNotificationsOff: on });

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-10-03T12:00:00+08:00'));
  await seedChurch('C1', { pastor: 'admin', office: 'staff', lead: 'staff', slides: 'staff', mei: 'staff', hao: 'staff', jun: 'staff', ting: 'staff' });
  await seedChurch('C2', { boss: 'admin', far: 'staff' });
  await db.doc('churches/C1/settings/services').set({
    services: [{ id: 'sunday', name: '主日崇拜' }, { id: 'youth', name: '青年崇拜' }],
    ids: ['sunday', 'youth'],
  });
  await db.doc('churches/C1/members/office').update({ groups: ['roster-editors'] });
  await db.doc('churches/C1/members/lead').update({ leadTypes: ['sunday'] });
  await db.doc('churches/C1/members/slides').update({ leadDuties: ['sunday/投影'] });
  await db.doc('users/hao').set({ fcm: { phone: 'tok-hao' } });
  await turnOn();
});

describe('who counts as off', () => {
  test('no token kept, or 服事表異動 turned off in this church; nothing but their ids is said', async () => {
    await db.doc('users/mei').set({ fcm: {}, pushStatus: { permission: 'denied', platform: 'iOS' } });
    await db.doc('users/jun').set({ fcm: { phone: 'tok-jun' } });
    await db.doc('churches/C1/members/jun').update({ 'notificationPrefs.muted': ['rosterChange'] });
    await db.doc('users/ting').set({ fcm: { phone: 'tok-ting', old: '' } });
    await db.doc('churches/C1/members/ting').update({ 'notificationPrefs.muted': ['swap', 'reminder'] });
    const answer = await notificationsOff(deps, caller('pastor'), { churchId: 'C1', serviceIds: ['sunday'], ids: ['hao', 'mei', 'jun', 'ting'] });
    assert.deepEqual(answer, { off: ['mei', 'jun'] });
  });

  describe("turned off in the phone's settings, its token kept", () => {
    const said = (permission: string, device?: string) => ({ permission, platform: 'iOS', tokenSaved: false, ...(device === undefined ? {} : { device }) });
    const mei = async (fcm: Record<string, string>, pushStatus?: unknown) => {
      await db.doc('users/mei').set({ fcm, ...(pushStatus ? { pushStatus } : {}) });
      return off('pastor', ['mei']);
    };

    test('off when the one token left is of the device that said so', async () => {
      assert.deepEqual(await mei({ phone: 'tok' }, said('denied', 'phone')), ['mei']);
    });

    test('on when it is of another: the one that said so signed out, or its token was dropped as dead', async () => {
      assert.deepEqual(await mei({ phone: 'tok' }, { ...said('denied', 'chrome'), tokenSaved: true }), []);
    });

    test('unsure is on: another device too, no status, or none of which device', async () => {
      assert.deepEqual(await mei({ phone: 'tok', tablet: 'tok-2' }, said('denied', 'phone')), []);
      assert.deepEqual(await mei({ phone: 'tok' }), []);
      assert.deepEqual(await mei({ phone: 'tok' }, said('denied')), []);
      assert.deepEqual(await mei({ phone: 'tok' }, { ...said('denied'), tokenSaved: true }), []);
      for (const permission of ['granted', 'provisional', 'notAsked']) {
        assert.deepEqual(await mei({ phone: 'tok' }, said(permission, 'phone')), [], permission);
      }
    });
  });

  test('of one without an account, their family: on when anyone but the one asking is', async () => {
    await db.doc('churches/C1/pendingMembers/kid').set({ name: '小恩' });
    const family = (people: string[]) =>
      db.doc('churches/C1/households/h1').set({ people: [...people, 'kid'], noAccount: ['kid'], invited: [], names: { kid: '小恩' } });
    await family(['mei']);
    assert.deepEqual(await off('pastor', ['kid']), ['kid'], 'her mother has none on');
    await family(['mei', 'hao']);
    assert.deepEqual(await off('pastor', ['kid']), [], 'her father has');
    await db.doc('users/pastor').set({ fcm: { phone: 'tok-pastor' } });
    await family(['mei', 'pastor']);
    assert.deepEqual(await off('pastor', ['kid']), ['kid'], 'the one pressing 通知 is not told');
    await family(['pastor']);
    assert.deepEqual(await off('pastor', ['kid']), [], 'nobody is told, so nobody is off');
  });
});

describe('who may ask, and about whom', () => {
  test('only who arranges every service asked for', async () => {
    for (const uid of ['mei', 'boss', 'stranger']) await assert.rejects(off(uid, ['mei']), { code: 'permission-denied' }, uid);
    await assert.rejects(off(null, ['mei']), { code: 'unauthenticated' });
    await assert.rejects(off('lead', ['mei'], { serviceIds: ['sunday', 'youth'] }), { code: 'permission-denied' });
    await assert.rejects(off('slides', ['mei'], { serviceIds: ['youth'] }), { code: 'permission-denied' });
  });

  test("another church's people are never said, whoever asks", async () => {
    assert.deepEqual(await off('pastor', ['far', 'boss', 'nobody']), []);
  });

  test('admins and 行政 arrange every service: anyone in the church', async () => {
    assert.deepEqual(await off('pastor', ['mei']), ['mei']);
    assert.deepEqual(await off('office', ['mei']), ['mei']);
  });

  // They may put anyone in the church on their days (editLedDuties,
  // firestore.rules), so tell anyone: on their lists or not, saved or not.
  test("a service's 負責人 and a duty's: anyone in the church, on no list and no day too", async () => {
    await db.doc('churches/C1/members/mei').update({ zones: [{ serviceType: 'youth', duties: ['司琴'] }] });
    for (const uid of ['lead', 'slides']) {
      assert.deepEqual(await off(uid, ['mei', 'hao', 'ting', 'far', 'nobody', uid]), ['mei', 'ting'], uid);
    }
  });

  test('a 負責人, of one without an account on none of their lists: their family', async () => {
    await db.doc('churches/C1/pendingMembers/kid').set({ name: '小恩' });
    await db.doc('churches/C1/households/h1').set({ people: ['mei', 'kid'], noAccount: ['kid'], invited: [], names: { kid: '小恩' } });
    assert.deepEqual(await off('slides', ['kid']), ['kid']);
  });
});

test('days just saved, not read yet: answered at once, as whose they are makes no difference', async () => {
  const { Timestamp } = await import('firebase-admin/firestore');
  const id = '2026-10-11_sunday';
  await db.doc(`churches/C1/rosters/${id}`).set({ type: 'sunday', dateKey: '2026-10-11', duties: [], via: 'plan', updatedAt: Timestamp.now() });
  const from = Date.now();
  assert.deepEqual(await off('slides', ['mei'], { rosterIds: [id] }), ['mei']);
  assert.ok(Date.now() - from < 3000, `${Date.now() - from} ms`);
});

test('off until platform/app.showNotificationsOff is true: says nobody, and still refuses who may not ask', async () => {
  for (const on of [false, 'true', undefined]) {
    await db.doc('platform/app').set(on === undefined ? {} : { showNotificationsOff: on });
    assert.deepEqual(await off('pastor', ['mei']), []);
  }
  await db.doc('platform/app').delete();
  assert.deepEqual(await off('pastor', ['mei']), []);
  await assert.rejects(off('mei', ['mei']), { code: 'permission-denied' });
});

test('anything else asked is refused', async () => {
  for (const more of [{ ids: 'mei' }, { ids: ['a/b'] }, { ids: [7] }, { ids: Array(501).fill('mei') }, { serviceIds: [] }, { rosterIds: ['a/b'] }, { why: true }]) {
    await assert.rejects(off('pastor', ['mei'], more), { code: 'invalid-argument' }, JSON.stringify(more).slice(0, 60));
  }
});
