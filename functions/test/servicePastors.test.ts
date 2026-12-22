import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { FieldValue } from 'firebase-admin/firestore';

import { claimPending, mergePending } from '../src/claim.js';
import { withIdentities, type Identity } from '../src/identities.js';
import { powersOf } from '../src/powers.js';
import { setServicePastor } from '../src/servicePastors.js';
import { onIdentitiesGiven, onPastorMade } from '../src/triggers.js';
import { caller, clearFirestore, db, deps, fakePush, recordWrites, rejectsWith, seedChurch } from './support.js';

// Taking a service off a 牧者, and giving it back (setServicePastor).

const ids = ['sunday', 'youth', 'old'];
const doc = (uid: string) => db.doc(`churches/C1/members/${uid}`);
const pendingDoc = (id: string) => db.doc(`churches/C1/pendingMembers/${id}`);
const get = async (uid: string) => (await doc(uid).get()).data()!;
const pastor = (more: Record<string, unknown> = {}) => ({ groups: ['pastors'], identities: [{ kind: 'pastor' }], leadTypes: [], ...more });
const partly = (services: string[], more: Record<string, unknown> = {}) => ({ identities: [{ kind: 'pastor', services }], leadTypes: services, ...more });
const set = (uid: string, service: string, leads: boolean, more: Record<string, unknown> = {}, by = 'admin') =>
  setServicePastor(deps, caller(by), { churchId: 'C1', uid, service, leads, ...more });

beforeEach(async () => {
  await clearFirestore();
  await seedChurch('C1', { admin: 'admin', p: 'staff', other: 'staff' });
  await db.doc('churches/C1/settings/services').set({ services: [{ id: 'sunday', name: '主日' }, { id: 'youth', name: '青年' }], ids });
});

describe('setServicePastor', () => {
  test('takes a service off, and gives it back; the last one off, still a 牧者', async () => {
    await doc('p').update(pastor());
    assert.deepEqual(await set('p', 'youth', false), { wasLead: false });
    assert.deepEqual((await get('p')).pastorOff, ['youth']);
    await set('p', 'sunday', false);
    assert.deepEqual((await get('p')).pastorOff, ['youth', 'sunday']);
    assert.deepEqual((await get('p')).identities, [{ kind: 'pastor' }]);
    assert.deepEqual((await get('p')).groups, ['pastors']);
    await set('p', 'sunday', false);
    assert.deepEqual((await get('p')).pastorOff, ['youth', 'sunday'], 'twice is once');
    await set('p', 'youth', true);
    assert.deepEqual((await get('p')).pastorOff, ['sunday']);
  });

  test('one who is its 負責人 too is taken off both in one write, and put back as both', async () => {
    await doc('p').update(pastor({
      identities: [{ kind: 'pastor' }, { kind: 'lead', service: 'youth' }, { kind: 'lead', service: 'sunday' }, { kind: 'dutyLead', service: 'youth', duty: '攝影' }],
      leadTypes: ['youth', 'sunday'], leadDuties: ['youth/攝影'],
    }));
    const writes = await recordWrites(async () => assert.deepEqual(await set('p', 'youth', false), { wasLead: true }));
    assert.equal(writes.filter((w) => w.path === 'churches/C1/members/p').length, 1);
    const off = await get('p');
    assert.deepEqual(off.pastorOff, ['youth']);
    assert.deepEqual(off.identities, [{ kind: 'pastor' }, { kind: 'lead', service: 'sunday' }, { kind: 'dutyLead', service: 'youth', duty: '攝影' }]);
    assert.deepEqual(off.leadTypes, ['sunday']);
    assert.deepEqual(off.leadDuties, ['youth/攝影'], 'a duty of it stays');
    assert.equal(powersOf(off, []).leadsService('youth'), false);

    await set('p', 'youth', true, { lead: true });
    const back = await get('p');
    assert.deepEqual(back.pastorOff, []);
    assert.deepEqual(new Set(back.leadTypes), new Set(['sunday', 'youth']));
    assert.ok(back.identities.some((i: Identity) => i.kind === 'lead' && 'service' in i && i.service === 'youth'));
  });

  test('one of given services, as an older app wrote them, becomes the one kind, leading no more than before', async () => {
    await doc('p').update(partly(['sunday', 'youth']));
    await set('p', 'youth', false);
    const m = await get('p');
    assert.deepEqual(m.identities, [{ kind: 'pastor' }]);
    assert.deepEqual(m.groups, ['pastors']);
    assert.deepEqual(m.leadTypes, []);
    assert.deepEqual(new Set(m.pastorOff), new Set(['youth', 'old']));
  });

  test('someone with no account', async () => {
    await pendingDoc('mei').set({ name: '美', identities: [{ kind: 'office' }, { kind: 'pastor' }] });
    await set('mei', 'youth', false);
    const m = (await pendingDoc('mei').get()).data()!;
    assert.deepEqual(m, { name: '美', identities: [{ kind: 'office' }, { kind: 'pastor' }], pastorOff: ['youth'] });
  });

  // Their powers ask nothing of it; the app's pages show them off the service.
  test('an admin who is a 牧者 is taken off and given back too, of either shape, still an admin of everything', async () => {
    for (const fields of [pastor(), partly(['sunday', 'youth'])]) {
      await doc('admin').update({ ...fields, pastorOff: [] });
      await set('admin', 'youth', false);
      const off = await get('admin');
      assert.ok(off.pastorOff.includes('youth'));
      assert.deepEqual(off.identities, [{ kind: 'pastor' }]);
      assert.equal(off.role, 'admin');
      const may = powersOf(off, ['sunday', 'youth']);
      assert.ok(may.editsRosters('youth') && may.editsService('youth', ['name']) && may.mayEditSmallGroup('youth', 'youth'));
      assert.ok(may.seesAttendance({ kind: 'service', id: 'youth' }) && may.seesOffering({ finance: [], officeSees: false }, 'youth'));
      assert.ok(may.arrangesRosters && may.makesEvents);
      await set('admin', 'youth', true);
      assert.ok(!(await get('admin')).pastorOff.includes('youth'));
    }
  });

  test('admins alone, not the 牧者 themself; only of a 牧者, and a service the church has or had', async () => {
    await doc('p').update(pastor({ pastorOff: ['youth'] }));
    await doc('other').update({ groups: ['roster-editors', 'calendar-editors'], identities: [{ kind: 'office' }] });
    for (const by of ['p', 'other']) await rejectsWith(set('p', 'youth', true, {}, by), 'permissionDenied');
    assert.deepEqual((await get('p')).pastorOff, ['youth']);
    await rejectsWith(set('other', 'youth', false), 'conflict');
    await rejectsWith(set('gone', 'youth', false), 'notFound');
    await rejectsWith(set('p', 'nope', false), 'unknown');
    await rejectsWith(set('p', 'youth', true, { also: 1 }), 'unknown');
  });
});

