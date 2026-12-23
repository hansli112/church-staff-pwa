import { Timestamp, type DocumentSnapshot, type QueryDocumentSnapshot } from 'firebase-admin/firestore';

import { isChurchOpen } from './access.js';
import { calendarAccess, logGoogleFailure, type CalDeps, type CalendarEvent } from './calendar.js';
import {
  addCopy, copyMoved, eventsOf, isDeleted, isDeletedIn, isUnsent, keepCopy, keptOf, mayHaveNewId, ourEvent, ourEventOrGone, printOf, read, samePrint, whereIs,
} from './appEvents.js';
import { DAY_MS } from './common.js';
import { cancelGone, cancelWithEvent, eventRosterDays, eventRosterFate, followEdit, followEvent, isCancelled, isEvent, relinkTo, setAside, stateOf, takeTimeZone } from './eventRosters.js';
import { dateKeyIn, earliestDay, instantOf, instantOfTime, timeZoneOf, timeZonesAt, type ChurchTimeZone } from './timeZones.js';
import { loggable } from './redact.js';

/**
 * Events' rosters (活動的服事表) against the calendar, for what was done in
 * Google Calendar itself; calendarWrite already takes the roster along with
 * a change made in the app. An event kept with us (appEvents.ts) is checked
 * too, calendar or none: its roster may have missed that, or been saved
 * from an old screen after the event was deleted. Run every hour, for the churches whose clock
 * says one of [SYNC_HOURS] (half past: before the evening reminders). For
 * each roster still to come, or cancelled:
 *
 * - The event changed: the roster takes its title and days, and a move is
 *   told (rosterNewsQueue.ts).
 * - The event was deleted: the roster is cancelled, as when deleted in the
 *   app. Back within 30 days (Google's trash), it is on again.
 * - A day of a recurring event got a new id (a "this and following" edit,
 *   or the whole series moved): the roster moves to it.
 * - Cancelled for over 30 days: deleted.
 *
 * Only an event of ours marked deleted, or one read from the calendar the
 * roster was made on, counts as deleted. Another calendar picked since or
 * Google out of reach only leave the roster as it is until the next run.
 * With the grant refused it goes by our copy of the event, as with no
 * calendar; one gone from Google itself is left until it is connected
 * again, as it may be there under another id. What Google has not got yet
 * of what was changed here goes by ours too. What is read from Google is
 * put in our copy.
 */

/** How long a cancelled roster is kept: for undo, and Google's trash. */
export const CANCELLED_KEEP_DAYS = 30;

export interface SyncCounts {
  checked: number;
  updated: number;
  cancelled: number;
  restored: number;
  relinked: number;
  purged: number;
}

/** The hours, on a church's clock, its events' rosters are synced in. */
export const SYNC_HOURS = [6, 12, 18];

/** The church's day of an event start as Google gives it, an all-day date or an instant. */
const dayOf = (start: string, timeZone: ChurchTimeZone) => dateKeyIn(timeZone, new Date(instantOfTime(timeZone, start)));

/** The series id a recurring event keeps when it is split ("this and following" adds `_R<date>`). */
const seriesOf = (id: string) => id.split('_R')[0];

export async function syncEventRosters(deps: CalDeps): Promise<SyncCounts> {
  const counts: SyncCounts = { checked: 0, updated: 0, cancelled: 0, restored: 0, relinked: 0, purged: 0 };
  const now = deps.now();
  const due = timeZonesAt(SYNC_HOURS, now);
  if (!due.size) return counts;
  // Each church then goes by its own today.
  const from = earliestDay(now, due);
  const [ahead, cancelled] = await Promise.all([
    deps.db.collectionGroup('rosters').where('endDateKey', '>=', from).get(),
    deps.db.collectionGroup('rosters').where('cancelledAt', '>', Timestamp.fromMillis(0)).get(),
  ]);
  const byChurch = new Map<string, Map<string, QueryDocumentSnapshot>>();
  for (const d of [...ahead.docs, ...cancelled.docs]) {
    if (!isEvent(d)) continue;
    const cid = d.ref.parent.parent!.id;
    if (!byChurch.has(cid)) byChurch.set(cid, new Map());
    byChurch.get(cid)!.set(d.id, d);
  }
  const keepFrom = deps.now().getTime() - CANCELLED_KEEP_DAYS * DAY_MS;
  for (const [cid, rosters] of byChurch) {
    try {
      await syncChurch(deps, cid, [...rosters.values()], { due, keepFrom }, counts);
    } catch (e) {
      console.error(`event roster sync ${cid}`, loggable(e));
    }
  }
  return counts;
}

