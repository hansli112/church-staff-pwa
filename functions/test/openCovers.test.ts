import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { beforeEach, describe, test } from 'node:test';

import { backfillArgs, planOpenCovers } from '../scripts/backfill-open-covers.js';
import { coverViewers, onCoversMemberWritten, onCoversRosterWritten, syncOpenCover } from '../src/openCovers.js';
import { answerSwap, askCover, askSwap, sendSwapPushes, undoSwap, voidStaleSwaps, withdrawSwap } from '../src/swaps.js';
import { caller, clearFirestore, db, deps, fakePush, seedChurch, setNow } from './support.js';

describe('coverViewers (testdata/swaps.json)', () => {
  const rules = JSON.parse(readFileSync(new URL('../../testdata/swaps.json', import.meta.url), 'utf8'));
  for (const r of rules.coverViewers) {
    test(r.why, () => {
      const members = r.members.map((m: { uid: string }) => ({ id: m.uid, data: () => m }));
      assert.deepEqual(coverViewers(members, r.service, r.duty, r.from, r.asked, r.passed), r.viewers);
    });
  }
});

const appUrl = 'https://app.example';
let push: ReturnType<typeof fakePush>;
const d = () => ({ ...deps, messaging: push.messaging, appUrl });

beforeEach(async () => {
  await clearFirestore();
  // Monday 2 November 2026, 10:00 in Taipei.
  setNow(new Date('2026-11-02T10:00:00+08:00'));
  push = fakePush();
});

const UIDS: Record<string, string> = { 王小明: 'wang', 李美玉: 'mei', 陳志豪: 'hao', 林負責: 'lead' };
const duty = (role: string, people: string[]) => ({
  role,
  people,
  uids: Object.fromEntries(people.filter((p) => UIDS[p]).map((p) => [p, UIDS[p]])),
});
const day = (dateKey: string, duties: unknown[], extra: Record<string, unknown> = {}) =>
  db.doc(`churches/C1/rosters/${dateKey}_sunday`).set({ type: 'sunday', dateKey, duties, ...extra });

/**
 * 主日崇拜: 王小明 plays on 11/15; 李美玉 and 陳志豪 are on 司琴's list; 林負責
 * leads the service; 管 is the admin, 行 is 行政.
 */
async function church() {
  await seedChurch('C1', { wang: 'staff', mei: 'staff', hao: 'staff', lead: 'staff', boss: 'admin', office: 'staff' });
  await db.doc('churches/C1/settings/services').set({ services: [{ id: 'sunday', name: '主日崇拜' }], ids: ['sunday'] });
  const sunday = [{ serviceType: 'sunday', duties: ['司琴'] }];
  for (const [uid, name] of [['wang', '王小明'], ['mei', '李美玉'], ['hao', '陳志豪']]) {
    await db.doc(`churches/C1/members/${uid}`).update({ name, zones: sunday });
  }
  await db.doc('churches/C1/members/lead').update({ name: '林負責', leadTypes: ['sunday'] });
  await db.doc('churches/C1/members/office').update({ groups: ['roster-editors'] });
  await day('2026-11-15', [duty('司琴', ['王小明'])]);
}

async function cover(to?: string) {
  const { id } = await askCover(d(), caller('wang'), { churchId: 'C1', serviceId: 'sunday', dateKey: '2026-11-15', duty: '司琴', ...(to ? { to } : {}) });
  await syncOpenCover(deps, 'C1', id);
  return id;
}

/** Who can read [id]'s row, sorted. */
const viewers = async (id: string) =>
  (await db.collection('churches/C1/openCovers').where('requestId', '==', id).get()).docs.map((x) => x.get('uid') as string).sort();

describe('who sees an open 找人代 (openCovers)', () => {
  test("the service's 負責人, one document each with only what the row shows", async () => {
    await church();
    const id = await cover();
    assert.deepEqual(await viewers(id), ['lead']);
    assert.deepEqual((await db.doc(`churches/C1/openCovers/${id}_lead`).get()).data(), {
      uid: 'lead',
      requestId: id,
      serviceId: 'sunday',
      dateKey: '2026-11-15',
      rosterId: '2026-11-15_sunday',
      duty: '司琴',
      from: 'wang',
      fromName: '王小明',
    });
  });
});

