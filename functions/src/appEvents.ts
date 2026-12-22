import { createHash, randomUUID } from 'node:crypto';

import { Timestamp, type DocumentReference, type DocumentSnapshot, type Transaction } from 'firebase-admin/firestore';

import type { CalendarEvent, GoogleApi } from './calendar.js';
import { DAY_MS, fail, type Deps } from './common.js';
import { groupsOf } from './powers.js';
import { loggable } from './redact.js';
import { instantOf, instantOfTime, type ChurchTimeZone } from './timeZones.js';

/**
 * App 內建行事曆 (#228): the events a church keeps with us, in
 * churches/{cid}/calendarEvents/{event id}, so a church needs no Google
 * Calendar. Backend only, as Google's are: members read them through
 * calendarEvents, together with Google's, and calendarWrite checks who
 * may change one.
 *
 * An id is one Google Calendar takes for an event given to it, so the event
 * can be put there later under the same id, and its roster (ev_<id>) stays.
 *
 * With a calendar connected, an event is Google's when its [AppEvent.calendarId]
 * is that calendar: shown, and changed, as Google has it, and what we keep
 * is a copy that follows it ([keepCopy]). Any other is ours, though Google
 * may have it by its id already: it is on its way there (calendarMove.ts).
 *
 * One deleted leaves its document with no more than `deletedAt` and where
 * it was, which tells it from an event that was only ever Google's: its
 * roster goes, theirs stay.
 *
 * What a document has besides the event, for the move and what follows it:
 * - `moving`: on its way ([Moving]). A deleted one is still to be taken out.
 * - `synced`, `syncedAt`: how it was when it last was the same here and in
 *   `calendarId`, and when; so what each side changed since can be told.
 * - `recurringEventId`: of one that is a day of a series in Google.
 * - `mergedInto` (a deleted one): it is this event of Google's now.
 * - `goneFromGoogle` (a deleted one): Google has it no more, and nobody
 *   deleted it here: a day of a series may be there under another id.
 */
export interface AppEvent {
  /** Times as Google gives them: a date, or an instant (`…Z`). */
  event: CalendarEvent & { id: string };
  /** The Google calendar that has it under this id too; none: only here. */
  calendarId?: string;
}

/** An event on its way into calendar `to`: since when, how Google was last given it (none: not known), and when that last failed. */
export interface Moving {
  to: string;
  at: Timestamp;
  sent?: Print;
  failedAt?: Timestamp;
}

/** Google's rule for an event id given to it, and so for every one made here: base32hex, 5 to 1024 characters. */
export const isGoogleId = (id: string) => /^[a-v0-9]{5,1024}$/.test(id);
/** Whether an event may be kept under [id]: Google's own too, which a day of a series has with a `_`. */
export const isKeptId = (id: string) => /^(?!__.*__$)[A-Za-z0-9_-]{1,1024}$/.test(id);
const newId = () => randomUUID().replaceAll('-', '');

export const eventsOf = (deps: Pick<Deps, 'db'>, cid: string) => deps.db.collection(`churches/${cid}/calendarEvents`);

export const read = (d: DocumentSnapshot): AppEvent => {
  const { title, start, end, allDay, location, description, groups, calendarId } = d.data() as Omit<CalendarEvent, 'id'> & { calendarId?: string };
  return {
    event: {
      id: d.id,
      title,
      start,
      end,
      allDay,
      ...(location !== undefined ? { location } : {}),
      ...(description !== undefined ? { description } : {}),
      // As Google's are read: neither for the church's.
      ...(groups?.length ? { group: groups[0], groups } : {}),
    },
    ...(calendarId ? { calendarId } : {}),
  };
};

/** Whether one kept as in [calendarId] of its own is ours to show and change with [connected] (null: none is), not Google's. */
const isOurs = (e: Pick<AppEvent, 'calendarId'>, connected: string | null) => connected === null || e.calendarId !== connected;

export const isDeleted = (d: DocumentSnapshot) => d.get('deletedAt') != null;

