import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { beforeEach, describe, test } from 'node:test';

import { Timestamp } from 'firebase-admin/firestore';

import { purgeDeletedChurches } from '../src/church.js';
import { diffDuties, quietUntil, sendTime } from '../src/heldPushes.js';
import { onRosterWritten } from '../src/rosterChange.js';
import { notifyPlanned, sendHeldPushes, sendPlannedPushes } from '../src/rosterNewsQueue.js';
import { sendQueued, webhookSave, type WebhookDeps } from '../src/webhook.js';
import { caller, clearFirestore, db, deps, fakeFetch, fakePush, purgeDeps, seedChurch, setNow, settle, type SentPush } from './support.js';

const HOOK = 'https://n8n.example/roster';
const key = randomBytes(32).toString('base64');
const appUrl = 'https://app.example';

let f: ReturnType<typeof fakeFetch>;
let d: WebhookDeps;
let push: ReturnType<typeof fakePush>;
let pushed: SentPush[];

const triggerDeps = () => ({ ...d, messaging: push.messaging, appUrl });
/** The editing settles: the roster pushes held for it go out. */
const told = () => settle(triggerDeps());

/** 美玉 (mei) and 志豪 (hao) have accounts; 林同工 does not. */
async function church(cid = 'C1', events: { calendar: boolean; roster: boolean } | null = { calendar: false, roster: true }) {
  await seedChurch(cid, { pastor: 'admin', mei: 'staff', hao: 'staff' }, { name: '恩典堂' });
  await db.doc(`churches/${cid}/members/pastor`).update({ name: '王牧師' });
  await db.doc(`churches/${cid}/settings/services`).set({ services: [{ id: 'sunday', name: '主日崇拜' }], ids: ['sunday'] });
  await db.doc('users/mei').set({ fcm: { phone: 'tok-mei', tablet: 'tok-mei-2' } });
  await db.doc('users/hao').set({ fcm: { phone: 'tok-hao' } });
  if (events) await webhookSave(d, caller('pastor'), { churchId: cid, url: HOOK, events });
}

/** 黃鎮台 (old-huang) is one of the 同工 without an account: no member, nobody to tell. */
const UIDS: Record<string, string> = { 美玉: 'mei', 志豪: 'hao', 黃鎮台: 'old-huang' };
const duty = (role: string, people: string[]) => ({
  role,
  people,
  uids: Object.fromEntries(people.filter((p) => UIDS[p]).map((p) => [p, UIDS[p]])),
});

let n = 0;
/** Writes a roster day and runs the trigger on it, as [editedBy]. */
async function write(
  cid: string,
  day: string,
  duties: ReturnType<typeof duty>[],
  opts: { via?: string; editedBy?: string; noService?: boolean; movedTo?: string; movedFrom?: string; service?: string } = {},
) {
  const service = opts.service ?? 'sunday';
  const ref = db.doc(`churches/${cid}/rosters/${day}_${service}`);
  const before = await ref.get();
  await ref.set({
    type: service,
    dateKey: day,
    duties,
    ...(opts.via ? { via: opts.via } : {}),
    ...(opts.noService ? { noService: true } : {}),
    ...(opts.movedTo ? { movedTo: opts.movedTo } : {}),
    ...(opts.movedFrom ? { movedFrom: opts.movedFrom } : {}),
  });
  return onRosterWritten(triggerDeps(), cid, before, await ref.get(), opts.editedBy ?? 'pastor', `ev${++n}`);
}

/** Deletes a roster day and runs the trigger on it. */
async function remove(cid: string, day: string) {
  const ref = db.doc(`churches/${cid}/rosters/${day}_sunday`);
  const before = await ref.get();
  await ref.delete();
  return onRosterWritten(triggerDeps(), cid, before, await ref.get(), 'pastor', `ev${++n}`);
}

/** Writes (or with null deletes) event x1's roster and runs the trigger, as [editedBy]. */
async function writeEvent(
  cid: string,
  data: Record<string, unknown> | null,
  opts: { editedBy?: string | null } = {},
) {
  const ref = db.doc(`churches/${cid}/rosters/ev_x1`);
  const before = await ref.get();
  if (data) {
    await ref.set({ kind: 'event', eventId: 'x1', title: '聖誕晚會', dateKey: '2026-12-24', endDateKey: '2026-12-24', ...data });
  } else {
    await ref.delete();
  }
  const by = opts.editedBy === undefined ? 'pastor' : (opts.editedBy ?? undefined);
  return onRosterWritten(triggerDeps(), cid, before, await ref.get(), by, `ev${++n}`);
}

const queued = async (cid = 'C1') => (await db.collection(`webhookOutbox/${cid}/rosterChanges`).get()).docs.map((x) => x.data());
const bodies = () => f.requests.map((r) => JSON.parse(r.body));

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-10-03T19:00:00+08:00')); // Saturday evening
  f = fakeFetch({ [HOOK]: { status: 200 } });
  d = { ...deps, fetch: f.fetch, secretKey: key };
  push = fakePush();
  pushed = push.sent;
});

describe('reading a roster change', () => {
  test('who was put on and taken off which duty, by account and by name', () => {
    const c = diffDuties(
      [duty('司琴', ['美玉']), duty('招待', ['林同工'])],
      [duty('司琴', ['志豪']), duty('招待', ['美玉', '林同工']), duty('音控', ['林同工'])],
    );
    assert.deepEqual([...c.added], [['hao', ['司琴']], ['mei', ['招待']]]);
    assert.deepEqual([...c.removed], [['mei', ['司琴']]]);
    assert.deepEqual(c.duties, [
      { duty: '司琴', added: ['志豪'], removed: ['美玉'] },
      { duty: '招待', added: ['美玉'], removed: [] },
      { duty: '音控', added: ['林同工'], removed: [] },
    ]);
  });

  test('a uid whose name is no longer listed holds nothing', () => {
    const c = diffDuties([], [{ role: '司琴', people: [], uids: { 美玉: 'mei' } }]);
    assert.equal(c.added.size, 0);
    assert.deepEqual(c.duties, []);
  });

  test('nothing to tell: a past day, a closed church, or nobody moved', async () => {
    await church();
    assert.equal(await write('C1', '2026-09-27', [duty('司琴', ['美玉'])]), null, 'past day');
    await write('C1', '2026-10-04', [duty('司琴', ['美玉'])]);
    assert.equal(await write('C1', '2026-10-04', [duty('司琴', ['美玉'])]), null, 'same people');
    await db.doc('churches/C1').update({ status: 'suspended' });
    assert.equal(await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]), null, 'suspended');
    await db.doc('churches/C1').update({ status: 'active' });
    await told();
    assert.equal(pushed.length, 1);
    assert.equal((await queued()).length, 1);
  });

  test("a deleted service's day tells nothing: changed or deleted, its rosters are out of sight (#121)", async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    await told();
    const before = { pushes: pushed.length, queued: (await queued()).length };
    // Deleted: off the list, its ID kept.
    await db.doc('churches/C1/settings/services').set({ services: [], ids: ['sunday'] });
    assert.equal(await write('C1', '2026-10-11', [duty('司琴', ['志豪'])]), null, 'changed');
    const ref = db.doc('churches/C1/rosters/2026-10-11_sunday');
    const was = await ref.get();
    await ref.delete();
    assert.equal(await onRosterWritten(triggerDeps(), 'C1', was, await ref.get(), 'pastor', 'gone'), null, 'deleted');
    await told();
    assert.equal(pushed.length, before.pushes);
    assert.equal((await queued()).length, before.queued);
  });

  test("a past day is the church's", async () => {
    await church();
    // Saturday 19:00 in Taipei is still Saturday 4:00 in Los Angeles, and
    // already Saturday in Taipei.
    await db.doc('churches/C1').update({ timeZone: 'America/Los_Angeles' });
    assert.notEqual(await write('C1', '2026-10-03', [duty('司琴', ['美玉'])]), null);
    await db.doc('churches/C1').update({ timeZone: 'Pacific/Auckland' });
    assert.equal(await write('C1', '2026-10-03', [duty('司琴', ['志豪'])]), null, 'Sunday already in Auckland');
  });
});

/** The bodies in [uid]'s 通知列表, oldest first. */
const listed = async (uid: string) =>
  (await db.collection(`users/${uid}/notifications`).orderBy('at').get()).docs.map((d) => d.get('body') as string);

