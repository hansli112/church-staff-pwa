import { FieldPath } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';

import { churchAccess, churchClosed, isChurchOpen } from './access.js';
import { fail, id, record, requireCaller, serverTime, text, type Caller, type Deps } from './common.js';
import { identitiesOf, parse, withIdentities, type Identity } from './identities.js';
import { personName, TEXT_LIMITS } from './limits.js';
import { namesAlike, oneByName } from './text.js';
import { namesOf, renameInChurch, renameWrite, rewriteDutiesOf } from './renames.js';
import { dateKeyIn, timeZoneOf } from './timeZones.js';
import { repointFamily } from './family.js';
import { moveUnavailable } from './unavailable.js';
import { repointFillers } from './attendance.js';
import { tellJoined } from './joinedPushes.js';
import type { PushDeps } from './push.js';
import { loggable } from './redact.js';
import { callerKeys, dropPending, emailKey, waitingFor, waitsFor, type ClaimDeps } from './pendingMembers.js';
import { claimedSmallGroups, smallGroupsByName } from './smallGroups.js';
import { isEvent } from './eventRosters.js';
import { keptServices } from './rosters.js';
import { withZones, zonesOf, type Zone } from './staff.js';

/**
 * 認領與合併: a pending member (moved from self-host) becomes a real member.
 *
 * - Claim: someone signs in with the pending member's email, verified, or
 *   has linked a Google or Apple account under it, and says yes. Never
 *   automatic: a file someone else uploaded must not pull a stranger into
 *   their church.
 * - Merge: an admin joins a pending member to someone who already joined
 *   under another email (e.g. switched to Google).
 *
 * - By name: a pending member with no email, by someone already in its
 *   church under the same name or written their way (namesAlike; joined by invite), who says it is them.
 *
 * Either way the member gets the pending member's role (claim only),
 * groups and zones, and the 小組 their zones name (#85; a self-host 小組長
 * leading them); the rosters that pointed at the pending member point at
 * them, and the pending member and its index entry are deleted.
 */
/** Pending members waiting for the caller, in open churches. */
export async function pendingClaims(deps: ClaimDeps, caller: Caller | null) {
  const c = requireCaller(caller);
  const keys = await callerKeys(deps, c);
  const claims = [];
  // Each pending member is under one email, so under one key at most.
  for (const [cid, pid] of (await Promise.all(keys.map((k) => waitingFor(deps, k)))).flat()) {
    const [church, pending, member] = await Promise.all([
      deps.db.doc(`churches/${cid}`).get(),
      deps.db.doc(`churches/${cid}/pendingMembers/${pid}`).get(),
      deps.db.doc(`churches/${cid}/members/${c.uid}`).get(),
    ]);
    if (!isChurchOpen(church) || !pending.exists || !waitsFor(pending, keys)) continue;
    // Said yes already: the pending member goes once the rosters point at them.
    if (member.get('claimedFrom') === pid) continue;
    claims.push({ churchId: cid, churchName: church.get('name') as string, pendingId: pid, name: pending.get('name') as string, serves: await servesOf(deps, church, pending) });
  }
  // By name: a pending member with no email to claim it with, in a church the
  // caller is in under that very name, and the only one so named (else the
  // admin merges). The church let them in; the name says which one is theirs.
  for (const m of (await deps.db.collectionGroup('members').where('uid', '==', c.uid).get()).docs) {
    const cid = m.ref.parent.parent!.id;
    const name = personName(m.get('name'));
    if (!name) continue;
    const [church, pending] = await Promise.all([deps.db.doc(`churches/${cid}`).get(), deps.db.collection(`churches/${cid}/pendingMembers`).get()]);
    // Written their way: 「忠秋 黃」 for 「黃忠秋」, 「琬婷」 for 「蘇琬婷」 (namesAlike).
    const one = oneByName(pending.docs.filter((p) => !p.get('emailHash')), name, (p) => String(p.get('name') ?? ''));
    if (!isChurchOpen(church) || !one || m.get('claimedFrom') === one.id) continue;
    claims.push({ churchId: cid, churchName: church.get('name') as string, pendingId: one.id, name: String(one.get('name') ?? ''), byName: true, serves: await servesOf(deps, church, one) });
  }
  return { claims };
}

