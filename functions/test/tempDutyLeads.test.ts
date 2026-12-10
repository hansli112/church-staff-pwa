import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';

import { revokeOverDutyLeads } from '../src/tempDutyLeads.js';
import { clearFirestore, db, deps, seedChurch, setNow } from './support.js';

const media = { kind: 'lead', ministry: 'media' };
const lead = (duty: string, service = 'sunday') => ({ kind: 'dutyLead', service, duty });

async function member(fields: Record<string, unknown>) {
  await seedChurch('C1', { admin: 'admin', media: 'staff' });
  await db.doc('churches/C1/members/media').update({ leadMinistries: ['media'], ...fields });
}
const read = async () => (await db.doc('churches/C1/members/media').get()).data()!;

beforeEach(clearFirestore);

test('a duty led for one day is taken back once the day is over (church time), the rest kept', async () => {
  await member({
    identities: [media, lead('攝影')],
    leadDuties: ['sunday/攝影'],
    tempDutyLeads: { 'sunday/攝影': '2030-10-06' },
    tempDutyLeadsEnd: '2030-10-06',
  });
  setNow(new Date('2030-10-07T00:30:00+08:00'));
  await revokeOverDutyLeads(deps);
  const m = await read();
  assert.deepEqual(m.identities, [media]);
  assert.deepEqual(m.leadDuties, []);
  assert.deepEqual(m.leadMinistries, ['media']);
  assert.equal(m.tempDutyLeads, undefined);
  assert.equal(m.tempDutyLeadsEnd, undefined);
});

test('not on the day itself, and not before it', async () => {
  await member({
    identities: [media, lead('攝影')],
    leadDuties: ['sunday/攝影'],
    tempDutyLeads: { 'sunday/攝影': '2030-10-06' },
    tempDutyLeadsEnd: '2030-10-06',
  });
  setNow(new Date('2030-10-06T23:30:00+08:00'));
  await revokeOverDutyLeads(deps);
  assert.deepEqual((await read()).leadDuties, ['sunday/攝影']);
});

test('a duty an admin gave (nothing noted) is never taken back', async () => {
  await member({ identities: [media, lead('攝影')], leadDuties: ['sunday/攝影'] });
  setNow(new Date('2031-01-01T10:00:00+08:00'));
  await revokeOverDutyLeads(deps);
  const m = await read();
  assert.deepEqual(m.identities, [media, lead('攝影')]);
  assert.deepEqual(m.leadDuties, ['sunday/攝影']);
});

test('several: only those whose last day is over go, the next one to end is noted', async () => {
  await member({
    identities: [media, lead('攝影'), lead('直播', 'youth'), lead('音控')],
    leadDuties: ['sunday/攝影', 'youth/直播', 'sunday/音控'],
    tempDutyLeads: { 'sunday/攝影': '2030-10-13', 'youth/直播': '2030-10-06' },
    tempDutyLeadsEnd: '2030-10-06',
  });
  setNow(new Date('2030-10-10T10:00:00+08:00'));
  await revokeOverDutyLeads(deps);
  const m = await read();
  assert.deepEqual(m.identities, [media, lead('攝影'), lead('音控')]);
  assert.deepEqual(m.leadDuties, ['sunday/攝影', 'sunday/音控']);
  assert.deepEqual(m.tempDutyLeads, { 'sunday/攝影': '2030-10-13' });
  assert.equal(m.tempDutyLeadsEnd, '2030-10-13');
});

test('run again: nothing changes, and a note of a duty already gone is only cleared', async () => {
  await member({
    identities: [media],
    leadDuties: [],
    tempDutyLeads: { 'sunday/攝影': '2030-10-06' },
    tempDutyLeadsEnd: '2030-10-06',
  });
  setNow(new Date('2030-10-08T10:00:00+08:00'));
  await revokeOverDutyLeads(deps);
  const once = await read();
  await revokeOverDutyLeads(deps);
  assert.deepEqual(await read(), once);
  assert.deepEqual(once.identities, [media]);
  assert.equal(once.tempDutyLeads, undefined);
});

const planned = (dateKey: string, role: string, type = 'sunday') =>
  db.doc(`churches/C1/rosters/${dateKey}_${type}`).set({ type, dateKey, duties: [{ role, people: ['美玉'] }], events: [] });

test('a later day someone else put the name on keeps it, the note moves to that day', async () => {
  await member({
    identities: [media, lead('攝影')],
    leadDuties: ['sunday/攝影'],
    tempDutyLeads: { 'sunday/攝影': '2030-10-06' },
    tempDutyLeadsEnd: '2030-10-06',
  });
  await planned('2030-10-20', '攝影');
  await planned('2030-10-13', '攝影');
  await planned('2030-10-27', '音控');
  setNow(new Date('2030-10-08T10:00:00+08:00'));
  await revokeOverDutyLeads(deps);
  const m = await read();
  assert.deepEqual(m.identities, [media, lead('攝影')]);
  assert.deepEqual(m.leadDuties, ['sunday/攝影']);
  assert.deepEqual(m.tempDutyLeads, { 'sunday/攝影': '2030-10-20' });
  assert.equal(m.tempDutyLeadsEnd, '2030-10-20');
});

test('the same name in another service, or only on days already over, does not keep it', async () => {
  await member({
    identities: [media, lead('攝影')],
    leadDuties: ['sunday/攝影'],
    tempDutyLeads: { 'sunday/攝影': '2030-10-06' },
    tempDutyLeadsEnd: '2030-10-06',
  });
  await planned('2030-10-20', '攝影', 'youth');
  await planned('2030-10-01', '攝影');
  setNow(new Date('2030-10-08T10:00:00+08:00'));
  await revokeOverDutyLeads(deps);
  assert.deepEqual((await read()).identities, [media]);
});