describe('push', () => {
  test('adding or moving an explicit same-name guest never notifies the member with that name', async () => {
    await church();
    await db.doc('churches/C1/members/mei').update({ name: '美玉' });
    const guest = { role: '主持', people: ['美玉'], uids: {} };
    const bound = duty('招待', ['志豪']);
    await writeEvent('C1', { duties: [guest, bound] });
    await told();
    assert.deepEqual(pushed.map((p) => p.tokens), [['tok-hao']]);
    pushed.length = 0;
    await writeEvent('C1', { dateKey: '2026-12-23', endDateKey: '2026-12-23', duties: [guest, bound] });
    await told();
    assert.deepEqual(pushed.map((p) => p.tokens), [['tok-hao']], 'moving an event uses persisted holders, not names');
  });
  test('both of a member’s devices hear about it; the editor does not', async () => {
    await church();
    const r = await write('C1', '2026-10-04', [duty('司琴', ['美玉']), duty('招待', ['志豪'])], { editedBy: 'hao' });
    assert.deepEqual(r, { push: 0, webhook: true });
    assert.equal(await told(), 2);
    assert.equal(pushed.length, 1);
    assert.deepEqual(pushed[0].tokens, ['tok-mei', 'tok-mei-2']);
    assert.match(pushed[0].body, /10\/4 主日崇拜：司琴/);
  });

  test('taken off: told they are off it, not who has it now', async () => {
    await church();
    await write('C1', '2026-10-04', [duty('司琴', ['美玉'])]);
    await told();
    await write('C1', '2026-10-04', [duty('司琴', ['志豪'])]);
    await told();
    assert.equal(pushed.at(-1)!.body, '你被移出 10/4 主日崇拜：司琴');
  });

  test('沒有聚會: everyone taken off hears the day has no meeting', async () => {
    await church();
    await write('C1', '2026-10-04', [duty('司琴', ['美玉']), duty('招待', ['志豪'])]);
    await told();
    pushed.length = 0;
    await write('C1', '2026-10-04', [duty('司琴', []), duty('招待', [])], { noService: true });
    await told();
    assert.deepEqual(pushed.map((p) => p.body).sort(), ['10/4 主日崇拜 沒有聚會', '10/4 主日崇拜 沒有聚會']);
  });

  test('改到別天 (#93): everyone on it hears it moved, once, and not as put on the day it moved to', async () => {
    await church();
    const on = [duty('司琴', ['美玉']), duty('招待', ['志豪'])];
    await write('C1', '2026-10-04', on);
    await told();
    pushed.length = 0;
    await write('C1', '2026-10-04', [duty('司琴', []), duty('招待', [])], { noService: true, movedTo: '2026-10-10' });
    await write('C1', '2026-10-10', on, { movedFrom: '2026-10-04' });
    await told();
    assert.deepEqual(pushed.map((p) => p.body), ['10/4 主日崇拜 改到 10/10（週六）', '10/4 主日崇拜 改到 10/10（週六）']);

    // 改回: back on the day it moved from; the day it moved to goes quietly.
    pushed.length = 0;
    await write('C1', '2026-10-04', on);
    await remove('C1', '2026-10-10');
    await told();
    assert.deepEqual(pushed.map((p) => p.body).sort(), ['你被排進 10/4 主日崇拜：司琴', '你被排進 10/4 主日崇拜：招待']);
  });

  test('改到別天 then 改回 before anyone heard: nothing to tell', async () => {
    await church();
    const on = [duty('司琴', ['美玉'])];
    await write('C1', '2026-10-04', on);
    await told();
    pushed.length = 0;
    await write('C1', '2026-10-04', [duty('司琴', [])], { noService: true, movedTo: '2026-10-10' });
    await write('C1', '2026-10-10', on, { movedFrom: '2026-10-04' });
    await write('C1', '2026-10-04', on);
    await remove('C1', '2026-10-10');
    await told();
    assert.deepEqual(pushed, []);
  });

  test("each in the language their app shows; the church's names as typed", async () => {
    await church();
    await db.doc('users/hao').update({ appLocale: 'en' });
    await write('C1', '2026-10-04', [duty('司琴', ['美玉', '志豪'])]);
    await told();
    // Sent in turn by uid.
    assert.deepEqual(pushed.map((p) => [p.tokens, p.body]), [
      [['tok-hao'], 'You’re on Oct 4 主日崇拜: 司琴'],
      [['tok-mei', 'tok-mei-2'], '你被排進 10/4 主日崇拜：司琴'],
    ]);
    pushed.length = 0;
    await write('C1', '2026-10-04', [duty('司琴', [])]);
    await told();
    assert.deepEqual(pushed.map((p) => p.body), ['You’re no longer on Oct 4 主日崇拜: 司琴', '你被移出 10/4 主日崇拜：司琴']);
  });

  test('muted members get no push, only the line in their 通知列表 (#89)', async () => {
    await church();
    await db.doc('churches/C1/members/mei').update({ 'notificationPrefs.muted': ['rosterChange'] });
    await write('C1', '2026-10-04', [duty('司琴', ['美玉'])]);
    await told();
    assert.equal(pushed.length, 0);
    assert.deepEqual(await listed('mei'), ['你被排進 10/4 主日崇拜：司琴']);
  });
});

