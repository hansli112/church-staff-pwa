// One-time backfill of 負責人 as 同工 (2026-12-08). Since then whoever is made
// the 負責人 of a 聚會, 事工 or 小組 (小組長) is one of its 同工 at the same
// time (identities.ts withIdentities). Those who already led, from before,
// are in its 同工 only if someone added them; this adds the rest, without
// taking anyone out or touching anything else: a 聚會 as a zone with no
// 服事項目 yet, a 服事項目 on the zone's list, a 事工 in `ministryStaff`, a
// 小組 in `smallGroups`. A group that is gone is skipped, and a 牧者 is left
// alone.
//
//   # Look first (writes nothing), on dev:
//   npx tsx scripts/backfill-lead-staff.ts --project marthasit-dev
//   # Then write:
//   npx tsx scripts/backfill-lead-staff.ts --project marthasit-dev --apply
//
// Every church, or one with --church. Prints counts, not names or IDs.
// Credentials: Application Default Credentials, as the other scripts. It
// only ever adds, and again changes nothing, so it may run twice. Run on the
// production project only when asked to.
import { pathToFileURL } from 'node:url';

import { initializeApp } from 'firebase-admin/app';
import { getFirestore, type Firestore } from 'firebase-admin/firestore';

import { identitiesOf, leadsMadeStaff } from '../src/identities.js';

/** What to write, per member doc path in [churches] (all when empty): the 同工 fields they lack for what they lead. */
export async function planLeadStaff(db: Firestore, churches: string[] = []) {
  const ids = churches.length > 0 ? churches : (await db.collection('churches').listDocuments()).map((d) => d.id);
  const plan: { path: string; fields: Record<string, unknown> }[] = [];
  for (const cid of ids) {
    const root = db.doc(`churches/${cid}`);
    const [services, ministries, small, members] = await Promise.all([
      root.collection('settings').doc('services').get(),
      root.collection('settings').doc('ministries').get(),
      root.collection('smallGroups').listDocuments(),
      root.collection('members').get(),
    ]);
    const exist = {
      service: new Set(((services.get('services') ?? []) as { id: string }[]).map((s) => s.id)),
      ministry: new Set(((ministries.get('ministries') ?? []) as { id: string }[]).map((m) => m.id)),
      smallGroup: new Set(small.map((d) => d.id)),
    };
    for (const d of members.docs) {
      const leads = identitiesOf(d.data()).filter((i) =>
        i.kind === 'dutyLead'
          ? exist.service.has(i.service)
          : i.kind === 'lead' &&
            ('service' in i ? exist.service.has(i.service) : 'ministry' in i ? exist.ministry.has(i.ministry) : exist.smallGroup.has(i.smallGroup)),
      );
      const fields = leadsMadeStaff(d.data(), leads);
      if (Object.keys(fields).length > 0) plan.push({ path: d.ref.path, fields });
    }
  }
  return plan;
}

export async function applyLeadStaff(db: Firestore, plan: Awaited<ReturnType<typeof planLeadStaff>>) {
  for (const { path, fields } of plan) await db.doc(path).update(fields);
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
  const plan = await planLeadStaff(db, church ? [church] : []);
  console.log(JSON.stringify({ members: plan.length }, null, 2));
  if (!argv.includes('--apply')) {
    console.log('Preview only: nothing written. Add --apply to write.');
    return;
  }
  await applyLeadStaff(db, plan);
  console.log(`Updated ${plan.length} members.`);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) await main(process.argv.slice(2));
