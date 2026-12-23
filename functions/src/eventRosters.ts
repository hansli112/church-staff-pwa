import { FieldValue, Timestamp, type CollectionReference, type DocumentReference, type DocumentSnapshot, type Transaction } from 'firebase-admin/firestore';

import { newId } from './appEvents.js';
import type { CalendarEvent } from './calendar.js';
import { DAY_MS, type Deps } from './common.js';
import { cutText, TEXT_LIMITS } from './limits.js';
import { groupsOf } from './powers.js';
import type { DutyDoc } from './renames.js';
import { tellsOf, viaOf } from './rosterNews.js';
import { dateKeyIn, type ChurchTimeZone } from './timeZones.js';

/**
 * 活動的服事表 (rosters/ev_<event id>): every way one changes after it is
 * made, and so whether its trigger tells anyone (rosterChange.ts asks
 * [isQuiet] and [movedBy]). A change made here says how in `via`:
 *
 * - `calendar`: took its event's title and days, from the app or Google. A
 *   move is told; one made in the app names who moved it (`movedBy`).
 * - `restore`: put back by undoing its event's delete, or out of Google's
 *   trash. Told nothing: nobody was told it went.
 * - `relink`: moved to its event's new id (a recurring day split off).
 *   Neither the old one going nor the new one is told.
 * - `timeZone`: its days on the clock of the church's new time zone.
 *   Nothing moved, so nothing is told.
 *
 * Cancelled (`cancelledAt`, its event deleted) it is told nothing at all,
 * neither the cancelling nor anything after, until it is put back.
 * Edits of its duties come from the app (`app`, or `import`), as any
 * roster's.
 */

/**
 * A change of an event: in the app (`edited`, `deleted`, `restored`, made
 * again by undoing its delete, under a new id), or as the sync finds it in
 * Google.
 */
export type EventChange = 'edited' | 'deleted' | 'restored' | 'seenInGoogle' | 'goneFromGoogle';

/**
 * What an event's roster does when its event has [change], by whether it
 * is there and cancelled (testdata/event_rosters.json, which the app runs
 * too): a cancelled one follows no edit, and only it moves onto the event
 * a delete undone makes again, or reopens when its event is back in Google.
 */
export function eventRosterFate(change: EventChange, roster: 'none' | 'on' | 'cancelled') {
  if (roster === 'none') return 'nothing';
  const on = roster === 'on';
  switch (change) {
    case 'edited':
      return on ? 'follows' : 'nothing';
    case 'deleted':
      return 'cancelled';
    case 'restored':
      return on ? 'nothing' : 'movesOnto';
    case 'seenInGoogle':
      return on ? 'follows' : 'reopens';
    case 'goneFromGoogle':
      return on ? 'cancelled' : 'nothing';
  }
}

/** [d] as [eventRosterFate] takes it. */
export const stateOf = (d: DocumentSnapshot | undefined) => (!isEvent(d) ? 'none' : isCancelled(d) ? 'cancelled' : 'on');

/** Whether [d] is an event's roster (活動的服事表). */
export const isEvent = (d: DocumentSnapshot | undefined) => d?.exists === true && d.get('kind') === 'event';

/** Whether [d] is an event's roster cancelled with its event. */
export const isCancelled = (d: DocumentSnapshot | undefined) => isEvent(d) && d!.get('cancelledAt') != null;

/** Whether the write of an event's roster from [before] to [after] tells nobody. */
export function isQuiet(before: DocumentSnapshot | undefined, after: DocumentSnapshot | undefined) {
  const doc = after?.exists ? after : before;
  if (!isEvent(doc)) return false;
  return isCancelled(before) || isCancelled(after) || tellsOf(viaOf(doc!.get('via'))) === 'nobody';
}

/** Who moved [after] in the app, when the backend wrote the move. */
export const movedBy = (after: DocumentSnapshot | undefined) =>
  after?.exists ? ((after.get('movedBy') as string | undefined) ?? undefined) : undefined;

