import { Timestamp } from 'firebase-admin/firestore';
import { isDeepStrictEqual } from 'node:util';

import { churchAccess, churchClosed, isChurchOpen } from './access.js';
import { weekdayOf } from './attendance.js';
import { fail, id, isDateKey, record, serverTime, type Caller, type Deps } from './common.js';
import { givenBy, identitiesOf, renamedDuty, sameIdentity, withIdentities, type Identity } from './identities.js';
import { LIMITS } from './limits.js';
import { MINISTRY_COLORS } from './ministries.js';
import { powersOf, type Powers } from './powers.js';
import { withZones, zonesOf } from './staff.js';
import { renamedCanSpans } from './unavailable.js';

interface Service {
  id: string;
  name: string;
  /** The first of [weekdays] when it has them, as older apps read it. */
  weekday: number;
  /** The days it meets, in order, when more than one; absent for one day. */
  weekdays?: number[];
  /** On its one day every other week (2) from [startsOn], a day it meets; absent for every week. */
  every?: 2;
  startsOn?: string;
  /** On its one day, those weeks of each month (1–4, in order); absent for every week. */
  monthWeeks?: number[];
  enabled: boolean;
  duties: string[];
  events: { name: string; color: number }[];
  /** The duties that take several people; absent until an admin sets one. */
  manyDuties?: string[];
  /** One of the app's ten colors (0-9, 2026-12-11): what its events and its 小組's show; absent until picked. */
  color?: number;
}

interface DutyRename { from: string; to: string }

function exactKeys(value: Record<string, unknown>, keys: string[]) {
  if (Object.keys(value).length !== keys.length || keys.some((k) => !Object.hasOwn(value, k))) fail('invalid-argument', 'unknown');
}

function label(value: unknown): string {
  if (typeof value !== 'string' || !value.trim()) fail('invalid-argument', 'unknown');
  return value;
}

function service(value: unknown): Service {
  const s = record(value);
  exactKeys(s, [
    'id', 'name', 'weekday', 'enabled', 'duties', 'events',
    ...['weekdays', 'every', 'startsOn', 'monthWeeks', 'manyDuties', 'color'].filter((k) => Object.hasOwn(s, k)),
  ]);
  const serviceId = id(s.id);
  const name = label(s.name);
  if (!Number.isInteger(s.weekday) || (s.weekday as number) < 1 || (s.weekday as number) > 7 || typeof s.enabled !== 'boolean') {
    fail('invalid-argument', 'unknown');
  }
  let weekdays: number[] | undefined;
  if (Object.hasOwn(s, 'weekdays')) {
    // Two or more, in order, the first its weekday.
    if (!Array.isArray(s.weekdays) || s.weekdays.length < 2 || s.weekdays[0] !== s.weekday
        || s.weekdays.some((d, i) => !Number.isInteger(d) || d < 1 || d > 7 || (i > 0 && d <= (s.weekdays as number[])[i - 1]))) {
      fail('invalid-argument', 'unknown');
    }
    weekdays = s.weekdays as number[];
  }
  if (!validServiceTime(weekdays ?? [s.weekday as number], s.every, s.startsOn, s.monthWeeks)
      || (Object.hasOwn(s, 'every') && s.every !== 2)) fail('invalid-argument', 'unknown');
  const time = {
    ...(s.every === 2 && { every: 2 as const, startsOn: s.startsOn as string }),
    ...(Object.hasOwn(s, 'monthWeeks') && { monthWeeks: s.monthWeeks as number[] }),
  };
  if (!Array.isArray(s.duties) || !Array.isArray(s.events)) fail('invalid-argument', 'unknown');
  const duties = s.duties.map(label);
  const events = s.events.map((value) => {
    const e = record(value);
    exactKeys(e, ['name', 'color']);
    if (!Number.isInteger(e.color)) fail('invalid-argument', 'unknown');
    return { name: label(e.name), color: e.color as number };
  });
  let manyDuties: string[] | undefined;
  if (Object.hasOwn(s, 'manyDuties')) {
    if (!Array.isArray(s.manyDuties)) fail('invalid-argument', 'unknown');
    manyDuties = s.manyDuties.map(label);
  }
  if (Object.hasOwn(s, 'color') && typeof s.color !== 'number') fail('invalid-argument', 'unknown');
  const color = Object.hasOwn(s, 'color') ? (s.color as number) : undefined;
  if (!validServiceShape(duties, events, manyDuties, color)) fail('invalid-argument', 'unknown');
  return {
    id: serviceId, name, weekday: s.weekday as number, ...(weekdays && { weekdays }), ...time,
    enabled: s.enabled, duties, events, ...(manyDuties && { manyDuties }), ...(color !== undefined && { color }),
  };
}

