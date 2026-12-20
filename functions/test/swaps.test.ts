import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { beforeEach, describe, test } from 'node:test';

import { Timestamp } from 'firebase-admin/firestore';

import { answerSwap, askCover, askSwap, coverAsked, coverCandidates, coverSoon, sendSwapPushes, stillHolds, swapCandidates, swapPartners, undoSwap, voidStaleSwaps, withdrawSwap } from '../src/swaps.js';
import { actsOf, caller, clearFirestore, db, deps, fakePush, rejectsWith, seedChurch, setNow, type SentPush } from './support.js';

/** The rows app/test/domain/swaps_test.dart runs too: both sides must agree. */
const rules = JSON.parse(readFileSync(new URL('../../testdata/swaps.json', import.meta.url), 'utf8'));

describe('coverAsked (testdata/swaps.json)', () => {
  // A row's `suggested` is 找一位同工代's order, which the app puts them in
  // (app/lib/domain/stand_in.dart); whom it asks is the same both sides.
  for (const r of rules.coverAsked) {
    test(r.why, () => assert.deepEqual(coverAsked(r.members, r.service, r.dateKey, r.duties, r.duty, r.from, r.away, r.anyone === true), r.asked));
  }
});

describe('stillHolds (testdata/swaps.json)', () => {
  for (const r of rules.stillHolds) {
    test(r.why, () => assert.equal(stillHolds(r.kind, r.duty, r.from, r.to, r.duties, r.other), r.holds));
  }
});

describe('swapPartners (testdata/swaps.json)', () => {
  for (const r of rules.swapPartners) {
    test(r.why, () => {
      const days = r.rosters.map((d: { service: string; dateKey: string; duties: unknown }) => ({ type: d.service, dateKey: d.dateKey, duties: d.duties }));
      const partners = swapPartners(days, r.service, r.dateKey, r.duty, r.me, r.today, (uid) => !r.noAccount.includes(uid), r.away);
      assert.deepEqual(partners.map((p) => [p.dateKey, p.uid]), r.partners);
    });
  }
});

describe('coverSoon (testdata/swaps.json)', () => {
  for (const r of rules.coverSoon) {
    test(r.why, () => assert.equal(coverSoon(r.today, r.dateKey), r.days));
  }
});

const appUrl = 'https://app.example';
let push: ReturnType<typeof fakePush>;
let pushed: SentPush[];
const d = () => ({ ...deps, messaging: push.messaging, appUrl });

beforeEach(async () => {
  await clearFirestore();
  // Monday 2 November 2026, 10:00 in Taipei.
  setNow(new Date('2026-11-02T10:00:00+08:00'));
  push = fakePush();
  pushed = push.sent;
});

const UIDS: Record<string, string> = { 王小明: 'wang', 李美玉: 'mei', 陳志豪: 'hao', 林負責: 'lead' };
const duty = (role: string, people: string[]) => ({
  role,
  people,
  uids: Object.fromEntries(people.filter((p) => UIDS[p]).map((p) => [p, UIDS[p]])),
});

/**
 * 恩典堂's 主日崇拜: 王小明, 李美玉 and 陳志豪 play the piano; 林負責 leads it.
 * 王小明 plays on 11/15, 陳志豪 on 11/22.
 */
async function church() {
  await seedChurch('C1', { wang: 'staff', mei: 'staff', hao: 'staff', lead: 'staff', boss: 'admin' }, { name: '恩典堂' });
  await db.doc('churches/C1/settings/services').set({ services: [{ id: 'sunday', name: '主日崇拜' }], ids: ['sunday'] });
  const sunday = [{ serviceType: 'sunday', duties: ['司琴'] }];
  for (const [uid, name] of [['wang', '王小明'], ['mei', '李美玉'], ['hao', '陳志豪']]) {
    await db.doc(`churches/C1/members/${uid}`).update({ name, zones: sunday });
  }
  await db.doc('churches/C1/members/lead').update({ name: '林負責', leadTypes: ['sunday'] });
  for (const uid of ['wang', 'mei', 'hao', 'lead', 'boss']) await db.doc(`users/${uid}`).set({ fcm: { phone: `tok-${uid}` } });
  await day('2026-11-15', [duty('司琴', ['王小明'])]);
  await day('2026-11-22', [duty('司琴', ['陳志豪'])]);
}

/** 陳行政 (office) is 行政; 鍾司琴 (piano) leads 主日崇拜's 司琴, 張投影 (slides) its 投影. */
async function seedMore() {
  await seedChurch('C1', { office: 'staff', piano: 'staff', slides: 'staff' }, { name: '恩典堂' });
  await db.doc('churches/C1/members/office').update({ name: '陳行政', groups: ['roster-editors', 'calendar-editors'] });
  await db.doc('churches/C1/members/piano').update({ name: '鍾司琴', leadDuties: ['sunday/司琴'] });
  await db.doc('churches/C1/members/slides').update({ name: '張投影', leadDuties: ['sunday/投影'] });
  for (const uid of ['office', 'piano', 'slides']) await db.doc(`users/${uid}`).set({ fcm: { phone: `tok-${uid}` } });
}

const day = (dateKey: string, duties: ReturnType<typeof duty>[]) =>
  db.doc(`churches/C1/rosters/${dateKey}_sunday`).set({ type: 'sunday', dateKey, duties, events: [] });
const pianists = async (dateKey: string) =>
  (await db.doc(`churches/C1/rosters/${dateKey}_sunday`).get()).get('duties').find((x: { role: string }) => x.role === '司琴');
const request = async (id: string) => (await db.doc(`churches/C1/swapRequests/${id}`).get()).data()!;
const said = () => pushed.flatMap((p) => p.tokens.map((t) => [t, p.body, p.link])).sort();

