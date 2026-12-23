import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { backfillSentThrough } from '../scripts/backfill-sent-through.js';
import { mergePending } from '../src/claim.js';
import { onPendingMemberDeleted } from '../src/pendingMembers.js';
import { onMemberDeleted } from '../src/triggers.js';
import { askUnavailable, joinedSpans, remindUnavailable, saveUnavailableDays, sendUnavailableDays, sentThroughOnAsk } from '../src/unavailable.js';
import { memoryGoogle } from '../src/memoryGoogle.js';
import { actsOf, caller, clearFirestore, db, deps, fakePush, rejectsWith, seedChurch, setNow } from './support.js';

const appUrl = 'https://app.example';

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-11-01T10:00:00+08:00'));
});

/** 恩典堂: 陳負責人 leads 主日崇拜; 美玉 plays there, 志豪 ushers, 小林 is in 青年崇拜. */
async function church() {
  await seedChurch('C1', { lead: 'staff', mei: 'staff', hao: 'staff', lin: 'staff' }, { name: '恩典堂' });
  await db.doc('churches/C1/settings/services').set({ services: [], ids: ['sunday', 'youth'] });
  await db.doc('churches/C1/members/lead').update({ leadTypes: ['sunday'], zones: [{ serviceType: 'sunday', duties: ['司琴'] }] });
  await db.doc('churches/C1/members/mei').update({ zones: [{ serviceType: 'sunday', duties: ['司琴'] }] });
  await db.doc('churches/C1/members/hao').update({ zones: [{ serviceType: 'sunday', duties: ['招待'] }] });
  await db.doc('churches/C1/members/lin').update({ zones: [{ serviceType: 'youth', duties: ['司琴'] }] });
  for (const uid of ['lead', 'mei', 'hao', 'lin']) await db.doc(`users/${uid}`).set({ fcm: { phone: `tok-${uid}` } });
}

/** What mei was last asked: [from, to]. */
async function meiAsked() {
  const d = await db.doc('churches/C1/unavailable/mei').get();
  return [d.get('asked.from'), d.get('asked.to')];
}