describe('waiting for the editing to settle', () => {
  const at = (iso: string) => setNow(new Date(iso));
  // The people's: those for who oversees the day are rosterOversight.test.ts's.
  const held = async () => (await db.collection('heldPushes').get()).docs.map((x) => x.data()).filter((x) => x.role !== 'overseer');
  const send = () => sendHeldPushes(triggerDeps());

  test('15 minutes after the last change, an hour after the first at most; to 7:00 when that is at night', () => {
    const when = (first: string, last: string) =>
      sendTime('Asia/Taipei', new Date(first), new Date(last)).toISOString();
    assert.equal(when('2026-10-03T19:00:00+08:00', '2026-10-03T19:00:00+08:00'), '2026-10-03T11:15:00.000Z');
    assert.equal(when('2026-10-03T19:00:00+08:00', '2026-10-03T19:30:00+08:00'), '2026-10-03T11:45:00.000Z');
    assert.equal(when('2026-10-03T19:00:00+08:00', '2026-10-03T19:50:00+08:00'), '2026-10-03T12:00:00.000Z');
    assert.equal(when('2026-10-03T21:50:00+08:00', '2026-10-03T21:50:00+08:00'), '2026-10-03T23:00:00.000Z', '22:05 is at night');
    // The hour from 21:30 runs into the night: it starts again at 7:00.
    assert.equal(when('2026-10-03T21:30:00+08:00', '2026-10-04T07:05:00+08:00'), '2026-10-03T23:20:00.000Z');
    // Held overnight, edited on at 7:00: told once that settles.
    assert.equal(when('2026-10-03T23:00:00+08:00', '2026-10-04T07:00:00+08:00'), '2026-10-03T23:15:00.000Z');
  });

  test('picking one person after another: nothing at once, one push once nothing changed for 15 minutes', async () => {
    await church();
    const r = await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', [])]);
    assert.deepEqual(r, { push: 0, webhook: true });
    at('2026-10-03T19:05:00+08:00');
    await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['美玉'])]);
    at('2026-10-03T19:12:00+08:00');
    await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['美玉']), duty('音控', ['美玉'])]);
    at('2026-10-03T19:20:00+08:00');
    await send();
    assert.equal(pushed.length, 0, '8 minutes since the last');
    assert.deepEqual(await listed('mei'), [], 'nor in the 通知列表 yet');
    at('2026-10-03T19:27:00+08:00');
    await send();
    assert.deepEqual(pushed.map((p) => p.body), ['你被排進 10/11 主日崇拜：司琴、招待、音控']);
    assert.deepEqual(await listed('mei'), ['你被排進 10/11 主日崇拜：司琴、招待、音控'], 'the same in the 通知列表');
    assert.deepEqual(await held(), []);
  });

  test('editing on and on: told an hour after the first change, and what comes after waits again', async () => {
    await church();
    for (let m = 0; m <= 50; m += 10) {
      at(`2026-10-03T19:${String(m).padStart(2, '0')}:00+08:00`);
      await write('C1', '2026-10-11', [duty('司琴', m % 20 ? ['美玉'] : ['美玉', '志豪'])]);
    }
    at('2026-10-03T19:59:00+08:00');
    await send();
    assert.equal(pushed.length, 0);
    at('2026-10-03T20:00:00+08:00');
    await send();
    // 志豪 last taken off at 19:50: on and off again is no news.
    assert.deepEqual(pushed.map((p) => `${p.tokens[0]} ${p.body}`), ['tok-mei 你被排進 10/11 主日崇拜：司琴']);
    at('2026-10-03T20:02:00+08:00');
    await write('C1', '2026-10-11', [duty('司琴', ['美玉', '志豪'])]);
    await told();
    assert.deepEqual(pushed.map((p) => `${p.tokens[0]} ${p.body}`).slice(1), ['tok-hao 你被排進 10/11 主日崇拜：司琴']);
  });

  test('put on and back off before it went: no push, nothing in the 通知列表', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    at('2026-10-03T19:03:00+08:00');
    await write('C1', '2026-10-11', [duty('司琴', [])]);
    await told();
    assert.equal(pushed.length, 0);
    assert.deepEqual(await listed('mei'), []);
    assert.deepEqual(await held(), []);
  });

  test('a change to anyone on the day keeps the day\'s pushes waiting, each with only their own news', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    at('2026-10-03T19:14:00+08:00');
    await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['林同工'])]);
    at('2026-10-03T19:15:00+08:00');
    await send();
    assert.equal(pushed.length, 0, 'still being edited');
    at('2026-10-03T19:29:00+08:00');
    await send();
    assert.deepEqual(pushed.map((p) => `${p.tokens[0]} ${p.body}`), ['tok-mei 你被排進 10/11 主日崇拜：司琴']);
  });

  test('triggers read out of order: told from the first version all the same', async () => {
    await church();
    const ref = db.doc('churches/C1/rosters/2026-10-11_sunday');
    const none = await ref.get();
    await ref.set({ type: 'sunday', dateKey: '2026-10-11', duties: [duty('司琴', ['美玉'])] });
    const a = await ref.get();
    await ref.set({ type: 'sunday', dateKey: '2026-10-11', duties: [duty('司琴', ['美玉']), duty('招待', ['美玉'])] });
    const b = await ref.get();
    await onRosterWritten(triggerDeps(), 'C1', a, b, 'pastor', 'b');
    await onRosterWritten(triggerDeps(), 'C1', none, a, 'pastor', 'a');
    await told();
    assert.deepEqual(pushed.map((p) => p.body), ['你被排進 10/11 主日崇拜：司琴、招待']);
  });

  test('a day cleared and set again meanwhile is not read as new', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    await told();
    pushed.length = 0;
    await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['志豪'])]);
    const ref = db.doc('churches/C1/rosters/2026-10-11_sunday');
    const before = await ref.get();
    await ref.delete();
    await onRosterWritten(triggerDeps(), 'C1', before, await ref.get(), 'pastor', 'del');
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    await told();
    assert.deepEqual(pushed.map((p) => p.body), [], '美玉 has what she had; 志豪 on and off again');
  });

  test('edited before 22:00 and again at 7:00: told once the morning\'s editing settles', async () => {
    await church();
    at('2026-10-03T21:30:00+08:00');
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    at('2026-10-04T07:05:00+08:00');
    await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['美玉'])]);
    at('2026-10-04T07:10:00+08:00');
    await send();
    assert.equal(pushed.length, 0);
    await told();
    assert.deepEqual(pushed.map((p) => p.body), ['你被排進 10/11 主日崇拜：司琴、招待']);
  });

  test('沒有聚會 is said only to those the marking took off', async () => {
    await church();
    await write('C1', '2026-10-04', [duty('司琴', ['美玉']), duty('招待', ['志豪'])]);
    await told();
    pushed.length = 0;
    await write('C1', '2026-10-04', [duty('司琴', ['美玉']), duty('招待', [])]);
    await write('C1', '2026-10-04', [duty('司琴', []), duty('招待', [])], { noService: true });
    await told();
    assert.deepEqual(pushed.map((p) => `${p.tokens[0]} ${p.body}`), ['tok-hao 你被移出 10/4 主日崇拜：招待', 'tok-mei 10/4 主日崇拜 沒有聚會']);
  });

  test('another day is another line of the same push, and one entry in the 通知列表 (#116f)', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    await write('C1', '2026-10-18', [duty('司琴', ['美玉'])]);
    await told();
    assert.deepEqual(pushed.map((p) => p.body), ['你的服事有異動\n10/11 主日崇拜 排進司琴\n10/18 主日崇拜 排進司琴']);
    assert.equal(pushed[0].link, '/c/C1?to=%2Frosters%2Fsunday%2F2026-10-11', 'two days put on: the first of them');
    assert.deepEqual(await listed('mei'), ['你的服事有異動\n10/11 主日崇拜 排進司琴\n10/18 主日崇拜 排進司琴']);
  });

  test('put on and taken off, on one day or two: one push, a line a day', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('招待', ['美玉'])]);
    await write('C1', '2026-10-18', [duty('音控', ['美玉'])]);
    await told();
    pushed.length = 0;
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    await write('C1', '2026-10-18', [duty('音控', [])]);
    await told();
    assert.deepEqual(pushed.map((p) => p.body), ['你的服事有異動\n10/11 主日崇拜 排進司琴；移出招待\n10/18 主日崇拜 移出音控']);
  });

  test('one day alone reads as before, and its link opens that day', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    await told();
    assert.deepEqual(pushed.map((p) => p.body), ['你被排進 10/11 主日崇拜：司琴']);
    assert.equal(pushed[0].link, '/c/C1?to=%2Frosters%2Fsunday%2F2026-10-11');
  });

  test('swapped from one day to another: it opens the day put on, though the one taken off comes first', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    await told();
    pushed.length = 0;
    await write('C1', '2026-10-11', [duty('司琴', [])]);
    await write('C1', '2026-10-18', [duty('司琴', ['美玉'])]);
    await told();
    assert.deepEqual(pushed.map((p) => p.link), ['/c/C1?to=%2Frosters%2Fsunday%2F2026-10-18']);
  });

  test('taken off two days and put on none: it opens the first of them, however they were edited', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    await write('C1', '2026-10-18', [duty('司琴', ['美玉'])]);
    await told();
    pushed.length = 0;
    await write('C1', '2026-10-18', [duty('司琴', [])]);
    await write('C1', '2026-10-11', [duty('司琴', [])]);
    await told();
    assert.deepEqual(pushed.map((p) => p.link), ['/c/C1?to=%2Frosters%2Fsunday%2F2026-10-11']);
  });

  test('days of two services: it opens the day put on in its own service', async () => {
    await church();
    await db.doc('churches/C1/settings/services').set({
      services: [{ id: 'sunday', name: '主日崇拜' }, { id: 'youth', name: '青年崇拜' }],
      ids: ['sunday', 'youth'],
    });
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    await told();
    pushed.length = 0;
    await write('C1', '2026-10-11', [duty('司琴', [])]);
    await write('C1', '2026-10-18', [duty('招待', ['美玉'])], { service: 'youth' });
    await told();
    assert.deepEqual(pushed.map((p) => p.link), ['/c/C1?to=%2Frosters%2Fyouth%2F2026-10-18']);
  });

  test('another day still being edited keeps all of a person\'s days waiting, and they go together', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    at('2026-10-03T19:10:00+08:00');
    await write('C1', '2026-10-18', [duty('司琴', ['美玉'])]);
    at('2026-10-03T19:16:00+08:00');
    await send();
    assert.equal(pushed.length, 0, 'the first day settled, the second did not');
    at('2026-10-03T19:26:00+08:00');
    await send();
    assert.deepEqual(pushed.map((p) => p.body), ['你的服事有異動\n10/11 主日崇拜 排進司琴\n10/18 主日崇拜 排進司琴']);
    assert.deepEqual(await held(), []);
  });

  test('the hour is counted from the earliest day of the batch, not the one still being edited', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    for (const m of [30, 40, 50]) {
      at(`2026-10-03T19:${m}:00+08:00`);
      await write('C1', '2026-10-18', [duty('司琴', ['美玉']), duty('招待', m % 20 ? ['志豪'] : [])]);
    }
    at('2026-10-03T19:59:00+08:00');
    await send();
    assert.equal(pushed.length, 0);
    at('2026-10-03T20:00:00+08:00');
    await send();
    assert.deepEqual(pushed.filter((p) => p.tokens[0] === 'tok-mei').map((p) => p.body), ['你的服事有異動\n10/11 主日崇拜 排進司琴\n10/18 主日崇拜 排進司琴']);
  });

  test('each person has their own batch: another one still editing does not keep theirs waiting', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    at('2026-10-03T19:10:00+08:00');
    await write('C1', '2026-10-18', [duty('司琴', ['志豪'])]);
    at('2026-10-03T19:16:00+08:00');
    await send();
    assert.deepEqual(pushed.map((p) => `${p.tokens[0]} ${p.body}`), ['tok-mei 你被排進 10/11 主日崇拜：司琴']);
  });

  test('days each edited by someone else alone are still one push for who is told (#116f review)', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])], { editedBy: 'hao' });
    await write('C1', '2026-10-18', [duty('司琴', ['美玉'])], { editedBy: 'pastor' });
    await told();
    assert.deepEqual(pushed.map((p) => `${p.tokens[0]} ${p.body}`), ['tok-mei 你的服事有異動\n10/11 主日崇拜 排進司琴\n10/18 主日崇拜 排進司琴']);
    assert.deepEqual(await listed('mei'), ['你的服事有異動\n10/11 主日崇拜 排進司琴\n10/18 主日崇拜 排進司琴']);
  });

  test('one day edited by the person alone is left out; the other days still go in one push', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])], { editedBy: 'mei' });
    await write('C1', '2026-10-18', [duty('司琴', ['美玉'])], { editedBy: 'hao' });
    await write('C1', '2026-10-25', [duty('司琴', ['美玉'])], { editedBy: 'pastor' });
    await told();
    assert.deepEqual(pushed.map((p) => p.body), ['你的服事有異動\n10/18 主日崇拜 排進司琴\n10/25 主日崇拜 排進司琴']);
  });

  test('a day that came to nothing is not a line: the others still go', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    await write('C1', '2026-10-18', [duty('司琴', ['美玉'])]);
    await write('C1', '2026-10-18', [duty('司琴', [])]);
    await told();
    assert.deepEqual(pushed.map((p) => p.body), ['你被排進 10/11 主日崇拜：司琴']);
  });
});

