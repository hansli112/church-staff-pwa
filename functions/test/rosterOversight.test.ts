import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { overseersOf, sightOf } from '../src/overseers.js';
import { onRosterWritten } from '../src/rosterChange.js';
import { notifyPlanned, sendPlannedPushes } from '../src/rosterNewsQueue.js';
import { caller, clearFirestore, db, deps, fakePush, seedChurch, setNow, settle, type SentPush } from './support.js';

const appUrl = 'https://app.example';
let push: ReturnType<typeof fakePush>;
let pushed: SentPush[];
const d = () => ({ ...deps, messaging: push.messaging, appUrl });
const told = () => settle(d());

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-12-01T10:00:00+08:00')); // Tuesday morning
  push = fakePush();
  pushed = push.sent;
});

describe('who oversees a day (overseersOf)', () => {
  test('a service’s day: admins, 行政, its 負責人 and 牧者 all of it; a duty’s 負責人 that duty', () => {
    const sunday = { serviceId: 'sunday' };
    assert.equal(sightOf({ role: 'admin' }, sunday), 'all');
    assert.equal(sightOf({ role: 'staff', groups: ['roster-editors'] }, sunday), 'all');
    assert.equal(sightOf({ role: 'staff', leadTypes: ['sunday'] }, sunday), 'all');
    assert.deepEqual(sightOf({ role: 'staff', leadDuties: ['sunday/音控', 'youth/投影'] }, sunday), new Set(['音控']));
    assert.equal(sightOf({ role: 'staff', leadTypes: ['youth'] }, sunday), null);
    assert.equal(sightOf({ role: 'staff', groups: ['calendar-editors'] }, sunday), null);
    assert.equal(sightOf({ role: 'staff' }, sunday), null);
  });

  test('an event’s roster: admins, 行政 and its group’s 負責人; no duty’s 負責人', () => {
    const party = { serviceId: null, group: 'ministry:media' };
    assert.equal(sightOf({ role: 'admin' }, party), 'all');
    assert.equal(sightOf({ role: 'staff', groups: ['roster-editors', 'calendar-editors'] }, party), 'all');
    assert.equal(sightOf({ role: 'staff', leadMinistries: ['media'] }, party), 'all');
    assert.equal(sightOf({ role: 'staff', leadSmallGroups: ['sg1'] }, { serviceId: null, group: 'small:sg1' }), 'all');
    assert.equal(sightOf({ role: 'staff', leadTypes: ['sunday'], leadDuties: ['sunday/音控'] }, party), null);
    assert.equal(sightOf({ role: 'staff', leadMinistries: ['media'] }, { serviceId: null, group: '' }), null);
  });

  test('an event of several groups (#87): the 負責人 of any one of them', () => {
    const joint = { serviceId: null, groups: ['ministry:worship', 'ministry:media', 'small:sg1'] };
    assert.equal(sightOf({ role: 'staff', leadMinistries: ['media'] }, joint), 'all');
    assert.equal(sightOf({ role: 'staff', leadSmallGroups: ['sg1'] }, joint), 'all');
    assert.equal(sightOf({ role: 'staff', leadMinistries: ['youth'] }, joint), null);
    assert.equal(sightOf({ role: 'staff', leadMinistries: ['media'] }, { serviceId: null, groups: [] }), null, "the church's");
  });

  test('each once, by uid', async () => {
    await seedChurch('C2', { a: 'admin', b: 'staff' });
    await db.doc('churches/C2/members/a').update({ groups: ['roster-editors'], leadTypes: ['sunday'] });
    const members = (await db.collection('churches/C2/members').get()).docs;
    assert.deepEqual([...overseersOf(members, { serviceId: 'sunday' })], [['a', 'all']]);
  });
});

/**
 * 恩典堂's 主日崇拜. 王牧師 (pastor) is an admin, 陳行政 (office) 行政, 李柏嘉
 * (lead) leads 主日崇拜, 林京彧 (sound) leads its 音控, 青年負責 (youth) leads
 * 青年崇拜. 蔡美玲 (mei) and 周子洪 (hao) serve; 黃鎮台 has no account.
 */
