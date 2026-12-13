import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';

import { setMinistryColor } from '../src/ministries.js';
import { caller, clearFirestore, db, deps, rejectsWith, seedChurch } from './support.js';

// 顏色 on a 事工's page (2026-12-06): its 負責人 or an admin picks it.
async function church() {
  await seedChurch('C1', { admin: 'admin', lead: 'staff', other: 'staff' });
  await seedChurch('C2', { stranger: 'staff' });
  await db.doc('churches/C1/members/lead').update({ leadMinistries: ['media'] });
  await db.doc('churches/C1/members/other').update({ leadMinistries: ['worship'] });
  await db.doc('churches/C1/settings/ministries').set({
    ministries: [{ id: 'media', name: '多媒體', color: 0 }, { id: 'worship', name: '敬拜團' }],
    ids: ['media', 'worship'],
  });
}

const ministries = async () => (await db.doc('churches/C1/settings/ministries').get()).data()!;

beforeEach(clearFirestore);

test("a 事工's 負責人 picks its color, and nothing else of it changes", async () => {
  await church();
  await setMinistryColor(deps, caller('lead'), { churchId: 'C1', id: 'media', color: 4 });
  const after = await ministries();
  assert.deepEqual(after.ministries, [{ id: 'media', name: '多媒體', color: 4 }, { id: 'worship', name: '敬拜團' }]);
  assert.deepEqual(after.ids, ['media', 'worship']);
});

test('an admin picks any 事工 its color, one that had none too', async () => {
  await church();
  await setMinistryColor(deps, caller('admin'), { churchId: 'C1', id: 'worship', color: 5 });
  assert.deepEqual((await ministries()).ministries[1], { id: 'worship', name: '敬拜團', color: 5 });
});

test("not another 事工's 負責人, nor a stranger", async () => {
  await church();
  await rejectsWith(setMinistryColor(deps, caller('other'), { churchId: 'C1', id: 'media', color: 2 }), 'permissionDenied');
  await rejectsWith(setMinistryColor(deps, caller('stranger'), { churchId: 'C1', id: 'media', color: 2 }), 'permissionDenied');
  assert.equal((await ministries()).ministries[0].color, 0);
});

test('a new color (index 6 to 9) is picked as any other', async () => {
  await church();
  await setMinistryColor(deps, caller('admin'), { churchId: 'C1', id: 'media', color: 9 });
  assert.equal((await ministries()).ministries[0].color, 9);
});

test('only one of the ten colors, of a 事工 that is there', async () => {
  await church();
  for (const color of [10, -1, 1.5, '1', null]) {
    await rejectsWith(setMinistryColor(deps, caller('admin'), { churchId: 'C1', id: 'media', color }), 'unknown');
  }
  await rejectsWith(setMinistryColor(deps, caller('admin'), { churchId: 'C1', id: 'gone', color: 1 }), 'notFound');
});