const C = (path: string) => db.doc(`churches/C1/${path}`);
const request = async (id: string) => (await C(`swapRequests/${id}`).get()).data()!;
const answer = (id: string, uid: string, yes: boolean) => answerSwap(d(), caller(uid), { churchId: 'C1', id, yes });
const sync = (id: string) => syncOpenCover(deps, 'C1', id);

/** [write] to member [uid], then what its trigger does. */
async function member(uid: string, write: () => Promise<unknown>) {
  const before = await C(`members/${uid}`).get();
  await write();
  await onCoversMemberWritten(deps, 'C1', before, await C(`members/${uid}`).get());
}

describe('who sees an open 找人代: the leads the pushes tell (openCovers)', () => {
  test('a 牧者 and the duty 的負責人 too, but not a 牧者 taken off the service', async () => {
    await church();
    await C('members/mei').update({ groups: ['pastors'] });
    await C('members/hao').update({ leadDuties: ['sunday/司琴'] });
    await C('members/boss').update({ groups: ['pastors'], role: 'staff', pastorOff: ['sunday'] });
    // Both asked too: they are under 等你回覆 until they say 不方便.
    const id = await cover();
    assert.deepEqual(await viewers(id), ['lead']);
    await answer(id, 'mei', false);
    await sync(id);
    assert.deepEqual(await viewers(id), ['lead', 'mei']);
  });

  test('with none, 行政 and the admins', async () => {
    await church();
    await C('members/lead').update({ leadTypes: [] });
    assert.deepEqual(await viewers(await cover()), ['boss', 'office']);
  });

  test('not who asked, leading it or not; nobody else then, as the pushes', async () => {
    await church();
    await C('members/wang').update({ leadTypes: ['sunday'] });
    await C('members/lead').update({ leadTypes: [] });
    assert.deepEqual(await viewers(await cover()), []);
  });

  test('one asked by name (找一位同工代) who leads it does not see it; 交換 is never listed', async () => {
    await church();
    await C('members/mei').update({ leadTypes: ['sunday'] });
    assert.deepEqual(await viewers(await cover('mei')), ['lead']);
    await day('2026-11-22', [duty('司琴', ['陳志豪'])]);
    const swap = await askSwap(d(), caller('hao'), { churchId: 'C1', serviceId: 'sunday', dateKey: '2026-11-22', duty: '司琴', with: 'wang', withDateKey: '2026-11-15' });
    await sync(swap.id);
    assert.deepEqual(await viewers(swap.id), []);
  });
});

describe('gone once it is over (openCovers)', () => {
  const ends: [string, (id: string) => Promise<unknown>][] = [
    ['taken', (id) => answer(id, 'mei', true)],
    ['taken back (收回)', (id) => withdrawSwap(deps, caller('wang'), { churchId: 'C1', id })],
    ['void: the roster changed', async () => {
      await day('2026-11-15', [duty('司琴', ['陳志豪'])]);
      await voidStaleSwaps(deps, 'C1', '2026-11-15_sunday');
    }],
    ['the roster no longer bears it, not yet voided', () => day('2026-11-15', [duty('司琴', ['陳志豪'])])],
    ['the day marked 沒有聚會', () => day('2026-11-15', [duty('司琴', ['王小明'])], { noService: true })],
    ['the day gone by, on the church\'s clock', async () => setNow(new Date('2026-11-16T00:30:00+08:00'))],
    ['the day gone by everywhere, voided by the hourly run', async () => {
      setNow(new Date('2026-11-17T10:00:00+08:00'));
      await sendSwapPushes(d());
    }],
    ['the request deleted', (id) => C(`swapRequests/${id}`).delete()],
  ];
  for (const [why, end] of ends) {
    test(why, async () => {
      await church();
      const id = await cover();
      assert.deepEqual(await viewers(id), ['lead']);
      await end(id);
      await sync(id);
      assert.deepEqual(await viewers(id), []);
    });
  }

  test('one asked by name saying 不方便 ends it', async () => {
    await church();
    const id = await cover('mei');
    await answer(id, 'mei', false);
    await sync(id);
    assert.deepEqual(await viewers(id), []);
  });

  test('still there three days before and on the day', async () => {
    await church();
    const id = await cover();
    setNow(new Date('2026-11-15T09:00:00+08:00'));
    await sync(id);
    assert.deepEqual(await viewers(id), ['lead']);
  });

  test('again changes nothing', async () => {
    await church();
    const id = await cover();
    const at = async () => (await C(`openCovers/${id}_lead`).get()).updateTime!.toMillis();
    const was = await at();
    assert.deepEqual(await sync(id), { put: 0, removed: 0 });
    assert.equal(await at(), was);
  });
});