async function church() {
  await seedChurch('C1', { pastor: 'admin', office: 'staff', lead: 'staff', sound: 'staff', youth: 'staff', mei: 'staff', hao: 'staff' }, { name: '恩典堂' });
  await db.doc('churches/C1/settings/services').set({
    services: [{ id: 'sunday', name: '主日崇拜' }, { id: 'youth', name: '青年崇拜' }],
    ids: ['sunday', 'youth'],
  });
  const set = (uid: string, data: Record<string, unknown>) => db.doc(`churches/C1/members/${uid}`).update(data);
  await set('pastor', { name: '王牧師' });
  await set('office', { name: '陳行政', groups: ['roster-editors', 'calendar-editors'] });
  await set('lead', { name: '李柏嘉', leadTypes: ['sunday'] });
  await set('sound', { name: '林京彧', leadDuties: ['sunday/音控'] });
  await set('youth', { name: '青年負責', leadTypes: ['youth'] });
  await set('mei', { name: '蔡美玲' });
  await set('hao', { name: '周子洪' });
  for (const uid of ['pastor', 'office', 'lead', 'sound', 'youth', 'mei', 'hao']) {
    await db.doc(`users/${uid}`).set({ fcm: { phone: `tok-${uid}` } });
  }
}

const UIDS: Record<string, string> = { 蔡美玲: 'mei', 周子洪: 'hao', 李柏嘉: 'lead', 林京彧: 'sound', 陳行政: 'office' };
const duty = (role: string, people: string[]) => ({
  role,
  people,
  uids: Object.fromEntries(people.filter((p) => UIDS[p]).map((p) => [p, UIDS[p]])),
});

let n = 0;
/** Writes 主日崇拜 on [day] and runs the trigger, as [editedBy]. */
async function write(
  day: string,
  duties: ReturnType<typeof duty>[],
  opts: { via?: string; editedBy?: string; noService?: boolean; movedTo?: string; movedFrom?: string; service?: string } = {},
) {
  const service = opts.service ?? 'sunday';
  const ref = db.doc(`churches/C1/rosters/${day}_${service}`);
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
  return onRosterWritten(d(), 'C1', before, await ref.get(), opts.editedBy ?? 'pastor', `ev${++n}`);
}

/** [uid]'s pushes. */
const to = (uid: string) => pushed.filter((p) => p.tokens.includes(`tok-${uid}`)).map((p) => p.body);
const listed = async (uid: string) =>
  (await db.collection(`users/${uid}/notifications`).orderBy('at').get()).docs.map((x) => [x.get('kind'), x.get('body')]);

/** A day saved before, told already, with nothing held. */
async function saved(day: string, duties: ReturnType<typeof duty>[]) {
  await write(day, duties);
  await told();
  pushed.length = 0;
}

/** A 青年崇拜 day saved before, told already, with nothing held. */
async function savedYouth(day: string, duties: ReturnType<typeof duty>[]) {
  await write(day, duties, { service: 'youth' });
  await told();
  pushed.length = 0;
}

