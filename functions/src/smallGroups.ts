import { FieldValue, type DocumentSnapshot, type Transaction } from 'firebase-admin/firestore';
import { isDeepStrictEqual } from 'node:util';

import { accessIn, churchAccess, type ChurchAccess } from './access.js';
import { fail, isDateKey, record, strings, text, type Caller, type Deps } from './common.js';
import { weekdayOf } from './attendance.js';
import { givenBy, identitiesOf, withIdentities, type Identity } from './identities.js';
import { LIMITS, TEXT_LIMITS } from './limits.js';
import { smallGroupService, type Powers } from './powers.js';
import { renameGroupOnRosters } from './renames.js';

/**
 * 小組 (#85): churches/{cid}/smallGroups/{id}, each in one service
 * (`service`), with `name` and, for 回報人數, when it meets (`weekday`,
 * `every` 1 or 2 weeks, `startsOn` a day it met). settings/smallGroups
 * keeps every ID ever used (`ids`), which the rules check members' fields
 * against. An admin or the service's 負責人 or 牧者 opens, changes and
 * closes one and names its 小組長; its 小組長 may set when it meets (a 身分, `{kind: 'lead', smallGroup}`,
 * with `leadSmallGroups` for the rules), which the rules cannot let them
 * write on another member: all of it is done here.
 */

/** Makes or takes away [m]'s 小組長 of [id], as [by] asked, with the projection the rules read, and writes [also] with it. */
function setLead(tx: Transaction, m: DocumentSnapshot, id: string, lead: boolean, by: string, also: Record<string, unknown> = {}) {
  tx.update(m.ref, { ...ledSmallGroup(m.data()!, id, lead), ...givenBy(by), ...also });
}

/** Member doc [m]'s 身分 fields as 小組長 of [id] or not. */
export function ledSmallGroup(m: Record<string, unknown>, id: string, lead: boolean) {
  const others = identitiesOf(m).filter((i) => !('smallGroup' in i && i.smallGroup === id));
  return withIdentities(m, lead ? [...others, { kind: 'lead', smallGroup: id }] : others);
}

/**
 * `{ churchId, op: 'save', group: { id?, name, service, weekday?, every?,
 * monthWeeks?, startsOn? }, leads? }` opens a 小組 (no id) or changes one, and with
 * `leads` (uids) makes them its 小組長 and nobody else; `{ churchId, op:
 * 'delete', id }` closes it, taking it off its 小組長 and 同工. Its 人數
 * stay. Returns its id. A change saying what it was made over, `before`
 * (the 小組 as `group`) or `leadsBefore` (its 小組長), is refused
 * (conflict) once that has changed: an undo overwrites no one. `{
 * churchId, op: 'order', service, ids }` puts the service's 小組 in that
 * order (`order`, 0 on), refused (conflict) unless `ids` are all of them;
 * saving one keeps its place, which `before` leaves out.
 */