const PARTS = {
  title: (e: CalendarEvent) => e.title,
  time: (e: CalendarEvent) => (e.allDay ? `${e.start} ${e.end}` : `${Date.parse(e.start)} ${Date.parse(e.end)}`),
  location: (e: CalendarEvent) => e.location ?? '',
  description: (e: CalendarEvent) => e.description ?? '',
  groups: (e: CalendarEvent) => groupsOf(e).join('\n'),
};
/** A mark of each part of an event, which tells whether it changed and says nothing of what it was. */
export type Print = Record<keyof typeof PARTS, string>;
export const printOf = (e: CalendarEvent) =>
  Object.fromEntries(Object.entries(PARTS).map(([k, of]) => [k, createHash('sha256').update(of(e)).digest('base64url').slice(0, 12)])) as Print;
export const samePrint = (a: Print, b: Print) => (Object.keys(PARTS) as (keyof Print)[]).every((k) => a[k] === b[k]);

/** The document of [e] as Google has it in [calendarId] at [at], but for when it was made and changed. */
export const copyFields = (e: CalendarEvent, o: { calendarId: string; at: Timestamp }) => ({
  title: e.title,
  ...timesOf(e),
  ...(e.location ? { location: e.location } : {}),
  ...(e.description ? { description: e.description } : {}),
  groups: groupsOf(e),
  ...(e.recurringEventId ? { recurringEventId: e.recurringEventId } : {}),
  calendarId: o.calendarId,
  synced: printOf(e),
  syncedAt: o.at,
});

/** What is left of [d], deleted in calendar [calendarId] too as of [at]: nothing of the event. */
export const tombstone = (d: DocumentSnapshot, o: { calendarId: string; at: Timestamp; mergedInto?: string; goneFromGoogle?: true }) => ({
  deletedAt: (d.get('deletedAt') as Timestamp | undefined) ?? o.at,
  calendarId: o.calendarId,
  syncedAt: o.at,
  ...(d.get('synced') !== undefined ? { synced: d.get('synced') as Print } : {}),
  ...(o.mergedInto ? { mergedInto: o.mergedInto } : {}),
  ...(o.goneFromGoogle ? { goneFromGoogle: true } : {}),
});

/** What is left of [d], deleted here at [at]: where Google has it or may, and as what, to be deleted there too. */
function deletedHere(d: DocumentSnapshot, at: Timestamp) {
  const keep = ['calendarId', 'synced', 'syncedAt', 'moving', ...(d.get('moving') ? ['until'] : [])];
  return { deletedAt: at, ...Object.fromEntries(keep.flatMap((k) => (d.get(k) === undefined ? [] : [[k, d.get(k) as unknown]]))) };
}

/**
 * Event [id] was deleted in the App, and in [calendarId] just now: so is
 * our copy, if any, whatever was changed here that Google has not got. One
 * on its way there is left for the move, which may just have put it back.
 */
export function deleteCopy(deps: Deps, cid: string, calendarId: string, id: string) {
  const ref = eventsOf(deps, cid).doc(id);
  const at = Timestamp.fromDate(deps.now());
  return deps.db.runTransaction(async (tx) => {
    const d = await tx.get(ref);
    if (!d.exists || d.get('calendarId') !== calendarId || d.get('mergedInto')) return;
    tx.set(ref, d.get('moving') ? deletedHere(d, at) : tombstone(d, { calendarId, at }));
  });
}

/**
 * Our copy of event [id], as Google has it in [calendarId]: [e], or null
 * when it is not there, as Google said when asked at [asked]. False when
 * there is none, it is the same, or what it has is from later. One changed
 * here while [calendarId] was not connected is left for the move, which
 * sees to both; one put back from Google's trash is there again.
 */
