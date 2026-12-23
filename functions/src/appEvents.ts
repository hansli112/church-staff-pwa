import { createHash, randomUUID } from 'node:crypto';

import { FieldValue, Timestamp, type DocumentReference, type DocumentSnapshot, type Transaction } from 'firebase-admin/firestore';

import type { CalendarEvent, GoogleApi, MarkedEvent } from './calendar.js';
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
 * roster goes, theirs stay. It says nothing of another calendar that has
 * the event too ([isDeletedIn]).
 *
 * What a document has besides the event, for the move and what follows it:
 * - `moving`: on its way ([Moving]). A deleted one is still to be taken out.
 * - `synced`, `syncedAt`: how it was when it last was the same here and in
 *   `calendarId`, and when; so what each side changed since can be told.
 * - `recurringEventId`, `originalStart`: of one that is a day of a series in
 *   Google, and which day.
 * - `forRoster`: made in Google Calendar, and kept only while it has a
 *   roster. `guessed`: Google could not say how it is; this is what its
 *   roster says.
 * - `formerly`: in the calendar before this one it has another id ([Formerly]).
 * - `before`: how it was in the calendar before this one, by the same id
 *   ([Before]); it may be there still.
 * - `mergedInto` (a deleted one): it goes by this id now.
 * - `goneFromGoogle` (a deleted one): Google has it no more, and nobody
 *   deleted it here: a day of a series may be there under another id.
 */
export interface AppEvent {
  /** Times as Google gives them: a date, or an instant (`…Z`). */
  event: CalendarEvent & { id: string };
  /** The Google calendar that has it under this id too; none: only here. */
  calendarId?: string;
}

/**
 * An event on its way into calendar `to`: since when, how Google was last
 * given it (none: not known), and when that last failed. `giving`: what it
 * is being given, which it may have got. `deleted`: it is on its way out,
 * deleted here while `to` was not connected, or was and had not been given
 * it yet; as Google last had it (`sent`, at `at`), or it stays.
 */
export interface Moving {
  to: string;
  at: Timestamp;
  sent?: Print;
  giving?: Print;
  failedAt?: Timestamp;
  deleted?: true;
}

/** What an event was in the calendar it was in before, where its id is another (calendarMove.ts, rename). */
export interface Formerly {
  calendarId: string;
  id: string;
  synced: Print;
  syncedAt: Timestamp;
  recurringEventId?: string;
  originalStart?: string;
  forRoster?: true;
}

/** What an event was in the calendar it was in before, which has it under the same id. */
export type Before = Pick<Formerly, 'calendarId' | 'synced'>;

/** Google's rule for an event id given to it, and so for every one made here: base32hex, 5 to 1024 characters. */
export const isGoogleId = (id: string) => /^[a-v0-9]{5,1024}$/.test(id);
/** Whether an event may be kept under [id]: Google's own too, which a day of a series has with a `_`. */
export const isKeptId = (id: string) => /^(?!__.*__$)[A-Za-z0-9_-]{1,1024}$/.test(id);
export const newId = () => randomUUID().replaceAll('-', '');

/** What the app may name a request by, one of its own making: a UUID will do. */
export const isRequestId = (id: unknown): id is string => typeof id === 'string' && /^[A-Za-z0-9_-]{16,64}$/.test(id);
/** The id of the event that request [requestId] of [uid] adds to church [cid]: the same each time it is sent, and nobody else's. */
export const idOfRequest = (cid: string, uid: string, requestId: string) =>
  createHash('sha256').update(JSON.stringify([cid, uid, requestId])).digest('hex').slice(0, 32);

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

/**
 * Whether [d] was changed or deleted here while [calendarId], which has it
 * or is getting it, was not connected, and is still to be sent there
 * (calendarMove.ts).
 */
