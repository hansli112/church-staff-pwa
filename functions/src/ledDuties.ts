import { FieldValue } from 'firebase-admin/firestore';
import { isDeepStrictEqual } from 'node:util';

import { accessIn, churchAccess } from './access.js';
import { dutyKey, identitiesOf, sameIdentity, withIdentities, type Identity } from './identities.js';
import { fail, isDateKey, record, type Caller, type Deps } from './common.js';
import { APP_VIAS, type Via } from './rosterNews.js';
import { TEXT_LIMITS } from './limits.js';
import { characterCount } from './text.js';
import { logRosterEdit } from './usage.js';

/**
 * A 服事項目's 負責人 arranging the duties they lead: 主日崇拜's 攝影's
 * 負責人 puts people on it, and touches nothing else on the day. The rules cannot tell one duty from another in
 * a roster's duties list, so these writes come here instead of going to
 * Firestore.
 *
 * Like the app's own roster writes, a compare-and-set: [before] is the
 * days as the app showed them, refused with conflict once any differs from
 * what is stored, so nobody's newer change is overwritten.
 */

interface Duty {
  role: string;
  people: string[];
  uids: Record<string, string>;
  /** 服事交給小組: name → 小組 id. */
  groups?: Record<string, string>;
  /** 待定 on purpose (先空著), while nobody is on it. */
  undecided?: true;
}

type Roster = Record<string, unknown> & { duties: Duty[] };

/** What makes a day what it is; the rest (updatedAt, via, movedBy, editedBy) is bookkeeping. */
const CONTENT = ['type', 'kind', 'eventId', 'title', 'dateKey', 'endDateKey', 'calendarId', 'recurringEventId', 'originalStart', 'duties', 'events'];

/**
 * [data]'s content as the app encodes it (rosterToJson): no events or
 * duties is an empty list, and a name's uid counts only while the name is
 * listed. Days written by older versions or the backend compare equal to
 * the app's copy of them.
 */
function content(data: Record<string, unknown> | undefined) {
  if (data === undefined) return null;
  const out: Record<string, unknown> = Object.fromEntries(CONTENT.filter((k) => k in data).map((k) => [k, data[k]]));
  out.events = Array.isArray(data.events) ? data.events : [];
  out.duties = (Array.isArray(data.duties) ? data.duties : []).map((d: Record<string, unknown>) => {
    const people = Array.isArray(d?.people) ? (d.people as unknown[]) : [];
    const uids = d?.uids && typeof d.uids === 'object' ? (d.uids as Record<string, unknown>) : {};
    const groups = d?.groups && typeof d.groups === 'object' ? (d.groups as Record<string, unknown>) : {};
    return {
      role: d?.role,
      people,
      uids: Object.fromEntries(Object.entries(uids).filter(([name]) => people.includes(name))),
      groups: Object.fromEntries(Object.entries(groups).filter(([name]) => people.includes(name))),
      undecided: d?.undecided === true && people.length === 0,
    };
  });
  return out;
}

function duty(value: unknown): Duty {
  const d = record(value);
  const people = d.people;
  const uids = record(d.uids ?? {});
  const groups = d.groups === undefined ? undefined : record(d.groups);
  if (typeof d.role !== 'string' || !Array.isArray(people) || people.some((p) => typeof p !== 'string')
      || [...Object.values(uids), ...Object.values(groups ?? {})].some((u) => typeof u !== 'string')
      || !(d.undecided === undefined || typeof d.undecided === 'boolean')) fail('invalid-argument', 'unknown');
  return {
    role: d.role,
    people: people as string[],
    uids: uids as Record<string, string>,
    ...(groups ? { groups: groups as Record<string, string> } : {}),
    ...(d.undecided === true && people.length === 0 ? { undecided: true as const } : {}),
  };
}

function roster(value: unknown): Roster | null {
  if (value === null) return null;
  const r = record(value);
  if (!Array.isArray(r.duties)) fail('invalid-argument', 'unknown');
  return { ...r, duties: r.duties.map(duty) };
}

const isText = (v: unknown, max: number) => v === undefined || (typeof v === 'string' && v.length <= max);

/**
 * A day [id] that is not made yet, as firestore.rules would take it from
 * an editor: a service's day of a service the church has, or an event's
 * roster. Fails with invalid-argument when it is neither.
 */
function newDay(id: string, day: Roster, serviceTypes: string[]) {
  const keys = Object.keys(day);
  const ok = day.kind === 'event'
    ? keys.every((k) => ['kind', 'eventId', 'title', 'dateKey', 'endDateKey', 'duties', 'events', 'calendarId', 'recurringEventId', 'originalStart'].includes(k))
      && typeof day.eventId === 'string' && id === `ev_${day.eventId}`
      && typeof day.title === 'string' && day.title.length <= 800
      && isDateKey(day.dateKey)
      && isDateKey(day.endDateKey) && day.endDateKey >= day.dateKey
      && isText(day.calendarId, 1024) && isText(day.recurringEventId, 1024) && isText(day.originalStart, 64)
    : keys.every((k) => ['type', 'dateKey', 'duties', 'events'].includes(k))
      && typeof day.type === 'string' && serviceTypes.includes(day.type)
      && isDateKey(day.dateKey) && id === `${day.dateKey}_${day.type}`;
  if (!ok || !(day.events === undefined || (Array.isArray(day.events) && day.events.length === 0))) {
    fail('invalid-argument', 'unknown');
  }
}