async function syncChurch(
  deps: CalDeps,
  cid: string,
  rosters: QueryDocumentSnapshot[],
  at: { due: Set<ChurchTimeZone>; keepFrom: number },
  counts: SyncCounts,
) {
  const church = await deps.db.doc(`churches/${cid}`).get();
  const timeZone = timeZoneOf(church);
  if (!isChurchOpen(church) || !at.due.has(timeZone)) return;
  const today = dateKeyIn(timeZone, deps.now());
  const left: QueryDocumentSnapshot[] = [];
  for (const r of rosters) {
    const cancelledAt = r.get('cancelledAt') as Timestamp | undefined;
    if (cancelledAt && cancelledAt.toMillis() < at.keepFrom) {
      await r.ref.delete();
      counts.purged++;
    } else if ((r.get('endDateKey') as string) >= today) {
      // A cancelled one already over waits to be purged: nobody sees it.
      left.push(r);
    }
  }
  if (!left.length) return;
  const sync = await rosterSync(deps, cid, timeZone, await calendarAccess(deps, cid), left);
  for (const r of left) {
    counts.checked++;
    try {
      const done = await sync(r);
      if (done) counts[done]++;
    } catch (e) {
      logGoogleFailure('error', `event roster sync ${cid}/${r.id}`, e);
    }
  }
}

/**
 * What brings one roster of church [cid] up to its event, with [calendar]
 * as [calendarAccess] gives it. An event of Google's found on the way is
 * kept here too from then on ([addCopy]). [rosters]: all it will be asked.
 */
export async function rosterSync(
  deps: CalDeps, cid: string, timeZone: ChurchTimeZone, calendar: { token: string | null; calendarId: string | null } | null, rosters: DocumentSnapshot[],
) {
  const calendarId = calendar?.calendarId ?? null;
  // Null with a calendar connected that cannot be read now, too: which it
  // is still tells ours from our copies of its events.
  const readableNow = calendar?.token && calendarId ? { token: calendar.token, calendarId } : null;
  const kept = readableNow
    ? await keptOf(deps, cid, rosters.map((r) => r.get('eventId') as string), readableNow.calendarId)
    : new Map<string, DocumentSnapshot>();
  // Whether the calendar itself can be read, asked once before an event
  // missing from it counts as deleted: one unshared from the account that
  // connected it says every event is missing.
  let readable: Promise<boolean> | undefined;
  const calendarReadable = ({ token, calendarId }: Connected) =>
    (readable ??= deps.google
      .events(token, calendarId, deps.now(), new Date(deps.now().getTime() + DAY_MS))
      .then(() => true)
      .catch(() => false));
  return (r: DocumentSnapshot) => {
    const copy = kept.get(r.get('eventId') as string);
    // What Google has not got yet is as we have it, whatever is there.
    const from = { calendarId, connected: copy && calendarId && isUnsent(copy, calendarId) ? null : readableNow, kept: copy };
    return syncOne(deps, from, timeZone, r, calendarReadable);
  };
}

/**
 * [shown] are events the App is about to show, with [calendar] connected:
 * the roster of one that is there again after it was cancelled is seen to
 * now, as it can neither be shown nor written, and none added beside it.
 * Deleted from this calendar and back (Google's trash), the roster is on
 * again, as at the sync; deleted from another, which says nothing of this
 * one, it is out of the way ([setAside]). False: not all of them.
 */
export async function seeToCancelled(
  deps: CalDeps, cid: string, timeZone: ChurchTimeZone, calendar: Connected, shown: CalendarEvent[],
): Promise<boolean> {
  try {
    const all = await deps.db.collection(`churches/${cid}/rosters`).where('cancelledAt', '>', Timestamp.fromMillis(0)).get();
    const ids = new Set(shown.map((e) => e.id));
    const rosters = all.docs.filter((r) => isEvent(r) && ids.has(r.get('eventId') as string));
    if (!rosters.length) return true;
    const sync = await rosterSync(deps, cid, timeZone, calendar, rosters);
    await Promise.all(rosters.map((r) => ((r.get('calendarId') ?? calendar.calendarId) !== calendar.calendarId ? setAside(deps, r) : sync(r))));
    return true;
  } catch (e) {
    logGoogleFailure('warn', `cancelled rosters of ${cid}`, e);
    return false;
  }
}

