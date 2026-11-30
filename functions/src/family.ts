import type { DocumentReference, DocumentSnapshot, Transaction } from 'firebase-admin/firestore';

import { churchAccess } from './access.js';
import { fail, id, record, strings, type Caller, type Deps } from './common.js';
import { notifyMembers, type NotificationKind, type PushDeps, type PushMessage } from './push.js';
import type { Words } from './languages.js';

/**
 * 家人: churches/{cid}/households/{id}, people of one church who see each
 * other's serving, and hear about those of them without an account (小孩
 * without a phone).
 *
 * - `people`: uids and pending member IDs (沒有帳號的同工) in it;
 * - `noAccount`: those of [people] without an account;
 * - `invited`: uids asked to join and not answered yet; `invitedBy`: who
 *   asked each;
 * - `names`: everyone's name in it, as the church has it, for those who
 *   cannot read the member list.
 *
 * Someone without an account is added at once; someone with one is asked
 * (a push, and a row on their 首頁), and once they accept, the family they
 * had joins this one. Only the backend writes; those in it or asked, and
 * the admins, read (firestore.rules).
 */

export interface Household {
  people: string[];
  noAccount: string[];
  invited: string[];
  invitedBy: Record<string, string>;
  names: Record<string, string>;
}

const households = (deps: Pick<Deps, 'db'>, cid: string) => deps.db.collection(`churches/${cid}/households`);

const read = (doc: DocumentSnapshot): Household => household(doc.data() ?? {});

/** A household doc's data as a [Household]. */
export function household(d: Record<string, unknown>): Household {
  return {
    people: strings(d.people),
    noAccount: strings(d.noAccount),
    invited: strings(d.invited),
    invitedBy: { ...((d.invitedBy as Record<string, string> | undefined) ?? {}) },
    names: { ...((d.names as Record<string, string> | undefined) ?? {}) },
  };
}

/** [h] without [who]: out of it, or no longer asked. */
function without(h: Household, who: string): Household {
  // Asks [who] made go with them: nobody would be named as asking.
  const gone = new Set([who, ...h.invited.filter((p) => h.invitedBy[p] === who)]);
  const names = Object.fromEntries(Object.entries(h.names).filter(([p]) => p !== who && (!gone.has(p) || h.people.includes(p))));
  const invitedBy = Object.fromEntries(Object.entries(h.invitedBy).filter(([p]) => !gone.has(p)));
  return {
    people: h.people.filter((p) => p !== who),
    noAccount: h.noAccount.filter((p) => p !== who),
    invited: h.invited.filter((p) => !gone.has(p)),
    invitedBy,
    names,
  };
}

/** Whether [h] is a family still: someone with an account in it, and someone besides. */
const lasts = (h: Household) =>
  h.people.some((p) => !h.noAccount.includes(p)) && h.people.length + h.invited.length > 1;

/** Writes [h] at [ref] in [tx], or deletes it when it is no family any more. */
function put(tx: Transaction, ref: DocumentReference, h: Household) {
  if (lasts(h)) tx.set(ref, h);
  else tx.delete(ref);
}

/** The households [who] is in. */
const ofPerson = (tx: Transaction, deps: Pick<Deps, 'db'>, cid: string, who: string) =>
  tx.get(households(deps, cid).where('people', 'array-contains', who));

const nameOf = (d: DocumentSnapshot) => String(d.get('name') ?? '').trim();

/** What a family callable writes: households set (by ID) and deleted. */
export interface FamilyWrites {
  set: [string, Household][];
  delete: string[];
}

/** [h] at [id], or deleted when it is no family any more ([put]'s choice). */
const kept = (id: string, h: Household): FamilyWrites => (lasts(h) ? { set: [[id, h]], delete: [] } : { set: [], delete: [id] });

/** Writes [w] in [tx]. */
function writeAll(tx: Transaction, deps: Pick<Deps, 'db'>, cid: string, w: FamilyWrites) {
  for (const [id, h] of w.set) tx.set(households(deps, cid).doc(id), h);
  for (const id of w.delete) tx.delete(households(deps, cid).doc(id));
}

/**
 * What 加入家人 writes: [me] (uid and name) adding [who], a member called
 * [member] or one without an account called [pending] (null: not one),
 * [mine] the households they are in (by ID); a new one at [newId]. Null
 * when [who] is in or asked already; or the reason refused (thrown).
 */