const cover = (uid = 'wang') => askCover(d(), caller(uid), { churchId: 'C1', serviceId: 'sunday', dateKey: '2026-11-15', duty: '司琴' });
const swap = (uid = 'wang', extra: Record<string, unknown> = {}) =>
  askSwap(d(), caller(uid), { churchId: 'C1', serviceId: 'sunday', dateKey: '2026-11-15', duty: '司琴', with: 'hao', withDateKey: '2026-11-22', ...extra });
const answer = (id: string, uid: string, yes: boolean) => answerSwap(d(), caller(uid), { churchId: 'C1', id, yes });

describe('請人代 (askCover)', () => {
  test('asks everyone on the list free that day; the first to say 我來 takes it, and who asked and the lead hear', async () => {
    await church();
    const { id, asked } = await cover();
    assert.equal(asked, 2);
    assert.deepEqual(said(), [
      ['tok-hao', '「王小明」想請你代 11/15（週日）主日崇拜 司琴', `/c/C1?to=%2Frosters%2Frequest%2F${id}`],
      ['tok-mei', '「王小明」想請你代 11/15（週日）主日崇拜 司琴', `/c/C1?to=%2Frosters%2Frequest%2F${id}`],
    ]);
    pushed.length = 0;

    await answer(id, 'mei', true);
    assert.deepEqual(await pianists('2026-11-15'), duty('司琴', ['李美玉']));
    assert.equal((await db.doc('churches/C1/rosters/2026-11-15_sunday').get()).get('via'), 'swap');
    assert.deepEqual([(await request(id)).status, (await request(id)).taker], ['taken', 'mei']);
    assert.deepEqual(said(), [
      ['tok-boss', '11/15（週日）主日崇拜 司琴：「王小明」→「李美玉」', '/c/C1?to=%2Frosters%2Fsunday%2F2026-11-15'],
      ['tok-lead', '11/15（週日）主日崇拜 司琴：「王小明」→「李美玉」', '/c/C1?to=%2Frosters%2Fsunday%2F2026-11-15'],
      ['tok-wang', '「李美玉」接手了你 11/15（週日）主日崇拜 司琴', '/c/C1?to=%2Frosters%2Fsunday%2F2026-11-15'],
    ]);
    await rejectsWith(answer(id, 'hao', true), 'unknown');
  });

  test('不方便 tells nobody and leaves it to the others; only those asked answer', async () => {
    await church();
    const { id } = await cover();
    pushed.length = 0;
    await answer(id, 'hao', false);
    assert.deepEqual(pushed, []);
    assert.deepEqual([(await request(id)).status, (await request(id)).passed], ['open', ['hao']]);
    await rejectsWith(answer(id, 'lead', true), 'permissionDenied');
  });

  test('only for one of your own days still to come, once at a time', async () => {
    await church();
    await rejectsWith(cover('mei'), 'unknown');
    await cover();
    await rejectsWith(cover(), 'unknown');
    setNow(new Date('2026-11-16T10:00:00+08:00'));
    await rejectsWith(askCover(d(), caller('wang'), { churchId: 'C1', serviceId: 'sunday', dateKey: '2026-11-15', duty: '司琴' }), 'unknown');
  });

  test('a day with no 聚會 (noService) is refused, for 請人代, 找一位同工代 and 交換 alike', async () => {
    await church();
    await db.doc('churches/C1/rosters/2026-11-15_sunday').update({ noService: true });
    await rejectsWith(cover(), 'unknown');
    await rejectsWith(swap(), 'unknown');
    await rejectsWith(askCover(d(), caller('wang'), { churchId: 'C1', serviceId: 'sunday', dateKey: '2026-11-15', duty: '司琴', to: 'mei' }), 'unknown');
    await rejectsWith(coverCandidates(d(), caller('wang'), { churchId: 'C1', serviceId: 'sunday', dateKey: '2026-11-15', duty: '司琴' }), 'unknown');
  });

  test('交換 with a day with no 聚會 on the other side is refused, and it is no candidate', async () => {
    await church();
    await db.doc('churches/C1/rosters/2026-11-22_sunday').update({ noService: true });
    await rejectsWith(swap(), 'unknown');
    assert.deepEqual(await swapCandidates(d(), caller('wang'), { churchId: 'C1', serviceId: 'sunday', dateKey: '2026-11-15', duty: '司琴' }), { people: [] });
    await db.doc('churches/C1/rosters/2026-11-22_sunday').update({ noService: false });
    await swap();
  });

  test('swapCandidates refuses my own day with no 聚會', async () => {
    await church();
    await db.doc('churches/C1/rosters/2026-11-15_sunday').update({ noService: true });
    await rejectsWith(swapCandidates(d(), caller('wang'), { churchId: 'C1', serviceId: 'sunday', dateKey: '2026-11-15', duty: '司琴' }), 'unknown');
  });

  test('saying 我來 to an open request whose day (or the other day of a swap) has since no 聚會 is refused, and it is void', async () => {
    await church();
    const { id } = await cover();
    await db.doc('churches/C1/rosters/2026-11-15_sunday').update({ noService: true });
    await rejectsWith(answer(id, 'mei', true), 'unknown');
    assert.deepEqual(await pianists('2026-11-15'), duty('司琴', ['王小明']));
    await db.doc('churches/C1/rosters/2026-11-15_sunday').update({ noService: false });
    await db.doc(`churches/C1/swapRequests/${id}`).update({ status: 'withdrawn' });
    const { id: swapId } = await swap();
    await db.doc('churches/C1/rosters/2026-11-22_sunday').update({ noService: true });
    await rejectsWith(answer(swapId, 'hao', true), 'unknown');
    assert.deepEqual(await pianists('2026-11-15'), duty('司琴', ['王小明']));
  });

  test('with nobody on the list free that day, the leads and the others serving that day hear it, and not again three days before', async () => {
    await church();
    await day('2026-11-08', [duty('司琴', ['王小明']), duty('招待', ['陳志豪', '張三'])]);
    await db.doc('churches/C1/unavailable/mei').set({ spans: [{ from: '2026-11-08', to: '2026-11-08', note: '' }] });
    await db.doc('churches/C1/unavailable/hao').set({ spans: [{ from: '2026-11-01', to: '2026-11-30', note: '' }] });
    const { id, asked } = await askCover(d(), caller('wang'), { churchId: 'C1', serviceId: 'sunday', dateKey: '2026-11-08', duty: '司琴' });
    assert.equal(asked, 0);
    const told = '11/8（週日）主日崇拜 司琴：「王小明」不行';
    const link = '/c/C1?to=%2Frosters%2Fsunday%2F2026-11-08';
    assert.deepEqual(said(), [['tok-boss', told, link], ['tok-hao', told, link], ['tok-lead', told, link]]);
    assert.deepEqual([(await request(id)).status, (await request(id)).asked], ['open', []]);
    await rejectsWith(answer(id, 'hao', true), 'permissionDenied');

    pushed.length = 0;
    setNow(new Date('2026-11-05T19:00:00+08:00'));
    await sendSwapPushes(d());
    assert.deepEqual(pushed, [], 'the leads know already');
  });

  test('with nobody to ask in the night, they hear at 7:00', async () => {
    await church();
    await db.doc('churches/C1/members/mei').update({ zones: [] });
    await db.doc('churches/C1/members/hao').update({ zones: [] });
    setNow(new Date('2026-11-02T23:30:00+08:00'));
    await cover();
    assert.deepEqual(pushed, []);
    setNow(new Date('2026-11-03T07:00:00+08:00'));
    await sendSwapPushes(d());
    assert.deepEqual(said().map(([t]) => t), ['tok-boss', 'tok-lead']);
  });

  test('asked in the night, it goes out at 7:00', async () => {
    await church();
    setNow(new Date('2026-11-02T23:30:00+08:00'));
    const { id } = await cover();
    assert.deepEqual(pushed, []);
    setNow(new Date('2026-11-03T06:00:00+08:00'));
    await sendSwapPushes(d());
    assert.deepEqual(pushed, []);
    setNow(new Date('2026-11-03T07:00:00+08:00'));
    await sendSwapPushes(d());
    assert.equal(said().length, 2);
    assert.equal((await request(id)).sendAt, null);
  });

  test('three days before, at 19:00, the lead hears nobody took it, once', async () => {
    await church();
    await cover();
    setNow(new Date('2026-11-12T18:00:00+08:00'));
    pushed.length = 0;
    await sendSwapPushes(d());
    assert.deepEqual(pushed, []);
    setNow(new Date('2026-11-12T19:00:00+08:00'));
    await sendSwapPushes(d());
    assert.deepEqual(said(), [
      ['tok-boss', '11/15（週日）主日崇拜 司琴還沒人代', '/c/C1?to=%2Frosters%2Fsunday%2F2026-11-15'],
      ['tok-lead', '11/15（週日）主日崇拜 司琴還沒人代', '/c/C1?to=%2Frosters%2Fsunday%2F2026-11-15'],
    ]);
    const once = pushed.length;
    await sendSwapPushes(d());
    assert.equal(pushed.length, once, 'once');
  });

  test('taken in the night: who asked and the lead hear at 7:00', async () => {
    await church();
    const { id } = await cover();
    setNow(new Date('2026-11-02T23:00:00+08:00'));
    pushed.length = 0;
    await answer(id, 'mei', true);
    assert.deepEqual(pushed, []);
    setNow(new Date('2026-11-03T06:00:00+08:00'));
    await sendSwapPushes(d());
    assert.deepEqual(pushed, []);
    setNow(new Date('2026-11-03T07:00:00+08:00'));
    await sendSwapPushes(d());
    assert.deepEqual(said().map(([t]) => t).sort(), ['tok-boss', 'tok-lead', 'tok-wang']);
    pushed.length = 0;
    await sendSwapPushes(d());
    assert.deepEqual(pushed, [], 'once');
  });

  test('taken and given back in the night: who asked hears nothing, the others are asked at 7:00', async () => {
    await church();
    const { id } = await cover();
    setNow(new Date('2026-11-02T23:00:00+08:00'));
    pushed.length = 0;
    await answer(id, 'mei', true);
    await undoSwap(d(), caller('mei'), { churchId: 'C1', id });
    setNow(new Date('2026-11-03T07:00:00+08:00'));
    await sendSwapPushes(d());
    assert.ok(!said().some(([t]) => t === 'tok-wang' || t === 'tok-lead'));
  });

  test('only someone still on the list and free that day takes it', async () => {
    await church();
    const { id } = await cover();
    await db.doc('churches/C1/unavailable/mei').set({ spans: [{ from: '2026-11-15', to: '2026-11-15', note: '' }] });
    await rejectsWith(answer(id, 'mei', true), 'unknown');
    await db.doc('churches/C1/members/hao').update({ zones: [] });
    await rejectsWith(answer(id, 'hao', true), 'unknown');
    assert.equal((await request(id)).status, 'open');
  });

  test('the service’s 負責人, the duty’s, 行政 and the admins hear it together, each once, as who oversees the roster', async () => {
    await church();
    await seedMore();
    const { id } = await cover();
    pushed.length = 0;
    await answer(id, 'hao', true);
    assert.deepEqual(said().map(([t]) => t), ['tok-boss', 'tok-lead', 'tok-office', 'tok-piano', 'tok-wang']);
    const kinds = async (uid: string) => (await db.collection(`users/${uid}/notifications`).get()).docs.map((x) => x.get('kind'));
    // Who heard it before as 找人代／交換 still does: the service's 負責人 and the duty's.
    assert.deepEqual(await kinds('lead'), ['swap']);
    assert.deepEqual(await kinds('piano'), ['swap']);
    assert.deepEqual(await kinds('office'), ['rosterOversight']);
    assert.deepEqual(await kinds('boss'), ['rosterOversight']);
    assert.deepEqual((await kinds('wang')).sort(), ['swap']);
  });

  test('who heard it as 找人代／交換 keeps their switch; who oversees the roster besides hears it as that', async () => {
    await church();
    await seedMore();
    await db.doc('churches/C1/members/lead').update({ 'notificationPrefs.muted': ['swap'] });
    await db.doc('churches/C1/members/office').update({ 'notificationPrefs.muted': ['swap'] });
    const { id } = await cover();
    pushed.length = 0;
    await answer(id, 'hao', true);
    assert.deepEqual(said().map(([t]) => t), ['tok-boss', 'tok-office', 'tok-piano', 'tok-wang'], 'the 負責人 turned 找人代／交換 off');
    const kinds = async (uid: string) => (await db.collection(`users/${uid}/notifications`).get()).docs.map((x) => x.get('kind'));
    assert.deepEqual(await kinds('lead'), ['swap'], 'in the list still');
  });

  test('with no lead of the service nor the duty, 行政 and the admins hear it as 找人代／交換, as before', async () => {
    await church();
    await seedMore();
    await db.doc('churches/C1/members/lead').update({ leadTypes: [] });
    await db.doc('churches/C1/members/piano').update({ leadDuties: [] });
    const { id } = await cover();
    pushed.length = 0;
    await answer(id, 'hao', true);
    assert.deepEqual(said().map(([t]) => t), ['tok-boss', 'tok-office', 'tok-wang']);
    const kinds = async (uid: string) => (await db.collection(`users/${uid}/notifications`).get()).docs.map((x) => x.get('kind'));
    assert.deepEqual(await kinds('boss'), ['swap']);
    assert.deepEqual(await kinds('office'), ['swap']);
  });

  test('a cover nobody can take: the 負責人 and who serves that day as 找人代／交換, the rest who oversee it as theirs', async () => {
    await church();
    await seedMore();
    await db.doc('churches/C1/members/mei').update({ zones: [] });
    await db.doc('churches/C1/members/hao').update({ zones: [] });
    await day('2026-11-15', [duty('司琴', ['王小明']), duty('招待', ['陳志豪'])]);
    await cover();
    const kinds = async (uid: string) => (await db.collection(`users/${uid}/notifications`).get()).docs.map((x) => x.get('kind'));
    assert.deepEqual(await kinds('lead'), ['swap']);
    assert.deepEqual(await kinds('hao'), ['swap']);
    assert.deepEqual(await kinds('boss'), ['rosterOversight']);
    assert.deepEqual(await kinds('wang'), [], 'not who asked');
  });

  test('who oversees it hears it only once; who took it not as one of them', async () => {
    await church();
    await seedMore();
    await db.doc('churches/C1/members/hao').update({ groups: ['roster-editors'] });
    const { id } = await cover();
    pushed.length = 0;
    await answer(id, 'hao', true);
    assert.deepEqual(said().map(([t]) => t), ['tok-boss', 'tok-lead', 'tok-office', 'tok-piano', 'tok-wang']);
  });

  test('復原 puts it back and opens it again, and who asked hears; not once the roster moved on', async () => {
    await church();
    const { id } = await cover();
    await answer(id, 'mei', true);
    pushed.length = 0;
    await undoSwap(d(), caller('mei'), { churchId: 'C1', id });
    assert.deepEqual(await pianists('2026-11-15'), duty('司琴', ['王小明']));
    assert.equal((await request(id)).status, 'open');
    assert.ok(said().some(([t, body]) => t === 'tok-wang' && body === '「李美玉」取消了接手 11/15（週日）主日崇拜 司琴，還在找人'));
    assert.ok(said().some(([t, body]) => t === 'tok-lead' && body.includes('取消了接手')), 'the lead had heard it was taken');
    assert.deepEqual(said().filter(([, body]) => body.includes('想請你代')).map(([t]) => t), ['tok-hao'], 'asked again, but not who gave it back');

    await answer(id, 'hao', true);
    await rejectsWith(undoSwap(d(), caller('mei'), { churchId: 'C1', id }), 'permissionDenied');
    setNow(new Date('2026-11-02T10:11:00+08:00'));
    await assert.rejects(undoSwap(d(), caller('hao'), { churchId: 'C1', id }), (e: { details?: { detail?: string } }) => e.details?.detail === 'swapClosed', 'ten minutes on');
  });

  test('收回 by who asked; then nobody can answer', async () => {
    await church();
    const { id } = await cover();
    await rejectsWith(withdrawSwap(deps, caller('mei'), { churchId: 'C1', id }), 'permissionDenied');
    await withdrawSwap(deps, caller('wang'), { churchId: 'C1', id });
    assert.equal((await request(id)).status, 'withdrawn');
    await assert.rejects(answer(id, 'mei', true), (e: { details?: { detail?: string } }) => e.details?.detail === 'swapClosed');
  });

  test('the roster changed so that who asked is off it: void', async () => {
    await church();
    const { id } = await cover();
    await day('2026-11-15', [duty('司琴', ['李美玉'])]);
    assert.equal(await voidStaleSwaps(deps, 'C1', '2026-11-15_sunday'), 1);
    assert.equal((await request(id)).status, 'voided');
  });

  test('once its day has gone by, void', async () => {
    await church();
    const { id } = await cover();
    setNow(new Date('2026-11-17T10:00:00+08:00'));
    await sendSwapPushes(d());
    assert.equal((await request(id)).status, 'voided');
  });
});