/** One line of what a pending member serves: a day on a roster, or (no day) a duty they are down for. */
export type Serve = { dateKey?: string; service: string; duty: string };

/** A roster's ID starts with its day; the ones with none aren't for a day. */
const DAY_ID = /^\d{4}-\d{2}-\d{2}_/;

/** The next rosters of church [cid] from [today] on, a few months' worth: read once for many pending members. */
export async function rostersAhead(deps: Deps, cid: string, today: string) {
  const s = await deps.db.collection(`churches/${cid}/rosters`).where(FieldPath.documentId(), '>=', today).orderBy(FieldPath.documentId()).limit(150).get();
  return s.docs.filter((r) => DAY_ID.test(r.id));
}

/**
 * A few of [pending]'s duties, for whoever is asked to know them by: their
 * next three days on the rosters, or with none ahead the last three; with no
 * days at all, the duties of the services they are in. [ahead]: the church's
 * [rostersAhead], when already read.
 */
export async function servesOf(
  deps: Deps,
  church: FirebaseFirestore.DocumentSnapshot,
  pending: FirebaseFirestore.DocumentSnapshot,
  ahead?: FirebaseFirestore.QueryDocumentSnapshot[],
): Promise<Serve[]> {
  const cid = church.id;
  const pid = pending.id;
  const settings = await deps.db.doc(`churches/${cid}/settings/services`).get();
  const services = new Map(
    keptServices<{ id?: unknown; name?: unknown }>(settings)
      .filter((s) => typeof s?.id === 'string')
      .map((s) => [s.id as string, typeof s.name === 'string' ? s.name : '']),
  );
  const today = dateKeyIn(timeZoneOf(church), deps.now());
  const serveOn = (r: FirebaseFirestore.DocumentSnapshot): Serve | null => {
    const duty = ((r.get('duties') as { role?: unknown; uids?: Record<string, unknown> }[] | undefined) ?? [])
      .find((d) => Object.values(d?.uids ?? {}).includes(pid));
    if (!r.exists || r.get('cancelledAt') !== undefined || typeof duty?.role !== 'string') return null;
    // Not a deleted service's day: its roster stays saved, out of sight.
    if (!isEvent(r) && !services.has(r.get('type') as string)) return null;
    return { dateKey: r.id.slice(0, 10), service: services.get(r.get('type') as string) ?? '', duty: duty.role };
  };
  // The days ahead, whether recorded or not: one put on a day in the app
  // (added by name) has none recorded.
  const next = (ahead ?? (await rostersAhead(deps, cid, today))).map(serveOn).filter((s) => s !== null).slice(0, 3);
  if (next.length) return next;
  // The days recorded by the move: ahead past the ones read, or gone by.
  const days = ((pending.get('rosterIds') as unknown[] | undefined) ?? [])
    .filter((id): id is string => typeof id === 'string' && DAY_ID.test(id))
    .sort();
  const later = days.filter((id) => id.slice(0, 10) >= today);
  const order = later.length ? later : days.reverse();
  const serves: Serve[] = [];
  // A day may have been changed since: read a few more than shown.
  for (let i = 0; i < order.length && i < 12 && serves.length < 3; i += 6) {
    for (const r of await deps.db.getAll(...order.slice(i, i + 6).map((id) => deps.db.doc(`churches/${cid}/rosters/${id}`)))) {
      const serve = serveOn(r);
      if (serve && serves.length < 3) serves.push(serve);
    }
  }
  if (serves.length) return serves;
  return ((pending.get('zones') as { serviceType?: unknown; duties?: unknown }[] | undefined) ?? [])
    .flatMap((z) => (Array.isArray(z?.duties) ? z.duties : [])
      .filter((d): d is string => typeof d === 'string')
      .map((duty) => ({ service: services.get(z.serviceType as string) ?? '', duty })))
    .slice(0, 3);
}

