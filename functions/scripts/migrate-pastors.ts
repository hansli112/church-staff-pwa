// One-time move of a whole church's 牧者 off admin (2026-12-01). A member
// whose 身分 hold a whole church's 牧者 and no 管理員 was role admin; now
// they are the 負責人 of every service, in the pastors group, and no admin
// (identities.ts withIdentities, as the app writes a 身分 given from now
// on). Their other 身分 stay; every service's 服事表異動 is muted for them
// until they turn it on, as for one made a 牧者 now (triggers.ts
// onPastorMade). One who holds 管理員 too stays an admin.
//
// A church that would be left with no role admin is left as it is and
// listed as skipped: give someone 管理員 there first. Running it again
// changes nothing already moved.
//
//   # Look first (writes nothing):
//   npx tsx scripts/migrate-pastors.ts --project marthasit-dev
//   # Then write:
//   npx tsx scripts/migrate-pastors.ts --project marthasit-dev --apply
//
// Every church, or one with --church. Prints church and member IDs, not
// names. Credentials: Application Default Credentials, as the other scripts.
import { pathToFileURL } from 'node:url';

import { initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore, type DocumentSnapshot, type Firestore } from 'firebase-admin/firestore';

import { strings } from '../src/common.js';
import { identitiesOf, makesAdmin, parse, pastorOfAll, pastorOnly, PASTORS, withIdentities, type Identity } from '../src/identities.js';

/** Whether [m] is a whole church's 牧者 with no 管理員 stored, still as before: an admin, or out of the pastors group. */
function toMove(m: DocumentSnapshot) {
  const stored = (Array.isArray(m.get('identities')) ? m.get('identities') : []).map(parse).filter((i: Identity | null): i is Identity => i !== null);
  return stored.some(pastorOfAll) && !stored.some(makesAdmin) && (m.get('role') === 'admin' || !strings(m.get('groups')).includes(PASTORS));
}

/** What [m] is written as: the 身分 they hold, no admin for it. */
function moved(m: DocumentSnapshot) {
  const data = m.data()!;
  const update = withIdentities(data, identitiesOf({ ...data, role: 'staff' }));
  return pastorOnly({ ...data, ...update })
    ? { ...update, 'notificationPrefs.muted': FieldValue.arrayUnion('rosterOversight') }
    : update;
}

/**
 * The members of [churches] (all when empty) to move, and the churches
 * skipped as they would be left with no admin; with [apply], moved, each
 * church in a transaction.
 */
export async function migratePastors(db: Firestore, churches: string[] = [], apply = false) {
  const ids = churches.length > 0 ? churches : (await db.collection('churches').listDocuments()).map((d) => d.id);
  const out: { moved: { cid: string; uid: string }[]; skipped: string[] } = { moved: [], skipped: [] };
  for (const cid of ids) {
    const members = db.collection(`churches/${cid}/members`);
    const result = await db.runTransaction(async (tx) => {
      const all = (await tx.get(members)).docs;
      const move = all.filter(toMove);
      if (move.length === 0) return null;
      const left = all.filter((m) => m.get('role') === 'admin' && !move.some((x) => x.id === m.id));
      if (left.length === 0) return 'skipped' as const;
      if (apply) for (const m of move) tx.update(m.ref, moved(m));
      return move.map((m) => m.id);
    });
    if (result === 'skipped') out.skipped.push(cid);
    else if (result) out.moved.push(...result.map((uid) => ({ cid, uid })));
  }
  return out;
}

async function main(argv: string[]) {
  const flag = (name: string) => {
    const i = argv.indexOf(`--${name}`);
    return i >= 0 ? argv[i + 1] : undefined;
  };
  const emulated = !!process.env.FIRESTORE_EMULATOR_HOST;
  const project = flag('project') ?? (emulated ? 'demo-martha' : undefined);
  if (!project) throw new Error('Need --project (or the emulators)');
  const church = flag('church');
  const db = getFirestore(initializeApp({ projectId: project }));
  const apply = argv.includes('--apply');
  const { moved: done, skipped } = await migratePastors(db, church ? [church] : [], apply);
  for (const { cid, uid } of done) console.log(`${cid}/${uid}`);
  for (const cid of skipped) console.log(`${cid}: skipped, it would have no admin left`);
  const churchesMoved = new Set(done.map((m) => m.cid)).size;
  console.log(apply
    ? `Moved ${done.length} in ${churchesMoved} churches; skipped ${skipped.length} churches.`
    : `${done.length} to move in ${churchesMoved} churches; ${skipped.length} churches to skip. Preview only: nothing written. Add --apply to write.`);
  if (skipped.length > 0) process.exitCode = 1;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) await main(process.argv.slice(2));