/** The days an event's roster is on (`dateKey`s): the church's, an all-day end exclusive. */
export function eventRosterDays(e: { start: string; end?: string; allDay?: boolean }, timeZone: ChurchTimeZone) {
  const ymd = /^\d{4}-\d{2}-\d{2}$/;
  if (e.allDay === true || ymd.test(e.start)) {
    const last = inclusiveEnd(e.end);
    return { dateKey: e.start, endDateKey: last && last > e.start ? last : e.start };
  }
  const start = Date.parse(e.start);
  const end = e.end === undefined ? NaN : Date.parse(e.end);
  const dateKey = dateKeyIn(timeZone, new Date(start));
  return { dateKey, endDateKey: end > start ? dateKeyIn(timeZone, new Date(end - 1)) : dateKey };
}

/** Google's exclusive all-day end date → the last day covered. */
export function inclusiveEnd(end: string | undefined): string | null {
  if (typeof end !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(end)) return null;
  return new Date(Date.parse(`${end}T00:00:00Z`) - DAY_MS).toISOString().slice(0, 10);
}

const ref = (deps: Deps, churchId: string, eventId: string) => deps.db.doc(`churches/${churchId}/rosters/ev_${eventId}`);

/** The groups an event's roster [r] says it is of (#87): `groups`, else the one `group` an older app or sync wrote; none the church's. */
export const rosterGroups = (r: DocumentSnapshot): string[] => {
  const groups = r.get('groups') as unknown;
  if (Array.isArray(groups)) return groups.filter((g): g is string => typeof g === 'string' && g !== '');
  const group = r.get('group') as unknown;
  return typeof group === 'string' && group ? [group] : [];
};

/**
 * The fields a roster copies the groups of event [e] into: none for the
 * church's, `group` for one (as before #87), and with more also `groups`
 * (the app writes them back as it read them).
 */
const rosterGroupFields = (e: CalendarEvent) => {
  const groups = groupsOf(e);
  return groups.length > 1 ? { group: groups[0], groups } : groups.length === 1 ? { group: groups[0] } : {};
};

/** What an event's roster copies from [e]. `via` clears a quiet one, so a later move is told. */
const fromEvent = (e: CalendarEvent, timeZone: ChurchTimeZone) => ({
  title: cutText(e.title, TEXT_LIMITS.eventTitle),
  ...eventRosterDays(e, timeZone),
  // Whose the event is (#84, #87), which lets those groups' 負責人
  // arrange it: `group` the first, for an app that knows one, and
  // `groups` all; none for the church's, as the app writes it.
  ...rosterGroupFields(e),
  via: 'calendar',
  updatedAt: FieldValue.serverTimestamp(),
});

/** [fromEvent] as an update: an event now the church's drops its group. */
const updateFromEvent = (e: CalendarEvent, timeZone: ChurchTimeZone) => ({
  ...fromEvent(e, timeZone),
  // Fewer groups than it had: what no longer says them goes.
  ...(groupsOf(e).length === 0 ? { group: FieldValue.delete() } : {}),
  ...(groupsOf(e).length < 2 ? { groups: FieldValue.delete() } : {}),
});

/** What a roster records of where its event is in [calendarId], for later syncs. */
const stamps = (e: CalendarEvent, calendarId: string) => ({
  calendarId,
  ...(e.recurringEventId ? { recurringEventId: e.recurringEventId } : {}),
  ...(e.originalStart ? { originalStart: e.originalStart } : {}),
});

const same = (r: DocumentSnapshot, next: { title: string; dateKey: string; endDateKey: string }, e: CalendarEvent) =>
  r.get('title') === next.title && r.get('dateKey') === next.dateKey && r.get('endDateKey') === next.endDateKey
  && rosterGroups(r).join('\n') === groupsOf(e).join('\n');

// Changes made in the app (calendarWrite), after Google has them.

/**
 * Event [e] edited in the app by [by]: its roster, if still on, takes its
 * title and days. A move is told, to everyone but [by].
 */