/**
 * Points every roster that names [pid] at [uid] instead, `via: 'claim'`:
 * the same person on the same days, so nobody is told they were put on or
 * taken off (rosterNews.ts); the webhook hears, as of an import.
 */
const repoint = (deps: Deps, cid: string, pid: string, uid: string, recorded: string[]) =>
  rewriteDutiesOf(
    deps,
    cid,
    pid,
    recorded,
    (d) =>
      Object.values(d.uids ?? {}).includes(pid)
        ? { ...d, uids: Object.fromEntries(Object.entries(d.uids ?? {}).map(([name, u]) => [name, u === pid ? uid : u])) }
        : d,
    { via: 'claim' },
  );

/**
 * Renames pending member [pendingId] (admins and 行政): a typo fixed, on
 * the rosters they are on too. Refused for a name someone in the church has,
 * as adding one by name is.
 */
export async function renamePending(deps: Deps, caller: Caller | null, data: unknown) {
  const input = record(data);
  if (Object.keys(input).some((k) => !['churchId', 'pendingId', 'name'].includes(k))) fail('invalid-argument', 'unknown');
  const pid = id(input.pendingId);
  const name = text(input.name, TEXT_LIMITS.profileName);
  const { cid, powers } = await churchAccess(deps, caller, data, { group: 'roster-editors' });
  const root = deps.db.doc(`churches/${cid}`);
  const pending = await deps.db.runTransaction(async (tx) => {
    const [church, pending] = await tx.getAll(root, root.collection('pendingMembers').doc(pid));
    if (!isChurchOpen(church)) churchClosed();
    const [members, others] = await Promise.all([tx.get(root.collection('members')), tx.get(root.collection('pendingMembers'))]);
    // 行政 change anyone but an admin (an admin moved from self-host here).
    renameWrite(powers, { target: pending.data() ?? null, names: namesOf([...members.docs, ...others.docs.filter((d) => d.id !== pid)]) }, name);
    return pending;
  });
  // The rosters first: tried again, the old name is still there to find.
  await renameInChurch(deps, cid, pid, String(pending.get('name') ?? ''), name, (pending.get('rosterIds') as string[] | undefined) ?? []);
  await pending.ref.update({ name });
  return {};
}

const union = (a: unknown, b: unknown) => [
  ...new Set([...(Array.isArray(a) ? a : []), ...(Array.isArray(b) ? b : [])]),
];

/** [a]'s zones with [b]'s duties and small-group data added, by service. */
function mergeZones(a: unknown, b: unknown): Zone[] {
  const out = new Map<string, { serviceType: string; duties: string[]; smallGroups: string[] }>();
  for (const z of [...(Array.isArray(a) ? a : []), ...(Array.isArray(b) ? b : [])] as { serviceType?: string; duties?: unknown; smallGroups?: unknown }[]) {
    if (typeof z?.serviceType !== 'string') continue;
    const previous = out.get(z.serviceType);
    out.set(z.serviceType, {
      serviceType: z.serviceType,
      duties: union(previous?.duties, z.duties),
      smallGroups: union(previous?.smallGroups, z.smallGroups),
    });
  }
  return [...out.values()];
}

/**
 * Old permission groups as 身分 (#82): calendar-editors is folded into 行政
 * (both groups); roster-editors alone, which in self-host edited only the
 * rosters of their 牧區, makes them 負責人 of the services they are in.
 * Used when a pending member joins, and by scripts/migrate-leads.ts.
 */
export function claimedGroups(groups: unknown, zoneTypes: unknown): Identity[] {
  const held = Array.isArray(groups) ? groups.filter((g): g is string => typeof g === 'string') : [];
  const types = Array.isArray(zoneTypes) ? zoneTypes.filter((t): t is string => typeof t === 'string') : [];
  if (held.includes('calendar-editors')) return [{ kind: 'office' }];
  return held.includes('roster-editors') ? types.map((service) => ({ kind: 'lead', service })) : [];
}

type Doc = Record<string, unknown>;