export async function editSmallGroup(deps: Deps, caller: Caller | null, data: unknown) {
  const access = await churchAccess(deps, caller, data, 'member');
  const { cid } = access;
  const input = record(data);
  if (input.op === 'order') return orderSmallGroups(deps, access, input);
  if (input.op !== 'save' && input.op !== 'delete') fail('invalid-argument', 'unknown');
  const saving = input.op === 'save';
  const group = saving ? record(input.group) : {};
  const id = saving ? group.id : input.id;
  if (id !== undefined && (typeof id !== 'string' || !/^[A-Za-z0-9_-]{1,64}$/.test(id))) fail('invalid-argument', 'unknown');
  if (!saving && id === undefined) fail('invalid-argument', 'unknown');
  const uids = (v: unknown) => {
    if (v === undefined) return null;
    const list = strings(v);
    if (!Array.isArray(v) || list.length !== v.length || list.length > 20 || list.some((u) => !/^[A-Za-z0-9_-]{1,128}$/.test(u))) {
      fail('invalid-argument', 'unknown');
    }
    return list;
  };
  const leads = uids(input.leads);
  const leadsBefore = uids(input.leadsBefore);
  const ask: SmallGroupAsk = saving
    ? { op: 'save', isNew: id === undefined, group, before: input.before === undefined ? undefined : record(input.before), leads, leadsBefore }
    : { op: 'delete', isNew: false, leads, leadsBefore };
  // As the app sends them, checked before anything is read.
  checkedSmallGroup(ask);

  const root = deps.db.doc(`churches/${cid}`);
  const at = id === undefined ? root.collection('smallGroups').doc() : root.collection('smallGroups').doc(id as string);
  let renamed: string | null = null;
  await deps.db.runTransaction(async (tx) => {
    const { powers, docs: [services, was] } = await accessIn(tx, deps, access, root.collection('settings').doc('services'), at);
    // Who leads it now, and who is one of it: changed with it.
    const [nowLeads, staff, staffWithout] = await Promise.all([
      tx.get(root.collection('members').where('leadSmallGroups', 'array-contains', at.id)),
      saving ? null : tx.get(root.collection('members').where('smallGroups', 'array-contains', at.id)),
      // The 同工 without an account put in it too.
      saving ? null : tx.get(root.collection('pendingMembers').where('smallGroups', 'array-contains', at.id)),
    ]);
    const named = leads ? ((leads.length ? await tx.getAll(...leads.map((u) => root.collection('members').doc(u))) : []) as DocumentSnapshot[]) : [];
    const writes = smallGroupWrite(powers, {
      id: at.id,
      was: was.data() ?? null,
      services: services.data(),
      leadsNow: nowLeads.docs.map((m) => m.id),
      staff: staff?.docs.map((m) => m.id) ?? [],
      staffWithout: staffWithout?.docs.map((p) => p.id) ?? [],
      members: new Set(named.filter((m) => m.exists).map((m) => m.id)),
    }, ask);
    const docOf = new Map([...nowLeads.docs, ...named].map((m) => [m.id, m]));
    const out = { smallGroups: FieldValue.arrayRemove(at.id) };
    if (writes.group === null) tx.delete(at);
    else {
      tx.set(at, writes.group);
      tx.set(root.collection('settings').doc('smallGroups'), { ids: FieldValue.arrayUnion(at.id) }, { merge: true });
    }
    for (const l of writes.leads) setLead(tx, docOf.get(l.uid)!, at.id, l.lead, access.caller.uid, l.leave ? out : {});
    for (const uid of writes.leave.members) tx.update(root.collection('members').doc(uid), out);
    for (const pid of writes.leave.pending) tx.update(root.collection('pendingMembers').doc(pid), out);
    renamed = writes.renamed;
  });
  // The days that give it a duty (服事交給小組) call it by its new name.
  if (renamed !== null) await renameGroupOnRosters(deps, cid, at.id, renamed);
  return { id: at.id };
}

/** What editSmallGroup is asked, of a 小組: saved (`group`, made over `before`) or closed, with its 小組長 `leads` (made over `leadsBefore`). */
export interface SmallGroupAsk {
  op: 'save' | 'delete';
  /** Opened now: no id given. */
  isNew: boolean;
  group?: Record<string, unknown>;
  before?: Record<string, unknown>;
  leads: string[] | null;
  leadsBefore: string[] | null;
}

/** [ask]'s 小組 and what it was made over, checked: or refused (thrown). */
function checkedSmallGroup(ask: SmallGroupAsk) {
  const fields = ask.op === 'save' ? smallGroupFields(ask.group!) : null;
  const seen = ask.op === 'save' && !ask.isNew && ask.before !== undefined ? smallGroupSeen(ask.before) : null;
  return { fields, seen };
}

/** What editSmallGroup writes: the 小組 (null: deleted), who leads it now or not (and leaves it), who else leaves it, and its new name for the rosters (null: the same). */
export interface SmallGroupWrites {
  group: Record<string, unknown> | null;
  leads: { uid: string; lead: boolean; leave?: boolean }[];
  leave: { members: string[]; pending: string[] };
  renamed: string | null;
}

/**
 * What editSmallGroup writes for 小組 [id] as [powers] asked [ask], it
 * being [was] (null: none yet), the church's settings/services
 * [services], led by [leadsNow], with members [staff] and pending members
 * [staffWithout] in it, and [members] those of the `leads` asked who are
 * members: or the reason refused (thrown). Its fields are looked at
 * first, then whether it is there, who may, whether it changed since
 * (`before`), its service, whether its 小組長 changed since
 * (`leadsBefore`), and the 小組長 asked.
 */