describe('members and rosters changing (openCovers triggers)', () => {
  test('a lead no longer one: whoever is now; one added sees it', async () => {
    await church();
    const id = await cover();
    await member('lead', () => C('members/lead').update({ leadTypes: [] }));
    assert.deepEqual(await viewers(id), ['boss', 'office']);
    await member('hao', () => C('members/hao').update({ leadDuties: ['sunday/司琴'] }));
    await answer(id, 'hao', false);
    await sync(id);
    assert.deepEqual(await viewers(id), ['hao']);
  });

  test('one who left the church reads none, and another takes over', async () => {
    await church();
    const id = await cover();
    await member('lead', () => C('members/lead').delete());
    assert.deepEqual(await viewers(id), ['boss', 'office']);
    await member('boss', () => C('members/boss').delete());
    assert.deepEqual(await viewers(id), ['office']);
  });

  test('a change to nothing the list turns on writes nothing', async () => {
    await church();
    const id = await cover();
    await C('openCovers/' + `${id}_lead`).delete();
    await member('lead', () => C('members/lead').update({ reminderHour: 8 }));
    assert.deepEqual(await viewers(id), []);
  });

  test('沒有聚會 marked and unmarked', async () => {
    await church();
    const id = await cover();
    const roster = () => C('rosters/2026-11-15_sunday').get();
    const write = async (noService: boolean) => {
      const before = await roster();
      await day('2026-11-15', [duty('司琴', ['王小明'])], { noService });
      await onCoversRosterWritten(deps, 'C1', before, await roster());
    };
    await write(true);
    assert.deepEqual(await viewers(id), []);
    await write(false);
    assert.deepEqual(await viewers(id), ['lead']);
  });
});

/** 司琴 on 11/15 written as [people], and what the trigger voids or reopens: the write itself, to run when it pleases. */
async function write(people: string[]) {
  const ref = C('rosters/2026-11-15_sunday');
  const before = await ref.get();
  await day('2026-11-15', [duty('司琴', people)]);
  const after = await ref.get();
  return () => voidStaleSwaps(deps, 'C1', ref.id, { before, after });
}