/**
 * 身分 an admin set on [pending] before they joined (#107): only 管理員,
 * 牧者 and 行政 (what the app lets an admin pick for someone with no
 * account; 負責人 need one), whatever else was written.
 */
export function presetIdentities(pending: Doc): Identity[] {
  const list = Array.isArray(pending.identities) ? pending.identities : [];
  return list.map(parse).filter((i): i is Identity => !!i && (i.kind === 'admin' || i.kind === 'office' || i.kind === 'pastor'));
}

/** The 小組 of a church by service and name (smallGroups.ts smallGroupsByName). */
type ByName = Map<string, string>;

/** Member doc [member] with what pending member [pending] had added: the fields to update. */
function mergedMember(member: Doc, pending: Doc, byName: ByName, carry: boolean) {
  // Their old role is not taken over, but leading a 小組 is a 身分.
  const small = claimedSmallGroups(pending.zones, pending.role, byName);
  const prefs = (d: Doc) => (d.notificationPrefs as { muted?: unknown } | undefined)?.muted;
  return {
    ...withIdentities(member, [
      ...identitiesOf(member),
      ...claimedGroups(pending.groups, pending.zoneTypes),
      ...small.identities,
      ...(carry ? presetIdentities(pending) : []),
    ]),
    smallGroups: union(member.smallGroups, union(small.smallGroups, pending.smallGroups)),
    ministryStaff: union(member.ministryStaff, pending.ministryStaff),
    ...withZones(mergeZones(member.zones, pending.zones)),
    // Merge opt-outs, never reset a current preference to a pending default.
    // Updating this field alone also preserves any other current preferences.
    'notificationPrefs.muted': union(prefs(member), prefs(pending)),
  };
}

/** A new member doc for [who], as pending member [pending] was. */
function joinedMember(pending: Doc, who: Who, byName: ByName, carry: boolean) {
  const role = pending.role ?? 'member';
  const small = claimedSmallGroups(pending.zones, role, byName);
  return {
    uid: who.uid,
    name: personName(pending.name) || personName(who.name),
    email: who.email ?? '',
    ...withIdentities({ role }, [
      ...identitiesOf({ role }),
      ...claimedGroups(pending.groups, pending.zoneTypes),
      ...small.identities,
      ...(carry ? presetIdentities(pending) : []),
    ]),
    smallGroups: union(small.smallGroups, pending.smallGroups),
    ministryStaff: union(pending.ministryStaff, []),
    ...withZones(zonesOf(pending)),
    notificationPrefs: pending.notificationPrefs ?? { muted: [] },
  };
}

/** Who takes a pending member. */
interface Who {
  uid: string;
  email?: string;
  name?: string;
}

/** What taking a pending member writes on [who]'s member doc: a new one, or fields of theirs. */
export type TakeWrite = { create: Doc } | { update: Doc };

/**
 * What [who], their member doc [member] (null: none), taking pending member [pending] writes.
 * [carry]: whether the 身分 set on it come along (#107), when it is known to be them.
 */
export const takeWrite = (member: Doc | null, pending: Doc, who: Who, byName: ByName, carry: boolean): TakeWrite =>
  member ? { update: mergedMember(member, pending, byName, carry) } : { create: joinedMember(pending, who, byName, carry) };

/** Whether [pending] waits for the caller with one of [keys] (pendingMembers.ts callerKeys). */
const waits = (pending: Doc, keys: string[]) => keys.includes(pending.emailHash as string);

/** Whether [member] may take [pending] by name: it has no email, and their names may be one person's ([namesAlike]). */
const takesByName = (member: Doc | null, pending: Doc) =>
  !!member && !pending.emailHash && namesAlike(personName(member.name), personName(pending.name));

/**
 * What claimPending writes for [who], their member doc [member] (null:
 * not one yet), claiming pending member [pending] (null: gone) with their
 * email [keys]: null when nothing (it went already, to them), or the
 * reason refused (thrown).
 */