export function isUnsent(d: DocumentSnapshot, calendarId: string) {
  if ((d.get('moving') as Moving | undefined)?.to === calendarId) return true;
  if (d.get('calendarId') !== calendarId) return false;
  const synced = d.get('synced') as Print | undefined;
  if (!isDeleted(d)) return synced !== undefined && !samePrint(printOf(read(d).event), synced);
  return !d.get('mergedInto') && !d.get('goneFromGoogle') && !d.get('moving')
    && ((d.get('syncedAt') as Timestamp | undefined)?.toMillis() ?? Infinity) < (d.get('deletedAt') as Timestamp).toMillis();
}

/** Whether [d] is ours to say with [connected] (null: none is), not Google's: not there, or not as it is here yet. */
const isOurs = (d: DocumentSnapshot, connected: string | null) =>
  connected === null || d.get('calendarId') !== connected || isUnsent(d, connected);

/** What says which calendar church [cid] goes by: read these, then [connectedIn]. */
export const connectionOf = (deps: Pick<Deps, 'db'>, cid: string): [DocumentReference, DocumentReference] =>
  [deps.db.doc(`calendarTokens/${cid}`), deps.db.doc(`churches/${cid}/settings/calendar`)];

/**
 * The calendar whose events are Google's to say. Null: none is connected
 * or picked, or Google refuses the grant, when everything we have is ours
 * as if it had been disconnected, until it is connected again.
 */
export const connectedIn = ([grant, settings]: DocumentSnapshot[]) =>
  settings.get('needsReconnect') === true ? null : ((grant.get('calendarId') as string | null | undefined) ?? null);

export const isDeleted = (d: DocumentSnapshot) => d.get('deletedAt') != null;

/**
 * Whether [d], of an event deleted here, says so of calendar [calendarId]
 * (null: of no calendar): it was on its way there, or in it, or in none.
 * Deleted while another was connected, it may be in this one still,
 * which then shows it again.
 */
export function isDeletedIn(d: DocumentSnapshot, calendarId: string | null) {
  const [there, to] = [d.get('calendarId') as string | undefined, (d.get('moving') as Moving | undefined)?.to];
  const where = to ?? there;
  return isDeleted(d) && (calendarId === null || !where || where === calendarId);
}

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
  ...(e.originalStart ? { originalStart: e.originalStart } : {}),
  calendarId: o.calendarId,
  synced: printOf(e),
  syncedAt: o.at,
});

/** Those of [fields] that [d] has. */
const had = (d: DocumentSnapshot, fields: string[]) =>
  Object.fromEntries(fields.flatMap((k) => (d.get(k) === undefined ? [] : [[k, d.get(k) as unknown]])));

/** What a copy has that Google does not say, for one written whole in the calendar it is in: when it was made and changed, why it is kept and what it was before. */
export const ownFields = (d: DocumentSnapshot) => had(d, ['createdAt', 'updatedAt', 'forRoster', 'formerly', 'before']);

/** What is left of [d], deleted in calendar [calendarId] too as of [at]: nothing of the event. */
export const tombstone = (d: DocumentSnapshot, o: { calendarId: string; at: Timestamp; mergedInto?: string; goneFromGoogle?: true }) => ({
  deletedAt: (d.get('deletedAt') as Timestamp | undefined) ?? o.at,
  calendarId: o.calendarId,
  syncedAt: o.at,
  ...had(d, ['synced', 'recurringEventId', 'originalStart', 'forRoster']),
  ...(o.mergedInto ? { mergedInto: o.mergedInto } : {}),
  ...(o.goneFromGoogle ? { goneFromGoogle: true } : {}),
});

/** `until` of one Google may have at another time than it has here: every month read finds it, not to show Google's. */
const ANY_MONTH = Timestamp.fromDate(new Date('9999-01-01'));
/** Whether a calendar may have [d]. */
const mayBeInGoogle = (d: DocumentSnapshot) => d.get('moving') !== undefined || d.get('synced') !== undefined;

/**
 * What is left of [d], deleted here at [at]: where Google has it or may, and
 * as what, to be deleted there too. That is [connected] when one is: the
 * calendar just picked may have it from before, and is still to be given
 * the others (calendarMove.ts).
 */