/**
 * Whether a 事工's 負責人 who leads [roles] on a day may change it from
 * [before] to [after] (testdata/church_rules.json, ledDuties): only those
 * duties change; a day not made yet may be made with people only on them
 * (its other duties, from the template, empty); never deleted.
 */
export function ledChangeAllowed(roles: Set<string>, before: Roster | null, after: Roster | null) {
  if (roles.size === 0 || after === null) return false;
  if (before === null) {
    return after.duties.some((d) => roles.has(d.role))
      && after.duties.every((d) => roles.has(d.role) || d.people.length === 0)
      && (after.events === undefined || (Array.isArray(after.events) && after.events.length === 0));
  }
  const { duties: b, ...restBefore } = before;
  const { duties: a, ...restAfter } = after;
  if (!isDeepStrictEqual(content(restBefore), content(restAfter))) return false;
  const others = (ds: Duty[]) => ds.filter((d) => !roles.has(d.role));
  return isDeepStrictEqual(others(b), others(a));
}

/**
 * The one duty a 事工's 負責人 adds to a day (2026-12-10): in [after] and
 * not in [before] (a day not made yet: not among the service's [template]
 * duties, which it is made with), named 1 to 40 characters with nothing
 * around them. Null when [ministryLead] is not true, when none is added,
 * more than one, one of the [template] (those have their own 負責人), or
 * one named badly.
 */
export function addedLedRole(ministryLead: boolean, template: string[], before: Roster | null, after: Roster | null): string | null {
  if (!ministryLead || after === null) return null;
  const known = new Set((before?.duties.map((d) => d.role) ?? template));
  const added = after.duties.map((d) => d.role).filter((r) => !known.has(r));
  if (added.length !== 1 || new Set(after.duties.map((d) => d.role)).size !== after.duties.length) return null;
  const [role] = added;
  return role === role.trim() && !BAD_DUTY_CHAR.test(role) && characterCount(role) >= 1
    && characterCount(role) <= TEXT_LIMITS.ledDutyName && !template.includes(role) ? role : null;
}

/**
 * Line breaks, other control and format characters (but not the joiner
 * inside an emoji): a name with one could read as another service's
 * `service/duty` line in firestore.rules. As BAD_DUTY_CHAR in
 * app/lib/domain/models.dart.
 */
const BAD_DUTY_CHAR = /[\p{Cc}\p{Zl}\p{Zp}]|(?!\u200d)\p{Cf}/u;

/** What firestore.rules keeps of a member's `leadDuties` and `identities`. */
const MAX_LED_DUTIES = 100;
const MAX_IDENTITIES = 20;

/**
 * [ledChangeAllowed] for a 事工's 負責人 ([ministryLead]) who leads [roles]
 * on a day of a service with [template] duties, who may also add one duty
 * of their own ([addedLedRole]) and arrange it (testdata/church_rules.json,
 * ledDutyAdding).
 */
export function ledAddAllowed(ministryLead: boolean, roles: Set<string>, template: string[], before: Roster | null, after: Roster | null, added = addedLedRole(ministryLead, template, before, after)) {
  // A day not made yet is made as its template plus that one duty, so none
  // of the template's duties is lost.
  if (added !== null && before === null && (after!.duties.length !== template.length + 1
      || !template.every((t) => after!.duties.some((d) => d.role === t)))) return false;
  return ledChangeAllowed(added === null ? roles : new Set([...roles, added]), before, after);
}