describe('通知同工填 (askUnavailable)', () => {
  test('one push to each on the lists of what they arrange, opening the page to fill in', async () => {
    await church();
    const { messaging, sent } = fakePush();
    const r = await askUnavailable({ ...deps, messaging, appUrl }, caller('lead'), { churchId: 'C1', serviceId: 'sunday', from: '2026-12', to: '2027-01' });
    assert.deepEqual(r, { people: 2 });
    assert.deepEqual(sent.flatMap((p) => p.tokens.map((t) => [t, p.title, p.body, p.link])).sort(), [
      ['tok-hao', '恩典堂', '請填 12 月到 1 月不能服事的日子', '/c/C1?to=%2Fme%2Funavailable'],
      ['tok-mei', '恩典堂', '請填 12 月到 1 月不能服事的日子', '/c/C1?to=%2Fme%2Funavailable'],
    ]);
    assert.deepEqual(await meiAsked(), ['2026-12', '2027-01'], 'told in their own');
    assert.ok((await db.doc('churches/C1/unavailable/mei').get()).get('asked.at'));
    assert.equal((await db.doc('churches/C1/unavailableAsks/sunday').get()).exists, false, 'nothing kept of the ask itself');
  });

  test('only those yet to send all the months, each asked the months they have not', async () => {
    await church();
    await db.doc('churches/C1/unavailable/mei').set({ sentThrough: '2027-01' });
    await db.doc('churches/C1/unavailable/hao').set({ sentThrough: '2027-03' });
    const { messaging, sent } = fakePush();
    const r = await askUnavailable({ ...deps, messaging, appUrl }, caller('lead'), { churchId: 'C1', serviceId: 'sunday', from: '2026-12', to: '2027-03' });
    assert.deepEqual(r, { people: 1 }, 'hao sent through March already');
    assert.deepEqual(sent.flatMap((p) => p.tokens.map((t) => [t, p.body])), [['tok-mei', '請填 2 月到 3 月不能服事的日子']]);
    assert.deepEqual(await meiAsked(), ['2027-02', '2027-03']);
    assert.equal((await db.doc('churches/C1/unavailable/hao').get()).get('asked'), undefined, 'not asked');
  });

  test('sentThrough goes down to before the months asked, for apps from before sentMonths (#122)', async () => {
    await church();
    const mei = db.doc('churches/C1/unavailable/mei');
    await mei.set({ sentMonths: [{ from: '2026-12', to: '2027-01' }, { from: '2027-03', to: '2027-04' }], sentThrough: '2027-04' });
    const { messaging } = fakePush();
    await askUnavailable({ ...deps, messaging, appUrl }, caller('lead'), { churchId: 'C1', serviceId: 'sunday', from: '2026-12', to: '2027-04' });
    assert.deepEqual(await meiAsked(), ['2027-02', '2027-02']);
    const d = await mei.get();
    assert.equal(d.get('sentThrough'), '2027-01');
    assert.deepEqual(d.get('sentMonths'), [{ from: '2026-12', to: '2027-01' }, { from: '2027-03', to: '2027-04' }], 'what was sent stays');
  });

  test('one from before sentMonths: sentThrough lowered only with sentMonths written beside it (#122)', () => {
    const sent = [{ from: '2000-01', to: '2027-04' }];
    assert.deepEqual(sentThroughOnAsk({ from: '2027-03', to: '2027-06' }, '2027-04', false, sent), { sentMonths: sent, sentThrough: '2027-02' });
    assert.deepEqual(sentThroughOnAsk({ from: '2027-03', to: '2027-06' }, '2027-04', true, sent), { sentThrough: '2027-02' });
    assert.deepEqual(sentThroughOnAsk({ from: '2027-05', to: '2027-06' }, '2027-04', false, sent), {});
    assert.deepEqual(sentThroughOnAsk({ from: '2027-05', to: '2027-06' }, undefined, false, []), {});
  });

  test('sentThrough before the months asked stays as it is', async () => {
    await church();
    const mei = db.doc('churches/C1/unavailable/mei');
    await mei.set({ sentThrough: '2027-01' });
    const { messaging } = fakePush();
    await askUnavailable({ ...deps, messaging, appUrl }, caller('lead'), { churchId: 'C1', serviceId: 'sunday', from: '2027-02', to: '2027-03' });
    const d = await mei.get();
    assert.equal(d.get('sentThrough'), '2027-01');
    assert.equal(d.get('sentMonths'), undefined);
  });

  test('one who joined since is asked too', async () => {
    await church();
    const { messaging } = fakePush();
    const ask = () => askUnavailable({ ...deps, messaging, appUrl }, caller('lead'), { churchId: 'C1', serviceId: 'sunday', from: '2026-12', to: '2027-01' });
    await ask();
    await sendUnavailableDays(deps, caller('mei'), { churchId: 'C1' });
    await sendUnavailableDays(deps, caller('hao'), { churchId: 'C1' });
    await seedChurch('C1', { yu: 'staff' }, { name: '恩典堂' });
    await db.doc('churches/C1/members/yu').update({ zones: [{ serviceType: 'sunday', duties: ['招待'] }] });
    assert.deepEqual(await ask(), { people: 1 });
    assert.equal((await db.doc('churches/C1/unavailable/yu').get()).get('asked.from'), '2026-12');
  });

  test('asked again before sending, the months stretch over both; once sent, only the new', async () => {
    await church();
    await db.doc('churches/C1/members/lead').update({ leadTypes: ['sunday', 'youth'] });
    await db.doc('churches/C1/members/mei').update({ zones: [{ serviceType: 'sunday', duties: ['司琴'] }, { serviceType: 'youth', duties: ['司琴'] }] });
    const { messaging } = fakePush();
    const ask = (serviceId: string, from: string, to: string) =>
      askUnavailable({ ...deps, messaging, appUrl }, caller('lead'), { churchId: 'C1', serviceId, from, to });
    await ask('sunday', '2026-12', '2027-01');
    await ask('youth', '2027-01', '2027-03');
    assert.deepEqual(await meiAsked(), ['2026-12', '2027-03']);
    await sendUnavailableDays(deps, caller('mei'), { churchId: 'C1' });
    await ask('youth', '2027-04', '2027-04');
    assert.deepEqual(await meiAsked(), ['2027-04', '2027-04']);
  });

  test('stretched from this month on: months gone by are not asked again', async () => {
    await church();
    const { messaging } = fakePush();
    const ask = (from: string, to: string) =>
      askUnavailable({ ...deps, messaging, appUrl }, caller('lead'), { churchId: 'C1', serviceId: 'sunday', from, to });
    await ask('2026-11', '2027-01');
    setNow(new Date('2026-12-15T10:00:00+08:00'));
    await ask('2027-02', '2027-02');
    assert.deepEqual(await meiAsked(), ['2026-12', '2027-02'], 'November is gone by');
    setNow(new Date('2027-03-15T10:00:00+08:00'));
    await ask('2027-04', '2027-04');
    assert.deepEqual(await meiAsked(), ['2027-04', '2027-04'], 'all of the last is gone by');
  });

  test('one month is said once, in their language', async () => {
    await church();
    await db.doc('users/mei').update({ appLocale: 'en' });
    const { messaging, sent } = fakePush();
    await askUnavailable({ ...deps, messaging, appUrl }, caller('lead'), { churchId: 'C1', serviceId: 'sunday', from: '2026-12', to: '2026-12' });
    assert.deepEqual(sent.map((p) => p.body).sort(), ['Please mark the days you can\'t serve in December', '請填 12 月不能服事的日子']);
  });

  test('only who arranges the service asks, and only for months in order', async () => {
    await church();
    const { messaging } = fakePush();
    const ask = (uid: string, data: Record<string, unknown>) =>
      askUnavailable({ ...deps, messaging, appUrl }, caller(uid), { churchId: 'C1', serviceId: 'sunday', from: '2026-12', to: '2027-01', ...data });
    await rejectsWith(ask('mei', {}), 'permissionDenied');
    await rejectsWith(ask('lead', { serviceId: 'youth' }), 'permissionDenied');
    await rejectsWith(ask('lead', { from: '2027-02' }), 'unknown');
    await rejectsWith(ask('lead', { to: '2027-13' }), 'unknown');
    await rejectsWith(ask('lead', { extra: 1 }), 'unknown');
  });
});