export function smallGroupWrite(
  powers: Powers,
  read: {
    id: string;
    was: Record<string, unknown> | null;
    services: Record<string, unknown> | undefined;
    leadsNow: string[];
    staff: string[];
    staffWithout: string[];
    members: Set<string>;
  },
  ask: SmallGroupAsk,
): SmallGroupWrites {
  const { fields, seen } = checkedSmallGroup(ask);
  const { id, was, leadsNow } = read;
  if (!ask.isNew && !was) fail('not-found', 'notFound');
  const before = was ? smallGroupService(was) : null;
  const after = (fields?.service as string | undefined) ?? null;
  // Its 小組長 set when it meets, and nothing else.
  const scheduling = !!was && fields !== null && ask.leads === null
    && fields.name === was.name && fields.service === before
    && before !== null && powers.schedulesSmallGroup({ kind: 'small', id, service: before });
  if (!scheduling && !powers.mayEditSmallGroup(before, after)) fail('permission-denied', 'permissionDenied');
  const { order, ...stored } = was ?? {};
  if (seen && !isDeepStrictEqual(seen, { ...stored, service: before })) fail('aborted', 'conflict');
  if (after !== null && !((read.services?.services as { id: string }[] | undefined) ?? []).some((s) => s.id === after)) {
    fail('invalid-argument', 'unknown');
  }
  if (ask.leadsBefore && !isDeepStrictEqual(new Set(ask.leadsBefore), new Set(leadsNow))) fail('aborted', 'conflict');
  if (ask.leads?.some((u) => !read.members.has(u))) fail('not-found', 'notFound');
  if (fields === null) {
    return {
      group: null,
      leads: leadsNow.map((uid) => ({ uid, lead: false, leave: true })),
      leave: { members: read.staff.filter((u) => !leadsNow.includes(u)), pending: read.staffWithout },
      renamed: null,
    };
  }
  const leads = ask.leads;
  return {
    // Moved to another service: last there, till placed.
    group: order === undefined || after !== before ? fields : { ...fields, order },
    leads: leads
      ? [
          ...leadsNow.filter((u) => !leads.includes(u)).map((uid) => ({ uid, lead: false })),
          ...leads.filter((u) => !leadsNow.includes(u)).map((uid) => ({ uid, lead: true })),
        ]
      : [],
    leave: { members: [], pending: [] },
    renamed: was && was.name !== fields.name ? (fields.name as string) : null,
  };
}

/** editSmallGroup's `order`: [input].ids, every 小組 of [input].service, in that order. */
async function orderSmallGroups(deps: Deps, access: ChurchAccess, input: Record<string, unknown>) {
  const { service, ids } = input;
  if (typeof service !== 'string' || !/^[A-Za-z0-9_-]{1,64}$/.test(service) || !Array.isArray(ids)
      || ids.length > LIMITS.ordered || ids.some((id) => typeof id !== 'string' || !/^[A-Za-z0-9_-]{1,64}$/.test(id))) {
    fail('invalid-argument', 'unknown');
  }
  const root = deps.db.doc(`churches/${access.cid}`);
  await deps.db.runTransaction(async (tx) => {
    const { powers } = await accessIn(tx, deps, access);
    if (!powers.mayEditSmallGroup(service, service)) fail('permission-denied', 'permissionDenied');
    const now = await tx.get(root.collection('smallGroups').where('service', '==', service));
    const named = new Set(ids as string[]);
    if (named.size !== ids.length || named.size !== now.size || now.docs.some((g) => !named.has(g.id))) {
      fail('aborted', 'conflict');
    }
    (ids as string[]).forEach((id, i) => tx.update(root.collection('smallGroups').doc(id), { order: i }));
  });
  return {};
}

/**
 * A 小組's 聚會時間 as the app sends it, checked: `{ weekday?, every?, monthWeeks?, startsOn? }`,
 * or null when it is not one. The app's meetingTimeOf (domain/meeting_time.dart) is the same;
 * both run `meetingTime` in testdata/church_rules.json.
 */