interface Connected {
  token: string;
  calendarId: string;
}

type Outcome = 'updated' | 'cancelled' | 'restored' | 'relinked' | null;

async function syncOne(
  deps: CalDeps,
  /** The calendar connected (null: none), and how to ask it, if it is to be; our copy of the event, if any. */
  { calendarId: current, connected, kept }: { calendarId: string | null; connected: Connected | null; kept: DocumentSnapshot | undefined },
  timeZone: ChurchTimeZone,
  r: DocumentSnapshot,
  calendarReadable: (c: Connected) => Promise<boolean>,
): Promise<Outcome> {
  const madeOn = r.get('calendarId') as string | undefined;
  const id = r.get('eventId') as string;
  // The calendar to ask: none for a roster made on another.
  const there = connected && (!madeOn || madeOn === connected.calendarId) ? connected : null;
  const cid = r.ref.parent.parent!.id;
  const asked = deps.now();
  const e = there && (await deps.google.get(there.token, there.calendarId, id));
  if (there && e && !e.cancelled) {
    const done = await followEvent(r, e, there.calendarId, timeZone);
    if (!kept) await addCopy(deps, cid, there.calendarId, { ...e, id }, asked, { forRoster: true });
    // The roster is never ahead of our copy, which is all there is once the grant is refused.
    else if (!isDeleted(kept) && !samePrint(printOf(e), printOf(read(kept).event))) await keepCopy(deps, cid, there.calendarId, id, e, asked);
    return done;
  }
  const ours = await ourEventOrGone(deps, cid, id, current, { asked: there !== null, on: madeOn ?? current });
  const gone = ours === 'deleted' || ours === 'goneFromGoogle';
  if (ours && !gone && !('mergedInto' in ours)) return followEvent(r, ours, null, timeZone);
  if (ours && !gone) return followMerged(deps, { calendarId: current, connected }, timeZone, r, ours.mergedInto, calendarReadable);
  if (eventRosterFate('goneFromGoogle', stateOf(r)) === 'nothing') return null;
  // A day of a series deleted in Google may be there under another id.
  // Not to be asked now, that waits until it can be.
  if (ours === 'deleted') {
    await cancelGone(deps, r);
    return 'cancelled';
  }
  if (!there) return null;
  const { token, calendarId } = there;
  if (await relink(deps, token, calendarId, timeZone, r)) return 'relinked';
  // Only the calendar it was made on can say the event is gone, and only
  // while it can be read at all.
  if ((madeOn !== calendarId && !ours) || !(await calendarReadable(there))) return null;
  // Our copy too, which would have the roster on again once the grant is refused.
  await keepCopy(deps, cid, calendarId, id, null, asked);
  await cancelGone(deps, r);
  return 'cancelled';
}

/**
 * Roster [r] was saved from an old screen after its event got another id,
 * [mergedInto]: it goes onto that, joining what is there. When it is not
 * sure how, both stay on for someone to see to, rather than one going
 * unsaid, and [r] has the event's title and days as the other does.
 */
async function followMerged(
  deps: CalDeps,
  { calendarId: current, connected }: { calendarId: string | null; connected: Connected | null },
  timeZone: ChurchTimeZone,
  r: DocumentSnapshot,
  mergedInto: string,
  calendarReadable: (c: Connected) => Promise<boolean>,
): Promise<Outcome> {
  const cid = r.ref.parent.parent!.id;
  // It may have got yet another since.
  const where = await whereIs(deps, cid, mergedInto, current);
  const id = where.id as string;
  const own = await ourEvent(deps, cid, id, current);
  if (!own && current !== null && !connected) return null;
  let e: (CalendarEvent & { id: string }) | null = own ?? null;
  let gone = where.at === 'gone';
  const asked = deps.now();
  // Another id it may have in Google is looked for once that can be asked.
  if (!own && current === null && mayHaveNewId(await eventsOf(deps, cid).doc(id).get())) return null;
  if (!own && connected && !gone) {
    const { token, calendarId } = connected;
    const there = await deps.google.get(token, calendarId, id);
    if (there && !there.cancelled) e = { ...there, id };
    else {
      const copy = await eventsOf(deps, cid).doc(id).get();
      gone = isDeletedIn(copy, calendarId);
      // A day of a series may be there under a new id, but not when it was deleted in the App.
      if (!gone || copy.get('goneFromGoogle')) {
        e = await matchOf(deps, token, calendarId, timeZone, {
          id, series: copy.get('recurringEventId') as string | undefined, day: r.get('dateKey') as string,
          originalStart: copy.get('originalStart') as string | undefined,
        }, { sameDay: true });
        if (e) await copyMoved(deps, cid, calendarId, id, e, asked);
      }
    }
  }
  const at = own ? null : current;
  if (e) {
    if (await relinkTo(deps, r, e, at, timeZone, { join: true })) return 'relinked';
    console.warn(`event roster sync ${r.ref.path}: its event is ${e.id} now, which has a roster of its own`);
    return isCancelled(r) ? null : followEvent(r, e, at, timeZone);
  }
  if (eventRosterFate('goneFromGoogle', stateOf(r)) === 'nothing') return null;
  if (connected && !gone) {
    if (!(await calendarReadable(connected))) return null;
    await keepCopy(deps, cid, connected.calendarId, id, null, asked);
  }
  await cancelGone(deps, r);
  return 'cancelled';
}