describe('再通知 (remindUnavailable)', () => {
  test('one push again to those still here who have not sent the months shown', async () => {
    await church();
    await seedChurch('C1', { yu: 'staff' }, { name: '恩典堂' });
    await db.doc('churches/C1/members/yu').update({ zones: [{ serviceType: 'sunday', duties: ['招待'] }] });
    await db.doc('users/yu').set({ fcm: { phone: 'tok-yu' } });
    const first = fakePush();
    await askUnavailable({ ...deps, messaging: first.messaging, appUrl }, caller('lead'), { churchId: 'C1', serviceId: 'sunday', from: '2026-12', to: '2027-01' });
    await sendUnavailableDays(deps, caller('mei'), { churchId: 'C1' });
    await db.doc('churches/C1/members/yu').delete();
    const { messaging, sent } = fakePush();
    const r = await remindUnavailable({ ...deps, messaging, appUrl }, caller('lead'), { churchId: 'C1', serviceId: 'sunday', from: '2026-12', to: '2027-01' });
    assert.deepEqual(r, { people: 1 });
    assert.deepEqual(sent.flatMap((p) => p.tokens.map((t) => [t, p.body])), [['tok-hao', '請填 12 月到 1 月不能服事的日子']]);
  });

  test('more months than were sent: who sent only some is reminded of the rest', async () => {
    await church();
    const first = fakePush();
    await askUnavailable({ ...deps, messaging: first.messaging, appUrl }, caller('lead'), { churchId: 'C1', serviceId: 'sunday', from: '2026-12', to: '2027-01' });
    await sendUnavailableDays(deps, caller('mei'), { churchId: 'C1' });
    const { messaging, sent } = fakePush();
    const r = await remindUnavailable({ ...deps, messaging, appUrl }, caller('lead'), { churchId: 'C1', serviceId: 'sunday', from: '2026-12', to: '2027-03' });
    assert.deepEqual(r, { people: 2 });
    assert.deepEqual(sent.flatMap((p) => p.tokens.map((t) => [t, p.body])).sort(), [
      ['tok-hao', '請填 12 月到 3 月不能服事的日子'],
      ['tok-mei', '請填 2 月到 3 月不能服事的日子'],
    ]);
    assert.deepEqual(await meiAsked(), ['2027-02', '2027-03']);
  });

  test('changing their days is not sending them', async () => {
    await church();
    const first = fakePush();
    await askUnavailable({ ...deps, messaging: first.messaging, appUrl }, caller('lead'), { churchId: 'C1', serviceId: 'sunday', from: '2026-12', to: '2027-01' });
    await saveUnavailableDays(deps, caller('mei'), { churchId: 'C1', spans: [{ from: '2026-12-13', to: '2026-12-13' }] });
    const { messaging } = fakePush();
    const r = await remindUnavailable({ ...deps, messaging, appUrl }, caller('lead'), { churchId: 'C1', serviceId: 'sunday', from: '2026-12', to: '2027-01' });
    assert.deepEqual(r, { people: 2 });
  });

  test('another who arranges the service presses it: not reminded themself', async () => {
    await church();
    await db.doc('churches/C1/members/mei').update({ leadTypes: ['sunday'] });
    const { messaging, sent } = fakePush();
    const r = await remindUnavailable({ ...deps, messaging, appUrl }, caller('mei'), { churchId: 'C1', serviceId: 'sunday', from: '2026-12', to: '2027-01' });
    assert.deepEqual(r, { people: 2 });
    assert.deepEqual(sent.flatMap((p) => p.tokens).sort(), ['tok-hao', 'tok-lead']);
  });

  test('only who arranges the service, and only for months in order', async () => {
    await church();
    const { messaging } = fakePush();
    const remind = (uid: string, data: Record<string, unknown> = {}) =>
      remindUnavailable({ ...deps, messaging, appUrl }, caller(uid), { churchId: 'C1', serviceId: 'sunday', from: '2026-12', to: '2026-12', ...data });
    await rejectsWith(remind('mei'), 'permissionDenied');
    await rejectsWith(remind('lead', { serviceId: 'youth' }), 'permissionDenied');
    await rejectsWith(remind('lead', { from: '2027-01' }), 'unknown');
    await rejectsWith(remind('lead', { to: undefined }), 'unknown');
    await rejectsWith(remind('lead', { extra: 1 }), 'unknown');
  });
});