function deletedHere(d: DocumentSnapshot, at: Timestamp, connected: string | null) {
  const fields = ['calendarId', 'synced', 'syncedAt', 'moving', 'recurringEventId', 'originalStart', 'forRoster'];
  const moving = connected !== null && mayBeInGoogle(d) ? { moving: outOf(d, at, connected) } : {};
  return { deletedAt: at, ...had(d, fields), ...moving, ...(mayBeInGoogle(d) ? { until: ANY_MONTH } : {}) };
}

/** [Moving] of [d], deleted here at [at], out of [calendarId]: as that had it, if known, else as another was given it. */
function outOf(d: DocumentSnapshot, at: Timestamp, calendarId: string): Moving {
  const moving = d.get('moving') as Moving | undefined;
  const [there, synced, before] = [d.get('calendarId') as string | undefined, d.get('synced') as Print | undefined, d.get('before') as Before | undefined];
  const known = there === calendarId ? synced : before?.calendarId === calendarId ? before.synced : undefined;
  if (moving?.to === calendarId) return !moving.sent && known ? { ...moving, sent: known } : moving;
  const sent = known ?? synced ?? moving?.sent;
  return { to: calendarId, at, ...(sent ? { sent } : {}), deleted: true };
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
    tx.set(ref, d.get('moving') ? deletedHere(d, at, null) : tombstone(d, { calendarId, at }));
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
    else tx.set(ref, { ...copyFields(e, { calendarId, at }), createdAt: at, ...ownFields(d), updatedAt: at });
    return true;
  });
}

const HOUR_MS = 3600e3;

/** The church's first copy: Google is looked at every hour from now on, the first time for all that is to be kept (calendarMove.ts). */
const firstJob = (calendarId: string, now: Timestamp) =>
  ({ calendarId, pending: false, attempts: 0, retryAt: now, nextAt: Timestamp.fromMillis(now.toMillis() + HOUR_MS - 5 * 60e3) });

/** What is merged into [job] for all that is to go into [calendarId], picked just now, to do so; a run at it now starts over (calendarMove.ts). */
export const moveJob = (job: DocumentSnapshot, calendarId: string, now: Timestamp) => ({
  calendarId, pending: true, again: true, attempts: 0, nextAt: now, retryAt: now,
  ...(job.exists && job.get('calendarId') !== calendarId ? { pulledAt: FieldValue.delete() } : {}),
});

/** An event added in the App to [calendarId] could not be copied: the hourly look, which finds it by its mark, is to be on. */
export const copyLater = (deps: Pick<Deps, 'db' | 'now'>, cid: string, calendarId: string) =>
  deps.db.runTransaction(async (tx) => {
    const [grant, job] = await tx.getAll(deps.db.doc(`calendarTokens/${cid}`), deps.db.doc(`calendarMoves/${cid}`));
    if (grant.get('calendarId') === calendarId && job.get('calendarId') !== calendarId) tx.set(job.ref, firstJob(calendarId, Timestamp.fromDate(deps.now())));
  });

/**
 * Those of [events], the App's as Google marks them (GoogleApi.changes) in
 * [calendarId] at [asked], that have no copy get one; one added in the App
 * whose copy says it is kept for its roster is the App's from now on.
 * False: not all, as it was [until]. Some are done each time, so asked for
 * the same again it gets to the end.
 */
export async function addCopies(
  deps: Pick<Deps, 'db' | 'now'>, cid: string, calendarId: string, events: MarkedEvent[], asked: Date, until = Infinity,
) {
  let begun = false;
  for (let i = 0; i < events.length; i += 300) {
    const some = events.slice(i, i + 300);
    const kept = await keptOf(deps, cid, some.map((e) => e.id), calendarId);
    const left = some.filter((e) => {
      const d = kept.get(e.id);
      return !d || (e.added === true && !isDeleted(d) && d.get('forRoster') === true);
    });
    for (let j = 0; j < left.length; j += 10) {
      if (begun && deps.now().getTime() >= until) return false;
      begun = true;
      await Promise.all(left.slice(j, j + 10).map((e) => addCopy(deps, cid, calendarId, e, asked)));
    }
  }
  return true;
}