export function familyAdd(
  me: { uid: string; name: string },
  who: string,
  { member, pending }: { member: string | null; pending: string | null },
  mine: [string, Household][],
  newId: string,
): FamilyWrites | null {
  if (who === me.uid) fail('invalid-argument', 'unknown');
  if (member === null && pending === null) fail('not-found', 'notFound');
  if (mine.some(([, h]) => [...h.people, ...h.invited].includes(who))) return null;
  const [id, h]: [string, Household] = mine[0]
    ? [mine[0][0], household(mine[0][1] as unknown as Record<string, unknown>)]
    : [newId, { people: [me.uid], noAccount: [], invited: [], invitedBy: {}, names: { [me.uid]: me.name.trim() } }];
  if (member !== null) {
    h.invited.push(who);
    h.invitedBy[who] = me.uid;
    h.names[who] = member.trim();
  } else {
    h.people.push(who);
    h.noAccount.push(who);
    h.names[who] = pending!.trim();
  }
  return { set: [[id, h]], delete: [] };
}

/**
 * What [me] answering [yes] to being asked into household [hid] (read as
 * [asked]; null: none) writes, [theirs] the other households they are in:
 * or the reason refused (thrown).
 */
export function familyAnswer(me: string, hid: string, asked: Household | null, theirs: [string, Household][], yes: boolean): FamilyWrites {
  if (!asked || !asked.invited.includes(me)) fail('not-found', 'notFound');
  const mine = theirs.length > 1 ? [] : theirs;
  const h = household(asked as unknown as Record<string, unknown>);
  if (!yes) return kept(hid, without(h, me));
  const joined: Household = { ...without(h, me), names: h.names };
  joined.people.push(me);
  const gone: string[] = [];
  for (const [oid, o] of mine) {
    for (const p of o.people) if (!joined.people.includes(p)) joined.people.push(p);
    for (const p of o.noAccount) if (!joined.noAccount.includes(p)) joined.noAccount.push(p);
    for (const p of o.invited) {
      if (joined.people.includes(p) || joined.invited.includes(p)) continue;
      joined.invited.push(p);
      joined.invitedBy[p] = o.invitedBy[p];
    }
    joined.names = { ...o.names, ...joined.names };
    gone.push(oid);
  }
  joined.invited = joined.invited.filter((p) => !joined.people.includes(p));
  for (const p of Object.keys(joined.invitedBy)) if (!joined.invited.includes(p)) delete joined.invitedBy[p];
  return { set: [[hid, joined]], delete: gone };
}

/** What 移出 [who] from [mine], the caller's households, writes. */
export function familyRemove(who: string, mine: [string, Household][]): FamilyWrites {
  const out: FamilyWrites = { set: [], delete: [] };
  for (const [id, h] of mine) {
    const w = kept(id, without(h, who));
    out.set.push(...w.set);
    out.delete.push(...w.delete);
  }
  return out;
}

/** What an admin taking [who] out of household [hid] ([h]; null: none) writes; or the reason refused (thrown). */
export function householdRemove(hid: string, h: Household | null, who: string): FamilyWrites {
  if (!h || !h.people.includes(who)) fail('not-found', 'notFound');
  return kept(hid, without(h, who));
}

/**
 * Who hears of each of [ids] (同工 without an account) in [all], the
 * church's households: those with an account in their families, sorted
 * (pendingMembers `heardBy`, [onHouseholdWritten]).
 */
export function heardBy(all: Household[], ids: string[]) {
  const families = familiesIn(all, ids);
  return new Map(ids.map((id) => [id, [...(families.get(id)?.to ?? [])].sort()]));
}

/**
 * The family of each of [ids] without an account in households [all]:
 * their name (the first household's to know it), and the uids of those
 * with an account in their households.
 */
export function familiesIn(all: Household[], ids: string[]) {
  const out = new Map<string, { name: string; to: string[] }>();
  for (const h of all) {
    for (const kid of h.noAccount) {
      if (!ids.includes(kid)) continue;
      const was = out.get(kid);
      const to = h.people.filter((p) => !h.noAccount.includes(p));
      out.set(kid, { name: was?.name || h.names[kid] || '', to: [...new Set([...(was?.to ?? []), ...to])] });
    }
  }
  return out;
}

/**
 * 加入家人: the caller adds `data.id`, anyone else in the church, to their
 * family, making one if they have none. One without an account is in at
 * once; one with an account is asked, with a push.
 */
