import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { fillOffering } from '../src/offering.js';
import { caller, clearFirestore, db, deps, rejectsWith, seedChurch, setNow } from './support.js';

// Sunday 2026-10-18, evening.
const today = '2026-10-18';
const key = 'service:sunday';

async function church(extra: Record<string, unknown> = { offeringSince: '2026-10-01' }) {
  await seedChurch('C1', { pastor: 'admin', office: 'staff', filler: 'staff', plain: 'staff', money: 'staff' }, extra);
  await db.doc('churches/C1/settings/offering').set({
    categories: [{ id: 'a', name: '十一奉獻', order: 0 }, { id: 'b', name: '感恩', order: 1 }],
    currency: 'TWD',
    finance: ['money'],
    officeSees: false,
  });
  await db.doc(`churches/C1/offerings/${key}`).set({ fillers: ['filler'] });
}

const fill = (uid: string, extra: Record<string, unknown> = {}) =>
  fillOffering(deps, caller(uid), { churchId: 'C1', key, day: today, amounts: { a: 1000, b: 250 }, ...extra });

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-10-18T21:00:00+08:00'));
});

describe('fillOffering', () => {
  test('a filler writes the amounts and an amount-free marker', async () => {
    await church();
    await fill('filler', { confirmedBy: '王弟兄' });
    const day = (await db.doc(`churches/C1/offerings/${key}/days/${today}`).get()).data()!;
    assert.deepEqual(day.amounts, { a: 1000, b: 250 });
    assert.equal(day.confirmedBy, '王弟兄');
    assert.equal(day.by, 'filler');
    const marker = (await db.doc(`churches/C1/offerings/${key}/filled/${today}`).get()).data()!;
    assert.equal(marker.by, 'filler');
    assert.equal(marker.amounts, undefined);
  });

  test('一次沒收奉獻 is recorded as none', async () => {
    await church();
    await fillOffering(deps, caller('filler'), { churchId: 'C1', key, day: today, none: true });
    const marker = (await db.doc(`churches/C1/offerings/${key}/filled/${today}`).get()).data()!;
    assert.equal(marker.none, true);
  });

  test('a viewer (財務) may fill any past day, a filler only this week', async () => {
    await church();
    await fill('money', { day: '2026-09-01' });
    await rejectsWith(fill('filler', { day: '2026-09-01' }), 'permissionDenied');
    await rejectsWith(fill('filler', { day: '2026-10-25' }), 'permissionDenied');
  });

  test('admin, 牧者 and 財務 may fill; 行政 only with the switch on; others never', async () => {
    await church();
    await fill('pastor');
    await fill('money');
    await rejectsWith(fill('office'), 'permissionDenied');
    await rejectsWith(fill('plain'), 'permissionDenied');
    await db.doc('churches/C1/members/office').update({ groups: ['roster-editors'] });
    await rejectsWith(fill('office'), 'permissionDenied');
    await db.doc('churches/C1/settings/offering').update({ officeSees: true });
    await fill('office');
  });

  test('fails when the church has not turned 奉獻統計 on', async () => {
    await church({});
    await rejectsWith(fill('filler'), 'unknown');
  });

  test('rejects an unknown category, a negative or too large amount, a long 確認的人', async () => {
    await church();
    await rejectsWith(fill('filler', { amounts: { zzz: 1 } }), 'unknown');
    await rejectsWith(fill('filler', { amounts: { a: -1 } }), 'unknown');
    await rejectsWith(fill('filler', { amounts: { a: 1e12 + 1 } }), 'unknown');
    await rejectsWith(fill('filler', { amounts: { a: 1.5 } }), 'unknown');
    await rejectsWith(fill('filler', { confirmedBy: 'x'.repeat(41) }), 'unknown');
  });

  test('clear removes both the amounts and the marker', async () => {
    await church();
    await fill('filler');
    await fillOffering(deps, caller('filler'), { churchId: 'C1', key, day: today, clear: true });
    assert.equal((await db.doc(`churches/C1/offerings/${key}/days/${today}`).get()).exists, false);
    assert.equal((await db.doc(`churches/C1/offerings/${key}/filled/${today}`).get()).exists, false);
  });
});