export async function followEdit(deps: Deps, churchId: string, timeZone: ChurchTimeZone, e: CalendarEvent, by: string) {
  if (!e.id) return;
  const at = ref(deps, churchId, e.id);
  await deps.db.runTransaction(async (tx) => {
    const r = await tx.get(at);
    if (eventRosterFate('edited', stateOf(r)) !== 'follows') return;
    const next = updateFromEvent(e, timeZone);
    if (!same(r, next, e)) tx.update(at, { ...next, movedBy: by });
  });
}

/**
 * Event [eventId] deleted in the app, or found deleted in Google while on
 * its way there (calendarMove.ts): its roster is cancelled, not shown,
 * not reminded, kept for undo. [calendarId]: the calendar connected, if
 * any, which is the one it was deleted from ([setAside]). One set aside
 * after an earlier delete is not what undoing this one brings back.
 */
export async function cancelWithEvent(deps: Deps, churchId: string, eventId: string, calendarId?: string) {
  const at = ref(deps, churchId, eventId);
  await deps.db.runTransaction(async (tx) => {
    const [r, aside] = await Promise.all([tx.get(at), tx.get(asideOf(at.parent, eventId))]);
    for (const old of aside.docs) tx.update(old.ref, { setAsideFrom: FieldValue.delete() });
    if (eventRosterFate('deleted', stateOf(r)) === 'cancelled') {
      tx.update(at, { cancelledAt: Timestamp.fromDate(deps.now()), ...(calendarId ? { calendarId } : {}) });
    }
  });
}

/** The rosters of event [eventId] that were [setAside]. */
const asideOf = (rosters: CollectionReference, eventId: string) => rosters.where('setAsideFrom', '==', eventId);

/**
 * Cancelled roster [r], whose event was deleted from another calendar and
 * is shown in the one connected, which has it still (ADR 0001), out of the
 * way: the event has none and can be arranged anew. The app adds a roster
 * only where there is none, and nobody may write a cancelled one. It stays
 * cancelled, for undo and until it is purged, as that of an event there is
 * not, `setAsideFrom` the one it was of until that is deleted again
 * ([cancelWithEvent]). Told nobody, as it is cancelled.
 */
export async function setAside(deps: Deps, r: DocumentSnapshot) {
  const eventId = newId();
  await deps.db.runTransaction(async (tx) => {
    const now = await tx.get(r.ref);
    if (!isCancelled(now) || now.get('calendarId') !== r.get('calendarId')) return;
    tx.create(r.ref.parent.doc(`ev_${eventId}`), { ...now.data(), eventId, setAsideFrom: now.get('eventId') });
    tx.delete(r.ref);
  });
}

/** Where the roster cancelled with event [eventId] is: its own, or since [setAside]. */
export async function cancelledRosterOf(deps: Deps, churchId: string, eventId: string): Promise<DocumentReference> {
  const own = ref(deps, churchId, eventId);
  if (isCancelled(await own.get())) return own;
  const aside = await asideOf(own.parent, eventId).get();
  const at = (d: DocumentSnapshot) => (d.get('cancelledAt') as Timestamp | undefined)?.toMillis() ?? 0;
  return aside.docs.sort((a, b) => at(b) - at(a))[0]?.ref ?? own;
}

/**
 * A delete undone, the event made again as [e], in calendar [calendarId] if
 * one is connected: the cancelled roster of [fromId] moves onto it, quietly. Asked
 * for again after somebody arranged the new event, theirs stays, and the
 * cancelled one is left as it is.
 */