describe('quiet hours', () => {
  const at = (iso: string) => setNow(new Date(iso));
  // The people's: those for who oversees the day are rosterOversight.test.ts's.
  const held = async () => (await db.collection('heldPushes').get()).docs.map((x) => x.data()).filter((x) => x.role !== 'overseer');

  test('from 22:00 to 7:00 on the church\'s clock, until 7:00', () => {
    const until = (iso: string, zone = 'Asia/Taipei') => quietUntil(zone, new Date(iso))?.toISOString() ?? null;
    assert.equal(until('2026-10-03T21:59:00+08:00'), null);
    assert.equal(until('2026-10-03T22:00:00+08:00'), '2026-10-03T23:00:00.000Z');
    assert.equal(until('2026-10-04T06:59:00+08:00'), '2026-10-03T23:00:00.000Z');
    assert.equal(until('2026-10-04T07:00:00+08:00'), null);
    // Los Angeles's clocks go back on 1 November 2026: 7:00 there is UTC−8.
    assert.equal(until('2026-10-31T23:00:00-07:00', 'America/Los_Angeles'), '2026-11-01T15:00:00.000Z');
  });

  test('a change at night is told at 7:00, not before; the webhook does not wait', async () => {
    await church();
    at('2026-10-03T23:30:00+08:00');
    const r = await write('C1', '2026-10-04', [duty('司琴', ['美玉'])]);
    assert.deepEqual(r, { push: 0, webhook: true });
    assert.equal(pushed.length, 0);
    assert.deepEqual(await listed('mei'), [], 'nor in the 通知列表');
    assert.equal((await queued()).length, 1);
    at('2026-10-04T06:00:00+08:00');
    await sendHeldPushes(triggerDeps());
    assert.equal(pushed.length, 0, 'not yet');
    at('2026-10-04T07:00:00+08:00');
    await sendHeldPushes(triggerDeps());
    assert.deepEqual(pushed.map((p) => [p.tokens, p.body, p.link]), [
      [['tok-mei', 'tok-mei-2'], '你被排進 10/4 主日崇拜：司琴', '/c/C1?to=%2Frosters%2Fsunday%2F2026-10-04'],
    ]);
    assert.deepEqual(await held(), []);
    assert.deepEqual(await listed('mei'), ['你被排進 10/4 主日崇拜：司琴'], 'in the 通知列表 as pushed');
    await sendHeldPushes(triggerDeps());
    assert.equal(pushed.length, 1, 'once');
  });

  test('the hour of a batch that began at night is counted from 7:00, so it ends at 8:00 (#116f review)', async () => {
    await church();
    at('2026-10-03T23:00:00+08:00');
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    for (const m of ['00:20', '10', '20', '30', '40', '50']) {
      at(`2026-10-04T07:${m.length === 2 ? m + ':00' : m}+08:00`);
      await write('C1', '2026-10-18', [duty('司琴', ['美玉']), duty('招待', m === '20' || m === '40' ? ['志豪'] : [])]);
    }
    at('2026-10-04T07:59:00+08:00');
    await sendHeldPushes(triggerDeps());
    assert.equal(pushed.length, 0, 'the second day is still being edited, and the hour is not over');
    at('2026-10-04T08:00:00+08:00');
    await sendHeldPushes(triggerDeps());
    assert.deepEqual(pushed.filter((p) => p.tokens[0] === 'tok-mei').map((p) => p.body), ['你的服事有異動\n10/11 主日崇拜 排進司琴\n10/18 主日崇拜 排進司琴']);
  });

  test('what changed over the night, all told: on and off again is no news, a swap is', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', [])]);
    await told();
    pushed.length = 0;
    at('2026-10-03T23:00:00+08:00');
    await write('C1', '2026-10-11', [duty('司琴', ['志豪']), duty('招待', [])]);
    await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['志豪'])]);
    await write('C1', '2026-10-11', [duty('司琴', []), duty('招待', ['美玉', '志豪'])]);
    at('2026-10-04T07:00:00+08:00');
    await sendHeldPushes(triggerDeps());
    // 志豪: 司琴, then 招待 instead; 美玉: off 司琴, back on, then 招待 instead: put on and taken off in one push (#116f).
    assert.deepEqual(pushed.map((p) => `${p.tokens[0]} ${p.body}`).sort(), [
      'tok-hao 你被排進 10/11 主日崇拜：招待',
      'tok-mei 你的服事有異動\n10/11 主日崇拜 排進招待；移出司琴',
    ]);
  });

  test('their own edits and an import overnight are not news at 7:00', async () => {
    await church();
    at('2026-10-03T23:00:00+08:00');
    await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', [])]);
    await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['美玉'])], { editedBy: 'mei' });
    await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['美玉']), duty('音控', ['美玉'])], { via: 'import' });
    at('2026-10-04T07:00:00+08:00');
    await sendHeldPushes(triggerDeps());
    assert.deepEqual(pushed.map((p) => p.body), ['你被排進 10/11 主日崇拜：司琴']);
  });

  test('a change just after 7:00, before the held push went: one push with both, once it settles', async () => {
    await church();
    at('2026-10-03T23:00:00+08:00');
    await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', [])]);
    at('2026-10-04T07:00:20+08:00');
    await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['美玉'])]);
    await sendHeldPushes(triggerDeps());
    assert.equal(pushed.length, 0, 'still being edited');
    await told();
    assert.deepEqual(pushed.map((p) => p.body), ['你被排進 10/11 主日崇拜：司琴、招待']);
    await told();
    assert.equal(pushed.length, 1, 'nothing held is left to tell again');
  });

  test('a day that passed overnight, or a church closed overnight, tells nothing', async () => {
    await church();
    at('2026-10-03T23:00:00+08:00');
    await write('C1', '2026-10-03', [duty('司琴', ['美玉'])]);
    await write('C1', '2026-10-04', [duty('司琴', ['美玉'])]);
    assert.equal((await held()).length, 2);
    await db.doc('churches/C1').update({ status: 'suspended' });
    at('2026-10-04T07:00:00+08:00');
    await sendHeldPushes(triggerDeps());
    assert.equal(pushed.length, 0);
    assert.deepEqual(await held(), []);
  });
});

