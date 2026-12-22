import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { beforeEach, describe, test } from 'node:test';

import { churchAccess } from '../src/access.js';
import { fillOffering, readOffering } from '../src/offering.js';
import { overseersIn } from '../src/overseers.js';
import { fillAttendanceTogether, remindAttendance } from '../src/attendance.js';
import { addByName, setGroupMember } from '../src/groupMembers.js';
import { attendanceGroupOf, powersOf, smallGroupService } from '../src/powers.js';
import { editSmallGroup } from '../src/smallGroups.js';
import { saveUnavailableDays } from '../src/unavailable.js';
import { caller, clearFirestore, db, deps, fakePush, rejectsWith, seedChurch, setNow } from './support.js';

// One kind of 牧者 (2026-12-22): the 負責人 of every service but those an
// admin took off them (`pastorOff`).

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-12-20T21:00:00+08:00'));
});

interface Row {
  why: string;
  member: Record<string, unknown> & { finance?: boolean };
  rosters: string[];
  reads: string[];
  writes: string[];
  offering: string[];
  members: boolean;
  unavailable: boolean;
  keepsPending: boolean;
  editsLone: boolean;
  movesLone: boolean;
}
const { rows, noService } = JSON.parse(readFileSync(new URL('../../testdata/pastor_services.json', import.meta.url), 'utf8')) as { rows: Row[]; noService: { service?: string | null }[] };

const live = ['sunday', 'youth'];
const ids = [...live, 'old'];
const inService: Record<string, string> = { joy: 'sunday', hope: 'youth', lone: '' };
const groups = ['service:sunday', 'service:youth', 'service:old', 'small:joy', 'small:hope', 'small:lone', 'small:gone', 'ministry:worship', 'gathering:prayer'];
const groupIn = (key: string) => attendanceGroupOf(key, inService[key.split(':')[1]] ?? null)!;

const pastor = (pastorOff?: string[], more: Record<string, unknown> = {}) => ({
  role: 'staff', groups: ['pastors'], identities: [{ kind: 'pastor' }], ...(pastorOff && { pastorOff }), ...more,
});
const services = (...of: string[]) => ({ services: of.map((id) => ({ id, name: id, weekday: 7, enabled: true, duties: [] })), ids });
const put = (uid: string, m: Record<string, unknown>) => db.doc(`churches/C1/members/${uid}`).update(m);

describe('what a 牧者 may do (testdata/pastor_services.json)', () => {
  for (const r of rows) {
    test(r.why, async () => {
      const { finance, ...m } = r.member;
      const powers = powersOf({ ...m, uid: 'u' }, live);
      const config = { finance: finance ? ['u'] : [], officeSees: false };
      assert.deepEqual(ids.filter((s) => powers.editsRosters(s)), ids.filter((s) => r.rosters.includes(s)), 'rosters');
      assert.deepEqual(groups.filter((k) => powers.readsAttendance(groupIn(k))), groups.filter((k) => r.reads.includes(k)), 'reads');
      assert.deepEqual(groups.filter((k) => powers.writesAttendance(groupIn(k))), groups.filter((k) => r.writes.includes(k)), 'writes');
      for (const kept of noService) {
        const lone = attendanceGroupOf('small:lone', smallGroupService(kept))!;
        assert.deepEqual([powers.writesAttendance(lone), powers.readsAttendance(lone)], [r.writes, r.reads].map((k) => k.includes('small:lone')), `lone, ${JSON.stringify(kept)}`);
      }
      assert.deepEqual(ids.filter((s) => powers.seesOffering(config, s)), ids.filter((s) => r.offering.includes(s)), 'offering');
      assert.equal(powers.arrangesRosters, r.unavailable, 'unavailable');
      assert.equal(powers.writesUnavailable('pending'), r.keepsPending, 'keepsPending');

      // As a callable asks: the church's services read where it matters.
      await seedChurch('C1', { u: 'staff' });
      await db.doc('churches/C1/settings/services').set(services(...live));
      await put('u', m);
      const access = await churchAccess(deps, caller('u'), { churchId: 'C1' }, 'member');
      assert.equal(access.powers.arrangesRosters, r.unavailable, 'unavailable, as a callable asks');
    });
  }

});