export async function restoreOnto(deps: Deps, churchId: string, timeZone: ChurchTimeZone, fromId: string, e: CalendarEvent, calendarId?: string) {
  if (!/^[A-Za-z0-9_-]{1,1024}$/.test(fromId) || !e.id || fromId === e.id) return;
  const from = await cancelledRosterOf(deps, churchId, fromId);
  const to = ref(deps, churchId, e.id);
  await deps.db.runTransaction(async (tx) => {
    const [r, there] = await tx.getAll(from, to);
    if (there.exists || eventRosterFate('restored', stateOf(r)) !== 'movesOnto') return;
    const keep = (k: string) => (r.get(k) === undefined ? {} : { [k]: r.get(k) });
    tx.set(to, {
      kind: 'event',
      eventId: e.id,
      duties: r.get('duties') ?? [],
      events: [],
      ...(calendarId ? { calendarId } : keep('calendarId')),
      ...keep('recurringEventId'),
      ...keep('originalStart'),
      ...fromEvent(e, timeZone),
      via: 'restore',
    });
    tx.delete(from);
  });
}

// What the sync finds (eventSync.ts).

/**
 * Roster [r] against its event [e] as Google has it in [calendarId], or as
 * we keep it (null: appEvents.ts, its roster is on no calendar): a
 * cancelled one is on again, quietly (back from Google's trash); one on
 * takes a new title or days, and whoever moved it in the app before is
 * told this time.
 */
export async function followEvent(r: DocumentSnapshot, e: CalendarEvent, calendarId: string | null, timeZone: ChurchTimeZone) {
  const at = calendarId === null ? {} : stamps(e, calendarId);
  const next = { ...updateFromEvent(e, timeZone), ...at };
  if (eventRosterFate('seenInGoogle', stateOf(r)) === 'reopens') {
    await r.ref.update({ ...next, cancelledAt: FieldValue.delete(), via: 'restore' });
    return 'restored' as const;
  }
  if (same(r, next, e) && Object.entries(at).every(([k, v]) => r.get(k) === v)) return null;
  await r.ref.update({ ...next, movedBy: FieldValue.delete() });
  return 'updated' as const;
}

/** Roster [r]'s event gone: cancelled, as when deleted in the app. */
export async function cancelGone(deps: Deps, r: DocumentSnapshot) {
  await r.ref.update({ cancelledAt: Timestamp.fromDate(deps.now()) });
}

/**
 * Moves roster [r] onto [match], the same day of its recurring event under
 * a new id: quietly, then takes [match]'s title and days, so a change of
 * day is told. False, leaving it for the next sync, when the app saved it
 * meanwhile or [match] already has one; with [join], that one gets what is
 * on [r], and it is false only when they cannot be made one ([joinedDuties],
 * [goesById]). [calendarId]: where [match] is, null for one of our own.
 */
export async function relinkTo(
  deps: Deps, r: DocumentSnapshot, match: CalendarEvent & { id: string }, calendarId: string | null, timeZone: ChurchTimeZone, o: { join?: true } = {},
) {
  const to = r.ref.parent.doc(`ev_${match.id}`);
  // Marked first, so the old one's going is quiet.
  await r.ref.update({ via: 'relink' });
  const moved = await deps.db.runTransaction(async (tx) => {
    const [old, there] = await Promise.all([tx.get(r.ref), tx.get(to)]);
    if (!old.exists || old.get('via') !== 'relink') return false;
    if (!there.exists) {
      moveRoster(tx, old, to, match.id);
      return true;
    }
    const duties = o.join ? joinedDuties(dutiesOf(there), dutiesOf(old)) : null;
    if (!duties || (await goesById(tx, r.ref))) return false;
    tx.update(to, { duties, via: 'relink', updatedAt: FieldValue.serverTimestamp() });
    tx.delete(r.ref);
    return true;
  });
  if (!moved) return false;
  await takeMatch(to, match, calendarId, timeZone);
  return true;
}

/** `undecided`: what older apps mark an empty duty with; never written here. */
type StoredDuty = DutyDoc & { role?: string; undecided?: boolean };
const dutiesOf = (r: DocumentSnapshot) => (r.get('duties') as StoredDuty[] | undefined) ?? [];

const unmarked = ({ undecided: _, ...duty }: StoredDuty): StoredDuty => duty;