/**
 * Keeps [e], in Google's [calendarId] as of [asked], here too, so it is
 * still the church's when the calendar no longer is (calendarKeep.ts); from
 * then on [keepCopy] keeps it up. False when it was kept already, or was
 * deleted in the App. [forRoster]: it is not the App's, and is kept only
 * for the roster it has. [guessed]: [e] is no more than its roster says.
 */
export function addCopy(
  deps: Pick<Deps, 'db' | 'now'>, cid: string, calendarId: string, e: CalendarEvent & { id: string }, asked: Date,
  o: { forRoster?: true; guessed?: true } = {},
) {
  if (!isKeptId(e.id)) return Promise.resolve(false);
  const ref = eventsOf(deps, cid).doc(e.id);
  const at = Timestamp.fromDate(asked);
  return deps.db.runTransaction(async (tx) => {
    const [d, grant, job] = await tx.getAll(ref, deps.db.doc(`calendarTokens/${cid}`), deps.db.doc(`calendarMoves/${cid}`));
    if (d.exists && !missing(d, calendarId)) {
      if (!isDeleted(d) && !o.forRoster && d.get('forRoster')) tx.update(ref, { forRoster: FieldValue.delete() });
      return false;
    }
    const elsewhere = isDeleted(d) && !isDeletedIn(d, calendarId);
    // Here it goes by another id still, which it got on another calendar: that is it.
    const mergedInto = d.get('mergedInto') as string | undefined;
    const now = mergedInto ? await tx.get(eventsOf(deps, cid).doc(mergedInto)) : null;
    if (now && !isDeleted(now) && waitsFor(now, calendarId) === e.id) return false;
    if (d.exists && ((o.guessed && !elsewhere) || ((d.get('syncedAt') as Timestamp | undefined)?.toMillis() ?? 0) > at.toMillis())) return false;
    tx.set(ref, {
      ...copyFields(e, { calendarId, at }), createdAt: at, updatedAt: at,
      ...(o.forRoster ? { forRoster: true } : {}), ...(o.guessed ? { guessed: true } : {}),
    });
    const connected = grant.get('calendarId') as string | null | undefined;
    const due = Timestamp.fromDate(deps.now());
    if (connected && connected !== calendarId) {
      // Another was picked meanwhile: it goes there, as the rest does (calendarMove.ts).
      tx.set(job.ref, moveJob(job, connected, due), { merge: true });
    } else if (connected && job.get('calendarId') !== connected) {
      tx.set(job.ref, firstJob(calendarId, due));
    } else if (o.guessed && job.exists) {
      // All of them are looked at next time, which finds out how it is.
      tx.update(job.ref, { pulledAt: FieldValue.delete(), again: true });
    }
    return true;
  });
}

/** Whether [d] says nothing of its event though Google's [calendarId] has it: it went from there and is back, was deleted on another calendar, or is only a guess. */
function missing(d: DocumentSnapshot, calendarId: string) {
  if (isDeleted(d) && !isDeletedIn(d, calendarId)) return true;
  if (d.get('moving')) return false;
  if (isDeleted(d)) return d.get('mergedInto') !== undefined || d.get('goneFromGoogle') === true;
  return d.get('guessed') === true && d.get('calendarId') === calendarId && samePrint(printOf(read(d).event), d.get('synced') as Print);
}

/** The id [d] has in [calendarId], when it has another here: got on the calendar before, and still to be given back (calendarMove.ts, rename). */
function waitsFor(d: DocumentSnapshot, calendarId: string) {
  const formerly = d.get('formerly') as Formerly | undefined;
  return formerly?.calendarId === calendarId && d.get('calendarId') !== calendarId ? formerly.id : undefined;
}