describe('送出 (sendUnavailableDays)', () => {
  test('says when and through which month, keeping the days and what was asked', async () => {
    await church();
    const { messaging } = fakePush();
    await saveUnavailableDays(deps, caller('mei'), { churchId: 'C1', spans: [{ from: '2026-12-20', to: '2026-12-20', note: '' }] });
    await askUnavailable({ ...deps, messaging, appUrl }, caller('lead'), { churchId: 'C1', serviceId: 'sunday', from: '2026-12', to: '2026-12' });
    await sendUnavailableDays(deps, caller('mei'), { churchId: 'C1' });
    await saveUnavailableDays(deps, caller('mei'), { churchId: 'C1', spans: [] });
    const mei = await db.doc('churches/C1/unavailable/mei').get();
    assert.ok(mei.get('sentAt'));
    assert.equal(mei.get('sentThrough'), '2026-12');
    assert.deepEqual(mei.get('sentMonths'), [{ from: '2026-12', to: '2026-12' }]);
    assert.equal(mei.get('asked.from'), '2026-12');
    assert.deepEqual(mei.get('spans'), []);
    await rejectsWith(sendUnavailableDays(deps, caller('mei'), { churchId: 'C1', extra: 1 }), 'unknown');
    await rejectsWith(sendUnavailableDays(deps, caller('stranger'), { churchId: 'C1' }), 'permissionDenied');
  });

  test('through the later of the months last asked and those sent before', async () => {
    await church();
    const ref = db.doc('churches/C1/unavailable/mei');
    await ref.set({ sentThrough: '2027-03', asked: { at: new Date(), from: '2026-12', to: '2027-01' } });
    await sendUnavailableDays(deps, caller('mei'), { churchId: 'C1' });
    assert.equal((await ref.get()).get('sentThrough'), '2027-03');
    await ref.set({ asked: { at: new Date(), from: '2027-04', to: '2027-05' } }, { merge: true });
    await sendUnavailableDays(deps, caller('mei'), { churchId: 'C1' });
    assert.equal((await ref.get()).get('sentThrough'), '2027-05');
  });

  test('a month never asked between two sent stays unsent (#122)', async () => {
    await church();
    const ref = db.doc('churches/C1/unavailable/mei');
    await ref.set({ asked: { at: new Date(), from: '2026-12', to: '2027-01' } });
    await sendUnavailableDays(deps, caller('mei'), { churchId: 'C1' });
    await ref.set({ asked: { at: new Date(), from: '2027-03', to: '2027-04' } }, { merge: true });
    await sendUnavailableDays(deps, caller('mei'), { churchId: 'C1' });
    const sent = await ref.get();
    assert.deepEqual(sent.get('sentMonths'), [{ from: '2026-12', to: '2027-01' }, { from: '2027-03', to: '2027-04' }]);
    assert.equal(sent.get('sentThrough'), '2027-04');
  });

  test('one month: only that month is sent, the others stay to send (#128h)', async () => {
    await church();
    const ref = db.doc('churches/C1/unavailable/mei');
    await ref.set({ asked: { at: new Date(), from: '2027-01', to: '2027-03' }, sentThrough: '2026-12' });
    await sendUnavailableDays(deps, caller('mei'), { churchId: 'C1', month: '2027-01' });
    let mei = await ref.get();
    assert.deepEqual(mei.get('sentMonths'), [{ from: '2000-01', to: '2027-01' }]);
    assert.equal(mei.get('sentThrough'), '2027-01');
    assert.ok(mei.get('sentAt'));
    await sendUnavailableDays(deps, caller('mei'), { churchId: 'C1', month: '2027-03' });
    mei = await ref.get();
    assert.deepEqual(mei.get('sentMonths'), [{ from: '2000-01', to: '2027-01' }, { from: '2027-03', to: '2027-03' }]);
    assert.equal(mei.get('sentThrough'), '2027-01', 'a month skipped is not sent for apps that read only sentThrough');
  });

  test('a month outside what was asked, not a month, or with nothing asked is refused (#128h)', async () => {
    await church();
    await rejectsWith(sendUnavailableDays(deps, caller('mei'), { churchId: 'C1', month: '2027-01' }), 'unknown');
    await db.doc('churches/C1/unavailable/mei').set({ asked: { at: new Date(), from: '2027-01', to: '2027-02' } });
    await rejectsWith(sendUnavailableDays(deps, caller('mei'), { churchId: 'C1', month: '2027-03' }), 'unknown');
    await rejectsWith(sendUnavailableDays(deps, caller('mei'), { churchId: 'C1', month: '2027-1' }), 'unknown');
    await rejectsWith(sendUnavailableDays(deps, caller('mei'), { churchId: 'C1', month: 5 }), 'unknown');
    assert.equal((await db.doc('churches/C1/unavailable/mei').get()).get('sentMonths'), undefined);
  });

  test('never asked: sent, through no month', async () => {
    await church();
    await sendUnavailableDays(deps, caller('mei'), { churchId: 'C1' });
    const mei = await db.doc('churches/C1/unavailable/mei').get();
    assert.ok(mei.get('sentAt'));
    assert.equal(mei.get('sentThrough'), undefined);
  });
});