export function keepCopy(deps: Pick<Deps, 'db'>, cid: string, calendarId: string, id: string, e: CalendarEvent | null, asked: Date) {
  const ref = eventsOf(deps, cid).doc(id);
  const at = Timestamp.fromDate(asked);
  return deps.db.runTransaction(async (tx) => {
    const d = await tx.get(ref);
    if (!d.exists || d.get('calendarId') !== calendarId || d.get('moving') || d.get('mergedInto')) return false;
    const [synced, syncedAt] = [d.get('synced') as Print | undefined, d.get('syncedAt') as Timestamp | undefined];
    if (syncedAt && syncedAt.toMillis() > at.toMillis()) return false;
    if (isDeleted(d)) {
      const byApp = !syncedAt || syncedAt.toMillis() < (d.get('deletedAt') as Timestamp).toMillis();
      if (!e || byApp) return false;
    } else {
      const print = printOf(read(d).event);
      if (synced && !samePrint(print, synced)) return false;
      if (e && samePrint(printOf(e), print)) return false;
    }
    if (!e) tx.set(ref, tombstone(d, { calendarId, at, goneFromGoogle: true }));
    else tx.set(ref, { ...copyFields(e, { calendarId, at }), createdAt: (d.get('createdAt') as Timestamp | undefined) ?? at, updatedAt: at });
    return true;
  });
}

/** Those of [ids] kept here that are ours with [calendarId] connected (null: none is), by id. */
export async function ourEvents(deps: Pick<Deps, 'db'>, cid: string, ids: string[], calendarId: string | null) {
  const refs = [...new Set(ids)].filter(isKeptId).map((id) => eventsOf(deps, cid).doc(id));
  const docs = refs.length ? await deps.db.getAll(...refs) : [];
  const ours = docs.filter((d) => d.exists && !isDeleted(d)).map(read).filter((e) => isOurs(e, calendarId));
  return new Map(ours.map(({ event }) => [event.id, event]));
}

/** Event [id], when it is kept here and ours with [calendarId] connected (null: none is). */
export const ourEvent = async (deps: Pick<Deps, 'db'>, cid: string, id: unknown, calendarId: string | null) =>
  typeof id === 'string' ? (await ourEvents(deps, cid, [id], calendarId)).get(id) : undefined;

/**
 * Event [id] as [ourEvent]; or `deleted` when it was ours and was deleted
 * (`goneFromGoogle`: there, not here),
 * and `{ mergedInto }` when it is another of Google's now. What was
 * deleted in Google, or went into another there, counts only [asked]:
 * Google said just now it has none by [id]. Undefined: never ours.
 */
export async function ourEventOrGone(deps: Pick<Deps, 'db'>, cid: string, id: string, calendarId: string | null, asked: boolean) {
  if (!isKeptId(id)) return undefined;
  const d = await eventsOf(deps, cid).doc(id).get();
  if (!d.exists) return undefined;
  const ours = isOurs({ calendarId: d.get('calendarId') as string | undefined }, calendarId);
  if (!isDeleted(d)) return ours ? read(d).event : undefined;
  if (!ours && !asked) return undefined;
  const mergedInto = d.get('mergedInto') as string | undefined;
  if (mergedInto && !ours) return { mergedInto };
  return d.get('goneFromGoogle') && !ours ? ('goneFromGoogle' as const) : ('deleted' as const);
}

/**
 * Where event [id] is changed with [connected] (null: none is): `here`, one
 * of ours, or in `google`, with a `copy` here or none. `id`: what it goes
 * by now. `gone`: deleted here, and still to be deleted in Google.
 */
export async function whereIs(
  deps: Pick<Deps, 'db'>, cid: string, id: unknown, connected: string | null,
): Promise<{ at: 'here' | 'google' | 'gone'; id: unknown; copy?: boolean }> {
  if (typeof id !== 'string' || !isKeptId(id)) return { at: connected === null ? 'here' : 'google', id };
  const d = await eventsOf(deps, cid).doc(id).get();
  if (d.exists && isDeleted(d)) {
    const mergedInto = d.get('mergedInto') as string | undefined;
    if (mergedInto) return whereIs(deps, cid, mergedInto, connected);
    if (connected !== null && (d.get('moving') as Moving | undefined)?.to === connected) return { at: 'gone', id };
  }
  if (connected === null) return { at: 'here', id };
  if (!d.exists || isDeleted(d)) return { at: 'google', id };
  return isOurs(read(d), connected) ? { at: 'here', id } : { at: 'google', id, copy: true };
}

/** The ids of the events on their way into [calendarId], which Google may have, by the same id, as they were. */
export const movingInto = async (deps: Pick<Deps, 'db'>, cid: string, calendarId: string) =>
  new Set((await eventsOf(deps, cid).where('moving.to', '==', calendarId).get()).docs.map((d) => d.id));