/** Those of [ids] kept here, whether still there or deleted, but for those [addCopy] would make anew. */
export async function keptOf(deps: Pick<Deps, 'db'>, cid: string, ids: string[], calendarId: string) {
  const refs = [...new Set(ids)].filter(isKeptId).map((id) => eventsOf(deps, cid).doc(id));
  const docs = refs.length ? await deps.db.getAll(...refs) : [];
  return new Map(docs.filter((d) => d.exists && !missing(d, calendarId)).map((d) => [d.id, d]));
}

/**
 * Event [fromId] of [calendarId] goes by another id there now, as [e]: so
 * does our copy, and whoever still asks for the old one finds it. What was
 * changed here and Google has not got goes along; one just going there is
 * left to the move, which finds the new id too (calendarMove.ts).
 */
export async function copyMoved(deps: Pick<Deps, 'db' | 'now'>, cid: string, calendarId: string, fromId: string, e: CalendarEvent & { id: string }, asked: Date) {
  const [from, to] = [fromId, e.id].map((id) => eventsOf(deps, cid).doc(id));
  const at = Timestamp.fromDate(asked);
  const move = () => deps.db.runTransaction(async (tx) => {
    const [d, now] = await tx.getAll(from, to);
    if (d.get('moving')) return true;
    if (now.exists && !isDeleted(now)) {
      if (d.exists && d.get('calendarId') === calendarId) tx.set(from, tombstone(d, { calendarId, at, mergedInto: e.id }));
      return true;
    }
    const synced = d.get('synced') as Print | undefined;
    if (!d.exists || isDeleted(d) || d.get('calendarId') !== calendarId || !synced || samePrint(printOf(read(d).event), synced)) return false;
    const { recurringEventId, originalStart } = copyFields(e, { calendarId, at });
    tx.set(to, { ...d.data(), ...(recurringEventId ? { recurringEventId } : {}), ...(originalStart ? { originalStart } : {}) });
    tx.set(from, tombstone(d, { calendarId, at, mergedInto: e.id }));
    return true;
  });
  if (await move()) return;
  await addCopy(deps, cid, calendarId, e, asked, { forRoster: true });
  await move();
}

/** Those of [ids] kept here that are ours with [calendarId] connected (null: none is), by id. */
export async function ourEvents(deps: Pick<Deps, 'db'>, cid: string, ids: string[], calendarId: string | null) {
  const refs = [...new Set(ids)].filter(isKeptId).map((id) => eventsOf(deps, cid).doc(id));
  const docs = refs.length ? await deps.db.getAll(...refs) : [];
  const ours = docs.filter((d) => d.exists && !isDeleted(d) && isOurs(d, calendarId)).map(read);
  return new Map(ours.map(({ event }) => [event.id, event]));
}

/** Event [id], when it is kept here and ours with [calendarId] connected (null: none is). */
export const ourEvent = async (deps: Pick<Deps, 'db'>, cid: string, id: unknown, calendarId: string | null) =>
  typeof id === 'string' ? (await ourEvents(deps, cid, [id], calendarId)).get(id) : undefined;

/** Whether [d], deleted in Google, may be there by another id: only a day of a series gets one. */
export const mayHaveNewId = (d: DocumentSnapshot) => d.get('goneFromGoogle') === true && d.get('recurringEventId') !== undefined;

/**
 * Event [id] as [ourEvent]; or `deleted` when it was ours and was deleted
 * (`goneFromGoogle`: there, not here, or here while another calendar was
 * connected; it may be there by another id, though with none connected only
 * a day of a series is said to), and `{ mergedInto }` when it goes by
 * another id now. With a calendar connected, what went there counts only
 * [asked]: Google said just now it has none by [id]. Undefined: never ours,
 * or deleted on another calendar than [on], which the one asking is of.
 */