export function claimWrite(member: Doc | null, pending: Doc | null, keys: string[], byName: ByName, who: Who): TakeWrite | null {
  if (!pending) {
    // Claimed already (a double tap, a retry): fine if it was by them.
    if (member) return null;
    fail('not-found', 'notFound');
  }
  if (!waits(pending, keys) && !takesByName(member, pending)) {
    if (!keys.length) fail('failed-precondition', 'unverifiedEmail');
    fail('permission-denied', 'permissionDenied');
  }
  // Their verified email is the one it waits for; by name, an admin has not checked it is them.
  return takeWrite(member, pending, who, byName, waits(pending, keys));
}

/**
 * Joins the caller to the church as the pending member with one of their
 * emails, or, one with no email, merges it into them by name ([pendingClaims]).
 * One not a member before is told to its admins (joinedPushes.ts).
 */
export async function claimPending(deps: ClaimDeps & PushDeps, caller: Caller | null, data: unknown) {
  const c = requireCaller(caller);
  const pid = id((data as { pendingId?: unknown })?.pendingId);
  const keys = await callerKeys(deps, c);
  // Not a member yet, most likely: anyone signed in, but the church open.
  const { cid } = await churchAccess(deps, c, data, 'anyone');
  let joins = false;
  const took = await take(deps, cid, c, pid, async (member, pending, byName, tx) => {
    joins = !member.exists;
    const write = claimWrite(member.data() ?? null, pending.data() ?? null, keys, byName, c);
    if (write && !waits(pending.data()!, keys)) {
      // By name: only the one pendingClaims asks about; with two alike, the admin merges.
      const unclaimed = (await tx.get(deps.db.collection(`churches/${cid}/pendingMembers`))).docs.filter((p) => !p.get('emailHash'));
      const one = oneByName(unclaimed, personName(member.get('name')), (p) => String(p.get('name') ?? ''));
      if (one?.id !== pid) fail('permission-denied', 'permissionDenied');
    }
    return write;
  });
  if (took && joins) {
    // Joined as their pending data, as one joining by invite would (2026-11-24).
    try {
      const name = String((await deps.db.doc(`churches/${cid}/members/${c.uid}`).get()).get('name') ?? '');
      await tellJoined(deps, await deps.db.doc(`churches/${cid}`).get(), name, c.uid);
    } catch (e) {
      logger.error('Joined push failed', { cid, error: loggable(e).message });
    }
  }
  return { churchId: cid };
}

/**
 * Someone let into church [cid] by its admins (an invite, a request
 * allowed) whose verified [email] a pending member there waits for: it is
 * them, so they join as it, as a claim would, with nothing left to merge.
 * Whether one was taken.
 */
export async function takeWaiting(
  deps: Deps,
  cid: string,
  who: { uid: string; email: string; name?: string },
  /** Read and written in the same transaction: false lets them join otherwise. */
  still: (tx: FirebaseFirestore.Transaction) => Promise<boolean> = async () => true,
) {
  const key = emailKey(who.email);
  const pid = (await waitingFor(deps, key)).find(([c]) => c === cid)?.[1];
  if (!pid) return false;
  try {
    return await take(deps, cid, who, pid, async (member, pending, byName, tx) => {
      if (!pending.exists) fail('not-found', 'notFound');
      return !member.exists && waits(pending.data()!, [key]) && (await still(tx)) ? takeWrite(null, pending.data()!, who, byName, true) : null;
    });
  } catch (e) {
    // Taken or dropped meanwhile: they join as anyone else.
    if ((e as { code?: string }).code === 'not-found') return false;
    throw e;
  }
}

/**
 * Pending member [pid] of church [cid] becomes [who] if [decide] says so,
 * with what it says to write (or throws why not): a new member with its
 * role, or, already one, merged into them; the rosters then point at them
 * and it goes. Whether it did.
 */