export async function addFamily(deps: Deps & PushDeps, caller: Caller | null, data: unknown) {
  const input = record(data);
  if (Object.keys(input).some((k) => !['churchId', 'id'].includes(k))) fail('invalid-argument', 'unknown');
  const who = id(input.id);
  const { cid, caller: c, church, member: me } = await churchAccess(deps, caller, data, 'member');
  const root = deps.db.doc(`churches/${cid}`);
  const asked = await deps.db.runTransaction(async (tx) => {
    const [member, pending] = await tx.getAll(root.collection('members').doc(who), root.collection('pendingMembers').doc(who));
    const mine = member.exists || pending.exists ? (await ofPerson(tx, deps, cid, c.uid)).docs : [];
    const w = familyAdd(
      { uid: c.uid, name: String(me.get('name') ?? '') },
      who,
      { member: member.exists ? String(member.get('name') ?? '') : null, pending: pending.exists ? String(pending.get('name') ?? '') : null },
      mine.map((d) => [d.id, read(d)]),
      households(deps, cid).doc().id,
    );
    if (!w) return false;
    writeAll(tx, deps, cid, w);
    return member.exists;
  });
  if (asked) {
    const name = nameOf(me);
    // Asked once, and to be answered: the app has no switch to turn it off.
    await notifyMembers(deps, cid, [who], 'family', (w) => ({ title: church.get('name') as string, body: w.familyAsked(name), link: '/home' }));
  }
  return {};
}

/**
 * The caller answers being asked into household `data.householdId`:
 * `data.yes` joins it, and the family they had joins it too; no leaves it.
 * One in two families already (a child of parents apart, who each added
 * them before they signed in) joins only this one: theirs stay apart.
 */
export async function answerFamily(deps: Deps, caller: Caller | null, data: unknown) {
  const input = record(data);
  if (Object.keys(input).some((k) => !['churchId', 'householdId', 'yes'].includes(k)) || typeof input.yes !== 'boolean') {
    fail('invalid-argument', 'unknown');
  }
  const hid = id(input.householdId);
  const { cid, caller: c } = await churchAccess(deps, caller, data, 'member');
  await deps.db.runTransaction(async (tx) => {
    const doc = await tx.get(households(deps, cid).doc(hid));
    const asked = doc.exists ? read(doc) : null;
    const theirs = asked?.invited.includes(c.uid) ? (await ofPerson(tx, deps, cid, c.uid)).docs.filter((d) => d.id !== hid) : [];
    writeAll(tx, deps, cid, familyAnswer(c.uid, hid, asked, theirs.map((d) => [d.id, read(d)]), input.yes as boolean));
  });
  return {};
}

/**
 * 移出 (or 收回, for one asked): `data.id` out of the caller's family. The
 * caller themself leaves it. What is left of one is no family.
 */
export async function removeFamily(deps: Deps, caller: Caller | null, data: unknown) {
  const input = record(data);
  if (Object.keys(input).some((k) => !['churchId', 'id'].includes(k))) fail('invalid-argument', 'unknown');
  const who = id(input.id);
  const { cid, caller: c } = await churchAccess(deps, caller, data, 'member');
  await deps.db.runTransaction(async (tx) => {
    writeAll(tx, deps, cid, familyRemove(who, (await ofPerson(tx, deps, cid, c.uid)).docs.map((d) => [d.id, read(d)])));
  });
  return {};
}

/**
 * An admin, on someone's page: `data.id` out of household
 * `data.householdId`, as a family member's 移出 does.
 */
export async function removeFromHousehold(deps: Deps, caller: Caller | null, data: unknown) {
  const input = record(data);
  if (Object.keys(input).some((k) => !['churchId', 'householdId', 'id'].includes(k))) fail('invalid-argument', 'unknown');
  const who = id(input.id);
  const hid = id(input.householdId);
  const { cid } = await churchAccess(deps, caller, data, 'admin');
  await deps.db.runTransaction(async (tx) => {
    const doc = await tx.get(households(deps, cid).doc(hid));
    writeAll(tx, deps, cid, householdRemove(hid, doc.exists ? read(doc) : null, who));
  });
  return {};
}

/** Everyone in the church but the caller, to add as family: names, and whether each has an account. No emails. */
export async function familyCandidates(deps: Deps, caller: Caller | null, data: unknown) {
  const { cid, caller: c } = await churchAccess(deps, caller, data, 'member');
  const [members, pending] = await Promise.all([
    deps.db.collection(`churches/${cid}/members`).get(),
    deps.db.collection(`churches/${cid}/pendingMembers`).get(),
  ]);
  const people = [
    ...members.docs.filter((m) => m.id !== c.uid).map((m) => ({ id: m.id, name: nameOf(m), account: true })),
    ...pending.docs.map((p) => ({ id: p.id, name: nameOf(p), account: false })),
  ].filter((p) => p.name);
  return { people };
}