export async function ourEventOrGone(
  deps: Pick<Deps, 'db'>, cid: string, id: string, calendarId: string | null, { asked, on }: { asked: boolean; on: string | null },
) {
  if (!isKeptId(id)) return undefined;
  const d = await eventsOf(deps, cid).doc(id).get();
  if (!d.exists) return undefined;
  const ours = isOurs(d, calendarId);
  if (!isDeleted(d)) return ours ? read(d).event : undefined;
  if (!ours && !asked) return undefined;
  const mergedInto = d.get('mergedInto') as string | undefined;
  if (mergedInto) return { mergedInto };
  if (!isDeletedIn(d, on) && (calendarId === null || !isDeletedIn(d, calendarId))) return asked ? ('goneFromGoogle' as const) : undefined;
  return (!ours && d.get('goneFromGoogle')) || (calendarId === null && mayHaveNewId(d)) ? ('goneFromGoogle' as const) : ('deleted' as const);
}

/** What event [id], once kept here, goes by now, and whether it was deleted; null when it never was. */
export async function keptAs(deps: Pick<Deps, 'db'>, cid: string, id: string) {
  for (let turn = 0; ; turn++) {
    const d = await eventsOf(deps, cid).doc(id).get();
    if (!d.exists) return turn === 0 ? null : { id, deleted: true };
    const mergedInto = d.get('mergedInto') as string | undefined;
    if (!isDeleted(d) || !mergedInto || turn >= 5) return { id, deleted: isDeleted(d) };
    id = mergedInto;
  }
}

/**
 * Where event [id] is changed with [connected] (null: none is): `here`, one
 * of ours, or in `google`, with a `copy` here or none. `id`: what it goes
 * by now. `gone`: deleted here, and still to be deleted in Google.
 * `series`: the one it is a day of in Google, which only `there` (it is in
 * the calendar connected, though not as it is here yet) can be written to.
 */
export async function whereIs(
  deps: Pick<Deps, 'db'>, cid: string, id: unknown, connected: string | null,
): Promise<{ at: 'here' | 'google' | 'gone'; id: unknown; copy?: boolean; series?: string; there?: boolean }> {
  if (typeof id !== 'string' || !isKeptId(id)) return { at: connected === null ? 'here' : 'google', id };
  const d = await eventsOf(deps, cid).doc(id).get();
  if (d.exists && isDeleted(d)) {
    const mergedInto = d.get('mergedInto') as string | undefined;
    if (mergedInto) {
      const now = await eventsOf(deps, cid).doc(mergedInto).get();
      // It got that id on another calendar and was deleted there: here it goes by its own again.
      return isDeleted(now) && !now.get('mergedInto') && !isDeletedIn(now, connected) ? { at: 'google', id } : whereIs(deps, cid, mergedInto, connected);
    }
    if (connected !== null && isUnsent(d, connected)) return { at: 'gone', id };
  }
  if (!d.exists || isDeleted(d)) return { at: connected === null ? 'here' : 'google', id };
  if (!isOurs(d, connected)) return { at: 'google', id, copy: true };
  return { at: 'here', id, series: d.get('recurringEventId') as string | undefined, there: d.get('calendarId') === connected };
}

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
 * for a change (calendarWrite), also when it is Google's by another id
 * ([waitsFor]); one deleted here is not shown, though Google still has it. With none of ours it is [google] as it came.
 * [calendarId]: the one connected, null for none. With `asked`, copies of
 * ours that [google] shows changed take it.
 */