/**
 * A recurring event's day gone under its id but there under another: the
 * same series (or one split off it) on the same day it was, or, when the
 * whole series moved, the nearest day of the same series within three days.
 */
async function relink(deps: CalDeps, token: string, calendarId: string, timeZone: ChurchTimeZone, r: DocumentSnapshot) {
  const asked = deps.now();
  const match = await matchOf(deps, token, calendarId, timeZone, dayOfRoster(r));
  return match ? relinkDay(deps, r, match, calendarId, timeZone, asked) : false;
}

/** Roster [r] and our copy of its event onto [match], as Google had it at [asked]. */
async function relinkDay(deps: CalDeps, r: DocumentSnapshot, match: CalendarEvent & { id: string }, calendarId: string, timeZone: ChurchTimeZone, asked: Date) {
  if (!(await relinkTo(deps, r, match, calendarId, timeZone))) return false;
  await copyMoved(deps, r.ref.parent.parent!.id, calendarId, r.get('eventId') as string, match, asked)
    // The roster went; the next sync keeps its event.
    .catch((e: unknown) => console.warn(`copy of the event of ${r.ref.path}`, loggable(e)));
  return true;
}

/** A day of recurring event `series` by the `id` it had: the day it was on, on the church's clock, and its start in the series. */
interface SeriesDay {
  id: string;
  series: string | undefined;
  day: string;
  originalStart: string | undefined;
}

const dayOfRoster = (r: DocumentSnapshot): SeriesDay => ({
  id: r.get('eventId') as string,
  series: r.get('recurringEventId') as string | undefined,
  day: r.get('dateKey') as string,
  originalStart: r.get('originalStart') as string | undefined,
});

/**
 * [was], now under another id: see [relink]. [also] is a series its days
 * were split off to, whose id Google did not make like the old one's.
 * [sameDay]: only one the series has on the day it was.
 */
export async function matchOf(
  deps: CalDeps, token: string, calendarId: string, timeZone: ChurchTimeZone, of: SeriesDay, { also, sameDay }: { also?: string; sameDay?: true } = {},
) {
  const { series, day } = of;
  if (!series) return null;
  const originalStart = of.originalStart ?? day;
  const was = dayOf(originalStart, timeZone);
  const dayStart = instantOf(timeZone, day);
  const events = await deps.google.events(token, calendarId, new Date(dayStart - 3 * DAY_MS), new Date(dayStart + 4 * DAY_MS));
  const others = events.filter(
    (e) =>
      e.id && e.id !== of.id && !e.cancelled && e.recurringEventId
      && (seriesOf(e.recurringEventId) === seriesOf(series) || e.recurringEventId === also),
  );
  const startOf = (e: CalendarEvent) => instantOfTime(timeZone, e.start);
  const wasAt = instantOfTime(timeZone, originalStart);
  if (sameDay) {
    const match = others.find((e) => dayOf(e.originalStart ?? e.start, timeZone) === was);
    return match?.id ? { ...match, id: match.id } : null;
  }
  const match =
    others.find((e) => dayOf(e.originalStart ?? e.start, timeZone) === was || eventRosterDays(e, timeZone).dateKey === day) ??
    others
      .filter((e) => e.recurringEventId === series)
      .sort((a, b) => Math.abs(startOf(a) - wasAt) - Math.abs(startOf(b) - wasAt))[0];
  return match?.id ? { ...match, id: match.id } : null;
}

