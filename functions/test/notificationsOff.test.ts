import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { notificationsOff } from '../src/notificationsOff.js';
import { onRosterWritten } from '../src/rosterChange.js';
import { caller, clearFirestore, db, deps, fakeFetch, fakePush, seedChurch, setNow } from './support.js';

// Who of those 通知同工 is about to tell has no 服事表異動 notification on
// (#341). The church: 王牧師 (pastor, admin), 行政 (office), 主日崇拜's
// 負責人 (lead), 投影's 負責人 (slides), and the 同工.

const UIDS: Record<string, string> = { 美玉: 'mei', 志豪: 'hao', 惠君: 'jun', 小恩: 'kid', 雅婷: 'ting' };
const duty = (role: string, people: string[]) => ({ role, people, uids: Object.fromEntries(people.map((p) => [p, UIDS[p]])) });
const day = (date: string, service = 'sunday') => `${date}_${service}`;

let n = 0;
/** Saves a day in 安排服事; [read] false leaves its trigger not run yet. */
async function plan(date: string, duties: ReturnType<typeof duty>[], { service = 'sunday', read = true } = {}) {
  const ref = db.doc(`churches/C1/rosters/${day(date, service)}`);
  const before = await ref.get();
  await ref.set({ type: service, dateKey: date, duties, via: 'plan' });
  const d = { ...deps, fetch: fakeFetch({}).fetch, secretKey: '', messaging: fakePush().messaging, appUrl: 'https://app.example' };
  const run = async () => onRosterWritten(d, 'C1', before, await ref.get(), 'pastor', `ev${++n}`);
  if (read) await run();
  return run;
}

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

  test("a duty's 負責人: those with news of that duty, on it, or on its list; never the others", async () => {
    await plan('2026-10-11', [duty('投影', ['美玉']), duty('司琴', ['惠君'])]);
    assert.deepEqual(await off('slides', ['mei', 'jun', 'ting']), ['mei']);
    // On its list, not on any day yet: picked and not saved.
    const listed = (duties: string[], serviceType = 'sunday') => db.doc('churches/C1/members/ting').update({ zones: [{ serviceType, duties }] });
    await listed(['司琴']);
    assert.deepEqual(await off('slides', ['ting']), [], "another duty's list");
    await listed(['投影'], 'youth');
    assert.deepEqual(await off('slides', ['ting']), [], "another service's");
    await listed(['投影']);
    assert.deepEqual(await off('slides', ['ting']), ['ting']);
    // Taken off it, and not told yet.
    await plan('2026-10-11', [duty('投影', []), duty('司琴', ['惠君'])]);
    assert.deepEqual(await off('slides', ['mei']), [], 'on and off again: no news, not on it');
  });

  test('taken off a day saved before: still theirs to tell', async () => {
    await db.doc(`churches/C1/rosters/${day('2026-10-11')}`).set({ type: 'sunday', dateKey: '2026-10-11', duties: [duty('投影', ['美玉'])], via: 'app' });
    await plan('2026-10-11', [duty('投影', [])]);
    assert.deepEqual(await off('slides', ['mei']), ['mei']);
  });

  test('a day gone by says nobody', async () => {
    await db.doc(`churches/C1/rosters/${day('2026-09-27')}`).set({ type: 'sunday', dateKey: '2026-09-27', duties: [duty('投影', ['美玉'])] });
    assert.deepEqual(await off('slides', ['mei']), []);
  });

  test("a service's 負責人: its 同工 and its days', not another service's", async () => {
    await plan('2026-10-11', [duty('司琴', ['美玉'])]);
    await plan('2026-10-11', [duty('司琴', ['惠君'])], { service: 'youth' });
    await db.doc('churches/C1/members/ting').update({ zones: [{ serviceType: 'sunday', duties: [] }] });
    assert.deepEqual(await off('lead', ['mei', 'jun', 'ting']), ['mei', 'ting']);
  });

  test('a 小組 on the duty is those in it', async () => {
    await db.doc('churches/C1/members/mei').update({ smallGroups: ['g1'] });
    await db.doc('churches/C1/smallGroups/g1').set({ name: '喜樂小組', service: 'sunday' });
    await plan('2026-10-11', [{ role: '投影', people: ['喜樂小組'], uids: {}, groups: { 喜樂小組: 'g1' } } as never]);
    assert.deepEqual(await off('slides', ['mei', 'jun']), ['mei']);
  });
});

test('完成 has just saved the days: read first, for who was taken off them', async () => {
  await db.doc(`churches/C1/rosters/${day('2026-10-11')}`).set({ type: 'sunday', dateKey: '2026-10-11', duties: [duty('投影', ['美玉'])], via: 'app' });
  const { Timestamp } = await import('firebase-admin/firestore');
  const read = await plan('2026-10-11', [duty('投影', [])], { read: false });
  await db.doc(`churches/C1/rosters/${day('2026-10-11')}`).update({ updatedAt: Timestamp.now() });
  const asked = off('slides', ['mei'], { rosterIds: [day('2026-10-11')] });
  await new Promise((r) => setTimeout(r, 300));
  await read();
  assert.deepEqual(await asked, ['mei']);
});

test('a day never read: answers before the app stops waiting (8 seconds, RosterActions.whoIsOff), with whom it knows', async () => {
  const { Timestamp } = await import('firebase-admin/firestore');
  await db.doc('churches/C1/members/ting').update({ zones: [{ serviceType: 'sunday', duties: ['投影'] }] });
  await db.doc(`churches/C1/rosters/${day('2026-10-11')}`).set({ type: 'sunday', dateKey: '2026-10-11', duties: [], via: 'plan', updatedAt: Timestamp.now() });
  const from = Date.now();
  assert.deepEqual(await off('slides', ['mei', 'ting'], { rosterIds: [day('2026-10-11')] }), ['ting']);
  assert.ok(Date.now() - from < 7000, `${Date.now() - from} ms`);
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
