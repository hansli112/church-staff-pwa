// One-time backfill of 首頁's 還沒有人接手 (#267). The triggers write a
// church's openCovers documents as requests, members and rosters change;
// the 找人代 open before they were deployed have none until something does.
// This writes them, with the same code, and removes any that should not be.
//
//   # Look first (writes nothing), on dev:
//   npx tsx scripts/backfill-open-covers.ts --project marthasit-dev
//   # Then write:
//   npx tsx scripts/backfill-open-covers.ts --project marthasit-dev --apply
//
// Every church, or one with --church. Prints counts, not names or IDs.
// Credentials: Application Default Credentials, as the other scripts. It may
// run again and changes nothing then. Run it after the functions are
// deployed; on the production project only when asked to.
import { pathToFileURL } from 'node:url';

import { initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

import type { Deps } from '../src/common.js';
import { syncOpenCovers } from '../src/openCovers.js';

/** Writes (with [apply]) or counts what [churches] (all when empty) lack. */
export async function planOpenCovers(deps: Pick<Deps, 'db' | 'now'>, churches: string[], apply: boolean) {
  const ids = churches.length > 0 ? churches : (await deps.db.collection('churches').listDocuments()).map((d) => d.id);
  const total = { churches: ids.length, put: 0, removed: 0 };
  for (const cid of ids) {
    const one = await syncOpenCovers(deps, cid, apply);
    total.put += one.put;
    total.removed += one.removed;
  }
  return total;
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
  console.log(JSON.stringify(await planOpenCovers({ db, now: () => new Date() }, church ? [church] : [], apply), null, 2));
  if (!apply) console.log('Preview only: nothing written. Add --apply to write.');
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) await main(process.argv.slice(2));