function rename(value: unknown, before: Service, after: Service): DutyRename | undefined {
  if (value === undefined) return undefined;
  const r = record(value);
  exactKeys(r, ['from', 'to']);
  const from = label(r.from);
  const to = label(r.to);
  if (!validDutyRename(before.duties, after.duties, from, to)) fail('invalid-argument', 'unknown');
  // 可以排好幾位 goes with the duty under its new name.
  if (!isDeepStrictEqual(after.manyDuties, before.manyDuties?.map((d) => d === from ? to : d))) fail('invalid-argument', 'unknown');
  return { from, to };
}

/**
 * Whether a service with [duties], [events] and [manyDuties] (多人服事;
 * none: never set) may be saved: no duty or 特別活動 name twice, each
 * 特別活動 in one of the ten colors, 多人服事 only of its duties, each once
 * (testdata/church_rules.json, serviceShape); the service's own [color]
 * (none: not picked yet) one of the ten too.
 */
export function validServiceShape(
  duties: string[],
  events: { name: string; color: number }[],
  manyDuties?: string[],
  color?: number,
) {
  const names = events.map((e) => e.name);
  return new Set(duties).size === duties.length && new Set(names).size === names.length
    && events.every((e) => e.color >= 0 && e.color < MINISTRY_COLORS)
    && (color === undefined || (Number.isInteger(color) && color >= 0 && color < MINISTRY_COLORS))
    && (manyDuties === undefined || (new Set(manyDuties).size === manyDuties.length && manyDuties.every((d) => duties.includes(d))));
}

/**
 * Whether a service's 聚會時間 may be saved: every week on its [weekdays];
 * or on one weekday, every other week ([every] 2) from [startsOn], a day
 * on it, or on [monthWeeks] (1–4, in order) of each month
 * (testdata/church_rules.json, serviceTime).
 */
export function validServiceTime(weekdays: number[], every: unknown, startsOn: unknown, monthWeeks: unknown) {
  const often = every ?? 1;
  if (often !== 1 && often !== 2) return false;
  if ((often === 2) !== (startsOn !== undefined)) return false;
  if (startsOn !== undefined
      && (!isDateKey(startsOn)
        || weekdays.length !== 1 || weekdayOf(startsOn) !== weekdays[0])) {
    return false;
  }
  if (monthWeeks === undefined) return true;
  return Array.isArray(monthWeeks) && monthWeeks.length > 0 && weekdays.length === 1 && often === 1
    && monthWeeks.every((w, i) => Number.isInteger(w) && w >= 1 && w <= LIMITS.monthWeeks && (i === 0 || w > monthWeeks[i - 1]));
}

/**
 * Whether [after] is [before] with duty [from] renamed [to] in place and
 * nothing else changed (testdata/church_rules.json, dutyRename).
 */
export function validDutyRename(before: string[], after: string[], from: string, to: string) {
  return from !== to && before.includes(from) && !before.includes(to)
    && isDeepStrictEqual(after, before.map((d) => d === from ? to : d));
}

/** The keys of a service that [before] and [after] hold differently. */
function changedKeys(before: Service, after: Service): string[] {
  const keys = new Set([...Object.keys(before), ...Object.keys(after)]);
  return [...keys].filter((k) => !isDeepStrictEqual(before[k as keyof Service], after[k as keyof Service]));
}

/** What an editService call asks: [before] saved as [after], duty [rename]d in it when it says so. */
export interface ServiceEdit { before: Service; after: Service; rename?: DutyRename }

/**
 * What editService is asked, as it is allowed to be: a service saved as
 * another of the same ID, and the duty it renames. The app's memory backend
 * refuses what is not as this does (testdata/callables.json, editService).
 */
export function parseServiceEdit(data: unknown): ServiceEdit {
  const input = record(data);
  if (Object.keys(input).some((k) => !['churchId', 'before', 'after', 'dutyRename'].includes(k))) fail('invalid-argument', 'unknown');
  const before = service(input.before);
  const after = service(input.after);
  if (before.id !== after.id) fail('invalid-argument', 'unknown');
  return { before, after, rename: rename(input.dutyRename, before, after) };
}

/**
 * Whether [powers] may save [edit], as the keys it changes say
 * (serviceDutyEditing): admins anything; its 負責人 and 牧者 only its
 * duties, 多人服事 and color.
 */
export function serviceEditPermitted(powers: Powers, edit: ServiceEdit) {
  if (!powers.editsService(edit.before.id, changedKeys(edit.before, edit.after))) fail('permission-denied', 'permissionDenied');
}

/** Whether [stored], the service of that ID in the church's list (none: not there), is still what [edit] starts from. */
export function serviceEditCurrent(edit: ServiceEdit, stored: Service | undefined) {
  if (!isDeepStrictEqual(stored, edit.before)) fail('aborted', 'conflict');
}

/**
 * Edits one configured service; saved roster wording is never rewritten
 * here. Admins anything; a service's 負責人 and 牧者 only its duties,
 * 多人服事 (serviceDutyEditing, 2026-12-02) and color (2026-12-11).
 */