describe('saveUnavailableDays', () => {
  const save = (spans: unknown, uid = 'mei') => saveUnavailableDays(deps, caller(uid), { churchId: 'C1', spans });

  test("a member's own, in order, each reason trimmed", async () => {
    await church();
    await save([{ from: '2026-12-20', to: '2026-12-27', note: ' 出國 ' }, { from: '2026-11-15', to: '2026-11-15', note: '' }]);
    assert.deepEqual((await db.doc('churches/C1/unavailable/mei').get()).get('spans'), [
      { from: '2026-11-15', to: '2026-11-15', note: '' },
      { from: '2026-12-20', to: '2026-12-27', note: '出國' },
    ]);
  });

  test('refuses what the page never sends: a stretch backwards, a long reason, too many, a stranger', async () => {
    await church();
    const day = { from: '2026-11-15', to: '2026-11-15', note: '' };
    await rejectsWith(save([{ ...day, to: '2026-11-14' }]), 'unknown');
    await rejectsWith(save([{ ...day, from: '2026-11-31x' }]), 'unknown');
    await rejectsWith(save([{ ...day, note: '一'.repeat(31) }]), 'unknown');
    await rejectsWith(save([{ ...day, extra: 1 }]), 'unknown');
    await rejectsWith(save(Array(101).fill(day)), 'unknown');
    await save([{ ...day, note: '一'.repeat(30) }]);
    await rejectsWith(save([day], 'stranger'), 'permissionDenied');
  });
});