/** The days of series [series] kept here. */
export const copiesOfSeries = async (deps: Pick<Deps, 'db'>, cid: string, series: string) =>
  (await eventsOf(deps, cid).where('recurringEventId', '==', series).get()).docs.map((d) => d.id);

/** Those of [kept] that are copies of what [google] lists otherwise, brought up to it; a failure is left to the hourly look (calendarMove.ts). */
async function followListed(deps: Pick<Deps, 'db'>, cid: string, google: CalendarEvent[], calendarId: string, kept: DocumentSnapshot[], asked: Date) {
  const listed = new Map(google.map((e) => [e.id, e]));
  const changed = kept.flatMap((d) => {
    const e = listed.get(d.id);
    return e && !isDeleted(d) && d.get('calendarId') === calendarId && !samePrint(printOf(e), printOf(read(d).event)) ? [{ id: d.id, e }] : [];
  });
  const done = await Promise.allSettled(changed.map(({ id, e }) => keepCopy(deps, cid, calendarId, id, e, asked)));
  for (const r of done) if (r.status === 'rejected') console.warn(`copy of an event of ${cid}`, loggable(r.reason));
}

/** What is on from `from` to `to`; `asked`, when Google was, for one that may have got there since. */
interface OnBetween {
  timeZone: ChurchTimeZone;
  from: Date;
  to: Date;
  asked?: Date;
}

/** How long after an event is made in Google a list of its events may leave it out. */
const LISTED_WITHIN_MS = 60e3;

/**
 * [withOurs] for a church with [calendarId] connected, whose Google events
 * are still given when ours cannot be read. `whole`: ours are in it.
 */
export async function withOursIfRead(
  deps: Pick<Deps, 'db'>,
  cid: string,
  google: CalendarEvent[],
  calendarId: string,
  o: OnBetween,
) {
  try {
    return { events: await withOurs(deps, cid, google, calendarId, o), whole: true };
  } catch (e) {
    console.error(`church's own events of ${cid} not read`, loggable(e));
    return { events: google, whole: false };
  }
}

/**
 * [google], what Google has on from [from] to [to], with ours on then, in
 * order of start. An event in both is ours until it is Google's, as it is
 * for a change (calendarWrite); one deleted here is not shown, though
 * Google still has it. With none of ours it is [google] as it came.
 * [calendarId]: the one connected, null for none. With `asked`, copies of
 * ours that [google] shows changed take it.
 */
export async function withOurs(deps: Pick<Deps, 'db'>, cid: string, google: CalendarEvent[], calendarId: string | null, o: OnBetween) {
  const kept = await eventsOf(deps, cid).where('until', '>', Timestamp.fromDate(o.from)).get();
  const there = new Set(google.map((e) => e.id));
  const at = (t: string) => instantOfTime(o.timeZone, t);
  // Got there about when, or after, Google was asked.
  const missed = (d: DocumentSnapshot) =>
    o.asked !== undefined && !there.has(d.id) && ((d.get('syncedAt') as Timestamp | undefined)?.toMillis() ?? 0) > o.asked.getTime() - LISTED_WITHIN_MS;
  const notGoogles = kept.docs.filter((d) => isDeleted(d) || isOurs({ calendarId: d.get('calendarId') as string | undefined }, calendarId) || missed(d));
  const ours = notGoogles
    .filter((d) => !isDeleted(d))
    .map((d) => read(d).event)
    // [until] is no church's clock; these are this one's days.
    .filter((e) => at(e.start) < o.to.getTime() && Math.max(at(e.end), at(e.start) + 1) > o.from.getTime());
  if (o.asked && calendarId !== null) await followListed(deps, cid, google, calendarId, kept.docs, o.asked);
  const instead = new Set(notGoogles.map((d) => d.id).filter((id) => there.has(id)));
  if (ours.length === 0 && instead.size === 0) return google;
  return [...google.filter((e) => !instead.has(e.id!)), ...ours].sort((a, b) => at(a.start) - at(b.start));
}

/**
 * [e]'s times as they are kept, and `until`, a moment it is over by on
 * every clock, which a read asks by. Refuses what Google would: no such
 * date, or an end not after the start (a timed one may end as it starts).
 */
