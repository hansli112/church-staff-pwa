import type { DocumentSnapshot } from 'firebase-admin/firestore';

import { churchAccess } from './access.js';
import { fail, id, record, text, type Caller, type Deps } from './common.js';
import { renameInFamilies } from './family.js';
import { TEXT_LIMITS } from './limits.js';
import type { Powers } from './powers.js';
import { nameKey } from './text.js';

/**
 * Someone renamed: the rosters that name them, and the staff orders that
 * rank them, both of which hold names, not IDs.
 */

/** A roster duty as stored: the names shown, and those of members (or pending members) to their IDs. */
export type DutyDoc = { people?: string[]; uids?: Record<string, string>; groups?: Record<string, string> };

/**
 * Rewrites, with [change], each duty of every roster that names [id]: the
 * days [recorded] for them (a move's), and any they were put on since.
 * Every roster of the church is read for those, once a person. [change]
 * gives back the duty itself when nothing is to change. [also] is written
 * with the duties a day changed (a claim's `via`).
 */
export async function rewriteDutiesOf(
  deps: Deps,
  cid: string,
  id: string,
  recorded: string[],
  change: (d: DutyDoc) => DutyDoc,
  also: Record<string, unknown> = {},
) {
  const all = await deps.db.collection(`churches/${cid}/rosters`).get();
  const since = all.docs
    .filter((r) => ((r.get('duties') as DutyDoc[] | undefined) ?? [])
      .some((d) => Object.values(d?.uids ?? {}).includes(id)))
    .map((r) => r.id);
  const rosterIds = [...new Set([...recorded, ...since])];
  // One transaction per day, a few at a time: an editor changing the same
  // day meanwhile is never overwritten.
  const one = (rosterId: string) =>
    deps.db.runTransaction(async (tx) => {
      const ref = deps.db.doc(`churches/${cid}/rosters/${rosterId}`);
      const s = await tx.get(ref);
      const duties = s.get('duties') as DutyDoc[] | undefined;
      if (!s.exists || !Array.isArray(duties)) return;
      const next = duties.map(change);
      if (next.some((d, i) => d !== duties[i])) tx.update(ref, { ...also, duties: next });
    });
  for (let i = 0; i < rosterIds.length; i += 10) await Promise.all(rosterIds.slice(i, i + 10).map(one));
}

/**
 * [d] with [id]'s name now [name], where it was in `people` and in `uids`
 * (as Duty.renamed in the app); [d] itself when it is that already.
 */
export function renamedDuty(d: DutyDoc, id: string, name: string): DutyDoc {
  const old = new Set(Object.entries(d.uids ?? {}).filter(([n, u]) => u === id && n !== name).map(([n]) => n));
  if (old.size === 0) return d;
  return {
    ...d,
    people: [...new Set((d.people ?? []).map((p) => (old.has(p) ? name : p)))],
    uids: Object.fromEntries(Object.entries(d.uids ?? {}).map(([n, u]) => [old.has(n) ? name : n, u])),
  };
}

/**
 * [d] with 小組 [id] given it (服事交給小組) now named [name], in `people`
 * and `groups`, as Duty.renamedGroup in the app; [d] itself when it is
 * that already, or not given to it.
 */
export function renamedGroupDuty(d: DutyDoc, id: string, name: string): DutyDoc {
  const old = new Set(Object.entries(d.groups ?? {}).filter(([n, g]) => g === id && n !== name).map(([n]) => n));
  if (old.size === 0) return d;
  return {
    ...d,
    people: [...new Set((d.people ?? []).map((p) => (old.has(p) ? name : p)))],
    groups: Object.fromEntries(Object.entries(d.groups ?? {}).map(([n, g]) => [old.has(n) ? name : n, g])),
  };
}

/** 小組 [id] of church [cid] renamed [name]: every roster that gives it a duty says [name]. */
export async function renameGroupOnRosters(deps: Deps, cid: string, id: string, name: string) {
  const all = await deps.db.collection(`churches/${cid}/rosters`).get();
  const ids = all.docs
    .filter((r) => ((r.get('duties') as DutyDoc[] | undefined) ?? []).some((d) => Object.values(d?.groups ?? {}).includes(id)))
    .map((r) => r.id);
  for (const rosterId of ids) {
    await deps.db.runTransaction(async (tx) => {
      const ref = deps.db.doc(`churches/${cid}/rosters/${rosterId}`);
      const s = await tx.get(ref);
      const duties = s.get('duties') as DutyDoc[] | undefined;
      if (!s.exists || !Array.isArray(duties)) return;
      const next = duties.map((d) => renamedGroupDuty(d, id, name));
      if (next.some((d, i) => d !== duties[i])) tx.update(ref, { duties: next });
    });
  }
}

