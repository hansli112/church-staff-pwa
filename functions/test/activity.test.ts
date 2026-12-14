import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { Timestamp } from 'firebase-admin/firestore';

import { forgetActivity, mondayOf, onAttendanceFilled, onGroupJoined, onRosterEdited, onSeenChanged, readWeek, recordAction } from '../src/activity.js';
import { clearFirestore, db, deps, setNow } from './support.js';

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-12-09T10:00:00+08:00')); // Wednesday
});

const doc = async (week: string, uid: string) => (await db.doc(`activity/${week}/people/${uid}`).get()).data();

describe('每人每週紀錄 (activity)', () => {
  test('a week runs Monday to Sunday', () => {
    assert.equal(mondayOf('2026-12-07'), '2026-12-07');
    assert.equal(mondayOf('2026-12-13'), '2026-12-07');
    assert.equal(mondayOf('2026-12-14'), '2026-12-14');
    assert.equal(mondayOf('2027-01-01'), '2026-12-28');
  });

  test('an action is kept under the Monday of the day it was done, with its church', async () => {
    await recordAction(deps, 'mei', 'C1', 'report');
    await recordAction(deps, 'mei', 'C2', 'report');
    await recordAction(deps, 'mei', 'C1', 'swap');
    const d = (await doc('2026-12-07', 'mei'))!;
    assert.deepEqual([...d.acts.report].sort(), ['C1', 'C2']);
    assert.deepEqual(d.acts.swap, ['C1']);
    assert.equal(d.opened, undefined);
  });

  test('doing the same again changes nothing: a retried trigger is safe', async () => {
    await recordAction(deps, 'mei', 'C1', 'edit');
    await recordAction(deps, 'mei', 'C1', 'edit');
    assert.deepEqual((await doc('2026-12-07', 'mei'))!.acts.edit, ['C1']);
  });

  test('it expires about a year after the week, for the TTL policy', async () => {
    await recordAction(deps, 'mei', 'C1', 'edit');
    const at = (await doc('2026-12-07', 'mei'))!.expireAt.toDate() as Date;
    const days = (at.getTime() - new Date('2026-12-07T00:00:00+08:00').getTime()) / 86400e3;
    assert.ok(days >= 365 && days <= 400, String(days));
  });

  test('a failed record never fails what the person did', async () => {
    const broken = { ...deps, db: { doc: () => { throw new Error('down'); } } as unknown as typeof db };
    await recordAction(broken, 'mei', 'C1', 'edit');
  });

  test('opening: the day seenOn names, in the week of that day', async () => {
    const snap = async (seenOn: string | undefined) => {
      await db.doc('users/mei').set(seenOn ? { name: 'm', seenOn } : { name: 'm' });
      return db.doc('users/mei').get();
    };
    const before = await snap('2026-12-06');
    const after = await snap('2026-12-09');
    await onSeenChanged(deps, 'mei', before, after);
    await onSeenChanged(deps, 'mei', after, after);
    assert.deepEqual((await doc('2026-12-07', 'mei'))!.opened, ['2026-12-09']);
    assert.equal(await doc('2026-11-30', 'mei'), undefined, 'only the change is recorded, not the day before');
  });

  test('opening: a first seenOn is recorded, a doc with none is not', async () => {
    await db.doc('users/mei').set({ name: 'm' });
    const none = await db.doc('users/mei').get();
    await db.doc('users/mei').set({ name: 'm', seenOn: '2026-12-13' });
    const sunday = await db.doc('users/mei').get();
    await onSeenChanged(deps, 'mei', sunday, none);
    assert.equal(await doc('2026-12-07', 'mei'), undefined);
    await onSeenChanged(deps, 'mei', none, sunday);
    assert.deepEqual((await doc('2026-12-07', 'mei'))!.opened, ['2026-12-13']);
  });

  test('joining a 小組: recorded for who made the change, never for who was added', async () => {
    const member = async (smallGroups: string[]) => {
      await db.doc('churches/C1/members/mei').set({ uid: 'mei', smallGroups });
      return db.doc('churches/C1/members/mei').get();
    };
    const a = await member(['g1']);
    const b = await member(['g1']);
    await onGroupJoined(deps, 'C1', 'boss', a, b);
    assert.equal(await doc('2026-12-07', 'boss'), undefined, 'nothing new');
    const c = await member([]);
    await onGroupJoined(deps, 'C1', 'boss', a, c);
    assert.equal(await doc('2026-12-07', 'boss'), undefined, 'left');
    await onGroupJoined(deps, 'C1', undefined, c, a);
    assert.equal(await doc('2026-12-07', 'mei'), undefined, 'the backend wrote it: its callable records the caller');
    await onGroupJoined(deps, 'C1', 'boss', c, a);
    assert.deepEqual((await doc('2026-12-07', 'boss'))!.acts.joinGroup, ['C1']);
    assert.equal(await doc('2026-12-07', 'mei'), undefined, 'the one added did nothing');
  });

  test('the first record marks when records began, and the mark stays', async () => {
    await recordAction(deps, 'mei', 'C1', 'report');
    setNow(new Date('2026-12-16T10:00:00+08:00'));
    await recordAction(deps, 'mei', 'C1', 'swap');
    assert.equal((await db.doc('activity/started').get()).get('on'), '2026-12-09');
  });

  test('forgetting a person takes their records of every week, and no one else\'s', async () => {
    await recordAction(deps, 'mei', 'C1', 'report');
    await recordAction(deps, 'hao', 'C1', 'report');
    setNow(new Date('2026-11-04T10:00:00+08:00'));
    await recordAction(deps, 'mei', 'C1', 'edit');
    await db.doc('users/mei').set({ seenOn: '2026-10-21' });
    await onSeenChanged(deps, 'mei', undefined, await db.doc('users/mei').get());
    setNow(new Date('2026-12-09T10:00:00+08:00'));
    await forgetActivity(deps, 'mei');
    assert.equal(await doc('2026-12-07', 'mei'), undefined);
    assert.equal(await doc('2026-11-02', 'mei'), undefined);
    assert.equal(await doc('2026-10-19', 'mei'), undefined);
    assert.ok(await doc('2026-12-07', 'hao'));
  });

  test('a week is read as who did what', async () => {
    await recordAction(deps, 'mei', 'C1', 'report');
    await db.doc('users/hao').set({ seenOn: '2026-12-08' });
    await onSeenChanged(deps, 'hao', undefined, await db.doc('users/hao').get());
    const week = await readWeek(deps, '2026-12-07');
    assert.deepEqual([...week.keys()].sort(), ['hao', 'mei']);
    assert.deepEqual(week.get('mei'), { opened: false, acts: { report: ['C1'] } });
    assert.deepEqual(week.get('hao'), { opened: true, acts: {} });
    assert.equal((await readWeek(deps, '2026-11-30')).size, 0);
  });

  describe('a roster written in the app', () => {
    const roster = async (id: string, data: Record<string, unknown> | null) => {
      const ref = db.doc(`churches/C1/rosters/${id}`);
      if (data) await ref.set(data); else await ref.delete();
      return ref.get();
    };
    const duties = (people: string[]) => ({ duties: [{ role: '司琴', people, uids: {} }] });

    test('changing its duties is the editor arranging it', async () => {
      const before = await roster('2026-12-13_sunday', duties(['A']));
      const after = await roster('2026-12-13_sunday', duties(['A', 'B']));
      await onRosterEdited(deps, 'C1', 'mei', before, after);
      assert.deepEqual((await doc('2026-12-07', 'mei'))!.acts.edit, ['C1']);
    });

    test('not a write that left the duties as they were, a delete, nor the backend', async () => {
      const a = await roster('2026-12-13_sunday', { ...duties(['A']), note: 1 });
      const b = await roster('2026-12-13_sunday', { ...duties(['A']), note: 2 });
      await onRosterEdited(deps, 'C1', 'mei', a, b);
      await onRosterEdited(deps, 'C1', 'mei', b, await roster('2026-12-13_sunday', null));
      await onRosterEdited(deps, 'C1', undefined, a, await roster('2026-12-13_sunday', duties(['Z'])));
      assert.equal(await doc('2026-12-07', 'mei'), undefined);
    });

    test('an event made is arranged too, though it has no duties yet', async () => {
      await onRosterEdited(deps, 'C1', 'mei', undefined, await roster('ev_abc', { title: '福音聚會' }));
      assert.deepEqual((await doc('2026-12-07', 'mei'))!.acts.edit, ['C1']);
    });

    test('a roster the backend wrote for an editor says so (editedBy), as editLedDuties does', async () => {
      const before = await roster('2026-12-13_sunday', duties(['A']));
      const at = Timestamp.fromDate(new Date('2026-12-09T10:00:00+08:00'));
      const after = await roster('2026-12-13_sunday', { ...duties(['A', 'B']), updatedAt: at, editedBy: { uid: 'lead', at } });
      await onRosterEdited(deps, 'C1', undefined, before, after);
      assert.deepEqual((await doc('2026-12-07', 'lead'))!.acts.edit, ['C1']);
    });
  });

  describe('attendance filled in the app', () => {
    const day = async (data: Record<string, unknown> | null) => {
      const ref = db.doc('churches/C1/attendance/service:sunday/days/2026-12-13');
      if (data) await ref.set(data); else await ref.delete();
      return ref.get();
    };

    test('a count or 這次沒聚會 is a report by whoever wrote it', async () => {
      await onAttendanceFilled(deps, 'C1', 'mei', await day({ count: 40, by: 'mei' }));
      await onAttendanceFilled(deps, 'C1', 'hao', await day({ none: true, by: 'hao' }));
      assert.deepEqual((await doc('2026-12-07', 'mei'))!.acts.report, ['C1']);
      assert.deepEqual((await doc('2026-12-07', 'hao'))!.acts.report, ['C1']);
    });

    test('not a day cleared, nor one the backend wrote', async () => {
      await onAttendanceFilled(deps, 'C1', 'mei', await day(null));
      await onAttendanceFilled(deps, 'C1', undefined, await day({ count: 40, by: 'mei' }));
      assert.equal(await doc('2026-12-07', 'mei'), undefined);
    });
  });
});