describe('復原 of the change that voided a 找人代 opens it again', () => {
  async function voided() {
    await church();
    const id = await cover();
    await (await write(['陳志豪']))();
    assert.equal((await request(id)).status, 'voided');
    return id;
  }

  test('who asked put back: open, the row back, nobody asked again', async () => {
    const id = await voided();
    const told = push.sent.length;
    const undo = await write(['王小明']);
    await undo();
    await undo();
    assert.equal((await request(id)).status, 'open');
    assert.equal(push.sent.length, told);
    await sync(id);
    assert.deepEqual(await viewers(id), ['lead']);
    // And voided and taken back once more.
    await (await write(['陳志豪']))();
    await (await write(['王小明']))();
    assert.equal((await request(id)).status, 'open');
  });

  test('the voiding run again changes nothing', async () => {
    await church();
    const id = await cover();
    const change = await write(['陳志豪']);
    await change();
    await change();
    await (await write(['王小明']))();
    assert.equal((await request(id)).status, 'open');
  });

  test('the put back heard before the change: never void', async () => {
    await church();
    const id = await cover();
    const change = await write(['陳志豪']);
    const undo = await write(['王小明']);
    await undo();
    await change();
    assert.equal((await request(id)).status, 'open');
  });

  test('not after another change to the duty in between', async () => {
    const id = await voided();
    await (await write(['李美玉']))();
    await (await write(['王小明']))();
    assert.equal((await request(id)).status, 'voided');
  });

  test('another duty changed in between is no matter', async () => {
    const id = await voided();
    const ref = C('rosters/2026-11-15_sunday');
    const before = await ref.get();
    await day('2026-11-15', [duty('司琴', ['陳志豪']), duty('招待', ['李美玉'])]);
    await voidStaleSwaps(deps, 'C1', ref.id, { before, after: await ref.get() });
    const again = await ref.get();
    await day('2026-11-15', [duty('司琴', ['王小明']), duty('招待', ['李美玉'])]);
    await voidStaleSwaps(deps, 'C1', ref.id, { before: again, after: await ref.get() });
    assert.equal((await request(id)).status, 'open');
  });

  /** [minutes] after the clock every test starts on. */
  const later = (minutes: number) => setNow(new Date(Date.parse('2026-11-02T10:00:00+08:00') + minutes * 60_000));

  test('put back within 復原\'s ten minutes: open', async () => {
    const id = await voided();
    later(10);
    await (await write(['王小明']))();
    assert.equal((await request(id)).status, 'open');
  });

  test('put back later than that: stays void, and no longer watched for', async () => {
    const id = await voided();
    later(11);
    await (await write(['王小明']))();
    const req = await request(id);
    assert.equal(req.status, 'voided');
    assert.equal(req.undo, undefined);
  });

  test('three quick writes heard late leave nothing to reopen later', async () => {
    await church();
    const id = await cover();
    const first = await write(['陳志豪']);
    await first();
    // Two more before either is heard: neither is the 復原 of the first.
    const second = await write(['李美玉']);
    const third = await write(['王小明']);
    await second();
    await third();
    assert.equal((await request(id)).status, 'voided');
    later(60);
    await (await write(['陳志豪']))();
    await (await write(['王小明']))();
    const req = await request(id);
    assert.equal(req.status, 'voided');
    assert.equal(req.undo, undefined);
  });

  test('not once the day has gone by', async () => {
    await church();
    const id = await cover();
    setNow(new Date('2026-11-15T23:55:00+08:00'));
    await (await write(['陳志豪']))();
    setNow(new Date('2026-11-16T00:01:00+08:00'));
    await (await write(['王小明']))();
    assert.equal((await request(id)).status, 'voided');
  });

  test('not when they have asked again since', async () => {
    const id = await voided();
    await C('swapRequests/later').set({ ...(await request(id)), status: 'withdrawn', createdAt: new Date('2030-01-01') });
    await (await write(['王小明']))();
    assert.equal((await request(id)).status, 'voided');
  });

  test('not one voided another way', async () => {
    await church();
    const id = await cover();
    await day('2026-11-15', [duty('司琴', ['陳志豪'])]);
    await assert.rejects(answer(id, 'mei', true));
    assert.equal((await request(id)).status, 'voided');
    await (await write(['王小明']))();
    assert.equal((await request(id)).status, 'voided');
  });

  test('taking it (我來) and 復原 are as before', async () => {
    await church();
    const id = await cover();
    await answer(id, 'mei', true);
    await undoSwap(d(), caller('mei'), { churchId: 'C1', id });
    assert.equal((await request(id)).status, 'open');
  });
});

describe('the backfill of those open already (scripts/backfill-open-covers.ts)', () => {
  test('one church with --church; a flag left without its value stops it, not all churches', () => {
    assert.deepEqual(backfillArgs(['--project', 'p', '--church', 'C1', '--apply']), { project: 'p', church: 'C1', apply: true });
    assert.deepEqual(backfillArgs(['--project', 'p']), { project: 'p', church: undefined, apply: false });
    for (const argv of [['--church'], ['--church', '--apply'], ['--church', ''], ['--project', '--apply']]) {
      assert.throws(() => backfillArgs(argv), /needs a value/, argv.join(' '));
    }
  });

  test('looks without writing, then writes, then has nothing left', async () => {
    await church();
    const { id } = await askCover(d(), caller('wang'), { churchId: 'C1', serviceId: 'sunday', dateKey: '2026-11-15', duty: '司琴' });
    assert.deepEqual(await planOpenCovers(deps, [], false), { churches: 1, put: 1, removed: 0 });
    assert.deepEqual(await viewers(id), []);
    assert.deepEqual(await planOpenCovers(deps, ['C1'], true), { churches: 1, put: 1, removed: 0 });
    assert.deepEqual(await viewers(id), ['lead']);
    assert.deepEqual(await planOpenCovers(deps, [], true), { churches: 1, put: 0, removed: 0 });
  });
});