describe('服事表異動 to who oversees the day', () => {
  beforeEach(church);

  test('one change: admins, 行政 and the service’s 負責人 hear who changed what, once it settles', async () => {
    await saved('2026-12-27', [duty('招待', ['黃鎮台']), duty('音控', ['林京彧'])]);
    await write('2026-12-27', [duty('招待', ['蔡美玲']), duty('音控', ['林京彧'])], { editedBy: 'mei' });
    assert.deepEqual(pushed, [], 'held until it settles');
    await told();
    const said = '「蔡美玲」改了 12/27 主日崇拜：招待「黃鎮台」→「蔡美玲」';
    for (const uid of ['pastor', 'office', 'lead']) assert.deepEqual(to(uid), [said], uid);
    assert.deepEqual(to('sound'), [], 'not 音控');
    assert.deepEqual(to('youth'), [], 'another service');
    assert.deepEqual(to('mei'), [], 'who made it');
    assert.equal(pushed.find((p) => p.tokens.includes('tok-office'))!.title, '恩典堂');
    assert.equal(pushed.find((p) => p.tokens.includes('tok-office'))!.link, '/c/C1?to=%2Frosters%2Fsunday%2F2026-12-27');
    assert.deepEqual((await listed('office')).at(-1), ['rosterOversight', said]);
  });

  test('several duties in one push, a line each; a duty’s 負責人 sees only theirs; who alone made it hears nothing', async () => {
    await saved('2026-12-20', [duty('音控', ['林京彧']), duty('投影', []), duty('Vocal', ['楊捷伃']), duty('招待', [])]);
    await write('2026-12-20', [duty('音控', ['李柏嘉']), duty('投影', []), duty('Vocal', ['楊捷伃']), duty('招待', [])], { editedBy: 'lead' });
    await write('2026-12-20', [duty('音控', ['李柏嘉']), duty('投影', ['周子洪']), duty('Vocal', []), duty('招待', [])], { editedBy: 'lead' });
    await told();
    // 投影: a blank filled in is not told (#116f).
    assert.deepEqual(to('office'), ['「李柏嘉」改了 12/20 主日崇拜\n音控「林京彧」→「李柏嘉」\nVocal 移出「楊捷伃」']);
    assert.deepEqual(to('pastor'), to('office'));
    assert.deepEqual(to('sound'), ['你被移出 12/20 主日崇拜：音控'], 'taken off it: told so, and that alone');
    assert.deepEqual(to('lead'), [], 'who alone made the changes');
  });

  test('a duty’s 負責人 hears their duty’s lines alone', async () => {
    await saved('2026-12-20', [duty('音控', ['黃鎮台']), duty('投影', ['吳小明'])]);
    await write('2026-12-20', [duty('音控', ['蔡美玲']), duty('投影', ['周子洪'])], { editedBy: 'office' });
    await told();
    assert.deepEqual(to('sound'), ['「陳行政」改了 12/20 主日崇拜：音控「黃鎮台」→「蔡美玲」']);
    assert.deepEqual(to('lead'), ['「陳行政」改了 12/20 主日崇拜\n音控「黃鎮台」→「蔡美玲」\n投影「吳小明」→「周子洪」']);
  });

  test('two people editing: both named, and each hears it', async () => {
    await saved('2026-12-20', [duty('音控', ['吳小明']), duty('投影', ['吳小華'])]);
    await write('2026-12-20', [duty('音控', ['黃鎮台']), duty('投影', ['吳小華'])], { editedBy: 'office' });
    await write('2026-12-20', [duty('音控', ['黃鎮台']), duty('投影', ['楊捷伃'])], { editedBy: 'lead' });
    await told();
    const said = '「陳行政」、「李柏嘉」改了 12/20 主日崇拜\n音控「吳小明」→「黃鎮台」\n投影「吳小華」→「楊捷伃」';
    for (const uid of ['pastor', 'office', 'lead']) assert.deepEqual(to(uid), [said], uid);
  });

  test('a blank filled in, or one more beside who was there, is not told; a swap and a removal are (#116f)', async () => {
    await saved('2026-12-20', [duty('音控', []), duty('投影', ['吳小明']), duty('Vocal', ['楊捷伃', '吳小華']), duty('招待', ['黃鎮台'])]);
    await write(
      '2026-12-20',
      [duty('音控', ['蔡美玲']), duty('投影', ['吳小明', '周子洪']), duty('Vocal', ['楊捷伃', '周子洪']), duty('招待', ['李柏嘉', '陳行政'])],
      { editedBy: 'lead' },
    );
    await told();
    // 音控 a blank, 投影 one more; Vocal 吳小華 swapped for 周子洪; 招待 one swapped, the other beside.
    assert.deepEqual(to('pastor'), ['「李柏嘉」改了 12/20 主日崇拜\nVocal「吳小華」→「周子洪」\n招待「黃鎮台」→「李柏嘉」']);
  });

  test('only blanks filled in: nobody who oversees the day is told, and nothing is left held', async () => {
    await saved('2026-12-20', [duty('音控', []), duty('投影', ['吳小明'])]);
    await write('2026-12-20', [duty('音控', ['黃鎮台']), duty('投影', ['吳小明', '楊捷伃'])], { editedBy: 'office' });
    await told();
    assert.deepEqual(pushed, []);
    assert.deepEqual(await listed('pastor'), []);
    assert.equal((await db.collection('heldPushes').get()).size, 0);
  });

  test('two days: one push for each who oversees them, a day after another, opening the first', async () => {
    await saved('2026-12-20', [duty('音控', ['吳小明'])]);
    await saved('2026-12-27', [duty('音控', ['吳小華'])]);
    await write('2026-12-27', [duty('音控', [])], { editedBy: 'office' });
    await write('2026-12-20', [duty('音控', ['黃鎮台'])], { editedBy: 'office' });
    await told();
    assert.deepEqual(to('pastor'), ['「陳行政」改了 12/20 主日崇拜：音控「吳小明」→「黃鎮台」\n「陳行政」改了 12/27 主日崇拜：音控 移出「吳小華」']);
    assert.equal(pushed.find((p) => p.tokens.includes('tok-pastor'))!.link, '/c/C1?to=%2Frosters%2Fsunday%2F2026-12-20');
    assert.equal((await listed('pastor')).length, 1, 'one entry');
  });

  test('put on and taken off again: nothing', async () => {
    await saved('2026-12-20', [duty('音控', [])]);
    await write('2026-12-20', [duty('音控', ['黃鎮台'])], { editedBy: 'office' });
    await write('2026-12-20', [duty('音控', [])], { editedBy: 'office' });
    await told();
    assert.deepEqual(pushed, []);
    assert.deepEqual(await listed('pastor'), [], 'nor in the 通知列表');
    assert.equal((await db.collection('heldPushes').get()).size, 0);
  });

  test('one put on or taken off themself, or a 家人 of one who was, hears that, and the day’s other lines apart', async () => {
    await saved('2026-12-20', [duty('音控', ['黃鎮台']), duty('招待', ['楊捷伃'])]);
    await db.doc('churches/C1/pendingMembers/kid').set({ name: '小恩' });
    await db.doc('churches/C1/households/h1').set({ people: ['pastor', 'kid'], noAccount: ['kid'], invited: [], names: { pastor: '王牧師', kid: '小恩' } });
    await write(
      '2026-12-20',
      [{ ...duty('音控', ['陳行政']) }, { role: '招待', people: ['小恩'], uids: { 小恩: 'kid' } }],
      { editedBy: 'lead' },
    );
    await told();
    assert.deepEqual(to('office'), ['你被排進 12/20 主日崇拜：音控', '「李柏嘉」改了 12/20 主日崇拜：招待「楊捷伃」→「小恩」']);
    assert.deepEqual(to('pastor'), ['「小恩」被排進 12/20 主日崇拜：招待', '「李柏嘉」改了 12/20 主日崇拜：音控「黃鎮台」→「陳行政」']);
    assert.deepEqual((await listed('office')).map(([kind]) => kind), ['rosterChange', 'rosterOversight']);
    assert.equal(to('sound').length, 1, 'the 音控 負責人 hears it as who oversees it');
  });

  test('one put on with nothing else changed that day hears only that', async () => {
    await saved('2026-12-20', [duty('音控', ['楊捷伃']), duty('招待', ['黃鎮台'])]);
    await write('2026-12-20', [duty('音控', ['陳行政']), duty('招待', ['黃鎮台'])], { editedBy: 'lead' });
    await write('2026-12-20', [duty('音控', ['陳行政', '蔡美玲']), duty('招待', ['黃鎮台'])], { editedBy: 'lead' });
    await told();
    assert.deepEqual(to('office'), ['你被排進 12/20 主日崇拜：音控'], 'their own duty’s line not again');
    assert.deepEqual(to('pastor'), ['「李柏嘉」改了 12/20 主日崇拜：音控「楊捷伃」→「陳行政」'], 'one more beside is not told');
  });

  test('沒有聚會: who oversees it hears the day has no meeting, an empty day too', async () => {
    await saved('2026-12-27', [duty('音控', ['蔡美玲'])]);
    await write('2026-12-27', [duty('音控', [])], { editedBy: 'lead', noService: true });
    await write('2027-01-03', [duty('音控', [])], { editedBy: 'lead', noService: true });
    await told();
    assert.deepEqual(to('office'), ['12/27 主日崇拜 沒有聚會\n1/3 主日崇拜 沒有聚會'], 'two days, one push (#116f)');
    assert.deepEqual(to('sound'), ['12/27 主日崇拜 沒有聚會']);
    assert.deepEqual(to('mei'), ['12/27 主日崇拜 沒有聚會']);
  });

  test('改到別天 (#93): who oversees it hears the day it moved to, once', async () => {
    await saved('2026-12-27', [duty('音控', ['蔡美玲'])]);
    await write('2026-12-27', [duty('音控', [])], { editedBy: 'lead', noService: true, movedTo: '2026-12-26' });
    await write('2026-12-26', [duty('音控', ['蔡美玲'])], { editedBy: 'lead', movedFrom: '2026-12-27' });
    await told();
    assert.deepEqual(to('office'), ['12/27 主日崇拜 改到 12/26（週六）']);
    assert.deepEqual(to('mei'), ['12/27 主日崇拜 改到 12/26（週六）']);
  });

  test('an import, 安排服事 or a claim meanwhile is taken as given', async () => {
    await saved('2026-12-20', [duty('音控', ['吳小明']), duty('投影', [])]);
    await write('2026-12-20', [duty('音控', ['黃鎮台']), duty('投影', [])], { editedBy: 'office' });
    await write('2026-12-20', [duty('音控', ['黃鎮台']), duty('投影', ['楊捷伃'])], { editedBy: 'lead', via: 'plan' });
    await told();
    assert.deepEqual(to('pastor'), ['「陳行政」改了 12/20 主日崇拜：音控「吳小明」→「黃鎮台」']);
    pushed.length = 0;
    await write('2027-01-03', [duty('音控', ['黃鎮台'])], { via: 'import' });
    await told();
    assert.deepEqual(pushed, [], 'an import alone holds nothing');
    assert.equal((await db.collection('heldPushes').get()).size, 0);
  });

  test('one who put themself on while another edited too hears the other’s change', async () => {
    await saved('2026-12-20', [duty('音控', ['楊捷伃']), duty('招待', ['吳小明'])]);
    await write('2026-12-20', [duty('音控', ['楊捷伃']), duty('招待', ['陳行政'])], { editedBy: 'office' });
    await write('2026-12-20', [duty('音控', []), duty('招待', ['陳行政'])], { editedBy: 'lead' });
    await told();
    assert.deepEqual(to('office'), ['「陳行政」、「李柏嘉」改了 12/20 主日崇拜\n音控 移出「楊捷伃」\n招待「吳小明」→「陳行政」']);
  });

  test('a swap taken meanwhile on the same duty leaves the change made in the app told', async () => {
    await saved('2026-12-20', [duty('招待', ['黃鎮台', '楊捷伃'])]);
    await write('2026-12-20', [duty('招待', ['蔡美玲', '楊捷伃'])], { editedBy: 'office' });
    await write('2026-12-20', [duty('招待', ['蔡美玲', '周子洪'])], { via: 'swap' });
    await told();
    assert.deepEqual(to('pastor'), ['「陳行政」改了 12/20 主日崇拜：招待「黃鎮台」→「蔡美玲」']);
  });

  test('held over the night: at 7:00', async () => {
    await saved('2026-12-20', [duty('音控', ['黃鎮台'])]);
    setNow(new Date('2026-12-01T23:00:00+08:00'));
    await write('2026-12-20', [duty('音控', [])], { editedBy: 'office' });
    await told();
    assert.deepEqual(pushed, []);
    setNow(new Date('2026-12-02T06:50:00+08:00'));
    await told();
    assert.deepEqual(to('pastor'), ['「陳行政」改了 12/20 主日崇拜：音控 移出「黃鎮台」']);
  });

  test('an event’s roster: admins, 行政 and its group’s 負責人', async () => {
    await db.doc('churches/C1/members/youth').update({ leadMinistries: ['media'] });
    const ref = db.doc('churches/C1/rosters/ev_x1');
    const data = { kind: 'event', eventId: 'x1', title: '聖誕晚會', dateKey: '2026-12-24', endDateKey: '2026-12-24', group: 'ministry:media' };
    await ref.set({ ...data, duties: [duty('音控', ['吳小明'])] });
    const before = await ref.get();
    await ref.set({ ...data, duties: [duty('音控', ['黃鎮台'])] });
    await onRosterWritten(d(), 'C1', before, await ref.get(), 'office', `ev${++n}`);
    await told();
    const said = '「陳行政」改了 12/24 聖誕晚會：音控「吳小明」→「黃鎮台」';
    assert.deepEqual(to('youth'), [said]);
    assert.deepEqual(to('pastor'), [said]);
    assert.deepEqual([...to('lead'), ...to('sound')], [], 'a service’s 負責人, a duty’s: not an event’s');
    assert.equal(pushed.find((p) => p.tokens.includes('tok-youth'))!.link, '/c/C1?to=%2Frosters%2Fevent%2Fx1');
  });

  test('an event of several groups tells the 負責人 of each (#87)', async () => {
    await db.doc('churches/C1/members/youth').update({ leadMinistries: ['media'] });
    const ref = db.doc('churches/C1/rosters/ev_x2');
    const data = {
      kind: 'event', eventId: 'x2', title: '聖誕晚會', dateKey: '2026-12-24', endDateKey: '2026-12-24',
      group: 'ministry:worship', groups: ['ministry:worship', 'ministry:media'],
    };
    await ref.set({ ...data, duties: [duty('音控', ['吳小明'])] });
    const before = await ref.get();
    await ref.set({ ...data, duties: [duty('音控', ['黃鎮台'])] });
    await onRosterWritten(d(), 'C1', before, await ref.get(), 'office', `ev${++n}`);
    await told();
    assert.deepEqual(to('youth'), ['「陳行政」改了 12/24 聖誕晚會：音控「吳小明」→「黃鎮台」']);
  });
});