describe('替人填 (saveUnavailableDays with uid)', () => {
  const day = (d: string, note = '') => ({ from: d, to: d, note });
  const spansOf = async (uid: string) => (await db.doc(`churches/C1/unavailable/${uid}`).get()).get('spans');

  /** 恩典堂 with 行政 辦公室 and 張豪子 (p1), who has no account. */
  async function withOffice() {
    await church();
    await db.doc('churches/C1/members/office').set({ uid: 'office', name: '辦公室', role: 'staff', groups: ['roster-editors', 'calendar-editors'] });
    await db.doc('churches/C1/pendingMembers/p1').set({ name: '張豪子', zones: [{ serviceType: 'sunday', duties: ['司琴'] }] });
  }

  test("行政 keeps a member's, as written by them; the member's next change over a stale view is refused, then theirs", async () => {
    await withOffice();
    const mine = await saveUnavailableDays(deps, caller('mei'), { churchId: 'C1', spans: [day('2026-12-06', '出差')], since: null });
    const theirs = await saveUnavailableDays(deps, caller('office'), {
      churchId: 'C1', uid: 'mei', spans: [day('2026-12-06', '出差'), day('2026-12-13')], since: mine.updatedAt,
    });
    assert.ok(theirs.updatedAt > mine.updatedAt);
    assert.deepEqual(await spansOf('mei'), [day('2026-12-06', '出差'), { ...day('2026-12-13'), by: 'office', byName: '辦公室' }]);
    // 美玉 still had the page open from before.
    await rejectsWith(saveUnavailableDays(deps, caller('mei'), { churchId: 'C1', spans: [day('2026-12-20')], since: mine.updatedAt }), 'conflict');
    await saveUnavailableDays(deps, caller('mei'), {
      churchId: 'C1', spans: [day('2026-12-06', '出差'), day('2026-12-13', '回南部')], since: theirs.updatedAt,
    });
    assert.deepEqual(await spansOf('mei'), [day('2026-12-06', '出差'), day('2026-12-13', '回南部')], 'changed by her: hers');
    assert.equal((await db.doc('churches/C1/unavailable/mei').get()).get('sentThrough'), undefined, 'kept for her is not sent');
  });

  test('an older app sends no since: kept over whatever is there', async () => {
    await withOffice();
    await saveUnavailableDays(deps, caller('office'), { churchId: 'C1', uid: 'mei', spans: [day('2026-12-13')], since: null });
    await saveUnavailableDays(deps, caller('mei'), { churchId: 'C1', spans: [day('2026-12-20')] });
    assert.deepEqual(await spansOf('mei'), [day('2026-12-20')]);
  });

  test("a service's 負責人 keeps one's without an account, not a member's", async () => {
    await withOffice();
    await saveUnavailableDays(deps, caller('lead'), { churchId: 'C1', uid: 'p1', spans: [day('2027-01-31')], since: null });
    assert.deepEqual(await spansOf('p1'), [{ ...day('2027-01-31'), by: 'lead', byName: 'lead' }]);
    await rejectsWith(saveUnavailableDays(deps, caller('lead'), { churchId: 'C1', uid: 'mei', spans: [day('2027-01-31')], since: null }), 'permissionDenied');
    await rejectsWith(saveUnavailableDays(deps, caller('hao'), { churchId: 'C1', uid: 'p1', spans: [], since: null }), 'permissionDenied');
    await rejectsWith(saveUnavailableDays(deps, caller('office'), { churchId: 'C1', uid: 'nobody', spans: [], since: null }), 'notFound');
    await rejectsWith(saveUnavailableDays(deps, caller('office'), { churchId: 'C1', uid: 'p1', spans: [], since: '1' }), 'unknown');
  });

  test('merged into a member, their days become hers, joined with her own; deleted, they go', async () => {
    await withOffice();
    await db.doc('churches/C1/members/admin').set({ uid: 'admin', name: '管理員', role: 'admin' });
    await db.doc('churches/C1/unavailable/mei').set({ spans: [day('2027-01-30', '出國')], sentThrough: '2027-01' });
    await db.doc('churches/C1/unavailable/p1').set({ spans: [{ ...day('2027-01-31'), by: 'lead' }, { ...day('2027-02-14'), by: 'lead' }] });
    await mergePending(deps, caller('admin'), { churchId: 'C1', pendingId: 'p1', uid: 'mei' });
    const mei = await db.doc('churches/C1/unavailable/mei').get();
    assert.deepEqual(mei.get('spans'), [
      { from: '2027-01-30', to: '2027-01-31', note: '出國' },
      { ...day('2027-02-14'), by: 'lead' },
    ]);
    assert.equal(mei.get('sentThrough'), '2027-01', 'what she sent stays');
    assert.equal((await db.doc('churches/C1/unavailable/p1').get()).exists, false);

    await db.doc('churches/C1/pendingMembers/p2').set({ name: '蔡志翰' });
    await db.doc('churches/C1/unavailable/p2').set({ spans: [day('2027-01-31')] });
    const p2 = await db.doc('churches/C1/pendingMembers/p2').get();
    await p2.ref.delete();
    await onPendingMemberDeleted(deps, 'C1', p2);
    assert.equal((await db.doc('churches/C1/unavailable/p2').get()).exists, false);
  });
});