const chosen = (to: string, uid = 'wang') =>
  askCover(d(), caller(uid), { churchId: 'C1', serviceId: 'sunday', dateKey: '2026-11-15', duty: '司琴', to });

describe('找一位同工代 (askCover with to)', () => {
  test('asks that one person alone; 我來 takes it, and who asked and the lead hear', async () => {
    await church();
    const { id, asked } = await chosen('mei');
    assert.equal(asked, 1);
    assert.deepEqual(said(), [
      ['tok-mei', '「王小明」想請你代 11/15（週日）主日崇拜 司琴', `/c/C1?to=%2Frosters%2Frequest%2F${id}`],
    ]);
    assert.deepEqual([(await request(id)).asked, (await request(id)).to, (await request(id)).toName], [['mei'], 'mei', '李美玉']);
    await rejectsWith(answer(id, 'hao', true), 'permissionDenied');
    pushed.length = 0;
    await answer(id, 'mei', true);
    assert.deepEqual(await pianists('2026-11-15'), duty('司琴', ['李美玉']));
    assert.deepEqual(said().map(([t]) => t), ['tok-boss', 'tok-lead', 'tok-wang']);
  });

  test('不方便 tells who asked and closes it', async () => {
    await church();
    const { id } = await chosen('mei');
    pushed.length = 0;
    await answer(id, 'mei', false);
    assert.equal((await request(id)).status, 'declined');
    assert.deepEqual(said(), [['tok-wang', '「李美玉」不方便代 11/15（週日）主日崇拜 司琴', '/c/C1?to=%2Frosters%2Fsunday%2F2026-11-15']]);
  });

  test('whom to pick: those 請人代 would ask, by name; only for my own duty', async () => {
    await church();
    const ask = (uid: string) => coverCandidates(deps, caller(uid), { churchId: 'C1', serviceId: 'sunday', dateKey: '2026-11-15', duty: '司琴' });
    assert.deepEqual(await ask('wang'), { people: [{ uid: 'hao', name: '陳志豪' }, { uid: 'mei', name: '李美玉' }], others: [{ uid: 'boss', name: 'boss' }, { uid: 'lead', name: '林負責' }] });
    await db.doc('churches/C1/unavailable/mei').set({ spans: [{ from: '2026-11-15', to: '2026-11-15', note: '' }] });
    await db.doc('churches/C1/unavailable/lead').set({ spans: [{ from: '2026-11-15', to: '2026-11-15', note: '' }] });
    assert.deepEqual(await ask('wang'), { people: [{ uid: 'hao', name: '陳志豪' }], others: [{ uid: 'boss', name: 'boss' }] });
    await rejectsWith(ask('mei'), 'unknown');
  });

  test("someone off the duty's list may be asked too, and 我來 takes it all the same", async () => {
    await church();
    const { id, asked } = await chosen('lead');
    assert.equal(asked, 1);
    assert.deepEqual(said(), [['tok-lead', '「王小明」想請你代 11/15（週日）主日崇拜 司琴', `/c/C1?to=%2Frosters%2Frequest%2F${id}`]]);
    assert.equal((await request(id)).to, 'lead');
    await answer(id, 'lead', true);
    assert.deepEqual(await pianists('2026-11-15'), duty('司琴', ['林負責']));
  });

  test("請人代 still asks only the duty's list", async () => {
    await church();
    const { asked } = await cover();
    assert.equal(asked, 2);
    assert.ok(!(await db.collection('churches/C1/swapRequests').get()).docs.some((x) => (x.get('asked') as string[]).includes('lead')));
  });

  test('only someone free: not myself, not on it that day, not a stranger, not away', async () => {
    await church();
    await rejectsWith(chosen('wang'), 'unknown');
    await rejectsWith(chosen('nobody'), 'unknown');
    await db.doc('churches/C1/unavailable/mei').set({ spans: [{ from: '2026-11-15', to: '2026-11-15', note: '' }] });
    await assert.rejects(chosen('mei'), (e: { details?: { detail?: string } }) => e.details?.detail === 'away');
    await db.doc('churches/C1/unavailable/lead').set({ spans: [{ from: '2026-11-15', to: '2026-11-15', note: '' }] });
    await assert.rejects(chosen('lead'), (e: { details?: { detail?: string } }) => e.details?.detail === 'away');
    await rejectsWith(askCover(d(), caller('wang'), { churchId: 'C1', serviceId: 'sunday', dateKey: '2026-11-15', duty: '司琴', to: 5 }), 'unknown');
    assert.equal((await db.collection('churches/C1/swapRequests').get()).size, 0);
  });

  test('復原 gives it back and ends it, and who asked hears it is theirs again', async () => {
    await church();
    const { id } = await chosen('mei');
    await answer(id, 'mei', true);
    pushed.length = 0;
    await undoSwap(d(), caller('mei'), { churchId: 'C1', id });
    assert.deepEqual(await pianists('2026-11-15'), duty('司琴', ['王小明']));
    assert.equal((await request(id)).status, 'declined');
    assert.ok(said().some(([t, body]) => t === 'tok-wang' && body === '「李美玉」取消了接手，11/15（週日）主日崇拜 司琴還是你'));
    assert.ok(said().some(([t, body]) => t === 'tok-lead' && body === '「李美玉」取消了接手，11/15（週日）主日崇拜 司琴還是「王小明」'), 'not 還是你 to the lead');
    assert.ok(!said().some(([, body]) => body.includes('想請你代')), 'nobody else is asked');
  });
});