describe('a 小組 of no service, however kept (testdata/pastor_services.json, noService)', () => {
  /** Whether [act] is let through: refused, permissionDenied; anything else it says of the group is after who may. */
  const may = async (act: Promise<unknown>) => {
    try {
      await act;
      return true;
    } catch (e) {
      const reason = (e as { details?: { reason?: string } }).details?.reason;
      if (reason === 'permissionDenied') return false;
      if (reason === 'conflict') return true;
      throw e;
    }
  };
  /** Whether [act] is done: refused for who asks alone. */
  const saves = async (act: Promise<unknown>) => {
    try {
      await act;
      return true;
    } catch (e) {
      assert.equal((e as { details?: { reason?: string } }).details?.reason, 'permissionDenied');
      return false;
    }
  };
  const push = { ...deps, messaging: fakePush().messaging, appUrl: 'https://app.example' };

  for (const r of rows) {
    test(r.why, async () => {
      const { finance: _, ...m } = r.member;
      for (const kept of noService) {
        const how = JSON.stringify(kept);
        await clearFirestore();
        await seedChurch('C1', { u: 'staff', them: 'staff' }, { attendanceSince: '2026-10-01' });
        await db.doc('churches/C1/settings/services').set(services(...live));
        await put('u', m);
        const lone = db.doc('churches/C1/smallGroups/lone');
        await lone.set({ name: '獨立', weekday: 7, ...kept });
        await db.doc('churches/C1/smallGroups/other').set({ name: '另一個', weekday: 7, service: '' });
        const u = caller('u');
        const ask = { churchId: 'C1', key: 'small:lone', day: '2026-12-20' };
        const writes = r.writes.includes('small:lone');
        assert.equal(await may(remindAttendance(push, u, ask)), writes, `reminds, ${how}`);
        assert.equal(await may(fillAttendanceTogether(deps, u, { ...ask, count: 3, together: ['small:other'] })), writes, `fills in, ${how}`);
        assert.equal(await may(setGroupMember(deps, u, { churchId: 'C1', uid: 'them', smallGroup: 'lone', member: true })), r.movesLone, `adds, ${how}`);
        assert.equal(await may(addByName(deps, u, { churchId: 'C1', name: '新人', smallGroup: 'lone' })), r.movesLone, `adds by name, ${how}`);
        const save = { churchId: 'C1', op: 'save', group: { id: 'lone', name: '獨立', service: 'sunday', weekday: 7 } };
        assert.equal(await may(editSmallGroup(deps, u, save)), r.editsLone, `moves to a service, ${how}`);
        await lone.set({ name: '獨立', ...kept });
        for (const seen of noService) {
          // As the app saves one: over what it showed.
          await lone.set({ name: '獨立', order: 2, ...kept });
          assert.equal(await saves(editSmallGroup(deps, u, { ...save, before: { name: '獨立', ...seen } })), r.editsLone && r.rosters.includes('sunday'), `over ${JSON.stringify(seen)}, ${how}`);
        }
        for (const service of noService) {
          // Left in none: renamed, its 小組長 named, when it meets set.
          await lone.set({ name: '獨立', ...kept });
          const stay = { churchId: 'C1', op: 'save', group: { id: 'lone', name: '改名', weekday: 3, ...service }, before: { name: '獨立', ...kept }, leads: ['them'] };
          assert.equal(await saves(editSmallGroup(deps, u, stay)), r.editsLone, `renames in none, ${JSON.stringify(service)}, ${how}`);
          assert.equal((await lone.get()).get('name'), r.editsLone ? '改名' : '獨立');
        }
        await lone.set({ name: '獨立', ...kept });
        assert.equal(await may(editSmallGroup(deps, u, { churchId: 'C1', op: 'delete', id: 'lone' })), r.editsLone, `closes, ${how}`);
      }
    });
  }
});

