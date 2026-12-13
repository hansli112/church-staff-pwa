import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { getStorage } from 'firebase-admin/storage';

import { claimPending, mergePending } from '../src/claim.js';
import { moveCommit, type MoveDeps } from '../src/move.js';
import { onPendingMemberDeleted } from '../src/pendingMembers.js';
import { PENDING_STORES } from '../src/pendingRefs.js';
import { auth, caller, clearFirestore, db, deps, fakePush } from './support.js';

const bucket = getStorage().bucket('demo-martha.appspot.com');
const d: MoveDeps = { ...deps, bucket };
const cd = () => ({ ...deps, auth, messaging: fakePush().messaging, appUrl: 'https://app.example' });
const PID = 'old-mei';

/** A church moved from self-host, with 李美玉 pending (old-mei) and on a day. */
async function moved() {
  const path = 'moves/mover/f.json';
  await bucket.file(path).save(
    JSON.stringify({
      format: 'church-staff-pwa-move',
      version: 1,
      users: [{ id: PID, data: { name: '李美玉', email: 'Mei@Example.com', role: 'leader', zones: [{ serviceType: 'sunday', ministries: ['司琴'] }] } }],
      settings: [{ id: 'services', data: { services: [{ id: 'sunday', name: '主日崇拜' }], ids: ['sunday'] } }],
      rosters: [
        { id: '20261004_sunday', data: { type: 'sunday', duties: [{ role: '司琴', people: ['李美玉'], personIdsByName: { 李美玉: PID } }] } },
      ],
    }),
  );
  const cid = (await moveCommit(d, caller('mover'), { path, churchName: '恩典堂' })).churchId;
  await db.doc(`churches/${cid}/members/mei-google`).set({ uid: 'mei-google', name: '美玉', email: 'mei@gmail.com', role: 'staff', groups: [], zones: [], zoneTypes: [] });
  return cid;
}

/**
 * One place per store of PENDING_STORES that holds the pending member's id.
 * A store added without a line here fails 'every store is seeded', so
 * its two directions are never left untested.
 */
const seeds: Record<string, (cid: string) => Promise<unknown>> = {
  // A day put on in the app since the move (not among the ones it recorded), and an old binding.
  rosters: (cid) =>
    db.doc(`churches/${cid}/rosters/20261011_sunday`).set({
      type: 'sunday',
      duties: [{ role: '招待', people: ['李美玉'], uids: { 李美玉: PID, 舊名: PID } }],
    }),
  families: (cid) =>
    db.doc(`churches/${cid}/households/h1`).set({
      people: ['mom', PID],
      noAccount: [PID],
      invited: [],
      invitedBy: {},
      names: { mom: '媽媽', [PID]: '李美玉' },
    }),
  unavailable: (cid) => db.doc(`churches/${cid}/unavailable/${PID}`).set({ spans: [{ from: '2027-01-03', to: '2027-01-10', note: '' }] }),
  fillers: (cid) => db.doc(`churches/${cid}/attendance/service:sunday`).set({ fillers: ['someone', PID] }),
  asks: (cid) => db.doc(`churches/${cid}/claimAsks/ming`).set({ pendingId: PID }),
};

/** Where [PID] still shows in church [cid], by doc path (and field), under any collection, as a value, key or doc id. */
async function residue(cid: string): Promise<string[]> {
  const found: string[] = [];
  const within = (v: unknown, at: string): void => {
    if (v === PID) found.push(at);
    else if (Array.isArray(v)) v.forEach((x, i) => within(x, `${at}[${i}]`));
    else if (v && typeof v === 'object' && !('toMillis' in v)) {
      for (const [k, x] of Object.entries(v)) {
        if (k === PID) found.push(`${at}.${k}`);
        within(x, `${at}.${k}`);
      }
    }
  };
  const walk = async (ref: FirebaseFirestore.DocumentReference) => {
    for (const c of await ref.listCollections()) {
      for (const doc of await c.listDocuments()) {
        const s = await doc.get();
        if (doc.id === PID) found.push(doc.path);
        // Where a member came from is kept on purpose.
        if (s.exists) within(Object.fromEntries(Object.entries(s.data()!).filter(([k]) => k !== 'claimedFrom')), doc.path);
        await walk(doc);
      }
    }
  };
  await walk(db.doc(`churches/${cid}`));
  return found;
}