test('leaving the church takes their 不能服事的日子 with them', async () => {
  await church();
  await db.doc('churches/C1/unavailable/mei').set({ spans: [{ from: '2026-12-20', to: '2026-12-27', note: '出國' }] });
  const mei = await db.doc('churches/C1/members/mei').get();
  await mei.ref.delete();
  const { messaging } = fakePush();
  const cal = { ...deps, secretKey: '', google: memoryGoogle().google, config: { clientId: '', clientSecret: '', redirectUri: '', appUrl, tokenKey: '' } };
  await onMemberDeleted({ ...cal, messaging, appUrl }, 'C1', mei, 'mei');
  assert.equal((await db.doc('churches/C1/unavailable/mei').get()).exists, false);
});

test('the backfill: who sent at or after a service was last asked has sent through its months', async () => {
  await church();
  const at = new Date('2026-11-10T10:00:00+08:00');
  const [before, after] = [new Date('2026-11-09T10:00:00+08:00'), new Date('2026-11-11T10:00:00+08:00')];
  await db.doc('churches/C1/unavailableAsks/sunday').set({ at, by: 'lead', from: '2026-12', to: '2027-01', told: ['mei', 'hao', 'lin', 'yu'] });
  await db.doc('churches/C1/unavailableAsks/youth').set({ at, by: 'lead', from: '2026-12', to: '2027-03', told: ['lin'] });
  await db.doc('churches/C1/unavailable/mei').set({ sentAt: at });
  await db.doc('churches/C1/unavailable/hao').set({ sentAt: before });
  await db.doc('churches/C1/unavailable/lin').set({ sentAt: after });
  await db.doc('churches/C1/unavailable/lead').set({ sentAt: after });
  const marked = await backfillSentThrough(db, ['C1'], false);
  assert.deepEqual(marked.map((m) => [m.uid, m.month]).sort(), [['lin', '2027-03'], ['mei', '2027-01']]);
  assert.equal((await db.doc('churches/C1/unavailable/mei').get()).get('sentThrough'), undefined, 'a preview writes nothing');
  await backfillSentThrough(db, ['C1']);
  const through = async (uid: string) => (await db.doc(`churches/C1/unavailable/${uid}`).get()).get('sentThrough');
  assert.deepEqual(await Promise.all(['mei', 'hao', 'lin', 'lead'].map(through)), ['2027-01', undefined, '2027-03', undefined]);
  assert.deepEqual(await backfillSentThrough(db, ['C1']), [], 'once is enough');
});

