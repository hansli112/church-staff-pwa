// One-time marking of who hears of each of the 同工 without an account
// (2026-11-28): `heardBy` on their pending member, which the households
// trigger (family.ts onHouseholdWritten) keeps from now on, so 安排服事
// counts them among whom 通知 tells.
//
//   # Look first (writes nothing):
//   npx tsx scripts/backfill-heard-by.ts --project marthasit-dev
//   # Then write:
//   npx tsx scripts/backfill-heard-by.ts --project marthasit-dev --apply
//
// Every church, or one with --church. Prints counts, not names.
// Credentials: Application Default Credentials, as the other scripts.
import { pathToFileURL } from 'node:url';

import { initializeApp } from 'firebase-admin/app';
import { getFirestore, type Firestore } from 'firebase-admin/firestore';

import { onHouseholdWritten } from '../src/family.js';

/** Marks those in each household of [churches] (all when empty); with [apply] false, only counts them. Returns how many. */
export async function backfillHeardBy(db: Firestore, churches: string[] = [], apply = true) {
  const ids = churches.length > 0 ? churches : (await db.collection('churches').listDocuments()).map((d) => d.id);
  let households = 0;
  for (const cid of ids) {
    for (const h of (await db.collection(`churches/${cid}/households`).get()).docs) {
      households++;
      if (apply) await onHouseholdWritten({ db }, cid, undefined, h);
    }
  }
  return households;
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
  const households = await backfillHeardBy(db, church ? [church] : [], apply);
  console.log(apply ? `Marked the 同工 of ${households} households.` : `${households} households. Preview only: nothing written. Add --apply to write.`);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) await main(process.argv.slice(2));