export async function editService(deps: Deps, caller: Caller | null, data: unknown) {
  const { cid, caller: c } = await churchAccess(deps, caller, data, 'member');
  const edit = parseServiceEdit(data);
  const { before, after, rename: dutyRename } = edit;
  await deps.db.runTransaction(async (tx) => {
    const ref = deps.db.doc(`churches/${cid}/settings/services`);
    const [church, editor, settings] = await tx.getAll(
      deps.db.doc(`churches/${cid}`), deps.db.doc(`churches/${cid}/members/${c.uid}`), ref,
    );
    // Serialize authorization with all writes, not just the initial callable check.
    if (!editor.exists) fail('permission-denied', 'permissionDenied');
    if (!isChurchOpen(church)) churchClosed();
    serviceEditPermitted(powersOf({ ...editor.data(), uid: editor.id }, []), edit);
    const services = settings.get('services') as Service[] | undefined;
    const ids = settings.get('ids') as string[] | undefined;
    if (!Array.isArray(services) || services.length < 1 || services.length > LIMITS.services
        || !Array.isArray(ids) || ids.length > 100) fail('failed-precondition', 'unknown', 'invalidServiceSettings');
    serviceEditCurrent(edit, services.find((s) => s.id === before.id));
    if (dutyRename) {
      const [members, pending, order, unavailable] = await Promise.all([
        tx.get(deps.db.collection(`churches/${cid}/members`)),
        tx.get(deps.db.collection(`churches/${cid}/pendingMembers`)),
        tx.get(deps.db.doc(`churches/${cid}/staff_orders/${before.id}`)),
        tx.get(deps.db.collection(`churches/${cid}/unavailable`)),
      ]);
      const roles = order.get('roles') as Record<string, string[]> | undefined;
      if (roles && Object.hasOwn(roles, dutyRename.to)) fail('aborted', 'conflict');
      // Count settings and staff order too. A refused transaction commits none
      // of its queued updates; never split one rename into partial batches.
      let writeCount = 1 + (roles && Object.hasOwn(roles, dutyRename.from) ? 1 : 0);
      const renamed = { service: before.id, ...dutyRename };
      const renamedLead = (i: Identity) => !sameIdentity(renamedDuty(i, renamed), i);
      for (const member of [...members.docs, ...pending.docs]) {
        const zones = zonesOf(member.data());
        let changed = false;
        const next = zones.map((z) => {
          if (z.serviceType !== before.id || !z.duties.includes(dutyRename.from)) return z;
          changed = true;
          return { ...z, duties: [...new Set(z.duties.map((d) => d === dutyRename.from ? dutyRename.to : d))] };
        });
        // The duty's 負責人 keep leading it under its new name.
        const held = identitiesOf(member.data());
        const leads = held.some(renamedLead);
        if (changed || leads) {
          if (++writeCount > 500) fail('resource-exhausted', 'quotaExceeded', 'tooManyChanges');
          tx.update(member.ref, {
            ...(changed ? withZones(next) : {}),
            ...(leads ? {
              ...withIdentities(member.data(), held.map((i) => renamedDuty(i, renamed))),
              // They led it before: the rename puts no one on a list.
              ...withZones(next),
              // So the trigger tells them nothing new: they led it before.
              ...givenBy(c.uid, renamed),
            } : {}),
          });
        }
      }
      // The days one ticked it as still possible (這天還可以做), a new
      // updatedAt so a save made before does not write the old name back.
      for (const theirs of unavailable.docs) {
        const spans = renamedCanSpans(theirs.get('spans'), before.id, dutyRename.from, dutyRename.to);
        if (!spans) continue;
        if (++writeCount > 500) fail('resource-exhausted', 'quotaExceeded', 'tooManyChanges');
        const was = theirs.get('updatedAt');
        const at = Math.max(deps.now().getTime(), (was instanceof Timestamp ? was.toMillis() : 0) + 1);
        tx.update(theirs.ref, { spans, updatedAt: Timestamp.fromMillis(at) });
      }
      if (roles && Object.hasOwn(roles, dutyRename.from)) {
        const next = { ...roles, [dutyRename.to]: roles[dutyRename.from] };
        delete next[dutyRename.from];
        tx.update(order.ref, { roles: next });
      }
    }
    const next = services.map((s) => s.id === before.id ? after : s);
    tx.update(ref, {
      services: next,
      // An older app's write of the list would lose `weekdays`: firestore.rules turns it away.
      severalDays: next.some((s) => Array.isArray(s.weekdays)),
      // So is a service's every other week or some weeks of each month.
      repeats: next.some((s) => s.every === 2 || Array.isArray(s.monthWeeks)),
      updatedAt: serverTime(),
    });
  });
  return {};
}