export function meetingTimeFields(g: Record<string, unknown>): Record<string, unknown> | null {
  const out: Record<string, unknown> = {};
  if (g.weekday !== undefined && g.weekday !== null) {
    if (!Number.isInteger(g.weekday) || (g.weekday as number) < 1 || (g.weekday as number) > 7) return null;
    out.weekday = g.weekday;
  }
  if (g.every !== undefined && g.every !== null) {
    if (g.every !== 1 && g.every !== 2) return null;
    out.every = g.every;
  }
  // Those weeks of each month (第 1、3 個週五) instead of every [every].
  if (g.monthWeeks !== undefined && g.monthWeeks !== null) {
    const weeks = g.monthWeeks;
    if (!Array.isArray(weeks) || weeks.length > LIMITS.monthWeeks || new Set(weeks).size !== weeks.length
        || weeks.some((w) => !Number.isInteger(w) || w < 1 || w > LIMITS.monthWeeks) || out.weekday === undefined) {
      return null;
    }
    if (weeks.length > 0) out.monthWeeks = [...(weeks as number[])].sort((a, b) => a - b);
  }
  if (g.startsOn !== undefined && g.startsOn !== null) {
    // A day it meets: on its weekday.
    if (!isDateKey(g.startsOn) || out.weekday === undefined
        || weekdayOf(g.startsOn) !== out.weekday) return null;
    out.startsOn = g.startsOn;
  }
  return out;
}

/** What a 小組 is to be, as the app sends it, checked: it is in a service. */
function smallGroupFields(g: Record<string, unknown>) {
  if (typeof g.service !== 'string' || !/^[A-Za-z0-9_-]{1,64}$/.test(g.service)) fail('invalid-argument', 'unknown');
  return smallGroupSeen(g);
}

/** What a 小組 was, as the app showed it, checked: it may be in no service, '', null or not said ([smallGroupService]). */
function smallGroupSeen(g: Record<string, unknown>) {
  const service = g.service ?? '';
  if (typeof service !== 'string' || !/^[A-Za-z0-9_-]{0,64}$/.test(service)) fail('invalid-argument', 'unknown');
  const out: Record<string, unknown> = { name: text(g.name, TEXT_LIMITS.profileName), service };
  const time = meetingTimeFields(g);
  if (time === null) fail('invalid-argument', 'unknown');
  Object.assign(out, time);
  return out;
}

// From the names self-host and older versions kept (`zones[].smallGroups`).

/** The 小組 a member's [zones] name, once each: `{ service, name }`. */
export function namedSmallGroups(zones: unknown) {
  const out = new Map<string, { service: string; name: string }>();
  for (const z of (Array.isArray(zones) ? zones : []) as { serviceType?: unknown; smallGroups?: unknown }[]) {
    if (typeof z?.serviceType !== 'string') continue;
    for (const name of strings(z.smallGroups)) {
      const n = name.trim();
      if (n) out.set(nameKey(z.serviceType, n), { service: z.serviceType, name: n });
    }
  }
  return [...out.values()];
}

/** How [smallGroupsByName] keys a 小組. */
export const nameKey = (service: string, name: string) => `${service}\u0000${name.trim()}`;

/** The 小組 in [docs] (churches/{cid}/smallGroups) by service and name; the first, for two of one name. */
export function smallGroupsByName(docs: DocumentSnapshot[]) {
  const out = new Map<string, string>();
  for (const g of [...docs].sort((a, b) => a.id.localeCompare(b.id))) {
    const key = nameKey(g.get('service') as string, g.get('name') as string);
    if (!out.has(key)) out.set(key, g.id);
  }
  return out;
}

/**
 * What a member moved from self-host or an older version is in, by the
 * names their [zones] keep: the 小組 they are one of (`smallGroups`), and
 * for a 小組長 there (`role` leader) the 身分 of leading those.
 */
export function claimedSmallGroups(zones: unknown, role: unknown, byName: Map<string, string>) {
  const ids = [...new Set(namedSmallGroups(zones).flatMap((g) => byName.get(nameKey(g.service, g.name)) ?? []))];
  return {
    smallGroups: ids,
    identities: role === 'leader' ? ids.map((smallGroup): Identity => ({ kind: 'lead', smallGroup })) : [],
  };
}