test('the backfill also goes by what each was last asked, stretched past a service', async () => {
  await church();
  const at = new Date('2026-11-10T10:00:00+08:00');
  const after = new Date('2026-11-11T10:00:00+08:00');
  await db.doc('churches/C1/unavailableAsks/sunday').set({ at, by: 'lead', from: '2026-12', to: '2027-01', told: ['mei', 'hao'] });
  await db.doc('churches/C1/unavailable/mei').set({ sentAt: after, asked: { at, from: '2026-12', to: '2027-03' } });
  await db.doc('churches/C1/unavailable/hao').set({ sentAt: at, asked: { at: after, from: '2027-02', to: '2027-02' } });
  const marked = await backfillSentThrough(db, ['C1'], false);
  assert.deepEqual(marked.map((m) => [m.uid, m.month]).sort(), [['hao', '2027-01'], ['mei', '2027-03']]);
});

describe('每人每週紀錄', () => {
  test('saving days is recorded for whoever saved, for themself or for someone else', async () => {
    await church();
    await saveUnavailableDays(deps, caller('mei'), { churchId: 'C1', spans: [{ from: '2026-12-13', to: '2026-12-13' }] });
    assert.deepEqual(await actsOf('mei'), { unavailable: ['C1'] });
    await db.doc('churches/C1/members/office').set({ uid: 'office', name: '辦公室', role: 'staff', groups: ['roster-editors', 'calendar-editors'] });
    await saveUnavailableDays(deps, caller('office'), { churchId: 'C1', uid: 'hao', spans: [{ from: '2026-12-20', to: '2026-12-20' }], since: null });
    assert.deepEqual(await actsOf('office'), { unavailable: ['C1'] }, 'the one who filled it in');
    assert.deepEqual(await actsOf('hao'), {}, 'not the one filled in for');
  });

  test('都可以服事 (sending) counts, a refused save does not', async () => {
    await church();
    await sendUnavailableDays(deps, caller('mei'), { churchId: 'C1' });
    assert.deepEqual(await actsOf('mei'), { unavailable: ['C1'] });
    await rejectsWith(saveUnavailableDays(deps, caller('hao'), { churchId: 'C1', spans: 'x' }), 'unknown');
    assert.deepEqual(await actsOf('hao'), {});
  });
});

describe('joinedSpans with duties still possible (這天還可以做)', () => {
  const span = (from: number, to: number, rest: Record<string, unknown> = {}) => ({ from: `2026-12-${from}`, to: `2026-12-${to}`, note: '', ...rest });
  const make = ['sunday/投影檔案製作'];

  test('a day ticks only what every record of it ticks', () => {
    assert.deepEqual(joinedSpans([span(20, 22, { can: make })], [span(21, 23, { note: '出差' })]), [
      span(20, 20, { can: make }),
      span(21, 23, { note: '出差' }),
    ]);
    assert.deepEqual(joinedSpans([span(20, 22, { can: make })], [span(22, 22, { can: [...make, 'sunday/操作投影'] })]), [span(20, 22, { can: make })]);
  });

  test('touching stretches that tick differently stay apart', () => {
    assert.deepEqual(joinedSpans([span(20, 22, { can: make })], [span(23, 23)]), [span(20, 22, { can: make }), span(23, 23)]);
  });
});