describe('我不行 when the day is near (#191)', () => {
  const link = '/c/C1?to=%2Frosters%2Fsunday%2F2026-11-15';
  const line = '11/15（週日）主日崇拜 司琴：「王小明」不行';
  const toLeads = () => said().filter(([, body]) => body.includes('不行'));

  test('four days before: the leads hear nothing yet', async () => {
    await church();
    setNow(new Date('2026-11-11T10:00:00+08:00'));
    await cover();
    assert.deepEqual(said().map(([t]) => t), ['tok-hao', 'tok-mei']);
  });

  test('three days before: the leads hear it at once, with how many were asked', async () => {
    await church();
    setNow(new Date('2026-11-12T10:00:00+08:00'));
    const { asked } = await cover();
    assert.equal(asked, 2);
    assert.deepEqual(said().map(([t]) => t), ['tok-boss', 'tok-hao', 'tok-lead', 'tok-mei']);
    assert.deepEqual(toLeads(), [
      ['tok-boss', `${line}，只剩 3 天，已請 2 位同工代`, link],
      ['tok-lead', `${line}，只剩 3 天，已請 2 位同工代`, link],
    ]);
  });

  test('on the day itself', async () => {
    await church();
    setNow(new Date('2026-11-15T07:30:00+08:00'));
    await cover();
    assert.deepEqual(toLeads().map(([, body]) => body), Array(2).fill(`${line}，就在今天，已請 2 位同工代`));
  });

  test('with nobody to ask, the leads and who serves that day hear how near it is', async () => {
    await church();
    for (const uid of ['mei', 'hao']) await db.doc(`churches/C1/members/${uid}`).update({ zones: [] });
    await day('2026-11-15', [duty('司琴', ['王小明']), duty('招待', ['陳志豪'])]);
    setNow(new Date('2026-11-13T10:00:00+08:00'));
    await cover();
    assert.deepEqual(said(), ['tok-boss', 'tok-hao', 'tok-lead'].map((t) => [t, `${line}，只剩 2 天`, link]));
  });

  test('找一位同工代 is 我不行 too; 和別週交換 is not', async () => {
    await church();
    setNow(new Date('2026-11-12T10:00:00+08:00'));
    const { id } = await chosen('mei');
    assert.deepEqual(toLeads().map(([t, body]) => [t, body]), [
      ['tok-boss', `${line}，只剩 3 天，已請 1 位同工代`],
      ['tok-lead', `${line}，只剩 3 天，已請 1 位同工代`],
    ]);
    await withdrawSwap(d(), caller('wang'), { churchId: 'C1', id });
    pushed.length = 0;
    await swap();
    assert.deepEqual(said().map(([t]) => t), ['tok-hao']);
  });

  test('each hears it once: not who asked, and a lead asked to cover hears only that', async () => {
    await church();
    await db.doc('churches/C1/members/wang').update({ leadTypes: ['sunday'] });
    await db.doc('churches/C1/members/mei').update({ leadTypes: ['sunday'] });
    setNow(new Date('2026-11-12T10:00:00+08:00'));
    await cover();
    assert.deepEqual(said().map(([t]) => t), ['tok-boss', 'tok-hao', 'tok-lead', 'tok-mei']);
    assert.deepEqual(toLeads().map(([t]) => t), ['tok-boss', 'tok-lead']);
  });

  test('the day is the one on the church’s clock', async () => {
    await church();
    await db.doc('churches/C1').update({ timeZone: 'America/New_York' });
    // 11/12 in Taipei, still the evening of 11/11 in New York.
    setNow(new Date('2026-11-12T10:00:00+08:00'));
    const { id } = await cover();
    assert.deepEqual(toLeads(), []);
    await withdrawSwap(d(), caller('wang'), { churchId: 'C1', id });
    // 11/13 in Taipei, the evening of 11/12 in New York.
    setNow(new Date('2026-11-13T10:00:00+08:00'));
    await cover();
    assert.ok(toLeads().length === 2 && toLeads().every(([, body]) => body.includes('只剩 3 天')));
  });

  test('in the night the leads hear at 7:00, by the days left then; asked a day earlier they do not', async () => {
    await church();
    setNow(new Date('2026-11-11T23:00:00+08:00'));
    const { id } = await cover();
    setNow(new Date('2026-11-12T07:00:00+08:00'));
    await sendSwapPushes(d());
    assert.deepEqual(toLeads(), [], 'asked four days before');
    await withdrawSwap(d(), caller('wang'), { churchId: 'C1', id });
    setNow(new Date('2026-11-12T23:00:00+08:00'));
    pushed.length = 0;
    await cover();
    assert.deepEqual(pushed, []);
    setNow(new Date('2026-11-13T07:00:00+08:00'));
    await sendSwapPushes(d());
    assert.deepEqual(toLeads().map(([, body]) => body), Array(2).fill(`${line}，只剩 2 天，已請 2 位同工代`));
  });

  test('still not taken at 19:00 three days before, they hear that too; taken and given back, not 我不行 again', async () => {
    await church();
    setNow(new Date('2026-11-12T10:00:00+08:00'));
    const { id } = await cover();
    await answer(id, 'mei', true);
    pushed.length = 0;
    await undoSwap(d(), caller('mei'), { churchId: 'C1', id });
    assert.deepEqual(toLeads(), []);
    pushed.length = 0;
    setNow(new Date('2026-11-12T19:00:00+08:00'));
    await sendSwapPushes(d());
    assert.deepEqual(said().map(([t, body]) => [t, body]), [
      ['tok-boss', '11/15（週日）主日崇拜 司琴還沒人代'],
      ['tok-lead', '11/15（週日）主日崇拜 司琴還沒人代'],
    ]);
  });

  describe('找一位同工代 in the night, 不方便 before the 7:00 push', () => {
    /** 王小明 asks 李美玉 at 23:00 three days before, who says 不方便 at 23:30. */
    const declinedAtNight = async (asked = '2026-11-12') => {
      await church();
      setNow(new Date(`${asked}T23:00:00+08:00`));
      const { id } = await chosen('mei');
      setNow(new Date(`${asked}T23:30:00+08:00`));
      await answer(id, 'mei', false);
      assert.deepEqual(pushed, []);
      return id;
    };
    const morning = async (at = '2026-11-13') => {
      setNow(new Date(`${at}T07:00:00+08:00`));
      await sendSwapPushes(d());
    };

    test('the leads hear at 7:00 he cannot, nobody asked any more; once', async () => {
      await declinedAtNight();
      await morning();
      assert.deepEqual(said(), [
        ['tok-boss', `${line}，只剩 2 天`, link],
        ['tok-lead', `${line}，只剩 2 天`, link],
        ['tok-wang', '「李美玉」不方便代 11/15（週日）主日崇拜 司琴', link],
      ]);
      pushed.length = 0;
      await sendSwapPushes(d());
      setNow(new Date('2026-11-13T08:00:00+08:00'));
      await sendSwapPushes(d());
      assert.deepEqual(pushed, []);
    });

    test('taken and given back in the night is the same', async () => {
      await church();
      setNow(new Date('2026-11-12T23:00:00+08:00'));
      const { id } = await chosen('mei');
      await answer(id, 'mei', true);
      await undoSwap(d(), caller('mei'), { churchId: 'C1', id });
      pushed.length = 0;
      await morning();
      assert.deepEqual(toLeads().map(([t, body]) => [t, body]), [['tok-boss', `${line}，只剩 2 天`], ['tok-lead', `${line}，只剩 2 天`]]);
    });

    test('not when asked four days before, nor once the day has gone by', async () => {
      await declinedAtNight('2026-11-11');
      await morning('2026-11-12');
      assert.deepEqual(toLeads(), []);
      pushed.length = 0;
      await declinedAtNight();
      await morning('2026-11-16');
      assert.deepEqual(toLeads(), []);
    });

    test('not once someone else has the duty, or that day has no 聚會', async () => {
      await declinedAtNight();
      await day('2026-11-15', [duty('司琴', ['陳志豪'])]);
      await morning();
      assert.deepEqual(toLeads(), []);
      pushed.length = 0;
      await declinedAtNight();
      await db.doc('churches/C1/rosters/2026-11-15_sunday').update({ noService: true });
      await morning();
      assert.deepEqual(toLeads(), []);
    });

    test('asked another in the night since: the leads hear that one alone', async () => {
      await declinedAtNight();
      await chosen('hao');
      await morning();
      assert.deepEqual(toLeads().map(([t, body]) => [t, body]), [
        ['tok-boss', `${line}，只剩 2 天，已請 1 位同工代`],
        ['tok-lead', `${line}，只剩 2 天，已請 1 位同工代`],
      ]);
    });

    test('asked another since and took that back: nothing', async () => {
      await declinedAtNight();
      const { id } = await chosen('hao');
      await withdrawSwap(d(), caller('wang'), { churchId: 'C1', id });
      await morning();
      assert.deepEqual(toLeads(), []);
    });
  });

  test('a push that fails does not fail the asking', async () => {
    await church();
    setNow(new Date('2026-11-12T10:00:00+08:00'));
    const broken = { ...d(), messaging: { sendEachForMulticast: () => Promise.reject(new Error('FCM is down')) } };
    const { id, asked } = await askCover(broken, caller('wang'), { churchId: 'C1', serviceId: 'sunday', dateKey: '2026-11-15', duty: '司琴' });
    assert.equal(asked, 2);
    assert.equal((await request(id)).status, 'open');
    assert.equal((await db.collection('users/lead/notifications').get()).size, 1, 'in their list still');
  });
});