/** For each household [who] is in, one transaction's change [change] of it. */
async function eachHousehold(deps: Pick<Deps, 'db'>, cid: string, who: string, change: (h: Household) => Household) {
  const q = await households(deps, cid).where('people', 'array-contains', who).get();
  const asked = await households(deps, cid).where('invited', 'array-contains', who).get();
  for (const ref of new Set([...q.docs, ...asked.docs].map((d) => d.ref.path))) {
    await deps.db.runTransaction(async (tx) => {
      const doc = await tx.get(deps.db.doc(ref));
      if (doc.exists) put(tx, doc.ref, change(read(doc)));
    });
  }
}

/** [who] left the church, or was deleted: out of every family. */
export const leaveFamilies = (deps: Pick<Deps, 'db'>, cid: string, who: string) =>
  eachHousehold(deps, cid, who, (h) => without(h, who));

/** Pending member [pid] is member [uid] now, called [name]: their families keep them, with an account. */
export const repointFamily = (deps: Pick<Deps, 'db'>, cid: string, pid: string, uid: string, name: string) =>
  eachHousehold(deps, cid, pid, (h) => {
    const next = without(h, pid);
    if (!next.people.includes(uid)) next.people.push(uid);
    // Asked already, they are in now.
    next.invited = next.invited.filter((p) => p !== uid);
    delete next.invitedBy[uid];
    next.names[uid] = name || h.names[pid] || '';
    return next;
  });

/** [who] is called [name] now, in their families too. */
export const renameInFamilies = (deps: Pick<Deps, 'db'>, cid: string, who: string, name: string) =>
  eachHousehold(deps, cid, who, (h) => ({ ...h, names: { ...h.names, [who]: name } }));

/** The households with any of [ids] in them without an account. */
async function householdsOf(deps: Pick<Deps, 'db'>, cid: string, ids: string[]) {
  const all: Household[] = [];
  for (let i = 0; i < ids.length; i += 30) {
    const q = await households(deps, cid).where('noAccount', 'array-contains-any', ids.slice(i, i + 30)).get();
    all.push(...q.docs.map(read));
  }
  return all;
}

/**
 * The family of each of [ids] without an account: their name, and the uids
 * of those with an account in their households, who hear about them.
 */
export async function familiesOf(deps: Pick<Deps, 'db'>, cid: string, ids: string[]) {
  return familiesIn(await householdsOf(deps, cid, ids), ids);
}

/**
 * The households trigger: marks each of the 同工 without an account who
 * was or is in household [before]/[after] with who in their families now
 * hears of them, those with an account (`heardBy` on their pending
 * member), for those who arrange and cannot read households: 安排服事
 * counts them among whom 通知 tells, unless only the one pressing it
 * would hear (rosterNewsPeople.ts planned, tellPlanned). One claimed
 * meanwhile is pending no more and left so.
 */
export async function onHouseholdWritten(
  deps: Pick<Deps, 'db'>,
  cid: string,
  before: DocumentSnapshot | undefined,
  after: DocumentSnapshot | undefined,
) {
  const ids = [...new Set([...(before?.exists ? read(before).noAccount : []), ...(after?.exists ? read(after).noAccount : [])])];
  const heard = heardBy(ids.length ? await householdsOf(deps, cid, ids) : [], ids);
  for (const pid of ids) {
    try {
      await deps.db.doc(`churches/${cid}/pendingMembers/${pid}`).update({ heardBy: heard.get(pid)! });
    } catch (e) {
      // gRPC NOT_FOUND: claimed, or deleted.
      if ((e as { code?: number }).code !== 5) throw e;
    }
  }
}

/**
 * Tells [about] (a uid, or a pending member's ID) [message]: themself, if
 * they have an account, else their families, by their name ([message]'s
 * second argument; null for themself). [except] hears nothing (who made
 * the change). Returns how many devices it reached.
 */
export async function notifyAbout(
  deps: PushDeps,
  cid: string,
  about: string,
  kind: NotificationKind,
  message: (w: Words, name: string | null) => PushMessage,
  except?: string,
  /** [about]'s family, when the caller looked it up already ([familiesOf]); none is looked up. */
  known?: { name: string; to: string[] } | null,
) {
  let sent = 0;
  if (about !== except) sent += await notifyMembers(deps, cid, [about], kind, (w) => message(w, null));
  const family = known === undefined ? (await familiesOf(deps, cid, [about])).get(about) : known;
  if (family) {
    const to = family.to.filter((u) => u !== except);
    sent += await notifyMembers(deps, cid, to, kind, (w) => message(w, family.name));
  }
  return sent;
}