export async function editLedDuties(deps: Deps, caller: Caller | null, data: unknown) {
  const access = await churchAccess(deps, caller, data, 'member');
  const { cid } = access;
  const input = record(data);
  if (Object.keys(input).some((k) => !['churchId', 'before', 'after', 'via'].includes(k))) fail('invalid-argument', 'unknown');
  const before = record(input.before);
  const after = record(input.after);
  const ids = Object.keys(after);
  if (ids.length === 0 || ids.length > 500 || !isDeepStrictEqual(Object.keys(before).sort(), [...ids].sort())
      || ids.some((id) => !/^[A-Za-z0-9_-]{1,200}$/.test(id))) fail('invalid-argument', 'unknown');
  const via = input.via;
  if (!APP_VIAS.includes(via as Via)) fail('invalid-argument', 'unknown');

  // Who wrote it, for the roster trigger, which sees only the backend
  // ([editedByOf]): read only by the write that sets updatedAt with it.
  const stamp = FieldValue.serverTimestamp();
  const editedBy = { uid: access.caller.uid, at: stamp };
  await deps.db.runTransaction(async (tx) => {
    const refs = ids.map((id) => deps.db.doc(`churches/${cid}/rosters/${id}`));
    const meRef = deps.db.doc(`churches/${cid}/members/${access.caller.uid}`);
    const { powers, docs: [services, me, ...days] } = await accessIn(
      tx,
      deps,
      access,
      deps.db.doc(`churches/${cid}/settings/services`),
      meRef,
      ...refs,
    );
    const templates = (services.get('services') as { id: string; duties?: string[] }[] | undefined) ?? [];
    /** The duties added, which their adder leads from now on. */
    const added: Identity[] = [];
    /** Each duty added, with the day it was added to. */
    const addedOn: { duty: Identity; day: string }[] = [];
    /** The writes, made once every read is done. */
    const writes: (() => void)[] = [];
    for (const [i, id] of ids.entries()) {
      const stored = days[i];
      const was = roster(before[id]);
      const next = roster(after[id]);
      if (!isDeepStrictEqual(content(stored.exists ? stored.data() : undefined), was === null ? null : content(was))) {
        fail('aborted', 'conflict');
      }
      if (stored.get('cancelledAt') !== undefined) fail('permission-denied', 'permissionDenied');
      const day = next ?? was;
      const type = day?.kind === 'event' ? null : (day?.type as string);
      const roles = powers.ledDuties(type);
      const template = templates.find((t) => t.id === type)?.duties ?? [];
      const ministryLead = type !== null && powers.ministries.length > 0;
      const role = addedLedRole(ministryLead, template, was, next);
      if (!ledAddAllowed(ministryLead, roles, template, was, next, role)) fail('permission-denied', 'permissionDenied');
      if (role !== null) addedOn.push({ duty: { kind: 'dutyLead', service: type!, duty: role }, day: String((next ?? was)!.dateKey) });
      if (role !== null && !roles.has(role)) added.push({ kind: 'dutyLead', service: type!, duty: role });
      if (was === null) {
        newDay(id, next!, (services.get('ids') as string[] | undefined) ?? []);
        writes.push(() => tx.create(refs[i], { ...next, events: [], via, updatedAt: stamp, editedBy }));
      } else {
        writes.push(() => tx.update(refs[i], { duties: next!.duties, via, updatedAt: stamp, editedBy }));
      }
    }
    if (addedOn.length > 0) {
      // Who adds a duty leads it: one 身分 of their own doing, so nobody
      // tells them of it (no `identitiesBy`). Only a name nobody else leads
      // in that service: the 負責人 it has keeps it.
      const held = identitiesOf(me.data()!);
      const fresh = added.filter((a, i) => added.findIndex((b) => sameIdentity(a, b)) === i && !held.some((h) => sameIdentity(h, a)));
      const now = [...held, ...fresh];
      // What firestore.rules lets a member document hold, so that a later
      // edit of it (by an admin) is not refused as a whole.
      const leading = new Set(now.flatMap((i) => (i.kind === 'dutyLead' ? [dutyKey(i.service, i.duty)] : [])));
      if (fresh.length > 0 && (now.length > MAX_IDENTITIES || leading.size > MAX_LED_DUTIES)) fail('resource-exhausted', 'quotaExceeded', 'tooManyLedDuties');
      for (const a of fresh) {
        if (a.kind !== 'dutyLead') continue;
        const leaders = await tx.get(deps.db.collection(`churches/${cid}/members`)
          .where('leadDuties', 'array-contains', dutyKey(a.service, a.duty)));
        if (leaders.docs.some((d) => d.id !== access.caller.uid)) fail('permission-denied', 'permissionDenied', 'dutyHasLead');
      }
      // Led for the day only: each such duty keeps the last day it was
      // added to (`tempDutyLeads`), and is taken back after it
      // (tempDutyLeads.ts). One an admin gave, or that they led before
      // adding it to a day, is not noted: it is theirs to keep.
      const marks = { ...(me.get('tempDutyLeads') as Record<string, string> | undefined) };
      for (const { duty: a, day } of addedOn) {
        if (a.kind !== 'dutyLead') continue;
        const k = dutyKey(a.service, a.duty);
        if (k in marks || fresh.some((f) => sameIdentity(f, a))) marks[k] = marks[k] !== undefined && marks[k] > day ? marks[k] : day;
      }
      const ends = Object.values(marks);
      const update = {
        ...(fresh.length > 0 ? withIdentities(me.data()!, now) : {}),
        ...(ends.length > 0 ? { tempDutyLeads: marks, tempDutyLeadsEnd: ends.reduce((a, b) => (a < b ? a : b)) } : {}),
      };
      if (Object.keys(update).length > 0) writes.push(() => tx.update(meRef, update));
    }
    for (const write of writes) write();
  });
  for (const id of ids) logRosterEdit(cid, id, access.caller.uid, 'dutyLead');
}