/** The rosters of the days of series [series] from [from] (`YYYY-MM-DD`, none: all) that are still to come, in [calendarId]. */
async function aheadOfSeries(deps: CalDeps, cid: string, timeZone: ChurchTimeZone, calendarId: string, series: string, from?: string) {
  const today = dateKeyIn(timeZone, deps.now());
  const rosters = await deps.db.collection(`churches/${cid}/rosters`).where('recurringEventId', '==', series).get();
  return rosters.docs.filter((r) => {
    const madeOn = r.get('calendarId') as string | undefined;
    const first = (r.get('dateKey') ?? '') as string;
    return isEvent(r) && !(madeOn && madeOn !== calendarId) && (r.get('endDateKey') ?? first) >= today && (!from || first >= from);
  });
}

/**
 * A change made in the app to the days of series [series] from [from]
 * (`YYYY-MM-DD`; none: all) reaches their rosters at once rather than at
 * the next sync (重複活動的套用範圍): each still on takes its day as
 * Google has it now (title, days, group), a day that went under another
 * id (its time changed, or it was split off to series [also]) is found
 * again first. Quietly for [by], who made the change.
 */
export async function followSeriesWrite(
  deps: CalDeps,
  o: { token: string; calendarId: string; timeZone: ChurchTimeZone; churchId: string; series: string; by: string; from?: string; also?: string },
) {
  for (const r of await aheadOfSeries(deps, o.churchId, o.timeZone, o.calendarId, o.series, o.from)) {
    if (eventRosterFate('edited', stateOf(r)) !== 'follows') continue;
    const asked = deps.now();
    let e = await deps.google.get(o.token, o.calendarId, r.get('eventId') as string);
    if (!e || e.cancelled) {
      const match = await matchOf(deps, o.token, o.calendarId, o.timeZone, dayOfRoster(r), { also: o.also });
      if (!match || !(await relinkDay(deps, r, match, o.calendarId, o.timeZone, asked))) continue;
      e = match;
    }
    await followEdit(deps, o.churchId, o.timeZone, e, o.by);
  }
}

/** The days of series [series] from [from] (`YYYY-MM-DD`; none: all) are deleted: their rosters are cancelled, kept a while. */
export async function cancelSeriesRosters(deps: CalDeps, o: { churchId: string; timeZone: ChurchTimeZone; calendarId: string; series: string; from?: string }) {
  for (const r of await aheadOfSeries(deps, o.churchId, o.timeZone, o.calendarId, o.series, o.from)) {
    await cancelWithEvent(deps, o.churchId, r.get('eventId') as string, o.calendarId);
  }
}

/**
 * After the church's time zone changed: its events' rosters still to come
 * take their days on the new clock, as the calendar now shows them, and
 * quietly: nothing moved (eventRosters.ts).
 * Without the calendar or with Google out of reach, those of Google's
 * events are left for the next sync, which takes them along and tells.
 */
export async function followTimeZone(deps: CalDeps, cid: string, timeZone: ChurchTimeZone) {
  let calendar: Awaited<ReturnType<typeof calendarAccess>>;
  try {
    calendar = await calendarAccess(deps, cid);
  } catch (e) {
    // Not known which events are whose: all left for the next sync.
    console.error(`event roster time zone ${cid}`, loggable(e));
    return 0;
  }
  const calendarId = calendar?.calendarId ?? null;
  const rosters = await deps.db.collection(`churches/${cid}/rosters`).where('endDateKey', '>=', earliestDay(deps.now())).get();
  let moved = 0;
  for (const r of rosters.docs) {
    if (!isEvent(r) || isCancelled(r)) continue;
    const id = r.get('eventId') as string;
    const madeOn = r.get('calendarId') as string | undefined;
    try {
      let e: CalendarEvent | null | undefined = await ourEvent(deps, cid, id, calendarId);
      if (!e && calendar?.token && calendarId && (!madeOn || madeOn === calendarId)) e = await deps.google.get(calendar.token, calendarId, id);
      if (e && !e.cancelled && (await takeTimeZone(r, e, timeZone))) moved++;
    } catch (e) {
      console.error(`event roster time zone ${cid}/${r.id}`, loggable(e));
    }
  }
  return moved;
}
