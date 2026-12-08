import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';

import { applyLeadStaff, planLeadStaff } from '../scripts/backfill-lead-staff.js';
import { clearFirestore, db, seedChurch } from './support.js';

beforeEach(clearFirestore);

test('those who led before are added to what they lead, once, and nothing else changes (2026-12-08)', async () => {
  await seedChurch('C1', { mei: 'staff', hao: 'staff', john: 'staff', lee: 'staff' });
  await db.doc('churches/C1/settings/services').set({ services: [{ id: 'sunday', name: '主日崇拜' }], ids: ['sunday'] });
  await db.doc('churches/C1/settings/ministries').set({ ministries: [{ id: 'media', name: '多媒體' }], ids: ['media', 'gone'] });
  await db.doc('churches/C1/smallGroups/joy').set({ name: '喜樂小組', service: 'sunday' });
  await db.doc('churches/C1/members/mei').update({
    identities: [{ kind: 'lead', ministry: 'media' }, { kind: 'lead', ministry: 'gone' }, { kind: 'lead', smallGroup: 'joy' }],
    leadMinistries: ['media', 'gone'],
    leadSmallGroups: ['joy'],
    smallGroups: ['joy'],
  });
  await db.doc('churches/C1/members/hao').update({
    leadTypes: ['sunday'],
    identities: [{ kind: 'pastor', services: ['sunday'] }],
    zones: [{ serviceType: 'sunday', duties: ['司琴'], smallGroups: [] }],
    zoneTypes: ['sunday'],
  });
  await db.doc('churches/C1/members/john').update({ identities: [{ kind: 'lead', service: 'sunday' }], leadTypes: ['sunday'] });
  await db.doc('churches/C1/members/lee').update({ identities: [{ kind: 'dutyLead', service: 'sunday', duty: '攝影' }], leadDuties: ['sunday/攝影'] });

  const plan = await planLeadStaff(db, ['C1']);
  assert.deepEqual(plan.map((p) => p.path).sort(), ['churches/C1/members/john', 'churches/C1/members/lee', 'churches/C1/members/mei']);
  await applyLeadStaff(db, plan);

  const mei = (await db.doc('churches/C1/members/mei').get()).data()!;
  assert.deepEqual(mei.ministryStaff, ['media'], 'a 事工 gone is skipped');
  assert.deepEqual(mei.smallGroups, ['joy'], 'already in it, once');
  const john = (await db.doc('churches/C1/members/john').get()).data()!;
  assert.deepEqual(john.zones, [{ serviceType: 'sunday', duties: [], smallGroups: [] }]);
  assert.deepEqual(john.zoneTypes, ['sunday']);
  const lee = (await db.doc('churches/C1/members/lee').get()).data()!;
  assert.deepEqual(lee.zones, [{ serviceType: 'sunday', duties: ['攝影'], smallGroups: [] }], 'on the duty list, a 同工 of the service');
  assert.deepEqual((await db.doc('churches/C1/members/hao').get()).get('zones'), [{ serviceType: 'sunday', duties: ['司琴'], smallGroups: [] }]);
  assert.deepEqual(await planLeadStaff(db), [], 'nothing left, and it may run again');
});
