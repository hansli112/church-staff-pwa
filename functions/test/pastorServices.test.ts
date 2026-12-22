import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { beforeEach, describe, test } from 'node:test';

import { churchAccess } from '../src/access.js';
import { fillOffering, readOffering } from '../src/offering.js';
import { overseersIn } from '../src/overseers.js';
import { attendanceGroupOf, powersOf } from '../src/powers.js';
import { saveUnavailableDays } from '../src/unavailable.js';
import { caller, clearFirestore, db, deps, rejectsWith, seedChurch, setNow } from './support.js';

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
}
const { rows } = JSON.parse(readFileSync(new URL('../../testdata/pastor_services.json', import.meta.url), 'utf8')) as { rows: Row[] };

const live = ['sunday', 'youth'];
const ids = [...live, 'old'];
const inService: Record<string, string> = { joy: 'sunday', hope: 'youth' };
const groups = ['service:sunday', 'service:youth', 'service:old', 'small:joy', 'small:hope', 'small:lone', 'ministry:worship', 'gathering:prayer'];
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

  test('not knowing the services the church has, one with any taken off leads none', () => {
    assert.equal(powersOf(pastor(['youth'])).arrangesRosters, false);
    assert.equal(powersOf(pastor(['youth'])).leadsService('sunday'), true);
    assert.equal(powersOf(pastor()).arrangesRosters, true);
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