export async function withOurs(deps: Pick<Deps, 'db'>, cid: string, google: CalendarEvent[], calendarId: string | null, o: OnBetween) {
  const [kept, renamed] = await Promise.all([
    eventsOf(deps, cid).where('until', '>', Timestamp.fromDate(o.from)).get(),
    // Whenever they are now: Google may have them in this month.
    google.length > 0 ? eventsOf(deps, cid).where('formerly.calendarId', '==', calendarId).get() : null,
  ]);
  const there = new Set(google.map((e) => e.id));
  const at = (t: string) => instantOfTime(o.timeZone, t);
  // Got there about when, or after, Google was asked.
  const missed = (d: DocumentSnapshot) =>
    o.asked !== undefined && !there.has(d.id) && ((d.get('syncedAt') as Timestamp | undefined)?.toMillis() ?? 0) > o.asked.getTime() - LISTED_WITHIN_MS;
  const notGoogles = kept.docs.filter((d) =>
    isDeleted(d) ? isDeletedIn(d, calendarId) : isOurs(d, calendarId) || missed(d));
  const ours = notGoogles
    .filter((d) => !isDeleted(d))
    .map((d) => read(d).event)
    // [until] is no church's clock; these are this one's days.
    .filter((e) => at(e.start) < o.to.getTime() && Math.max(at(e.end), at(e.start) + 1) > o.from.getTime());
  if (o.asked && calendarId !== null) await followListed(deps, cid, google, calendarId, kept.docs, o.asked);
  const waiting = calendarId === null || !renamed ? [] : renamed.docs.filter((d) => !isDeleted(d)).map((d) => waitsFor(d, calendarId));
  const instead = new Set([...notGoogles.map((d) => d.id), ...waiting].filter((id) => there.has(id)));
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
export function appCalendar(deps: Deps, cid: string, connected: string | null): Pick<GoogleApi, 'get' | 'upsert' | 'insert' | 'remove'> {
  const change = async <T>(ref: DocumentReference, then: (tx: Transaction, d: DocumentSnapshot) => T) =>
    deps.db.runTransaction(async (tx) => {
      const [d, ...connection] = await tx.getAll(ref, ...connectionOf(deps, cid));
      if (connectedIn(connection) !== connected) throw new MovedMeanwhile();
      // It goes by another id now, or is on another calendar.
      if (d.get('mergedInto')) throw new MovedMeanwhile();
      if (d.exists && !isOurs(d, connected)) throw new MovedMeanwhile();
      return then(tx, d);
    });
  /** A new event, under its id; null when there is, or was, one by that. */
  const make = async (e: CalendarEvent & { id: string }) => {
    const ref = eventsOf(deps, cid).doc(e.id);
    const now = Timestamp.fromDate(deps.now());
    const { title, location, description } = e;
    const fields = {
      title,
      ...timesOf(e),
      ...(location !== undefined ? { location } : {}),
      ...(description !== undefined ? { description } : {}),
      groups: groupsOf(e),
      createdAt: now,
      updatedAt: now,
    };
    const made = await change(ref, (tx, d) => !d.exists && tx.create(ref, fields) !== undefined);
    return made ? read(await ref.get()).event : null;
  };
  return {
    insert: (_token, _calendarId, e) => make(e),
    async get(_token, _calendarId, id) {
      return (await ourEvent(deps, cid, id, connected)) ?? null;
    },
    /** As a PATCH in Google: what [e] leaves out, an event made before keeps. */
    async upsert(_token, _calendarId, e) {
      if (e.id === undefined) return (await make({ ...e, id: newId() }))!;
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
      if (!isKeptId(e.id)) fail('not-found', 'notFound');
      const ref = eventsOf(deps, cid).doc(e.id);
      return change(ref, (tx, d) => {
        // Deleted meanwhile: an edit does not make it again.
        if (!d.exists || isDeleted(d)) fail('not-found', 'notFound');
        // Sent to Google, it has its own again ([copyFields]).
        tx.update(ref, { ...fields, ...(mayBeInGoogle(d) ? { until: ANY_MONTH } : {}) });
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
        const at = Timestamp.fromDate(deps.now());
        tx.set(ref, deletedHere(d, at, connected));
        const its = connected === null ? undefined : waitsFor(d, connected);
        if (connected === null || !its) return;
        // The calendar's own, by the id it has there, goes too, and is not
        // shown until then, in whatever month it is.
        const { synced, syncedAt } = d.get('formerly') as Formerly;
        const moving: Moving = { to: connected, at: syncedAt, sent: synced, deleted: true };
        tx.set(eventsOf(deps, cid).doc(its), { deletedAt: at, calendarId: connected, synced, syncedAt, moving, until: ANY_MONTH });
      });
    },
  };
}