describe('saving a 小組 over what the app showed of it (`before`)', () => {
  const save = (who: string, service: unknown, before: Record<string, unknown>, id = 'lone') =>
    editSmallGroup(deps, caller(who), { churchId: 'C1', op: 'save', group: { id, name: '獨立', service }, before: { name: '獨立', ...before } });
  beforeEach(async () => {
    await clearFirestore();
    await seedChurch('C1', { admin: 'admin', p: 'staff', some: 'staff' });
    await db.doc('churches/C1/settings/services').set(services(...live));
    await put('p', pastor());
    await put('some', pastor(['youth']));
    await db.doc('churches/C1/smallGroups/lone').set({ name: '獨立', service: '' });
    await db.doc('churches/C1/smallGroups/joy').set({ name: '獨立', service: 'sunday' });
  });

  test('never into a service not theirs, whatever it says it was', async () => {
    for (const before of [...noService, { service: 'sunday' }]) {
      await rejectsWith(save('some', 'youth', before), 'permissionDenied');
      await rejectsWith(save('some', 'sunday', before), 'permissionDenied');
      await rejectsWith(save('some', 'youth', before, 'joy'), 'permissionDenied');
    }
  });

  test('one put in a service meanwhile is a conflict; one in none may stay so', async () => {
    await rejectsWith(save('admin', 'youth', { service: '' }, 'joy'), 'conflict');
    await rejectsWith(save('admin', 'sunday', { service: 3 }), 'unknown');
    for (const service of ['', null, undefined]) await save('admin', service, { service: '' });
    assert.equal((await db.doc('churches/C1/smallGroups/lone').get()).get('service'), '');
    await save('admin', 'sunday', { service: '' });
    assert.equal((await db.doc('churches/C1/smallGroups/lone').get()).get('service'), 'sunday');
  });

  test('none is opened in no service, nor one in a service taken out of it', async () => {
    for (const service of ['', null, undefined]) {
      await rejectsWith(save('admin', service, { service: 'sunday' }, 'joy'), 'unknown');
      await rejectsWith(editSmallGroup(deps, caller('admin'), { churchId: 'C1', op: 'save', group: { name: '新的', service } }), 'unknown');
    }
    assert.equal((await db.doc('churches/C1/smallGroups/joy').get()).get('service'), 'sunday');
  });

  test('the 小組長 of one in none still only sets when it meets', async () => {
    await put('p', { groups: [], identities: [{ kind: 'lead', smallGroup: 'lone' }], leadSmallGroups: ['lone'] });
    const ask = (group: Record<string, unknown>) => editSmallGroup(deps, caller('p'), { churchId: 'C1', op: 'save', group: { id: 'lone', name: '獨立', service: '', ...group } });
    await ask({ weekday: 5 });
    assert.equal((await db.doc('churches/C1/smallGroups/lone').get()).get('weekday'), 5);
    await rejectsWith(ask({ name: '改名' }), 'permissionDenied');
  });
});

describe('what follows from the services led', () => {
  const church = async (members: Record<string, Record<string, unknown>>) => {
    await seedChurch('C1', { admin: 'admin', ...Object.fromEntries(Object.keys(members).map((u) => [u, 'staff'])) }, { offeringSince: '2026-10-01' });
    await db.doc('churches/C1/settings/services').set(services(...live));
    for (const [uid, m] of Object.entries(members)) await put(uid, m);
  };

  test('服事表異動: those of the services they lead, and their events', async () => {
    await church({ p: pastor(['youth']), all: pastor(), none: pastor(ids), was: { identities: [{ kind: 'pastor', services: ['sunday'] }], leadTypes: ['sunday'] } });
    const uids = async (of: Parameters<typeof overseersIn>[2]) => [...(await overseersIn({ db }, 'C1', of)).keys()].sort();
    assert.deepEqual(await uids({ serviceId: 'sunday' }), ['admin', 'all', 'p', 'was']);
    assert.deepEqual(await uids({ serviceId: 'youth' }), ['admin', 'all']);
    assert.deepEqual(await uids({ serviceId: 'new' }), ['admin', 'all', 'none', 'p'], 'one made later');
    assert.deepEqual(await uids({ serviceId: null, groups: ['service:youth'] }), ['admin', 'all']);
    assert.deepEqual(await uids({ serviceId: null, groups: ['service:youth', 'service:sunday'] }), ['admin', 'all', 'p', 'was']);
  });

  test('奉獻: read and filled in for the services they lead alone', async () => {
    await church({ p: pastor(['youth']) });
    await db.doc('churches/C1/settings/offering').set({ categories: [{ id: 'a', name: '十一奉獻', order: 0 }], currency: 'TWD', finance: [], officeSees: false });
    const ask = (service: string) => ({ churchId: 'C1', key: `service:${service}`, day: '2026-12-20' });
    await fillOffering(deps, caller('p'), { ...ask('sunday'), amounts: { a: 10 } });
    await fillOffering(deps, caller('admin'), { ...ask('youth'), amounts: { a: 10 } });
    await readOffering(deps, caller('p'), ask('sunday'));
    await rejectsWith(readOffering(deps, caller('p'), ask('youth')), 'permissionDenied');
    await rejectsWith(fillOffering(deps, caller('p'), { ...ask('youth'), amounts: { a: 20 } }), 'permissionDenied');
  });

  test('不能服事的日子 of someone with no account: kept while they lead a service the church has', async () => {
    await church({ some: pastor(['youth']), none: pastor(live) });
    await db.doc('churches/C1/pendingMembers/mei').set({ name: '美' });
    const save = (uid: string) => saveUnavailableDays(deps, caller(uid), { churchId: 'C1', uid: 'mei', spans: [{ from: '2027-01-01', to: '2027-01-02' }] });
    await save('some');
    await rejectsWith(save('none'), 'permissionDenied');
    await db.doc('churches/C1/settings/services').set(services('youth'));
    await rejectsWith(save('some'), 'permissionDenied');
  });
});
