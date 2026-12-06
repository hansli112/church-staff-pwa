// One-time clean-up of the old `ministries` field (2026-12-06). Before #94 a
// member's (or pending member's) doc listed the 事工 they were a 同工 of in
// `ministries`; since then nothing reads or writes it, and a 事工's 同工
// are `ministryStaff` (groupMembers.ts), which starts empty. The old values
// are dropped, not carried over.
//
//   # Look first (writes nothing):
//   npx tsx scripts/clear-legacy-ministries.ts --project marthasit-dev
//   # Then write:
//   npx tsx scripts/clear-legacy-ministries.ts --project marthasit-dev --apply
//
// Every church, or one with --church. Prints counts, not names or IDs.
// Credentials: Application Default Credentials, as the other scripts.
import { pathToFileURL } from 'node:url';

import { initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore, type Firestore } from 'firebase-admin/firestore';

/** The docs, per church in [churches] (all when empty), that still hold `ministries`. */
export async function planLegacyMinistries(db: Firestore, churches: string[] = []) {
  const ids = churches.length > 0 ? churches : (await db.collection('churches').listDocuments()).map((d) => d.id);
  const paths: string[] = [];
  for (const cid of ids) {
    for (const collection of ['members', 'pendingMembers']) {
      const docs = await db.collection(`churches/${cid}/${collection}`).get();
      for (const d of docs.docs) if (d.data().ministries !== undefined) paths.push(d.ref.path);
    }
  }
  return paths;
}

export async function applyLegacyMinistries(db: Firestore, paths: string[]) {
  for (const path of paths) await db.doc(path).update({ ministries: FieldValue.delete() });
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
  const paths = await planLegacyMinistries(db, church ? [church] : []);
  console.log(JSON.stringify({ docs: paths.length }, null, 2));
  if (!argv.includes('--apply')) {
    console.log('Preview only: nothing written. Add --apply to write.');
    return;
  }
  await applyLegacyMinistries(db, paths);
  console.log(`Cleared ${paths.length} docs.`);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) await main(process.argv.slice(2));
