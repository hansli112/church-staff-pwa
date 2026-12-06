import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';

import { applyLegacyMinistries, planLegacyMinistries } from '../scripts/clear-legacy-ministries.js';
import { clearFirestore, db, seedChurch } from './support.js';

beforeEach(clearFirestore);

test('the old ministries field is dropped from members and pending members, nothing else touched', async () => {
  await seedChurch('C1', { admin: 'admin', mei: 'staff', hao: 'staff' });
  await seedChurch('C2', { other: 'staff' });
  await db.doc('churches/C1/members/mei').update({ ministries: ['worship'], ministryStaff: ['media'] });
  await db.doc('churches/C1/members/hao').update({ ministries: [] });
  await db.doc('churches/C1/pendingMembers/p1').set({ name: '陳小華', ministries: ['worship'], ministryStaff: [] });
  await db.doc('churches/C2/members/other').update({ ministries: ['x'] });

  const paths = await planLegacyMinistries(db, ['C1']);
  assert.deepEqual([...paths].sort(), [
    'churches/C1/members/hao',
    'churches/C1/members/mei',
    'churches/C1/pendingMembers/p1',
  ]);
  await applyLegacyMinistries(db, paths);

  const mei = (await db.doc('churches/C1/members/mei').get()).data()!;
  assert.equal('ministries' in mei, false);
  assert.deepEqual(mei.ministryStaff, ['media'], 'the new list stays');
  assert.equal('ministries' in (await db.doc('churches/C1/pendingMembers/p1').get()).data()!, false);
  assert.deepEqual((await db.doc('churches/C2/members/other').get()).get('ministries'), ['x'], 'another church stays');
  assert.deepEqual(await planLegacyMinistries(db, ['C1']), [], 'nothing left');
  assert.deepEqual(await planLegacyMinistries(db), ['churches/C2/members/other'], 'all churches when none is named');
});