function timesOf(e: Pick<CalendarEvent, 'start' | 'end' | 'allDay'>) {
  const shape = e.allDay ? /^\d{4}-\d{2}-\d{2}$/ : /^\d{4}-\d{2}-\d{2}T/;
  const at = (t: string) => (!shape.test(t) ? NaN : e.allDay ? instantOf('UTC', t) : Date.parse(t));
  const [start, end] = [at(e.start), at(e.end)];
  if (!(e.allDay ? end > start : end >= start)) fail('invalid-argument', 'unknown');
  if (e.allDay) return { start: e.start, end: e.end, allDay: true, until: Timestamp.fromMillis(end + DAY_MS / 2) };
  return {
    start: new Date(start).toISOString(),
    end: new Date(end).toISOString(),
    allDay: false,
    until: Timestamp.fromMillis(Math.max(end, start + 1)),
  };
}

/** A calendar was connected, or the event got there, since it was looked where the event is (calendarWrite): to be looked again. */
export class MovedMeanwhile extends Error {}

/**
 * The church's own events behind what calendarWrite asks of Google for one
 * event, with [connected] the calendar it found connected (null: none).
 * Its token and calendar mean nothing here. A change that finds the event
 * is no longer ours throws [MovedMeanwhile], having done nothing.
 */
export function appCalendar(deps: Deps, cid: string, connected: string | null): Pick<GoogleApi, 'get' | 'upsert' | 'remove'> {
  const change = async <T>(ref: DocumentReference, then: (tx: Transaction, d: DocumentSnapshot) => T) =>
    deps.db.runTransaction(async (tx) => {
      const [d, grant] = await tx.getAll(ref, deps.db.doc(`calendarTokens/${cid}`));
      if (((grant.get('calendarId') as string | null | undefined) ?? null) !== connected) throw new MovedMeanwhile();
      if (d.exists && !isOurs({ calendarId: d.get('calendarId') as string | undefined }, connected)) throw new MovedMeanwhile();
      return then(tx, d);
    });
  return {
    async get(_token, _calendarId, id) {
      return (await ourEvent(deps, cid, id, connected)) ?? null;
    },
    /** As a PATCH in Google: what [e] leaves out, an event made before keeps. */
    async upsert(_token, _calendarId, e) {
      const now = Timestamp.fromDate(deps.now());
      const { location, description } = e;
      const fields = {
        title: e.title,
        ...timesOf(e),
        ...(location !== undefined ? { location } : {}),
        ...(description !== undefined ? { description } : {}),
        ...(e.groups !== undefined || e.group !== undefined ? { groups: groupsOf(e) } : {}),
        updatedAt: now,
      };
      if (e.id === undefined) {
        const ref = eventsOf(deps, cid).doc(newId());
        await change(ref, (tx) => tx.create(ref, { groups: [], ...fields, createdAt: now }));
        return read(await ref.get()).event;
      }
      if (!isKeptId(e.id)) fail('not-found', 'notFound');
      const ref = eventsOf(deps, cid).doc(e.id);
      return change(ref, (tx, d) => {
        // Deleted meanwhile: an edit does not make it again.
        if (!d.exists || isDeleted(d)) fail('not-found', 'notFound');
        // On its way, Google may have it where it was: a read of then must
        // find it here too, to show it once.
        const was = d.get('until') as Timestamp;
        const until = d.get('moving') && was.toMillis() > fields.until.toMillis() ? was : fields.until;
        tx.update(ref, { ...fields, until });
        const { event } = read(d);
        const { until: _until, updatedAt: _at, groups = groupsOf(event), ...changed } = fields;
        const { group: _g, groups: _gs, ...kept } = event;
        return { ...kept, ...changed, ...(groups.length ? { group: groups[0], groups } : {}) };
      });
    },
    async remove(_token, _calendarId, id) {
      if (!isKeptId(id)) fail('not-found', 'notFound');
      const ref = eventsOf(deps, cid).doc(id);
      await change(ref, (tx, d) => {
        if (!d.exists || isDeleted(d)) fail('not-found', 'notFound');
        tx.set(ref, deletedHere(d, Timestamp.fromDate(deps.now())));
      });
    },
  };
}
