// One-time move of the 牧者 of given services to the one kind of 牧者
// (2026-12-22): the 負責人 of every service but those taken off them
// (`pastorOff`, src/identities.ts asOnePastor). Every service their church
// has or had that they did not lead is taken off, so they lead the same
// after as before; those made later they lead too. Members and those with
// no account (pendingMembers) alike.
//
// In this order: firestore.rules and the functions that read `pastorOff`,
// then the app that does, then this. The rules from before take one moved
// for the 負責人 of every service, and an app from before shows them as one.
// To go back to those rules, --restore first. Each is one write of one doc,
// so half way through everyone is one or the other, leading the same.
// Running it again moves whoever an older app made since, and changes
// nothing already moved.
//
//   # Look first (writes nothing):
//   npx tsx scripts/migrate-pastor-services.ts --project marthasit-dev
//   # Then write, keeping what each was in a new file:
//   npx tsx scripts/migrate-pastor-services.ts --project marthasit-dev --apply --rules-deployed --backup <file>
//   # Back as they were, by that file (looks first, writes with --apply):
//   npx tsx scripts/migrate-pastor-services.ts --project marthasit-dev --restore <file>
//
// Stopped half way, run it again with a new backup file: one is never
// written over, and holds only its own run, so going back takes --restore
// of every one. It puts back only those still as moved: whoever was given
// or taken off a service since (setServicePastor) is listed as skipped, and
// anyone it never moved is not looked at; those are put right by hand.
//
// Whoever would see 奉獻 or 人數 they do not now is listed so, and stops
// --apply unless --allow-seeing-more is given.
//
// Every church, or one with --church. Whoever would lead anything else
// than now is refused and listed, and left as they are. Prints church and
// member IDs, not names. Credentials: Application Default Credentials, as
// the other scripts.
import { readFileSync, writeFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import { isDeepStrictEqual } from 'node:util';

import { initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore, type DocumentReference, type DocumentSnapshot, type Firestore } from 'firebase-admin/firestore';

import { strings } from '../src/common.js';
import { presetIdentities } from '../src/claim.js';
import { asOnePastor, withIdentities } from '../src/identities.js';
import { attendanceGroupOf, powersOf, smallGroupService } from '../src/powers.js';
import { keptServices } from '../src/rosters.js';

type Doc = Record<string, unknown>;

/** The fields a move writes; kept as they were for a restore, null for one that was not there. */
const FIELDS = ['identities', 'groups', 'leadTypes', 'pastorOff'] as const;
const fieldsOf = (m: Doc): Doc => Object.fromEntries(FIELDS.map((f) => [f, m[f] ?? null]));

/** One to move: what they lead (before and after alike), and [FIELDS] before and after. */
export interface Move {
  path: string;
  leads: string[];
  /** What they see after and not before, by the rules of 2026-12-22: the 奉獻 of theirs, 人數 of what is no service's. */
  alsoSees: { offering: string[]; attendance: string[] };
  before: Doc;
  after: Doc;
}

interface Refused {
  path: string;
  why: string;
}

/** A church as moving asks about it. */
interface Church {
  ids: string[];
  current: string[];
  offering: boolean;
  /** The groups with 人數, a 小組's service beside it. */
  counted: { key: string; service: string | null }[];
}

/** What pending member [m] is once they join, as far as leading goes. */
const joined = (m: Doc): Doc => ({ ...withIdentities({ role: 'staff' }, presetIdentities(m)), pastorOff: m.pastorOff });

/** The move of [snap]; why it is refused; or null, there being nothing to move. */
function moveOf(snap: DocumentSnapshot, church: Church): Move | Refused | null {
  const m = snap.data()!;
  const pending = snap.ref.parent.id === 'pendingMembers';
  const update = asOnePastor(m, church.ids, pending);
  if (!update) return null;
  const path = snap.ref.path;
  const unlisted = church.current.filter((s) => !church.ids.includes(s));
  if (unlisted.length > 0) return { path, why: `the church's ids lack ${unlisted.join(', ')}` };
  const next = { ...m, ...update };
  const [was, now] = [m, next].map((d) => powersOf({ ...(pending ? joined(d) : d), uid: snap.id }, church.current));
  const led = (p: typeof was) => [...new Set([...church.ids, ...strings(m.leadTypes)])].filter((s) => p.leadsService(s));
  if (!isDeepStrictEqual(led(was), led(now))) return { path, why: `leads ${led(was).join(', ')} now, would ${led(now).join(', ')}` };
  if (was.arrangesRosters !== now.arrangesRosters) return { path, why: 'leads no service the church has now' };
  const offering = { finance: [], officeSees: false };
  const counted = church.counted.map((c) => ({ ...c, group: attendanceGroupOf(c.key, c.service)! }));
  if (counted.some((c) => was.readsAttendance(c.group) && !now.readsAttendance(c.group))) return { path, why: 'would see fewer 人數' };
  return {
    path,
    leads: led(was),
    alsoSees: {
      offering: church.offering ? church.ids.filter((s) => now.seesOffering(offering, s) && !was.seesOffering(offering, s)) : [],
      attendance: counted.filter((c) => now.readsAttendance(c.group) && !was.readsAttendance(c.group)).map((c) => c.key),
    },
    before: fieldsOf(m),
    after: fieldsOf(next),
  };
}

/** Church [root] as [moveOf] asks about it. */
async function churchOf(db: Firestore, root: DocumentReference): Promise<Church> {
  const [church, settings] = await db.getAll(root, root.collection('settings').doc('services'));
  const groups = await root.collection('attendance').listDocuments();
  const counted: Church['counted'] = [];
  for (const g of groups.sort((a, b) => a.id.localeCompare(b.id))) {
    if (!attendanceGroupOf(g.id) || (await g.collection('days').limit(1).get()).empty) continue;
    const service = g.id.startsWith('small:') ? smallGroupService((await root.collection('smallGroups').doc(g.id.slice('small:'.length)).get()).data()) : null;
    counted.push({ key: g.id, service });
  }
  return {
    ids: strings(settings.get('ids')),
    current: keptServices<{ id: string }>(settings).map((s) => s.id),
    offering: typeof church.get('offeringSince') === 'string',
    counted,
  };
}

/** Whoever of [churches] (all when empty) is to move, and whoever is refused. Writes nothing. */
export async function planPastorServices(db: Firestore, churches: string[] = []) {
  const roots = churches.length > 0 ? churches.map((cid) => db.doc(`churches/${cid}`)) : await db.collection('churches').listDocuments();
  const out: { moves: Move[]; refused: Refused[] } = { moves: [], refused: [] };
  for (const root of roots) {
    const people = (await Promise.all(['members', 'pendingMembers'].map((c) => root.collection(c).get()))).flatMap((s) => s.docs);
    if (!people.some((p) => asOnePastor(p.data(), []))) continue;
    const church = await churchOf(db, root);
    for (const p of people) {
      const move = moveOf(p, church);
      if (!move) continue;
      if ('why' in move) out.refused.push(move);
      else out.moves.push(move);
    }
  }
  return out;
}

/** What to write so [FIELDS] are [to]. */
const writeOf = (to: Doc) => Object.fromEntries(FIELDS.map((f) => [f, to[f] ?? FieldValue.delete()]));

/** Stops at any of [moves] that lets someone see more, unless that is let ([seeingMore]). */
function checkSeeingMore(moves: Move[], seeingMore: boolean) {
  const more = moves.filter((m) => m.alsoSees.offering.length + m.alsoSees.attendance.length > 0);
  if (more.length > 0 && !seeingMore) {
    throw new Error(`Nothing written: ${more.length} would see more than now (${more.map((m) => m.path).join(', ')}). Add --allow-seeing-more to move them all the same`);
  }
}

/**
 * Writes [moves], each in a transaction: one whose doc, or whose church's
 * services, are no longer as planned is skipped, to be planned again.
 * Writes none when any would see more than now, but with [seeingMore].
 */
export async function applyPlan(db: Firestore, moves: Move[], { seeingMore = false } = {}) {
  checkSeeingMore(moves, seeingMore);
  const out = { written: [] as string[], skipped: [] as string[] };
  for (const move of moves) {
    const ref = db.doc(move.path);
    const done = await db.runTransaction(async (tx) => {
      const [now, settings] = await tx.getAll(ref, ref.parent.parent!.collection('settings').doc('services'));
      if (!now.exists || !isDeepStrictEqual(fieldsOf(now.data()!), move.before)) return false;
      const ids = strings(settings.get('ids'));
      if (keptServices<{ id: string }>(settings).some((s) => !ids.includes(s.id))) return false;
      const update = asOnePastor(now.data()!, ids, ref.parent.id === 'pendingMembers');
      if (!update || !isDeepStrictEqual(fieldsOf({ ...now.data()!, ...update }), move.after)) return false;
      tx.update(ref, writeOf(move.after));
      return true;
    });
    (done ? out.written : out.skipped).push(move.path);
  }
  return out;
}

/**
 * Puts [moves], as kept in the backup, back as they were: whoever is still
 * as moved; one changed since is skipped, one never moved or back already
 * is neither. Writes only with [apply].
 */
export async function restorePastorServices(db: Firestore, moves: Move[], apply: boolean) {
  const out = { written: [] as string[], skipped: [] as string[] };
  for (const move of moves) {
    const ref = db.doc(move.path);
    const did = await db.runTransaction(async (tx) => {
      const now = await tx.get(ref);
      const fields = now.exists ? fieldsOf(now.data()!) : null;
      if (isDeepStrictEqual(fields, move.before)) return null;
      if (!isDeepStrictEqual(fields, move.after)) return 'skipped' as const;
      if (apply) tx.update(ref, writeOf(move.before));
      return 'written' as const;
    });
    if (did) out[did].push(move.path);
  }
  return out;
}

async function main(argv: string[]) {
  const flag = (name: string) => {
    const i = argv.indexOf(`--${name}`);
    if (i < 0) return undefined;
    const value = argv[i + 1];
    if (!value || value.startsWith('--')) throw new Error(`--${name} needs a value`);
    return value;
  };
  const emulated = !!process.env.FIRESTORE_EMULATOR_HOST;
  const project = flag('project') ?? (emulated ? 'demo-martha' : undefined);
  if (!project) throw new Error('Need --project (or the emulators)');
  const apply = argv.includes('--apply');
  const [church, backup, restore] = [flag('church'), flag('backup'), flag('restore')];
  const db = getFirestore(initializeApp({ projectId: project }));
  console.log(`Project ${project}${emulated ? ' (emulator)' : ''}: ${restore ? 'restoring' : 'moving'}, ${apply ? 'WRITING' : 'preview'}`);

  if (restore) {
    const kept = JSON.parse(readFileSync(restore, 'utf8')) as { project: string; moves: Move[] };
    if (kept.project !== project) throw new Error(`${restore} is of ${kept.project}, not ${project}`);
    const { written, skipped } = await restorePastorServices(db, kept.moves, apply);
    for (const path of written) console.log(path);
    for (const path of skipped) console.log(`${path}: skipped, changed since it was moved`);
    console.log(`${written.length} ${apply ? 'put back' : 'to put back'}, ${skipped.length} skipped.${apply ? '' : ' Preview only: nothing written. Add --apply to write.'}`);
    if (skipped.length > 0) process.exitCode = 1;
    return;
  }

  if (apply && !argv.includes('--rules-deployed')) {
    throw new Error('Deploy firestore.rules and the functions, then the app that reads pastorOff, before adding --rules-deployed: the rules from before would show them every service');
  }
  if (apply && !backup) throw new Error('--apply needs --backup <file>, a new file');
  const { moves, refused } = await planPastorServices(db, church ? [church] : []);
  for (const m of moves) {
    const more = [...m.alsoSees.offering.map((s) => `奉獻 ${s}`), ...m.alsoSees.attendance.map((k) => `人數 ${k}`)];
    console.log(`${m.path}: leads ${m.leads.join(', ')}, before and after; taken off ${strings(m.after.pastorOff).join(', ') || 'none'}${more.length > 0 ? `; sees besides: ${more.join(', ')}` : ''}`);
  }
  for (const r of refused) console.log(`${r.path}: refused, ${r.why}`);
  if (refused.length > 0) process.exitCode = 1;
  if (!apply) {
    console.log(`${moves.length} to move, ${refused.length} refused. Preview only: nothing written.`);
    return;
  }
  const seeingMore = argv.includes('--allow-seeing-more');
  checkSeeingMore(moves, seeingMore);
  // Before anything is written, and never over another run's.
  writeFileSync(backup!, `${JSON.stringify({ project, at: new Date().toISOString(), moves }, null, 2)}\n`, { flag: 'wx' });
  const { written, skipped } = await applyPlan(db, moves, { seeingMore });
  for (const path of skipped) console.log(`${path}: skipped, changed meanwhile; run again, with a new --backup file`);
  if (skipped.length > 0) process.exitCode = 1;
  console.log(`Moved ${written.length}, skipped ${skipped.length}, refused ${refused.length}. As they were: ${backup}`);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) await main(process.argv.slice(2));