describe('安排服事的「通知」 to who oversees the days', () => {
  beforeEach(church);

  const plan = (day: string, duties: ReturnType<typeof duty>[], editedBy = 'lead') => write(day, duties, { via: 'plan', editedBy });
  const notify = (uid = 'lead') => notifyPlanned(d(), caller(uid), { churchId: 'C1', serviceId: 'sunday' });
  const waiting = async () => (await db.collection('plannedPushes').get()).docs.filter((x) => x.get('role') === 'overseer');

  test('one push each for all the days told, as the usual one reads; not who pressed it, nor counted', async () => {
    await saved('2026-12-20', [duty('音控', ['楊捷伃']), duty('招待', ['吳小明'])]);
    await saved('2026-12-27', [duty('投影', ['楊捷伃'])]);
    await plan('2026-12-27', [duty('投影', ['周子洪'])]);
    await plan('2026-12-20', [duty('音控', ['蔡美玲']), duty('招待', ['黃鎮台'])]);
    await told();
    assert.deepEqual(pushed, [], 'not yet: 安排服事 waits for 通知');
    assert.deepEqual(await notify(), { people: 2, later: false }, 'the 同工 alone');
    const said = '「李柏嘉」改了 12/20 主日崇拜\n音控「楊捷伃」→「蔡美玲」\n招待「吳小明」→「黃鎮台」\n「李柏嘉」改了 12/27 主日崇拜：投影「楊捷伃」→「周子洪」';
    for (const uid of ['pastor', 'office']) assert.deepEqual(to(uid), [said], uid);
    assert.deepEqual(to('sound'), ['「李柏嘉」改了 12/20 主日崇拜：音控「楊捷伃」→「蔡美玲」'], 'their duty alone');
    assert.deepEqual(to('lead'), [], 'who pressed it');
    assert.deepEqual(to('youth'), [], 'another service');
    assert.deepEqual(to('mei'), ['主日崇拜的服事排好了\n排進 12/20 音控']);
    assert.equal(pushed.find((p) => p.tokens.includes('tok-office'))!.link, '/c/C1?to=%2Frosters%2Fsunday%2F2026-12-20');
    assert.deepEqual((await listed('office')).at(-1), ['rosterOversight', said]);
    assert.deepEqual(await waiting(), []);
    pushed.length = 0;
    await notify('pastor');
    await told();
    assert.deepEqual(pushed, [], 'told once');
  });

  test('通知 for two services at once: one push each for who oversees both, the days of both in it', async () => {
    await saved('2026-12-27', [duty('音控', ['吳小華'])]);
    await savedYouth('2026-12-20', [duty('音控', ['吳小明'])]);
    await plan('2026-12-27', [duty('音控', ['蔡美玲'])]);
    await write('2026-12-20', [duty('音控', ['周子洪'])], { via: 'plan', editedBy: 'youth', service: 'youth' });
    await told();
    assert.deepEqual(await notifyPlanned(d(), caller('pastor'), { churchId: 'C1', serviceIds: ['sunday', 'youth'] }), { people: 2, later: false });
    const said = '「青年負責」改了 12/20 青年崇拜：音控「吳小明」→「周子洪」\n「李柏嘉」改了 12/27 主日崇拜：音控「吳小華」→「蔡美玲」';
    assert.deepEqual(to('office'), [said]);
    assert.deepEqual((await listed('office')).filter(([kind]) => kind === 'rosterOversight'), [['rosterOversight', said]]);
    assert.deepEqual(to('lead'), [], 'who made the sunday one');
    assert.deepEqual(to('youth'), [], 'who made the youth one');
    assert.deepEqual(to('pastor'), [], 'who pressed it');
    assert.deepEqual(await waiting(), []);
  });

  test('通知 for two services: one who oversees only one hears only its lines', async () => {
    await saved('2026-12-20', [duty('音控', ['吳小華'])]);
    await savedYouth('2026-12-20', [duty('音控', ['吳小明'])]);
    await write('2026-12-20', [duty('音控', ['蔡美玲'])], { via: 'plan', editedBy: 'office' });
    await write('2026-12-20', [duty('音控', ['周子洪'])], { via: 'plan', editedBy: 'office', service: 'youth' });
    await told();
    await notifyPlanned(d(), caller('pastor'), { churchId: 'C1', serviceIds: ['sunday', 'youth'] });
    assert.deepEqual(to('lead'), ['「陳行政」改了 12/20 主日崇拜：音控「吳小華」→「蔡美玲」']);
    assert.deepEqual(to('sound'), ['「陳行政」改了 12/20 主日崇拜：音控「吳小華」→「蔡美玲」']);
    assert.deepEqual(to('youth'), ['「陳行政」改了 12/20 青年崇拜：音控「吳小明」→「周子洪」']);
    assert.deepEqual(to('office'), [], 'who made them');
  });

  test('通知 for two services on one day: the lines and the link go by service, not by how they were read', async () => {
    await saved('2026-12-20', [duty('音控', ['吳小華'])]);
    await savedYouth('2026-12-20', [duty('音控', ['吳小明'])]);
    await write('2026-12-20', [duty('音控', ['周子洪'])], { via: 'plan', editedBy: 'youth', service: 'youth' });
    await write('2026-12-20', [duty('音控', ['蔡美玲'])], { via: 'plan', editedBy: 'lead' });
    await told();
    await notifyPlanned(d(), caller('pastor'), { churchId: 'C1', serviceIds: ['youth', 'sunday'] });
    assert.deepEqual(to('office'), ['「李柏嘉」改了 12/20 主日崇拜：音控「吳小華」→「蔡美玲」\n「青年負責」改了 12/20 青年崇拜：音控「吳小明」→「周子洪」']);
    assert.equal(pushed.find((p) => p.tokens.includes('tok-office'))!.link, '/c/C1?to=%2Frosters%2Fsunday%2F2026-12-20');
  });

  test('who else made the changes is named; one who alone made them hears nothing', async () => {
    await saved('2026-12-20', [duty('音控', ['吳小明'])]);
    await plan('2026-12-20', [duty('音控', ['周子洪'])], 'office');
    await notify();
    assert.deepEqual(to('pastor'), ['「陳行政」改了 12/20 主日崇拜：音控「吳小明」→「周子洪」']);
    assert.deepEqual(to('office'), [], 'who alone made them');
  });

  test('one put on or taken off there hears that, and the other lines apart', async () => {
    await saved('2026-12-20', [duty('音控', ['楊捷伃']), duty('招待', ['吳小明'])]);
    await saved('2026-12-27', [duty('音控', ['吳小華'])]);
    await plan('2026-12-20', [duty('音控', ['陳行政']), duty('招待', ['黃鎮台'])]);
    await plan('2026-12-27', [duty('音控', ['陳行政'])]);
    await notify();
    assert.deepEqual(to('office'), ['主日崇拜的服事排好了\n排進 12/20 音控\n排進 12/27 音控', '「李柏嘉」改了 12/20 主日崇拜：招待「吳小明」→「黃鎮台」']);
    assert.deepEqual((await listed('office')).map(([kind]) => kind), ['rosterChange', 'rosterOversight']);
  });

  test('a duty’s 負責人 pressing it tells only of their duty; the rest waits for whoever arranges it', async () => {
    await saved('2026-12-20', [duty('音控', ['楊捷伃']), duty('招待', ['吳小明'])]);
    await plan('2026-12-20', [duty('音控', ['蔡美玲']), duty('招待', ['周子洪'])], 'office');
    assert.deepEqual(await notify('sound'), { people: 1, later: false });
    assert.deepEqual(to('pastor'), ['「陳行政」改了 12/20 主日崇拜：音控「楊捷伃」→「蔡美玲」']);
    assert.deepEqual(to('lead'), to('pastor'));
    assert.deepEqual(to('sound'), [], 'who pressed it');
    pushed.length = 0;
    assert.deepEqual(await notify('sound'), { people: 0, later: false });
    assert.deepEqual(pushed, [], 'nothing of theirs left');
    await notify('pastor');
    assert.deepEqual(to('lead'), ['「陳行政」改了 12/20 主日崇拜：招待「吳小明」→「周子洪」']);
    assert.deepEqual(to('sound'), [], 'not their duty');
    assert.deepEqual(to('pastor'), [], 'who pressed it');
    assert.deepEqual(await waiting(), []);
  });

  test('what a duty’s 負責人 left to tell names only who changed it, and who alone did is not told', async () => {
    await saved('2026-12-20', [duty('音控', ['楊捷伃']), duty('招待', ['吳小明'])]);
    await plan('2026-12-20', [duty('音控', ['蔡美玲']), duty('招待', ['吳小明'])], 'office');
    await plan('2026-12-20', [duty('音控', ['蔡美玲']), duty('招待', ['周子洪'])], 'lead');
    await notify('sound');
    assert.deepEqual(to('pastor'), ['「陳行政」改了 12/20 主日崇拜：音控「楊捷伃」→「蔡美玲」']);
    pushed.length = 0;
    await notify('pastor');
    assert.deepEqual(to('office'), ['「李柏嘉」改了 12/20 主日崇拜：招待「吳小明」→「周子洪」']);
    assert.deepEqual(to('lead'), [], 'who alone changed 招待');
  });

  test('only one without an account changed: none of the 同工 to tell, who oversees the day still hears', async () => {
    await saved('2026-12-20', [duty('招待', ['黃鎮台'])]);
    await plan('2026-12-20', [duty('招待', [])]);
    assert.deepEqual(await notify(), { people: 0, later: false });
    assert.deepEqual(to('pastor'), ['「李柏嘉」改了 12/20 主日崇拜：招待 移出「黃鎮台」']);
    assert.equal(pushed.length, 2, 'admin and 行政 alone');
    pushed.length = 0;
    assert.deepEqual(await notify(), { people: 0, later: false });
    assert.deepEqual(pushed, [], 'nothing left: nothing done');
  });

  test('only blanks filled in there: who oversees the day is not told, the 同工 are, and nothing waits (#116f)', async () => {
    await saved('2026-12-20', [duty('音控', []), duty('投影', ['吳小明'])]);
    await plan('2026-12-20', [duty('音控', ['周子洪']), duty('投影', ['吳小明', '楊捷伃'])]);
    assert.deepEqual(await notify(), { people: 1, later: false });
    assert.deepEqual(to('hao'), ['主日崇拜的服事排好了\n排進 12/20 音控']);
    assert.deepEqual([...to('pastor'), ...to('office'), ...to('sound')], []);
    assert.deepEqual(await waiting(), []);
  });

  test('先不要: nobody hears, until someone presses 通知', async () => {
    await saved('2026-12-20', [duty('音控', ['吳小明'])]);
    await plan('2026-12-20', [duty('音控', ['周子洪'])]);
    await told();
    setNow(new Date('2026-12-02T10:00:00+08:00'));
    await sendPlannedPushes(d());
    await told();
    assert.deepEqual(pushed, []);
    await notify('office');
    assert.deepEqual(to('pastor'), ['「李柏嘉」改了 12/20 主日崇拜：音控「吳小明」→「周子洪」']);
  });

  test('put on and taken off again before 通知: nothing', async () => {
    await saved('2026-12-20', [duty('音控', [])]);
    await plan('2026-12-20', [duty('音控', ['周子洪'])]);
    await plan('2026-12-20', [duty('音控', [])]);
    await notify();
    assert.deepEqual(pushed, []);
    assert.deepEqual(await waiting(), []);
  });

  test('a change in the app meanwhile is told the usual way, not again', async () => {
    await saved('2026-12-20', [duty('音控', ['吳小明']), duty('招待', ['吳小華'])]);
    await plan('2026-12-20', [duty('音控', ['周子洪']), duty('招待', ['吳小華'])]);
    await write('2026-12-20', [duty('音控', ['周子洪']), duty('招待', ['黃鎮台'])], { editedBy: 'office' });
    await told();
    assert.deepEqual(to('pastor'), ['「陳行政」改了 12/20 主日崇拜：招待「吳小華」→「黃鎮台」']);
    pushed.length = 0;
    await notify();
    assert.deepEqual(to('pastor'), ['「李柏嘉」改了 12/20 主日崇拜：音控「吳小明」→「周子洪」']);
  });

  test('pressed in quiet hours: at 7:00, still not who pressed it', async () => {
    await saved('2026-12-20', [duty('音控', ['吳小明'])]);
    await plan('2026-12-20', [duty('音控', ['周子洪'])], 'office');
    setNow(new Date('2026-12-01T23:00:00+08:00'));
    assert.deepEqual(await notify(), { people: 1, later: true });
    await sendPlannedPushes(d());
    assert.deepEqual(pushed, []);
    setNow(new Date('2026-12-02T07:00:00+08:00'));
    await sendPlannedPushes(d());
    assert.deepEqual(to('pastor'), ['「陳行政」改了 12/20 主日崇拜：音控「吳小明」→「周子洪」']);
    assert.deepEqual(to('lead'), [], 'who pressed it');
    assert.deepEqual(await waiting(), []);
  });

  test('pressed at night by a duty’s 負責人, then by whoever arranges it all: all of it at 7:00, neither of them told', async () => {
    await saved('2026-12-20', [duty('音控', ['楊捷伃']), duty('招待', ['吳小明'])]);
    await plan('2026-12-20', [duty('音控', ['蔡美玲']), duty('招待', ['周子洪'])], 'office');
    setNow(new Date('2026-12-01T23:00:00+08:00'));
    await notify('sound');
    await notify('lead');
    setNow(new Date('2026-12-02T07:00:00+08:00'));
    await sendPlannedPushes(d());
    assert.deepEqual(to('pastor'), ['「陳行政」改了 12/20 主日崇拜\n音控「楊捷伃」→「蔡美玲」\n招待「吳小明」→「周子洪」']);
    assert.deepEqual([...to('lead'), ...to('sound')], []);
    assert.deepEqual(await waiting(), []);
  });
});