describe('a 牧者 joining', () => {
  const cd = { ...deps, ...(() => { const { messaging } = fakePush(); return { messaging, appUrl: 'https://app.example', auth: { getUser: async () => null } }; })() };

  test('what was taken off them comes along', async () => {
    await pendingDoc('old-hao').set({ name: '豪', email: 'hao@example.com', emailHash: null, role: 'staff', zones: [], zoneTypes: [], identities: [{ kind: 'pastor' }], pastorOff: ['youth'] });
    await mergePending(deps, caller('admin'), { churchId: 'C1', pendingId: 'old-hao', uid: 'p' });
    const m = await get('p');
    assert.deepEqual(m.groups, ['pastors']);
    assert.deepEqual(m.pastorOff, ['youth']);
  });

  test('merged into one who is a 牧者 already, theirs stands', async () => {
    await doc('p').update(pastor({ pastorOff: ['sunday'] }));
    await pendingDoc('old-hao').set({ name: '豪', email: null, emailHash: null, role: 'staff', zones: [], zoneTypes: [], identities: [{ kind: 'pastor' }], pastorOff: ['youth'] });
    await mergePending(deps, caller('admin'), { churchId: 'C1', pendingId: 'old-hao', uid: 'p' });
    assert.deepEqual((await get('p')).pastorOff, ['sunday']);
  });

  test('a claim by name brings neither', async () => {
    await doc('p').update({ name: '豪' });
    await pendingDoc('old-hao').set({ name: '豪', email: null, emailHash: null, role: 'staff', zones: [], zoneTypes: [], identities: [{ kind: 'pastor' }], pastorOff: ['youth'] });
    await claimPending(cd as never, caller('p'), { churchId: 'C1', pendingId: 'old-hao' });
    assert.equal((await get('p')).pastorOff, undefined);
    assert.equal(powersOf(await get('p'), []).leadsService('sunday'), false);
  });
});

describe('told of being a 牧者, and 服事表異動 muted', () => {
  /** What is told, and what is muted, once p goes from [from] by [write]. */
  const change = async (from: Record<string, unknown>, write: () => Promise<unknown>) => {
    const { messaging, sent } = fakePush();
    await db.doc('users/p').set({ fcm: { phone: 'tok-p' } });
    await doc('p').set({ uid: 'p', name: 'p', role: 'staff', groups: [], leadTypes: [], notificationPrefs: { muted: ['reminder'] }, ...from });
    const before = await doc('p').get();
    await write();
    const after = await doc('p').get();
    await onPastorMade({ db }, 'C1', before, after);
    await onIdentitiesGiven({ db, messaging, appUrl: 'https://app.example' }, 'C1', before, after, 'admin');
    return { pushed: sent.length, muted: (await get('p')).notificationPrefs.muted };
  };
  const to = (fields: Record<string, unknown>) => () => doc('p').update(fields);
  const was = partly(['sunday'], { groups: [] });
  const now = pastor({ pastorOff: ['youth', 'old'] });
  const nothing = { pushed: 0, muted: ['reminder'] };

  test('moved from given services to the one kind, or back, they hear nothing and their switches stay', async () => {
    assert.deepEqual(await change(was, to(now)), nothing);
    assert.deepEqual(await change(now, to({ ...was, pastorOff: FieldValue.delete() })), nothing);
  });

  test('given a service back, or it taken off, the same, whichever shape they were', async () => {
    for (const from of [was, now]) {
      assert.deepEqual(await change(from, () => set('p', 'youth', true)), nothing);
      assert.deepEqual(await change(from, () => set('p', 'sunday', false)), nothing);
    }
  });

  test('made one of every service by an older app, which writes no list: told, and muted', async () => {
    const { pastorOff: _, ...whole } = pastor({ pastorOff: [] });
    assert.deepEqual(await change(was, to(whole)), { pushed: 1, muted: ['reminder', 'rosterOversight'] });
    // And back, over the list left on them.
    assert.deepEqual(await change(now, to(was)), { pushed: 1, muted: ['reminder'] });
  });

  test('made a 牧者, or an older app’s of more services than before, as ever', async () => {
    assert.deepEqual(await change({}, to(pastor())), { pushed: 1, muted: ['reminder', 'rosterOversight'] });
    assert.deepEqual(await change(was, to(withIdentities({ role: 'staff' }, [{ kind: 'pastor', services: ['sunday', 'youth'] }]))), { pushed: 1, muted: ['reminder'] });
  });
});