describe('和別週交換 (askSwap)', () => {
  const partners = (uid = 'wang') => swapCandidates(deps, caller(uid), { churchId: 'C1', serviceId: 'sunday', dateKey: '2026-11-15', duty: '司琴' });

  test('whom to pick: who is on it on later days, by day; only for my own duty', async () => {
    await church();
    await day('2026-11-29', [duty('司琴', ['李美玉'])]);
    await day('2026-11-01', [duty('司琴', ['李美玉'])]);
    assert.deepEqual(await partners(), { people: [{ uid: 'hao', name: '陳志豪', dateKey: '2026-11-22' }, { uid: 'mei', name: '李美玉', dateKey: '2026-11-29' }] });
    await rejectsWith(partners('mei'), 'unknown');
  });

  test('not one who cannot serve my day, nor a day I cannot serve', async () => {
    await church();
    await day('2026-11-29', [duty('司琴', ['李美玉'])]);
    await db.doc('churches/C1/unavailable/hao').set({ spans: [{ from: '2026-11-15', to: '2026-11-15', note: '' }] });
    await db.doc('churches/C1/unavailable/wang').set({ spans: [{ from: '2026-11-29', to: '2026-11-29', note: '' }] });
    assert.deepEqual(await partners(), { people: [] });
    await assert.rejects(swap(), (e: { details?: { detail?: string } }) => e.details?.detail === 'away');
    await rejectsWith(swap('wang', { with: 'mei', withDateKey: '2026-11-29' }), 'unknown');
    assert.equal((await db.collection('churches/C1/swapRequests').get()).size, 0);
    assert.deepEqual(said(), []);
  });

  test('a binding whose name is no longer on the duty is nobody: not asking, not a candidate', async () => {
    await church();
    // 王小明's name was taken off 11/15 and 陳志豪's off 11/22; the uids still bind them.
    await day('2026-11-15', [{ role: '司琴', people: ['李美玉'], uids: { 王小明: 'wang', 李美玉: 'mei' } }]);
    await day('2026-11-22', [{ role: '司琴', people: [], uids: { 陳志豪: 'hao' } }]);
    await rejectsWith(cover('wang'), 'unknown');
    await rejectsWith(swap('wang'), 'unknown');
    assert.deepEqual(await partners('mei'), { people: [] });
    assert.deepEqual(said(), []);
  });

  test('not with one of the 同工 without an account, who could never answer', async () => {
    await church();
    await day('2026-11-22', [{ role: '司琴', people: ['黃鎮台'], uids: { 黃鎮台: 'old-huang' } }]);
    await rejectsWith(swap('wang', { with: 'old-huang' }), 'notFound');
    assert.deepEqual(said(), []);
  });

  test('asks the one person; 接受 trades the two days, and who asked and the lead hear', async () => {
    await church();
    const { id } = await swap();
    assert.deepEqual(said(), [['tok-hao', '「王小明」想用 11/15（週日）和你交換 11/22（週日）主日崇拜 司琴', `/c/C1?to=%2Frosters%2Frequest%2F${id}`]]);
    pushed.length = 0;
    await rejectsWith(answer(id, 'mei', true), 'permissionDenied');
    await answer(id, 'hao', true);
    assert.deepEqual(await pianists('2026-11-15'), duty('司琴', ['陳志豪']));
    assert.deepEqual(await pianists('2026-11-22'), duty('司琴', ['王小明']));
    assert.deepEqual(said(), [
      ['tok-boss', '主日崇拜 司琴：「王小明」11/15（週日）和「陳志豪」11/22（週日）交換了', '/c/C1?to=%2Frosters%2Fsunday%2F2026-11-15'],
      ['tok-lead', '主日崇拜 司琴：「王小明」11/15（週日）和「陳志豪」11/22（週日）交換了', '/c/C1?to=%2Frosters%2Fsunday%2F2026-11-15'],
      ['tok-wang', '「陳志豪」和你交換了，你改成 11/22（週日）主日崇拜 司琴', '/c/C1?to=%2Frosters%2Fsunday%2F2026-11-22'],
    ]);
    pushed.length = 0;
    await undoSwap(d(), caller('hao'), { churchId: 'C1', id });
    assert.deepEqual(await pianists('2026-11-15'), duty('司琴', ['王小明']));
    assert.deepEqual(await pianists('2026-11-22'), duty('司琴', ['陳志豪']));
    assert.equal((await request(id)).status, 'declined', 'as if they had said 不方便');
    assert.ok(said().some(([t, body]) => t === 'tok-wang' && body === '「陳志豪」取消了交換，11/15（週日）主日崇拜 司琴還是你'));
    assert.ok(said().some(([t, body]) => t === 'tok-lead' && body === '「陳志豪」取消了和「王小明」的交換，兩天都換回原本的人'), 'both days, to the lead');

    // Not once a roster has moved on since.
    const again = (await swap()).id;
    await answer(again, 'hao', true);
    await day('2026-11-22', [duty('司琴', ['李美玉'])]);
    await rejectsWith(undoSwap(d(), caller('hao'), { churchId: 'C1', id: again }), 'conflict');
  });

  test('不方便 tells who asked and closes it', async () => {
    await church();
    const { id } = await swap();
    pushed.length = 0;
    await answer(id, 'hao', false);
    assert.equal((await request(id)).status, 'declined');
    assert.deepEqual(said(), [['tok-wang', '「陳志豪」不方便和你交換 11/15（週日）主日崇拜 司琴', '/c/C1?to=%2Frosters%2Fsunday%2F2026-11-15']]);
  });

  test('不方便 in the night, who asked hears at 7:00', async () => {
    await church();
    const { id } = await swap();
    setNow(new Date('2026-11-02T23:00:00+08:00'));
    pushed.length = 0;
    await answer(id, 'hao', false);
    assert.deepEqual(pushed, []);
    setNow(new Date('2026-11-03T07:00:00+08:00'));
    await sendSwapPushes(d());
    assert.deepEqual(said(), [['tok-wang', '「陳志豪」不方便和你交換 11/15（週日）主日崇拜 司琴', '/c/C1?to=%2Frosters%2Fsunday%2F2026-11-15']]);
  });

  test('only with someone on the duty on another day from tomorrow; void once they are not', async () => {
    await church();
    await rejectsWith(swap('wang', { with: 'mei' }), 'unknown');
    await rejectsWith(swap('wang', { withDateKey: '2026-11-15' }), 'unknown');
    await day('2026-11-02', [duty('司琴', ['陳志豪'])]);
    await rejectsWith(swap('wang', { withDateKey: '2026-11-02' }), 'unknown');
    const { id } = await swap();
    await day('2026-11-22', [duty('司琴', ['李美玉'])]);
    assert.equal(await voidStaleSwaps(deps, 'C1', '2026-11-22_sunday'), 1);
    assert.equal((await request(id)).status, 'voided');
    await assert.rejects(answer(id, 'hao', true), (e: { details?: { detail?: string } }) => e.details?.detail === 'swapClosed');
  });
});

test('a request is kept for its day', async () => {
  await church();
  const { id } = await cover();
  const r = await request(id);
  assert.deepEqual([r.kind, r.rosterId, r.dateKey, r.duty, r.from, r.fromName, r.asked], ['cover', '2026-11-15_sunday', '2026-11-15', '司琴', 'wang', '王小明', ['hao', 'mei']]);
  assert.ok(r.createdAt instanceof Timestamp);
});

describe('每人每週紀錄', () => {
  test('asking for a cover or a swap is recorded for who asked, not who was asked', async () => {
    await church();
    await cover();
    assert.deepEqual(await actsOf('wang'), { swap: ['C1'] });
    assert.deepEqual(await actsOf('mei'), {});
    assert.deepEqual(await actsOf('hao'), {});
  });
});