async function take(
  deps: Deps,
  cid: string,
  who: { uid: string; email?: string; name?: string },
  pid: string,
  decide: (
    member: FirebaseFirestore.DocumentSnapshot,
    pending: FirebaseFirestore.DocumentSnapshot,
    byName: ByName,
    tx: FirebaseFirestore.Transaction,
  ) => TakeWrite | null | Promise<TakeWrite | null>,
) {
  const pending = await deps.db.runTransaction(async (tx) => {
    const [church, member, pending] = await tx.getAll(
      deps.db.doc(`churches/${cid}`),
      deps.db.doc(`churches/${cid}/members/${who.uid}`),
      deps.db.doc(`churches/${cid}/pendingMembers/${pid}`),
    );
    const byName = smallGroupsByName((await tx.get(deps.db.collection(`churches/${cid}/smallGroups`))).docs);
    if (!isChurchOpen(church)) churchClosed();
    const write = await decide(member, pending, byName, tx);
    if (!write) return null;
    // Read current preferences in the transaction: concurrent edits are kept.
    if ('update' in write) tx.update(member.ref, { ...write.update, claimedFrom: pid });
    else tx.create(member.ref, { ...write.create, joinedAt: serverTime(), claimedFrom: pid });
    return pending;
  });
  if (!pending) return false;
  await repoint(deps, cid, pid, who.uid, (pending.get('rosterIds') as string[] | undefined) ?? []);
  await repointFamily(deps, cid, pid, who.uid, await memberName(deps, cid, who.uid));
  await moveUnavailable(deps, cid, pid, who.uid);
  await repointFillers(deps, cid, pid, who.uid);
  await dropPending(deps, cid, pending);
  return true;
}

/**
 * Merges pending member [pendingId] into member [uid] of the same church
 * (admins): for someone who joined with a different email.
 */
export async function mergePending(deps: Deps, caller: Caller | null, data: unknown) {
  const input = (data ?? {}) as { pendingId?: unknown; uid?: unknown };
  const pid = id(input.pendingId);
  const uid = id(input.uid);
  const { cid, caller: c } = await churchAccess(deps, caller, data, 'admin');
  await mergeInto(deps, cid, c.uid, pid, uid);
  return {};
}

/**
 * What mergePending writes on member doc [member] (null: none), merging
 * pending member [pending] (null: gone) into it, as asked by [me] (their
 * member doc): the fields to update, or the reason refused (thrown).
 */
export function mergeWrite(me: Doc, member: Doc | null, pending: Doc | null, byName: ByName): Doc {
  if (me.role !== 'admin') fail('permission-denied', 'permissionDenied');
  if (!pending || !member) fail('not-found', 'notFound');
  return mergedMember(member, pending, byName, true);
}

/**
 * Pending member [pid] merged into member [uid] of church [cid] by its
 * admin [admin]: the member gains what the pending member had, the rosters
 * point at them, and the pending member goes.
 */
export async function mergeInto(deps: Deps, cid: string, admin: string, pid: string, uid: string) {
  // Both looked up under this church only, so nothing crosses churches.
  const pending = await deps.db.runTransaction(async (tx) => {
    const [church, me, pending, member] = await tx.getAll(
      deps.db.doc(`churches/${cid}`),
      deps.db.doc(`churches/${cid}/members/${admin}`),
      deps.db.doc(`churches/${cid}/pendingMembers/${pid}`),
      deps.db.doc(`churches/${cid}/members/${uid}`),
    );
    const byName = smallGroupsByName((await tx.get(deps.db.collection(`churches/${cid}/smallGroups`))).docs);
    if (!me.exists) fail('permission-denied', 'permissionDenied');
    if (!isChurchOpen(church)) churchClosed();
    tx.update(member.ref, mergeWrite(me.data()!, member.data() ?? null, pending.data() ?? null, byName));
    return pending;
  });
  await repoint(deps, cid, pid, uid, (pending.get('rosterIds') as string[] | undefined) ?? []);
  await repointFamily(deps, cid, pid, uid, await memberName(deps, cid, uid));
  await moveUnavailable(deps, cid, pid, uid);
  await repointFillers(deps, cid, pid, uid);
  await dropPending(deps, cid, pending);
}

/** Member [uid]'s name in church [cid]. */
const memberName = async (deps: Deps, cid: string, uid: string) =>
  String((await deps.db.doc(`churches/${cid}/members/${uid}`).get()).get('name') ?? '');