/**
 * The duties [a] with those of [b], a roster made as if [a] were not there,
 * so all on it is to be added: everyone on either. Null when it is not
 * sure: a duty twice on one of them, or one name for two people.
 */
export function joinedDuties(a: StoredDuty[], b: StoredDuty[]): StoredDuty[] | null {
  if ([a, b].some((ds) => new Set(ds.map((d) => d.role)).size !== ds.length)) return null;
  const out = a.map(unmarked);
  for (const d of b.map(unmarked)) {
    const i = out.findIndex((x) => x.role === d.role);
    if (i < 0) {
      out.push(d);
      continue;
    }
    const was = out[i];
    const [there, added] = [was.people ?? [], d.people ?? []];
    // One bound to a name no longer listed is no one's (rosters.ts, holders).
    const listed = (x: StoredDuty, of: 'uids' | 'groups') => Object.fromEntries(Object.entries(x[of] ?? {}).filter(([n]) => x.people?.includes(n)));
    const who = (x: StoredDuty, n: string) => listed(x, 'uids')[n] ?? listed(x, 'groups')[n];
    if (added.some((n) => who(was, n) && who(d, n) && who(was, n) !== who(d, n))) return null;
    const people = [...new Set([...there, ...added])];
    out[i] = {
      ...was,
      people,
      ...(was.uids || d.uids ? { uids: { ...listed(was, 'uids'), ...listed(d, 'uids') } } : {}),
      ...(was.groups || d.groups ? { groups: { ...listed(was, 'groups'), ...listed(d, 'groups') } } : {}),
    };
  }
  return out;
}

/** Whether something else goes by the id of the roster at [r], and would be lost with it: its 備註, or someone asked to take over a duty. */
export async function goesById(tx: Transaction, r: DocumentReference) {
  const church = r.parent.parent!;
  const [note, ...asked] = await Promise.all([
    tx.get(church.collection('rosterNotes').doc(r.id)),
    ...['rosterId', 'toRosterId'].map((k) => tx.get(church.collection('swapRequests').where(k, '==', r.id).where('status', '==', 'open').limit(1))),
  ]);
  return note.exists || asked.some((q) => !q.empty);
}

/** Where an event is, as its roster records it: none of it for one that is only here. */
export type Whereabouts = Partial<Record<'calendarId' | 'recurringEventId' | 'originalStart', string>>;

/**
 * Roster [old], marked `relink` before so that its going is quiet, onto
 * [to], event [eventId]'s, where there is none; [now] is where that is,
 * when not where it was.
 */
export function moveRoster(tx: Transaction, old: DocumentSnapshot, to: DocumentReference, eventId: string, now?: Whereabouts) {
  const { cancelledAt: _gone, movedBy: _by, ...data } = old.data()!;
  if (now) for (const k of ['calendarId', 'recurringEventId', 'originalStart']) delete data[k];
  tx.set(to, { ...data, ...now, eventId, via: 'relink', updatedAt: FieldValue.serverTimestamp() });
  tx.delete(old.ref);
}

/** Roster [to], just moved onto [match], takes its title and days and where it is. */
export async function takeMatch(to: DocumentReference, match: CalendarEvent, calendarId: string | null, timeZone: ChurchTimeZone) {
  await to.update({ ...updateFromEvent(match, timeZone), ...(calendarId === null ? {} : stamps(match, calendarId)) });
}

/** The church's time zone changed: roster [r] takes [e]'s days on the new clock, quietly. False when they are the same. */
export async function takeTimeZone(r: DocumentSnapshot, e: CalendarEvent, timeZone: ChurchTimeZone) {
  const days = eventRosterDays(e, timeZone);
  if (r.get('dateKey') === days.dateKey && r.get('endDateKey') === days.endDateKey) return false;
  await r.ref.update({ ...days, via: 'timeZone', movedBy: FieldValue.delete(), updatedAt: FieldValue.serverTimestamp() });
  return true;
}
