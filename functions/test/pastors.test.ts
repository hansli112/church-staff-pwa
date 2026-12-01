import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { migratePastors } from '../scripts/migrate-pastors.js';
import { withIdentities } from '../src/identities.js';
import { overseersIn } from '../src/overseers.js';
import { onPastorMade } from '../src/triggers.js';
import { clearFirestore, db, seedChurch } from './support.js';

// A whole church's 牧者 (2026-12-01): no admin, the 負責人 of every service
// (the pastors group), not hearing of every service's 服事表異動 until they
// turn it on.

beforeEach(clearFirestore);

const pastor = [{ kind: 'pastor' }] as const;
const muted = async (cid: string, uid: string) =>
  ((await db.doc(`churches/${cid}/members/${uid}`).get()).get('notificationPrefs.muted') as string[] | undefined) ?? [];

describe('who oversees a roster', () => {
  test("a whole church's 牧者 every service's days and their events, not the church's events", async () => {
    await seedChurch('C1', { admin: 'admin', p: 'staff', mei: 'staff' });
    await db.doc('churches/C1/members/p').update(withIdentities({ role: 'staff' }, [...pastor]));
    const uids = async (of: Parameters<typeof overseersIn>[2]) => [...(await overseersIn({ db }, 'C1', of)).keys()].sort();
    assert.deepEqual(await uids({ serviceId: 'youth' }), ['admin', 'p']);
    assert.deepEqual(await uids({ serviceId: null, group: 'service:sunday' }), ['admin', 'p']);
    assert.deepEqual(await uids({ serviceId: null, group: '' }), ['admin']);
    assert.deepEqual(await uids({ serviceId: null, group: 'ministry:worship' }), ['admin']);
  });
});

describe('made a whole church’s 牧者 (onPastorMade)', () => {
  test('hears no 每個聚會的服事表異動 until they turn it on; an admin or 行政 who is one too does', async () => {
    await seedChurch('C1', { admin: 'admin', p: 'staff', both: 'staff', office: 'staff' });
    const make = async (uid: string, identities: { kind: string }[]) => {
      const ref = db.doc(`churches/C1/members/${uid}`);
      const before = await ref.get();
      await ref.update(withIdentities(before.data()!, identities as never));
      await onPastorMade({ db }, 'C1', before, await ref.get());
    };
    await db.doc('churches/C1/members/p').update({ notificationPrefs: { muted: ['reminder'] } });
    await make('p', [...pastor]);
    assert.deepEqual(await muted('C1', 'p'), ['reminder', 'rosterOversight']);
    await make('both', [{ kind: 'admin' }, ...pastor]);
    await make('office', [{ kind: 'office' }, ...pastor]);
    assert.deepEqual(await muted('C1', 'both'), []);
    assert.deepEqual(await muted('C1', 'office'), []);

    // Turned on, it stays on as their other 身分 change.
    await db.doc('churches/C1/members/p').update({ 'notificationPrefs.muted': ['reminder'] });
    await make('p', [...pastor, { kind: 'lead', ministry: 'worship' }]);
    assert.deepEqual(await muted('C1', 'p'), ['reminder']);
  });
});

describe('moving over the 牧者 who were admins (scripts/migrate-pastors.ts)', () => {
  test('a whole church’s 牧者 alone becomes one of the pastors group, once; 管理員 and 牧者 both stays', async () => {
    await seedChurch('C1', { admin: 'admin', p: 'admin', both: 'admin', lead: 'staff' });
    await db.doc('churches/C1/members/p').update({ identities: [{ kind: 'pastor' }, { kind: 'lead', smallGroup: 'joy' }], leadSmallGroups: ['joy'] });
    await db.doc('churches/C1/members/both').update({ identities: [{ kind: 'admin' }, { kind: 'pastor' }] });
    await db.doc('churches/C1/members/lead').update({ identities: [{ kind: 'pastor', services: ['sunday'] }], leadTypes: ['sunday'] });

    const preview = await migratePastors(db, [], false);
    assert.deepEqual(preview, { moved: [{ cid: 'C1', uid: 'p' }], skipped: [] });
    assert.equal((await db.doc('churches/C1/members/p').get()).get('role'), 'admin', 'a preview writes nothing');

    assert.deepEqual(await migratePastors(db, [], true), preview);
    const p = (await db.doc('churches/C1/members/p').get()).data()!;
    assert.equal(p.role, 'staff');
    assert.deepEqual(p.groups, ['pastors']);
    assert.deepEqual(p.identities, [{ kind: 'pastor' }, { kind: 'lead', smallGroup: 'joy' }]);
    assert.deepEqual(p.leadSmallGroups, ['joy']);
    assert.deepEqual(p.notificationPrefs.muted, ['rosterOversight']);
    const both = (await db.doc('churches/C1/members/both').get()).data()!;
    assert.equal(both.role, 'admin');
    assert.deepEqual(both.groups, []);

    assert.deepEqual(await migratePastors(db, [], true), { moved: [], skipped: [] }, 'once');
  });

  test('a church that would be left with no admin is left as it is, and said so', async () => {
    await seedChurch('C1', { p1: 'admin', p2: 'admin' });
    await seedChurch('C2', { admin: 'admin', p: 'admin' });
    for (const ref of ['C1/members/p1', 'C1/members/p2', 'C2/members/p']) await db.doc(`churches/${ref}`).update({ identities: [{ kind: 'pastor' }] });

    assert.deepEqual(await migratePastors(db, [], true), { moved: [{ cid: 'C2', uid: 'p' }], skipped: ['C1'] });
    for (const uid of ['p1', 'p2']) assert.equal((await db.doc(`churches/C1/members/${uid}`).get()).get('role'), 'admin');
    assert.equal((await db.doc('churches/C2/members/p').get()).get('role'), 'staff');
  });

  test('a deleted church’s are moved too; one church alone with --church', async () => {
    await seedChurch('C1', { admin: 'admin', p: 'admin' }, { status: 'deleted' });
    await seedChurch('C2', { admin: 'admin', p: 'admin' });
    for (const cid of ['C1', 'C2']) await db.doc(`churches/${cid}/members/p`).update({ identities: [{ kind: 'pastor' }] });
    assert.deepEqual(await migratePastors(db, ['C2'], true), { moved: [{ cid: 'C2', uid: 'p' }], skipped: [] });
    assert.deepEqual(await migratePastors(db, [], true), { moved: [{ cid: 'C1', uid: 'p' }], skipped: [] });
  });
});