/**
 * [id] (a member's uid, or a pending member's ID) of church [cid], once
 * [old], is [name] now: every roster naming them says [name], the days
 * [recorded] for them too, every staff order ranking [old] ranks [name] in
 * its place, and their 家人 call them [name]. Safe to run again.
 */
export async function renameInChurch(deps: Deps, cid: string, id: string, old: string, name: string, recorded: string[] = []) {
  await rewriteDutiesOf(deps, cid, id, recorded, (d) => renamedDuty(d, id, name));
  if (old !== name) await renameInFamilies(deps, cid, id, name);
  if (!old || old === name) return;
  const orders = await deps.db.collection(`churches/${cid}/staff_orders`).get();
  await Promise.all(
    orders.docs
      .filter((o) => Object.values((o.get('roles') as Record<string, unknown> | undefined) ?? {}).some((l) => Array.isArray(l) && l.includes(old)))
      .map((o) =>
        deps.db.runTransaction(async (tx) => {
          const s = await tx.get(o.ref);
          const roles = (s.get('roles') as Record<string, unknown> | undefined) ?? {};
          const next = Object.fromEntries(
            Object.entries(roles).map(([role, l]) => [role, Array.isArray(l) ? [...new Set(l.map((n) => (n === old ? name : n)))] : l]),
          );
          tx.update(o.ref, { roles: next });
        }),
      ),
  );
}

/**
 * 改同工的名字: an admin, or 行政 of anyone but an admin, calls [data.uid] [data.name] in this
 * church only, on its rosters too. Not to a name someone in the church
 * has, as renamePending: rosters and pickers tell people apart by name.
 * Their own new account name later is theirs in every church again
 * (syncProfileName).
 */
export async function renameMember(deps: Deps, caller: Caller | null, data: unknown) {
  const input = record(data);
  if (Object.keys(input).some((k) => !['churchId', 'uid', 'name'].includes(k))) fail('invalid-argument', 'unknown');
  const uid = id(input.uid);
  const name = text(input.name, TEXT_LIMITS.profileName);
  const { cid, powers } = await churchAccess(deps, caller, data, { group: 'roster-editors' });
  const [member, members, pending] = await Promise.all([
    deps.db.doc(`churches/${cid}/members/${uid}`).get(),
    deps.db.collection(`churches/${cid}/members`).get(),
    deps.db.collection(`churches/${cid}/pendingMembers`).get(),
  ]);
  renameWrite(powers, { target: member.data() ?? null, names: namesOf([...members.docs.filter((m) => m.id !== uid), ...pending.docs]) }, name);
  // The rosters first: tried again, the old name is still there to find.
  await renameInChurch(deps, cid, uid, String(member.get('name') ?? ''), name);
  await member.ref.update({ name });
  return {};
}

/** The names of [docs] (members, pending members), as a name taken is looked for. */
export const namesOf = (docs: DocumentSnapshot[]) => docs.map((d) => String(d.get('name') ?? ''));

/**
 * What renaming [target] (a member or a pending member; null: none) to
 * [raw] writes, as [powers] asked, [names] being everyone else's in the
 * church: or the reason refused (thrown). The name is looked at first,
 * then who may (an admin, or 行政 of anyone but an admin), then whom, then
 * whether someone has the name: rosters and pickers tell people apart by it.
 */
export function renameWrite(
  powers: Powers,
  { target, names }: { target: Record<string, unknown> | null; names: string[] },
  raw: unknown,
): { name: string } {
  const name = text(raw, TEXT_LIMITS.profileName);
  if (!powers.inGroup('roster-editors')) fail('permission-denied', 'permissionDenied');
  if (!target) fail('not-found', 'notFound');
  // 行政 change anyone but an admin, as they move them (groupMembership).
  if (!powers.admin && target.role === 'admin') fail('permission-denied', 'permissionDenied');
  const key = nameKey(name);
  if (names.some((n) => nameKey(n) === key)) fail('already-exists', 'duplicateName');
  return { name };
}
