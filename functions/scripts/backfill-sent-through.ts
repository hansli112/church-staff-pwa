// One-time marking of how far each sent their 不能服事的日子 (2026-11-29):
// `sentThrough` on unavailable/{uid}, which 誰填了 and 通知同工填 now go by
// (sendUnavailableDays writes it from now on). One who sent theirs at or
// after they were last asked (their own `asked: {at, to}`), or after a
// service's last 通知同工填 that told them (unavailableAsks/{type}: at, to,
// told), has sent through its `to`: the latest of those, never earlier than
// a sentThrough already there. Everyone else is left without.
//
//   # Look first (writes nothing):
//   npx tsx scripts/backfill-sent-through.ts --project marthasit-dev
//   # Then write:
//   npx tsx scripts/backfill-sent-through.ts --project marthasit-dev --apply
//
// Every church, or one with --church. Prints who it marks (church, uid, month).
// Credentials: Application Default Credentials, as the other scripts.
import { pathToFileURL } from 'node:url';

import { initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp, type Firestore } from 'firebase-admin/firestore';

const MONTH = /^\d{4}-(0[1-9]|1[0-2])$/;

/** Whether [a] is no earlier than [b]. */
function notBefore(a: unknown, b: Timestamp) {
  return a instanceof Timestamp && a.toMillis() >= b.toMillis();
}

/**
 * Who of [churches] (all when empty) to mark, and through which month; with
 * [apply], marked. Returns them.
 */
export async function backfillSentThrough(db: Firestore, churches: string[] = [], apply = true) {
  const ids = churches.length > 0 ? churches : (await db.collection('churches').listDocuments()).map((d) => d.id);
  const marked: { cid: string; uid: string; month: string }[] = [];
  for (const cid of ids) {
    const asks = (await db.collection(`churches/${cid}/unavailableAsks`).get()).docs;
    const theirs = new Map((await db.collection(`churches/${cid}/unavailable`).get()).docs.map((d) => [d.id, d]));
    const through = new Map<string, string>();
    const mark = (uid: string, to: string) => {
      if ((through.get(uid) ?? '') < to) through.set(uid, to);
    };
    // What each was last asked, as sendUnavailableDays now goes by: its
    // months may stretch past a service's.
    for (const [uid, d] of theirs) {
      const [at, to] = [d.get('asked.at'), d.get('asked.to')];
      if (at instanceof Timestamp && typeof to === 'string' && MONTH.test(to) && notBefore(d.get('sentAt'), at)) mark(uid, to);
    }
    for (const ask of asks) {
      const [at, to, told] = [ask.get('at'), ask.get('to'), ask.get('told')];
      if (!(at instanceof Timestamp) || typeof to !== 'string' || !MONTH.test(to) || !Array.isArray(told)) continue;
      for (const uid of told) {
        if (typeof uid !== 'string' || !notBefore(theirs.get(uid)?.get('sentAt'), at)) continue;
        mark(uid, to);
      }
    }
    for (const [uid, month] of through) {
      const before = theirs.get(uid)!.get('sentThrough');
      if (typeof before === 'string' && before >= month) continue;
      marked.push({ cid, uid, month });
      if (apply) await db.doc(`churches/${cid}/unavailable/${uid}`).update({ sentThrough: month });
    }
  }
  return marked;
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
  const marked = await backfillSentThrough(db, church ? [church] : [], apply);
  for (const { cid, uid, month } of marked) console.log(`${cid}/${uid} → ${month}`);
  console.log(apply ? `Marked ${marked.length}.` : `${marked.length} to mark. Preview only: nothing written. Add --apply to write.`);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) await main(process.argv.slice(2));