describe('安排服事 (#90)', () => {
  const plan = (day: string, duties: ReturnType<typeof duty>[], editedBy = 'pastor') =>
    write('C1', day, duties, { via: 'plan', editedBy });
  const notify = (uid = 'pastor', serviceId = 'sunday') =>
    notifyPlanned(triggerDeps(), caller(uid), { churchId: 'C1', serviceId });
  const planned = async () => (await db.collection('plannedPushes').get()).docs.map((x) => x.data()).filter((x) => x.role !== 'overseer');

  test('a change made there tells nobody yet; the webhook still hears of it', async () => {
    await church();
    const r = await plan('2026-10-11', [duty('司琴', ['美玉'])]);
    assert.deepEqual(r, { push: 0, webhook: true });
    assert.equal(pushed.length, 0);
    assert.equal((await queued()).length, 1);
    assert.deepEqual(await listed('mei'), []);
  });

  test('通知同工: one push each, for all their days, only what changed in the end', async () => {
    await church();
    await plan('2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['志豪'])]);
    await plan('2026-10-18', [duty('司琴', ['美玉']), duty('招待', ['美玉'])]);
    await plan('2026-10-25', [duty('司琴', ['志豪']), duty('招待', [])]);
    // On and off again: no news.
    await plan('2026-10-25', [duty('司琴', []), duty('招待', [])]);
    assert.deepEqual(await notify(), { people: 2, later: false });
    assert.deepEqual(pushed.map((p) => [p.tokens[0], p.title, p.body, p.link]).sort(), [
      ['tok-hao', '恩典堂', '主日崇拜的服事排好了\n排進 10/11 招待', '/c/C1?to=%2Frosters%2Fsunday%2F2026-10-11'],
      ['tok-mei', '恩典堂', '主日崇拜的服事排好了\n排進 10/11 司琴\n排進 10/18 司琴、招待', '/c/C1?to=%2Frosters%2Fsunday%2F2026-10-11'],
    ]);
    assert.deepEqual(await planned(), []);
    assert.deepEqual(await notify(), { people: 0, later: false }, 'nothing left to tell');
  });

  test('通知 for two services at once: one push each, the lines naming their service; alone in one, as for one', async () => {
    await church();
    await db.doc('churches/C1/settings/services').set({
      services: [{ id: 'sunday', name: '主日崇拜' }, { id: 'youth', name: '青年崇拜' }],
      ids: ['sunday', 'youth'],
    });
    await plan('2026-10-11', [duty('司琴', ['美玉'])]);
    await write('C1', '2026-10-11', [duty('招待', ['美玉', '志豪'])], { via: 'plan', editedBy: 'pastor', service: 'youth' });
    await write('C1', '2026-10-18', [duty('招待', ['美玉'])], { via: 'plan', editedBy: 'pastor', service: 'youth' });
    assert.deepEqual(await notifyPlanned(triggerDeps(), caller('pastor'), { churchId: 'C1', serviceIds: ['sunday', 'youth'] }), { people: 2, later: false });
    const to = (tok: string) => pushed.filter((p) => p.tokens.includes(tok)).map((p) => [p.body, p.link]);
    assert.deepEqual(to('tok-mei'), [
      ['主日崇拜 / 青年崇拜的服事排好了\n排進 主日崇拜 10/11 司琴\n排進 青年崇拜 10/11 招待\n排進 青年崇拜 10/18 招待', '/c/C1?to=%2Frosters%2Fsunday%2F2026-10-11'],
    ]);
    assert.deepEqual(to('tok-hao'), [['青年崇拜的服事排好了\n排進 10/11 招待', '/c/C1?to=%2Frosters%2Fyouth%2F2026-10-11']]);
    assert.deepEqual(await listed('mei'), ['主日崇拜 / 青年崇拜的服事排好了\n排進 主日崇拜 10/11 司琴\n排進 青年崇拜 10/11 招待\n排進 青年崇拜 10/18 招待']);
    assert.deepEqual(await planned(), []);
  });

  test('通知 for two services on one day: the link is the same whichever was read first, the lines by service', async () => {
    await church();
    await db.doc('churches/C1/settings/services').set({
      services: [{ id: 'sunday', name: '主日崇拜' }, { id: 'youth', name: '青年崇拜' }],
      ids: ['sunday', 'youth'],
    });
    await write('C1', '2026-10-11', [duty('招待', ['美玉'])], { via: 'plan', editedBy: 'pastor', service: 'youth' });
    await plan('2026-10-11', [duty('司琴', ['美玉'])]);
    await notifyPlanned(triggerDeps(), caller('pastor'), { churchId: 'C1', serviceIds: ['youth', 'sunday'] });
    assert.deepEqual(pushed.filter((p) => p.tokens.includes('tok-mei')).map((p) => [p.body, p.link]), [
      ['主日崇拜 / 青年崇拜的服事排好了\n排進 主日崇拜 10/11 司琴\n排進 青年崇拜 10/11 招待', '/c/C1?to=%2Frosters%2Fsunday%2F2026-10-11'],
    ]);
  });

  test('通知 for two services: one with a 家人 on both hears once, in the family’s words, nothing missing', async () => {
    await church();
    await db.doc('churches/C1/settings/services').set({
      services: [{ id: 'sunday', name: '主日崇拜' }, { id: 'youth', name: '青年崇拜' }],
      ids: ['sunday', 'youth'],
    });
    await db.doc('churches/C1/pendingMembers/kid').set({ name: '小恩' });
    await db.doc('churches/C1/households/h1').set({ people: ['hao', 'kid'], noAccount: ['kid'], invited: [], names: { hao: '志豪', kid: '小恩' } });
    const kid = (role: string) => ({ role, people: ['小恩'], uids: { 小恩: 'kid' } });
    await write('C1', '2026-10-11', [kid('司琴')], { via: 'plan', editedBy: 'pastor' });
    await write('C1', '2026-10-11', [kid('招待')], { via: 'plan', editedBy: 'pastor', service: 'youth' });
    await notifyPlanned(triggerDeps(), caller('pastor'), { churchId: 'C1', serviceIds: ['sunday', 'youth'] });
    assert.deepEqual(pushed.filter((p) => p.tokens.includes('tok-hao')).map((p) => p.body), [
      '「小恩」的主日崇拜 / 青年崇拜服事排好了\n排進 主日崇拜 10/11 司琴\n排進 青年崇拜 10/11 招待',
    ]);
  });

  test('通知 for several services is refused unless the caller arranges every one of them', async () => {
    await church();
    await db.doc('churches/C1/settings/services').set({
      services: [{ id: 'sunday', name: '主日崇拜' }, { id: 'youth', name: '青年崇拜' }],
      ids: ['sunday', 'youth'],
    });
    await db.doc('churches/C1/members/hao').update({ leadTypes: ['youth'] });
    await plan('2026-10-11', [duty('司琴', ['美玉'])]);
    await assert.rejects(
      notifyPlanned(triggerDeps(), caller('hao'), { churchId: 'C1', serviceIds: ['youth', 'sunday'] }),
      /permission/i,
    );
    for (const data of [{ serviceIds: [] }, { serviceIds: 'sunday' }, { serviceIds: [7] }, { serviceIds: ['sunday'], serviceId: 'sunday' }]) {
      await assert.rejects(notifyPlanned(triggerDeps(), caller('pastor'), { churchId: 'C1', ...data }), { code: 'invalid-argument' });
    }
  });

  test('完成 saves the days and tells at once: told once the backend has read them, not before', async () => {
    await church();
    // Saved, its trigger not run yet.
    const ref = db.doc('churches/C1/rosters/2026-10-11_sunday');
    const before = await ref.get();
    await ref.set({ type: 'sunday', dateKey: '2026-10-11', duties: [duty('司琴', ['美玉'])], via: 'plan', updatedAt: Timestamp.now() });
    const told = notifyPlanned(triggerDeps(), caller('pastor'), { churchId: 'C1', serviceId: 'sunday', rosterIds: ['2026-10-11_sunday'] });
    await new Promise((r) => setTimeout(r, 300));
    await onRosterWritten(triggerDeps(), 'C1', before, await ref.get(), 'pastor', 'late');
    assert.deepEqual(await told, { people: 1, later: false });
    assert.match(pushed.at(-1)!.body, /排進 10\/11 司琴/);
  });

  test('a day read out of order still counts as read as of its last write', async () => {
    await church();
    const ref = db.doc('churches/C1/rosters/2026-10-11_sunday');
    const none = await ref.get();
    await ref.set({ type: 'sunday', dateKey: '2026-10-11', duties: [duty('司琴', ['美玉'])], via: 'plan', updatedAt: Timestamp.fromMillis(1000) });
    const first = await ref.get();
    await ref.set({ type: 'sunday', dateKey: '2026-10-11', duties: [duty('司琴', ['志豪'])], via: 'plan', updatedAt: Timestamp.fromMillis(2000) });
    const second = await ref.get();
    await onRosterWritten(triggerDeps(), 'C1', first, second, 'pastor', 'b');
    await onRosterWritten(triggerDeps(), 'C1', none, first, 'pastor', 'a');
    const started = Date.now();
    await notifyPlanned(triggerDeps(), caller('pastor'), { churchId: 'C1', serviceId: 'sunday', rosterIds: ['2026-10-11_sunday'] });
    assert.ok(Date.now() - started < 5000, 'not waiting on a write already read');
  });

  test('one without an account is not counted among those told', async () => {
    await church();
    await plan('2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['黃鎮台'])]);
    assert.deepEqual(await notify(), { people: 1, later: false });
  });

  test('通知: several days open the earliest they were newly put on, else the earliest taken off (#338c)', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['志豪'])]);
    await write('C1', '2026-10-18', [duty('招待', ['志豪'])]);
    await told();
    pushed.length = 0;
    await plan('2026-10-11', [duty('司琴', []), duty('招待', [])]);
    await plan('2026-10-18', [duty('招待', []), duty('司琴', ['美玉'])]);
    await notify();
    const links = Object.fromEntries(pushed.map((p) => [p.tokens[0], p.link]));
    // 美玉: off 10/11, on 10/18. 志豪: off both.
    assert.equal(links['tok-mei'], '/c/C1?to=%2Frosters%2Fsunday%2F2026-10-18');
    assert.equal(links['tok-hao'], '/c/C1?to=%2Frosters%2Fsunday%2F2026-10-11');
  });

  test('taken off a day arranged before: told so; their own edits are not news', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    await told();
    pushed.length = 0;
    await plan('2026-10-11', [duty('司琴', ['志豪'])]);
    await plan('2026-10-18', [duty('司琴', ['志豪'])], 'hao');
    await db.doc('users/hao').update({ appLocale: 'en' });
    await notify();
    assert.deepEqual(pushed.map((p) => p.body).sort(), [
      '主日崇拜: your serving is arranged\nOn Oct 11: 司琴',
      '主日崇拜的服事排好了\n移出 10/11 司琴',
    ]);
  });

  test('a change told the usual way meanwhile is not told again', async () => {
    await church();
    await plan('2026-10-11', [duty('司琴', ['美玉']), duty('招待', [])]);
    await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['美玉'])]);
    await told();
    assert.deepEqual(pushed.map((p) => p.body), ['你被排進 10/11 主日崇拜：招待']);
    await notify();
    assert.deepEqual(pushed.slice(1).map((p) => p.body), ['主日崇拜的服事排好了\n排進 10/11 司琴']);
  });

  test('pressed in quiet hours: told at 7:00', async () => {
    await church();
    await plan('2026-10-11', [duty('司琴', ['美玉'])]);
    setNow(new Date('2026-10-03T23:00:00+08:00'));
    assert.deepEqual(await notify(), { people: 1, later: true });
    await sendPlannedPushes(triggerDeps());
    assert.equal(pushed.length, 0);
    setNow(new Date('2026-10-04T07:00:00+08:00'));
    assert.equal(await sendPlannedPushes(triggerDeps()), 1);
    assert.deepEqual(pushed.map((p) => p.body), ['主日崇拜的服事排好了\n排進 10/11 司琴']);
    assert.deepEqual(await planned(), []);
  });

  test('two services pressed in quiet hours: one push each at 7:00', async () => {
    await church();
    await db.doc('churches/C1/settings/services').set({
      services: [{ id: 'sunday', name: '主日崇拜' }, { id: 'youth', name: '青年崇拜' }],
      ids: ['sunday', 'youth'],
    });
    await plan('2026-10-11', [duty('司琴', ['美玉'])]);
    await write('C1', '2026-10-11', [duty('招待', ['美玉'])], { via: 'plan', editedBy: 'pastor', service: 'youth' });
    setNow(new Date('2026-10-03T23:00:00+08:00'));
    assert.deepEqual(await notifyPlanned(triggerDeps(), caller('pastor'), { churchId: 'C1', serviceIds: ['sunday', 'youth'] }), { people: 1, later: true });
    setNow(new Date('2026-10-04T07:00:00+08:00'));
    assert.equal(await sendPlannedPushes(triggerDeps()), 1);
    assert.deepEqual(pushed.filter((p) => p.tokens.includes('tok-mei')).map((p) => p.body), [
      '主日崇拜 / 青年崇拜的服事排好了\n排進 主日崇拜 10/11 司琴\n排進 青年崇拜 10/11 招待',
    ]);
    assert.deepEqual(await planned(), []);
  });

  test('put on and taken off again: nothing waits, so the button greys again', async () => {
    await church();
    await plan('2026-10-11', [duty('司琴', ['美玉'])]);
    await plan('2026-10-11', [duty('司琴', [])]);
    assert.deepEqual(await planned(), []);
    // Told the usual way meanwhile: nothing left either.
    await plan('2026-10-18', [duty('司琴', ['美玉'])]);
    await write('C1', '2026-10-18', [duty('司琴', [])]);
    assert.deepEqual(await planned(), []);
  });

  test('days past everywhere are cleared every hour, unpressed', async () => {
    await church();
    await plan('2026-10-04', [duty('司琴', ['美玉'])]);
    await plan('2026-10-11', [duty('司琴', ['美玉'])]);
    setNow(new Date('2026-10-06T09:00:00+08:00'));
    await sendPlannedPushes(triggerDeps());
    assert.deepEqual((await planned()).map((p) => p.dateKey), ['2026-10-11']);
    assert.equal(pushed.length, 0);
  });

  test('a day that has passed tells nothing', async () => {
    await church();
    await plan('2026-10-04', [duty('司琴', ['美玉'])]);
    setNow(new Date('2026-10-05T09:00:00+08:00'));
    assert.deepEqual(await notify(), { people: 0, later: false });
    assert.equal(pushed.length, 0);
    assert.deepEqual(await planned(), []);
  });

  test('an import meanwhile is taken as given, not told', async () => {
    await church();
    await plan('2026-10-11', [duty('司琴', ['美玉']), duty('招待', [])]);
    await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['美玉'])], { via: 'import' });
    await notify();
    assert.deepEqual(pushed.map((p) => p.body), ['主日崇拜的服事排好了\n排進 10/11 司琴']);
  });

  test('arranged at night, then pressed by day: told at once, not held as well', async () => {
    await church();
    setNow(new Date('2026-10-03T23:00:00+08:00'));
    await plan('2026-10-11', [duty('司琴', ['美玉'])]);
    assert.equal((await db.collection('heldPushes').get()).size, 0);
    setNow(new Date('2026-10-04T08:00:00+08:00'));
    await notify();
    await sendHeldPushes(triggerDeps());
    assert.deepEqual(pushed.map((p) => p.body), ['主日崇拜的服事排好了\n排進 10/11 司琴']);
  });

  test('a push held over the night tells only what came before; 通知同工 the rest', async () => {
    await church();
    setNow(new Date('2026-10-03T23:00:00+08:00'));
    await write('C1', '2026-10-11', [duty('司琴', ['美玉']), duty('招待', [])]);
    await plan('2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['美玉'])]);
    setNow(new Date('2026-10-04T07:00:00+08:00'));
    await sendHeldPushes(triggerDeps());
    await notify();
    assert.deepEqual(pushed.map((p) => p.body), ['你被排進 10/11 主日崇拜：司琴', '主日崇拜的服事排好了\n排進 10/11 招待']);
  });

  test('a day deleted there tells who was on it; in the 通知列表 as pushed, muted or not', async () => {
    await church();
    await write('C1', '2026-10-11', [duty('司琴', ['美玉'])]);
    await told();
    pushed.length = 0;
    await db.doc('churches/C1/members/mei').update({ 'notificationPrefs.muted': ['rosterChange'] });
    const ref = db.doc('churches/C1/rosters/2026-10-11_sunday');
    const before = await ref.get();
    await ref.delete();
    await onRosterWritten(triggerDeps(), 'C1', before, await ref.get(), 'pastor', 'del');
    await told();
    // A deleted day keeps how it was last written: by hand, so this is news.
    assert.equal(pushed.length, 0, 'muted');
    assert.deepEqual((await listed('mei')).at(-1), '你被移出 10/11 主日崇拜：司琴');
    await write('C1', '2026-10-18', [duty('司琴', ['美玉'])], { via: 'plan' });
    const ref2 = db.doc('churches/C1/rosters/2026-10-18_sunday');
    const before2 = await ref2.get();
    await ref2.delete();
    await onRosterWritten(triggerDeps(), 'C1', before2, await ref2.get(), 'pastor', 'del2');
    assert.deepEqual(await notify(), { people: 0, later: false }, 'on and off again');
    assert.equal(pushed.length, 0);
  });

  test('pressed, then the church closed before 7:00: nobody is told, nothing is left', async () => {
    await church();
    await plan('2026-10-11', [duty('司琴', ['美玉'])]);
    setNow(new Date('2026-10-03T23:00:00+08:00'));
    await notify();
    await db.doc('churches/C1').update({ status: 'suspended' });
    setNow(new Date('2026-10-04T07:00:00+08:00'));
    assert.equal(await sendPlannedPushes(triggerDeps()), 0);
    assert.equal(pushed.length, 0);
    assert.deepEqual(await planned(), []);
  });

  test('a duty’s 負責人 may press it for the service the duty is in', async () => {
    await church();
    await db.doc('churches/C1/members/hao').update({ leadDuties: ['sunday/司琴'] });
    await plan('2026-10-11', [duty('司琴', ['美玉'])], 'hao');
    assert.deepEqual(await notify('hao'), { people: 1, later: false });
  });

  test('a duty’s 負責人 tells only of their duty; the rest still waits for whoever arranges it', async () => {
    await church();
    await db.doc('churches/C1/members/hao').update({ leadDuties: ['sunday/司琴'] });
    await plan('2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['美玉'])]);
    await plan('2026-10-18', [duty('招待', ['美玉'])]);
    assert.deepEqual(await notify('hao'), { people: 1, later: false });
    assert.deepEqual(pushed.map((p) => p.body), ['主日崇拜的服事排好了\n排進 10/11 司琴']);
    assert.deepEqual((await planned()).map((p) => [p.dateKey, p.uid, p.roles]).sort(), [
      ['2026-10-11', 'mei', ['司琴']],
      ['2026-10-18', 'mei', []],
    ]);
    assert.deepEqual(await notify('hao'), { people: 0, later: false }, 'nothing of theirs left');
    assert.deepEqual(await notify(), { people: 1, later: false });
    assert.deepEqual(pushed.slice(1).map((p) => p.body), ['主日崇拜的服事排好了\n排進 10/11 招待\n排進 10/18 招待']);
    assert.deepEqual(await planned(), []);
  });

  test('a duty’s 負責人 pressing it in quiet hours: only their duty goes at 7:00; the rest still waits', async () => {
    await church();
    await db.doc('churches/C1/members/hao').update({ leadDuties: ['sunday/司琴'] });
    await plan('2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['美玉'])]);
    setNow(new Date('2026-10-03T23:00:00+08:00'));
    assert.deepEqual(await notify('hao'), { people: 1, later: true });
    setNow(new Date('2026-10-04T07:00:00+08:00'));
    assert.equal(await sendPlannedPushes(triggerDeps()), 1);
    assert.deepEqual(pushed.map((p) => p.body), ['主日崇拜的服事排好了\n排進 10/11 司琴']);
    assert.deepEqual((await planned()).map((p) => [p.uid, p.roles, p.sendAt]), [['mei', ['司琴'], null]]);
    assert.deepEqual(await notify(), { people: 1, later: false });
    assert.deepEqual(pushed.slice(1).map((p) => p.body), ['主日崇拜的服事排好了\n排進 10/11 招待']);
  });

  test('pressed at night by a duty’s 負責人, then by whoever arranges it all: all of it goes at 7:00', async () => {
    await church();
    await db.doc('churches/C1/members/hao').update({ leadDuties: ['sunday/司琴'] });
    await plan('2026-10-11', [duty('司琴', ['美玉']), duty('招待', ['美玉'])]);
    setNow(new Date('2026-10-03T23:00:00+08:00'));
    assert.deepEqual(await notify('hao'), { people: 1, later: true });
    assert.deepEqual(await notify(), { people: 1, later: true });
    setNow(new Date('2026-10-04T07:00:00+08:00'));
    assert.equal(await sendPlannedPushes(triggerDeps()), 1);
    assert.deepEqual(pushed.map((p) => p.body), ['主日崇拜的服事排好了\n排進 10/11 司琴、招待']);
    assert.deepEqual(await planned(), []);
  });

  test('the one who presses it is not told of their own days, and they wait no more', async () => {
    await church();
    await db.doc('churches/C1/members/hao').update({ leadTypes: ['sunday'] });
    await plan('2026-10-11', [duty('司琴', ['美玉', '志豪'])]);
    assert.deepEqual(await notify('hao'), { people: 1, later: false });
    assert.deepEqual(pushed.map((p) => p.tokens[0]), ['tok-mei']);
    assert.deepEqual(await planned(), []);
    assert.deepEqual(await notify(), { people: 0, later: false });
  });

  test('pressed in quiet hours by one on the days: not told of their own at 7:00 either', async () => {
    await church();
    await db.doc('churches/C1/members/hao').update({ leadTypes: ['sunday'] });
    await plan('2026-10-11', [duty('司琴', ['美玉', '志豪'])]);
    setNow(new Date('2026-10-03T23:00:00+08:00'));
    assert.deepEqual(await notify('hao'), { people: 1, later: true });
    setNow(new Date('2026-10-04T07:00:00+08:00'));
    assert.equal(await sendPlannedPushes(triggerDeps()), 1);
    assert.deepEqual(pushed.map((p) => p.tokens[0]), ['tok-mei']);
    assert.deepEqual(await planned(), []);
  });

  test('a service that is not one, or anything else sent along, is refused', async () => {
    await church();
    for (const data of [
      { serviceId: 'a/b' },
      { serviceId: 7 },
      { serviceId: 'sunday', extra: 1 },
      { serviceId: 'sunday', rosterIds: 'x' },
      { serviceId: 'sunday', rosterIds: ['../x'] },
    ]) {
      await assert.rejects(notifyPlanned(triggerDeps(), caller('pastor'), { churchId: 'C1', ...data }), { code: 'invalid-argument' });
    }
  });

  test('only someone who arranges the service may press it, and only for that service', async () => {
    await church();
    await db.doc('churches/C1/settings/services').set({
      services: [{ id: 'sunday', name: '主日崇拜' }, { id: 'youth', name: '青年崇拜' }],
      ids: ['sunday', 'youth'],
    });
    await plan('2026-10-11', [duty('司琴', ['美玉'])]);
    await assert.rejects(notify('hao'), /permission/i);
    await db.doc('churches/C1/members/hao').update({ leadTypes: ['youth'] });
    assert.deepEqual(await notify('hao', 'youth'), { people: 0, later: false });
    assert.equal((await planned()).length, 1, 'the 主日 one is still waiting');
  });
});

describe('imports', () => {
  test('an imported day sends no push but is queued for the webhook, marked imported', async () => {
    await church();
    const r = await write('C1', '2026-10-04', [duty('司琴', ['美玉'])], { via: 'import' });
    assert.deepEqual(r, { push: 0, webhook: true });
    assert.equal(pushed.length, 0);
    assert.equal((await queued())[0].via, 'import');
  });

  test('deleting a day as it was imported (undoing the import) sends no push either', async () => {
    await church();
    await write('C1', '2026-10-04', [duty('司琴', ['美玉'])], { via: 'import' });
    const ref = db.doc('churches/C1/rosters/2026-10-04_sunday');
    const before = await ref.get();
    await ref.delete();
    const r = await onRosterWritten(triggerDeps(), 'C1', before, await ref.get(), 'pastor', 'undo');
    assert.deepEqual(r, { push: 0, webhook: true });
    assert.equal(pushed.length, 0);
    assert.deepEqual((await queued()).map((q) => q.via), ['import', 'import']);
  });

  test('deleting a day someone edited by hand tells the people taken off', async () => {
    await church();
    await write('C1', '2026-10-04', [duty('司琴', ['美玉'])]);
    await told();
    const ref = db.doc('churches/C1/rosters/2026-10-04_sunday');
    const before = await ref.get();
    await ref.delete();
    await onRosterWritten(triggerDeps(), 'C1', before, await ref.get(), 'pastor', 'del');
    await told();
    assert.equal(pushed.length, 2, 'once for being put on, once for being taken off');
  });

  test('a whole import is one webhook notice', async () => {
    await church();
    for (let day = 4; day <= 25; day += 7) {
      await write('C1', `2026-10-${String(day).padStart(2, '0')}`, [duty('司會', ['王牧師'])], { via: 'import' });
    }
    await sendQueued(d);
    assert.equal(f.requests.length, 1);
    assert.equal(bodies()[0].count, 4);
    assert.equal(bodies()[0].imported, true);
  });
});

describe('push and webhook are independent', () => {
  test('push fails: the webhook entry is still queued, and the held push is not tried again', async () => {
    await church();
    push.goDown();
    await write('C1', '2026-10-04', [duty('司琴', ['美玉'])]);
    assert.equal((await queued()).length, 1);
    assert.equal(await told(), 0);
    assert.equal((await db.collection('heldPushes').get()).size, 0);
  });

  test('webhook outbox unreachable: the push still goes out', async () => {
    await church();
    const ref = db.doc('churches/C1/rosters/2026-10-04_sunday');
    await ref.set({ type: 'sunday', dateKey: '2026-10-04', duties: [duty('司琴', ['美玉'])] });
    // An event id Firestore refuses as a document ID.
    await assert.rejects(onRosterWritten(triggerDeps(), 'C1', undefined, await ref.get(), 'pastor', '__bad__'));
    await told();
    assert.equal(pushed.length, 1);
  });

  test('roster notices off: the push goes out, nothing is queued', async () => {
    await church('C1', { calendar: true, roster: false });
    assert.deepEqual(await write('C1', '2026-10-04', [duty('司琴', ['美玉'])]), { push: 0, webhook: false });
    assert.equal(await told(), 2);
  });

  test('someone without an account moved: no push, but the webhook hears it', async () => {
    await church();
    assert.deepEqual(await write('C1', '2026-10-04', [duty('音控', ['林同工'])]), { push: 0, webhook: true });
    assert.equal(await told(), 0);
  });
});

describe('an event’s roster', () => {
  test('put on or taken off: told by the event’s title, and the link opens it', async () => {
    await church();
    await writeEvent('C1', { duties: [duty('主持', ['美玉'])] });
    await told();
    await writeEvent('C1', { duties: [duty('主持', ['志豪'])] });
    await told();
    assert.deepEqual(
      pushed.map((p) => [p.body, p.link]),
      [
        ['你被排進 12/24 聖誕晚會：主持', '/c/C1?to=%2Frosters%2Fevent%2Fx1'],
        ['你被排進 12/24 聖誕晚會：主持', '/c/C1?to=%2Frosters%2Fevent%2Fx1'],
        ['你被移出 12/24 聖誕晚會：主持', '/c/C1?to=%2Frosters%2Fevent%2Fx1'],
      ],
    );
  });

  test('moved to another day: everyone on it is told the new date, by nobody in particular', async () => {
    await church();
    await writeEvent('C1', { duties: [duty('主持', ['美玉']), duty('招待', ['志豪', '林同工'])] });
    await told();
    pushed.length = 0;
    // calendarWrite moves it as the backend, naming who moved it: 美玉 is not told.
    await writeEvent(
      'C1',
      { dateKey: '2026-12-23', endDateKey: '2026-12-23', movedBy: 'mei', duties: [duty('主持', ['美玉']), duty('招待', ['志豪', '林同工'])] },
      { editedBy: null },
    );
    await told();
    assert.deepEqual(pushed.map((p) => [p.tokens, p.body]), [[['tok-hao'], '「聖誕晚會」改到 12/23（週三）']]);
    pushed.length = 0;
    await db.doc('users/hao').update({ appLocale: 'en' });
    await writeEvent('C1', { dateKey: '2026-12-22', endDateKey: '2026-12-22', duties: [duty('主持', ['美玉']), duty('招待', ['志豪', '林同工'])] });
    await told();
    assert.deepEqual(pushed.map((p) => p.body), ['聖誕晚會 moved to Dec 22 (Tue)', '「聖誕晚會」改到 12/22（週二）']);
  });

  test('deleted by an editor, as any day', async () => {
    await church();
    await writeEvent('C1', { duties: [duty('主持', ['美玉'])] });
    await told();
    pushed.length = 0;
    await writeEvent('C1', null);
    await told();
    assert.deepEqual(pushed.map((p) => p.body), ['你被移出 12/24 聖誕晚會：主持']);
  });

  test('a two-day event started yesterday is still news; one that ended is not', async () => {
    await church();
    setNow(new Date('2026-12-25T10:00:00+08:00'));
    await writeEvent('C1', { endDateKey: '2026-12-25', duties: [duty('主持', ['美玉'])] });
    await told();
    assert.equal(pushed.length, 1);
    setNow(new Date('2026-12-26T10:00:00+08:00'));
    assert.equal(await writeEvent('C1', { endDateKey: '2026-12-25', duties: [duty('主持', ['志豪'])] }), null);
  });

  test('the webhook names the event, with no service', async () => {
    await church();
    await writeEvent('C1', { duties: [duty('主持', ['美玉'])] });
    await sendQueued(d);
    assert.deepEqual(bodies()[0].changes[0], {
      date: '2026-12-24',
      serviceId: null,
      serviceName: '聖誕晚會',
      eventId: 'x1',
      title: '聖誕晚會',
      duties: [{ duty: '主持', added: ['美玉'], removed: [] }],
      actorUid: 'pastor',
      actorName: '王牧師',
      via: 'app',
    });
  });
});

describe('roster webhooks', () => {
  test('changes within the window go out as one notice, then the outbox is empty', async () => {
    await church();
    await write('C1', '2026-10-04', [duty('司琴', ['美玉'])]);
    await write('C1', '2026-10-04', [duty('司琴', ['志豪'])]);
    await write('C1', '2026-10-11', [duty('招待', ['美玉', '志豪'])]);
    assert.equal(await sendQueued(d), 1);
    assert.equal(f.requests.length, 1);
    assert.equal(f.requests[0].headers['x-martha-event'], 'roster.changed');
    const body = bodies()[0];
    assert.deepEqual(Object.keys(body), [
      'action', 'source', 'churchId', 'churchName', 'timeZone', 'count', 'imported', 'changes', 'more',
    ]);
    assert.equal(body.action, 'changed');
    assert.equal(body.source, 'martha');
    assert.equal(body.churchId, 'C1');
    assert.equal(body.churchName, '恩典堂');
    assert.equal(body.timeZone, 'Asia/Taipei');
    assert.equal(body.count, 3);
    assert.equal(body.imported, false);
    assert.equal(body.more, 0);
    assert.deepEqual(body.changes[1], {
      date: '2026-10-04',
      serviceId: 'sunday',
      serviceName: '主日崇拜',
      eventId: null,
      title: null,
      duties: [{ duty: '司琴', added: ['志豪'], removed: ['美玉'] }],
      actorUid: 'pastor',
      actorName: '王牧師',
      via: 'app',
    });
    assert.equal((await queued()).length, 0);
    assert.equal(await sendQueued(d), 0, 'nothing left to send');
  });

  test('each church gets its own single notice', async () => {
    await church('C1');
    await church('C2');
    await write('C1', '2026-10-04', [duty('司琴', ['甲'])]);
    await write('C2', '2026-10-04', [duty('司琴', ['乙'])]);
    await write('C2', '2026-10-11', [duty('司琴', ['丙'])]);
    assert.equal(await sendQueued(d), 2);
    const byChurch = Object.fromEntries(bodies().map((b) => [b.churchId, b.count]));
    assert.deepEqual(byChurch, { C1: 1, C2: 2 });
  });

  test('a church suspended after queueing sends nothing and its outbox is dropped', async () => {
    await church();
    await write('C1', '2026-10-04', [duty('司琴', ['甲'])]);
    await db.doc('churches/C1').update({ status: 'suspended' });
    assert.equal(await sendQueued(d), 0);
    assert.equal(f.requests.length, 0);
    assert.equal((await queued()).length, 0);
  });

  test('purging a church clears its outbox', async () => {
    await church('Old');
    await write('Old', '2026-10-04', [duty('司琴', ['甲'])]);
    await db.doc('churches/Old').update({ status: 'deleted', deletedAt: Timestamp.fromDate(new Date('2026-08-01T00:00:00Z')) });
    await purgeDeletedChurches(purgeDeps);
    assert.equal((await queued('Old')).length, 0);
  });
});
