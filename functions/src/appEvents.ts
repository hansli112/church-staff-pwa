import { randomUUID } from 'node:crypto';

import { Timestamp, type DocumentSnapshot } from 'firebase-admin/firestore';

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
 * is that calendar: shown, and changed, as Google has it. Any other is ours.
 *
 * One deleted leaves its document with nothing but `deletedAt`, which tells
 * it from an event that was only ever Google's: its roster goes, theirs stay.
 */
export interface AppEvent {
  /** Times as Google gives them: a date, or an instant (`…Z`). */
  event: CalendarEvent & { id: string };
  /**
   * The Google calendar that has it under this id too; none: only here.
   * Nothing sets it yet: whatever puts an event in Google will.
   */
  calendarId?: string;
}

/** Google's rule for an event id given to it, and so every id here: base32hex, 5 to 1024 characters. */
const EVENT_ID = /^[a-v0-9]{5,1024}$/;
const newId = () => randomUUID().replaceAll('-', '');

const eventsOf = (deps: Pick<Deps, 'db'>, cid: string) => deps.db.collection(`churches/${cid}/calendarEvents`);

const read = (d: DocumentSnapshot): AppEvent => {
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

const isDeleted = (d: DocumentSnapshot) => d.get('deletedAt') != null;

/** Those of [ids] kept here that are ours with [calendarId] connected (null: none is), by id. */
export async function ourEvents(deps: Pick<Deps, 'db'>, cid: string, ids: string[], calendarId: string | null) {
  const refs = [...new Set(ids)].filter((id) => EVENT_ID.test(id)).map((id) => eventsOf(deps, cid).doc(id));
  const docs = refs.length ? await deps.db.getAll(...refs) : [];
  const ours = docs.filter((d) => d.exists && !isDeleted(d)).map(read).filter((e) => isOurs(e, calendarId));
  return new Map(ours.map(({ event }) => [event.id, event]));
}

/** Event [id], when it is kept here and ours with [calendarId] connected (null: none is). */
export const ourEvent = async (deps: Pick<Deps, 'db'>, cid: string, id: unknown, calendarId: string | null) =>
  typeof id === 'string' ? (await ourEvents(deps, cid, [id], calendarId)).get(id) : undefined;

/** Event [id] as [ourEvent], or `deleted` when it was ours and was deleted; undefined: never ours. */
export async function ourEventOrDeleted(deps: Pick<Deps, 'db'>, cid: string, id: string, calendarId: string | null) {
  if (!EVENT_ID.test(id)) return undefined;
  const d = await eventsOf(deps, cid).doc(id).get();
  if (!d.exists || !isOurs({ calendarId: d.get('calendarId') as string | undefined }, calendarId)) return undefined;
  return isDeleted(d) ? ('deleted' as const) : read(d).event;
}

/**
 * [withOurs] for a church with [calendarId] connected, whose Google events
 * are still given when ours cannot be read. `whole`: ours are in it.
 */
export async function withOursIfRead(
  deps: Pick<Deps, 'db'>,
  cid: string,
  google: CalendarEvent[],
  calendarId: string,
  o: { timeZone: ChurchTimeZone; from: Date; to: Date },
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
 * order of start; an event in both is Google's. With none of ours it is
 * [google] as it came. [calendarId]: the one connected, null for none.
 */
export async function withOurs(
  deps: Pick<Deps, 'db'>,
  cid: string,
  google: CalendarEvent[],
  calendarId: string | null,
  o: { timeZone: ChurchTimeZone; from: Date; to: Date },
) {
  const kept = await eventsOf(deps, cid).where('until', '>', Timestamp.fromDate(o.from)).get();
  const there = new Set(google.map((e) => e.id));
  const at = (t: string) => instantOfTime(o.timeZone, t);
  const ours = kept.docs
    .map(read)
    .filter((e) => isOurs(e, calendarId) && !there.has(e.event.id))
    .map((e) => e.event)
    // [until] is no church's clock; these are this one's days.
    .filter((e) => at(e.start) < o.to.getTime() && Math.max(at(e.end), at(e.start) + 1) > o.from.getTime());
  if (ours.length === 0) return google;
  return [...google, ...ours].sort((a, b) => at(a.start) - at(b.start));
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

/**
 * The church's own events behind what calendarWrite asks of Google for one
 * event. Its token and calendar mean nothing here.
 */
export function appCalendar(deps: Deps, cid: string): Pick<GoogleApi, 'get' | 'upsert' | 'remove'> {
  return {
    async get(_token, _calendarId, id) {
      return (await ourEvent(deps, cid, id, null)) ?? null;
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
        await ref.create({ groups: [], ...fields, createdAt: now });
        return read(await ref.get()).event;
      }
      if (!EVENT_ID.test(e.id)) fail('not-found', 'notFound');
      const ref = eventsOf(deps, cid).doc(e.id);
      return deps.db.runTransaction(async (tx) => {
        const d = await tx.get(ref);
        // Deleted meanwhile: an edit does not make it again.
        if (!d.exists || isDeleted(d)) fail('not-found', 'notFound');
        tx.update(ref, fields);
        const { event } = read(d);
        const { until: _until, updatedAt: _at, groups = groupsOf(event), ...changed } = fields;
        const { group: _g, groups: _gs, ...kept } = event;
        return { ...kept, ...changed, ...(groups.length ? { group: groups[0], groups } : {}) };
      });
    },
    async remove(_token, _calendarId, id) {
      if (!EVENT_ID.test(id)) fail('not-found', 'notFound');
      const ref = eventsOf(deps, cid).doc(id);
      await deps.db.runTransaction(async (tx) => {
        const d = await tx.get(ref);
        if (!d.exists || isDeleted(d)) fail('not-found', 'notFound');
        const calendar = d.get('calendarId') as string | undefined;
        tx.set(ref, { deletedAt: Timestamp.fromDate(deps.now()), ...(calendar ? { calendarId: calendar } : {}) });
      });
    },
  };
}