beforeEach(async () => {
  await clearFirestore();
  await bucket.deleteFiles({ prefix: 'moves/' });
});

describe('where a pending member is kept', () => {
  test('every store is seeded', () => {
    // A store with nothing to do in either direction (its reason is in pendingRefs.ts) holds nothing to seed.
    const acting = PENDING_STORES.filter((s) => s.handOver || s.forget).map((s) => s.name);
    assert.deepEqual(Object.keys(seeds).sort(), acting.sort());
  });

  const seeded = async () => {
    const cid = await moved();
    for (const seed of Object.values(seeds)) await seed(cid);
    return cid;
  };

  /** [act], then the trigger on the pending member's deletion, as it runs in the cloud. */
  const andTrigger = async (cid: string, act: () => Promise<unknown>) => {
    const snap = await db.doc(`churches/${cid}/pendingMembers/${PID}`).get();
    await act();
    assert.equal((await db.doc(`churches/${cid}/pendingMembers/${PID}`).get()).exists, false);
    await onPendingMemberDeleted(deps, cid, snap);
  };

  test('claimed, nothing is left pointing at them, and each store is theirs now', async () => {
    const cid = await seeded();
    await andTrigger(cid, () => claimPending(cd(), caller('new-mei', { email: 'mei@example.com' }), { churchId: cid, pendingId: PID }));
    assert.deepEqual(await residue(cid), []);
    assert.deepEqual((await db.doc(`churches/${cid}/attendance/service:sunday`).get()).get('fillers'), ['someone', 'new-mei']);
    assert.ok((await db.doc(`churches/${cid}/unavailable/new-mei`).get()).exists);
    assert.deepEqual((await db.doc(`churches/${cid}/households/h1`).get()).get('people').sort(), ['mom', 'new-mei']);
    const duty = (await db.doc(`churches/${cid}/rosters/20261011_sunday`).get()).get('duties')[0];
    assert.deepEqual(duty.uids, { 李美玉: 'new-mei', 舊名: 'new-mei' });
  });

  test("merged, nothing is left pointing at them, and each store is the member's", async () => {
    const cid = await seeded();
    await andTrigger(cid, () => mergePending(deps, caller('mover'), { churchId: cid, pendingId: PID, uid: 'mei-google' }));
    assert.deepEqual(await residue(cid), []);
    assert.deepEqual((await db.doc(`churches/${cid}/attendance/service:sunday`).get()).get('fillers'), ['someone', 'mei-google']);
    assert.ok((await db.doc(`churches/${cid}/unavailable/mei-google`).get()).exists);
    assert.deepEqual((await db.doc(`churches/${cid}/households/h1`).get()).get('people').sort(), ['mei-google', 'mom']);
    const duty = (await db.doc(`churches/${cid}/rosters/20261011_sunday`).get()).get('duties')[0];
    assert.deepEqual(duty.uids, { 李美玉: 'mei-google', 舊名: 'mei-google' });
  });

  test('deleted, nothing is left but the days they were put on', async () => {
    const cid = await seeded();
    const ref = db.doc(`churches/${cid}/pendingMembers/${PID}`);
    const snap = await ref.get();
    await ref.delete();
    await onPendingMemberDeleted(deps, cid, snap);
    // Their name stays on the days, as before.
    assert.deepEqual((await residue(cid)).filter((p) => !/\/rosters\/[^/.]+\.duties/.test(p)), []);
  });
});
