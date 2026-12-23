import type { DocumentSnapshot, QueryDocumentSnapshot } from 'firebase-admin/firestore';

import { isChurchOpen } from './access.js';
import { addCopies, addCopy, eventsOf, isDeleted, isKeptId, keptOf, printOf, read, samePrint, type Print } from './appEvents.js';
import { calendarAccess, expectedRefusal, isGoogleDown, logGoogleFailure, type CalDeps, type CalendarEvent, type GoogleApi } from './calendar.js';
import { pullLast, type LookAll } from './calendarMove.js';
import { DAY_MS } from './common.js';
import { isCancelled, isEvent, rosterGroups } from './eventRosters.js';
import { rosterSync } from './eventSync.js';
import { groupsOf } from './powers.js';
import { unseal } from './sealing.js';
import { dateKeyIn, timeZoneOf, type ChurchTimeZone } from './timeZones.js';

/**
 * What stays with a church when its Google calendar goes (#228):
 * disconnected, another picked, connected anew, or let go of because who
 * connected it left the church. The events added in the App and those
 * with a roster stay, as Google had them last, and every roster does; what
 * was only ever in Google does not, and nothing in Google is touched.
 *
 * Google may be out of reach by then, so our copies (appEvents.ts) are kept
 * up all along: one is made when an event is added in the App
 * (calendarWrite), when a roster is ([onEventRosterMade]), by the roster
 * sync (eventSync.ts) and, for one that bears the App's mark (its own, or a
 * team's: GoogleApi.changes), by the hourly look (calendarMove.ts).
 * [leave] makes up for what those missed, just before the connection goes
 * and, for what was made in that moment, just after.
 *
 * Google failing or slow never holds it up: an event with a roster that
 * could not be read is kept as its roster says it is, all day.
 */

/** Google is not waited for after this long in all, before the connection goes: a function has 60 seconds. What our own database takes comes on top. */
const KEEP_MS = 20e3;
/** The same after the connection is gone, when next to nothing is left. */
const AGAIN_MS = 8e3;
/** Nor one answer of its for longer than this. */
const ANSWER_MS = 8e3;
const AT_ONCE = 10;

/** An event's roster was just made: its event is kept here from now on. A failure is left to the sync. */
export async function onEventRosterMade(deps: CalDeps, cid: string, r: DocumentSnapshot) {
  const id = r.get('eventId') as unknown;
  if (!isEvent(r) || isCancelled(r) || typeof id !== 'string' || !isKeptId(id)) return;
  try {
    // Kept already, as most are: no need to ask which calendar.
    const d = await eventsOf(deps, cid).doc(id).get();
    if (d.exists && !isDeleted(d)) return;
    const calendar = await calendarAccess(deps, cid);
    if (!calendar?.token || !calendar.calendarId || !isOn(r, calendar.calendarId)) return;
    await keepOf(deps, cid, calendar.token, calendar.calendarId, id);
  } catch (e) {
    logGoogleFailure('warn', `event of ${r.ref.path} not kept yet`, e);
  }
}

/** Whether roster [r] is of an event of [calendarId], as far as it says. */
const isOn = (r: DocumentSnapshot, calendarId: string) => ((r.get('calendarId') as string | undefined) ?? calendarId) === calendarId;

/** Event [id], which has a roster, is kept if it is there. */
async function keepOf(deps: CalDeps, cid: string, token: string, calendarId: string, id: string) {
  const asked = deps.now();
  const e = await deps.google.get(token, calendarId, id);
  if (e && !e.cancelled) await addCopy(deps, cid, calendarId, { ...e, id }, asked, { forRoster: true });
}

/** The calendar a church is leaving, null when it had none; [again] once it has left. */
export interface Leaving {
  calendarId: string | null;
  again: () => Promise<void>;
}

/**
 * Before church [cid]'s calendar goes: what is to stay of its events is
 * kept. Whatever fails is logged, never thrown, and it can be run again.
 */
export async function leave(deps: CalDeps, cid: string): Promise<Leaving> {
  const [grant, church, settings] = await deps.db.getAll(
    deps.db.doc(`calendarTokens/${cid}`), deps.db.doc(`churches/${cid}`), deps.db.doc(`churches/${cid}/settings/calendar`),
  );
  const calendarId = (grant.get('calendarId') as string | null | undefined) ?? null;
  // One being deleted keeps nothing.
  if (!calendarId || !isChurchOpen(church)) return { calendarId, again: async () => {} };
  const by = (until: number) => ({ deps: { ...deps, google: answering(deps, until) }, cid, calendarId, timeZone: timeZoneOf(church) });
  const until = deps.now().getTime() + KEEP_MS;
  const o = by(until);
  const token = settings.get('needsReconnect') === true ? null : await readable(o.deps, grant, calendarId);
  // First, as nothing else says what these were.
  if (token) await step(`events added to ${cid}`, () => keepAdded(o, token));
  await step(`events of ${cid}`, () => keepRostered(o, token, until, true));
  if (token) await step(`copies of ${cid}`, () => pullLast({ ...o.deps, google: askingAgain(o.deps.google) }, cid, calendarId, token, lookLast(o.deps, cid, until))
    // What it asks before it looks at any (what changed in Google): only that says how many there were to read.
    .catch((e: unknown) => {
      if (!(e instanceof NoAnswer)) throw e;
      console.error(`leaving a calendar: copies of ${cid}: not told what changed, so not known how many events were not read`);
    }));
  await step(`copies of ${cid}`, () => dropUnrostered(deps, cid, calendarId));
  const again = () => {
    const last = deps.now().getTime() + AGAIN_MS;
    return step(`events of ${cid}`, () => keepRostered(by(last), token, last, false));
  };
  return { calendarId, again };
}

/** [google], an [answering] one, asked once more what it does not answer in time, as far as the time goes. */
const askingAgain = (google: GoogleApi) =>
  new Proxy(google, {
    get: (g, method: keyof GoogleApi) => (...args: unknown[]) => {
      const ask = () => (g[method] as (...args: unknown[]) => Promise<unknown>)(...args);
      return ask().catch((e: unknown) => (e instanceof NoAnswer ? ask() : Promise.reject(e)));
    },
  });

/**
 * The last looks at church [cid]'s events, [AT_ONCE] at a time. When Google cannot be used now
 * ([isGoogleDown]: a quota too) none further is asked, and nothing again.
 * How many were not read, by [until] or at all, is logged; what failed
 * otherwise is thrown once none is being read any more.
 */
const lookLast = (deps: CalDeps, cid: string, until: number): LookAll => async (docs, lookAt) => {
  let unread = 0;
  let down = false;
  let failed: unknown;
  await each(docs, async (d) => {
    if (down || deps.now().getTime() >= until) return void unread++;
    try {
      await lookAt(d);
    } catch (e) {
      unread++;
      if (e instanceof NoAnswer) return;
      // One not expected is not to be hidden by one that was.
      if (failed === undefined || (expectedRefusal(failed) && !expectedRefusal(e))) failed = e;
      down ||= isGoogleDown(e);
    }
  });
  if (unread) console.error(`leaving a calendar: copies of ${cid}: ${unread} of ${docs.length} events not read`);
  if (failed) throw failed;
};

async function step(what: string, run: () => Promise<unknown>) {
  try {
    await run();
  } catch (e) {
    logGoogleFailure('error', `leaving a calendar: ${what}`, e);
  }
}

/** The token to ask [calendarId] with, null when it cannot be read now. */
async function readable(deps: CalDeps, grant: DocumentSnapshot, calendarId: string) {
  try {
    const at = grant.updateTime!;
    const token = await deps.google.accessToken(
      unseal(grant.get('token') as string, deps.config.tokenKey), deps.config, { churchId: grant.id, revision: `${at.seconds}:${at.nanoseconds}` },
    );
    // One no longer shared says every event is gone.
    await deps.google.events(token, calendarId, deps.now(), new Date(deps.now().getTime() + DAY_MS));
    return token;
  } catch (e) {
    logGoogleFailure('info', `leaving a calendar: ${grant.id}'s cannot be read`, e);
    return null;
  }
}

/** Google did not answer in time ([answering]). */
export class NoAnswer extends Error {}

/** Google, for which no answer in [ANSWER_MS], or by [until], is a failure. */
export const answering = ({ google, now }: CalDeps, until: number) =>
  new Proxy(google, {
    get: (g, method: keyof GoogleApi) => async (...args: unknown[]) => {
      const left = Math.min(ANSWER_MS, until - now().getTime());
      const none = () => new NoAnswer(`google: no answer to ${method}`);
      if (left <= 0) throw none();
      let timer: NodeJS.Timeout;
      const late = new Promise((_, reject) => (timer = setTimeout(() => reject(none()), left)));
      return Promise.race([(g[method] as (...args: unknown[]) => Promise<unknown>)(...args), late]).finally(() => clearTimeout(timer));
    },
  });

interface Left {
  deps: CalDeps;
  cid: string;
  calendarId: string;
  timeZone: ChurchTimeZone;
}

/** Every event the App put in [calendarId], or gave a team, is kept: also those from before it kept copies, or whose copy failed. */
async function keepAdded({ deps, cid, calendarId }: Left, token: string) {
  const asked = deps.now();
  const ask = () => deps.google.changes(token, calendarId, null);
  // Not again when it was slow: the rosters' events are to be read yet.
  const all = await ask().catch((e: unknown) => (e instanceof NoAnswer ? Promise.reject(e) : ask()));
  // All of them, however long it takes: cut off, the calendar is still
  // connected, and leaving it again goes on from there.
  await addCopies(deps, cid, calendarId, all?.marked ?? [], asked);
}

/**
 * Every event of [calendarId] with a roster is kept. With [sync], a roster
 * still to come first takes what was done to its event in Google, for the
 * last time (eventSync.ts). None is read after [until].
 */
async function keepRostered(o: Left, token: string | null, until: number, sync: boolean) {
  const { deps, cid, calendarId, timeZone } = o;
  const all = (await deps.db.collection(`churches/${cid}/rosters`).where('kind', '==', 'event').get()).docs;
  const rosters = all.filter((r) => !isCancelled(r) && isOn(r, calendarId) && isKeptId((r.get('eventId') as string | undefined) ?? ''));
  const today = dateKeyIn(timeZone, deps.now());
  const inTime = () => deps.now().getTime() < until;
  const unread = new Set<string>();
  if (token && sync) {
    const ahead = rosters.filter((r) => (r.get('endDateKey') as string) >= today);
    const syncOne = await rosterSync(deps, cid, timeZone, { token, calendarId }, ahead);
    await each(ahead, async (r) => {
      if (inTime()) await twice(() => syncOne(r)).catch((e: unknown) => logGoogleFailure('warn', `leaving a calendar: ${r.ref.path}`, e));
    });
  }
  const ids = async (rs: QueryDocumentSnapshot[]) => {
    const kept = await keptOf(deps, cid, rs.map((r) => r.get('eventId') as string), calendarId);
    return rs.filter((r) => !kept.has(r.get('eventId') as string));
  };
  const missing = await ids(rosters);
  await each(missing, async (r) => {
    if (!token || !inTime()) return void unread.add(r.id);
    await twice(() => keepOf(deps, cid, token, calendarId, r.get('eventId') as string)).catch((e: unknown) => {
      logGoogleFailure('warn', `leaving a calendar: ${r.ref.path}`, e);
      unread.add(r.id);
    });
  });
  await each(missing.filter((r) => unread.has(r.id)), async (r) => {
    // It may have gone with its event, or moved to its new id, since.
    const now = await r.ref.get();
    const e = isCancelled(now) || !now.exists ? null : asRosterSays(now);
    if (e) await addCopy(deps, cid, calendarId, e, deps.now(), { forRoster: true, guessed: true });
  });
}

/** The event of roster [r], as far as that says: which days, not when. */
function asRosterSays(r: DocumentSnapshot): (CalendarEvent & { id: string }) | null {
  const [first, last] = [r.get('dateKey') as unknown, r.get('endDateKey') as unknown];
  if (typeof first !== 'string') return null;
  const end = new Date(Date.parse(`${typeof last === 'string' && last > first ? last : first}T00:00:00Z`) + DAY_MS);
  const groups = rosterGroups(r);
  const say = (k: string) => (typeof r.get(k) === 'string' ? { [k]: r.get(k) as string } : {});
  return {
    id: r.get('eventId') as string,
    title: (r.get('title') as string | undefined) ?? '',
    start: first,
    end: end.toISOString().slice(0, 10),
    allDay: true,
    ...(groups.length ? { group: groups[0], groups } : {}),
    ...say('recurringEventId'),
    ...say('originalStart'),
  };
}

/** Those kept for a roster they no longer have are Google's alone again, but for a team's. */
async function dropUnrostered(deps: CalDeps, cid: string, calendarId: string) {
  const kept = await eventsOf(deps, cid).where('forRoster', '==', true).get();
  await each(kept.docs, (d) =>
    deps.db.runTransaction(async (tx) => {
      const [now, roster] = await tx.getAll(d.ref, deps.db.doc(`churches/${cid}/rosters/ev_${d.id}`));
      if (!now.exists || isDeleted(now) || roster.exists || now.get('calendarId') !== calendarId || now.get('moving') || !now.get('forRoster')) return;
      // The App gave it a team since: it is the church's.
      if (groupsOf(read(now).event).length > 0) return;
      // Changed here while no calendar was connected, and Google has not got it yet.
      if (!samePrint(printOf(read(now).event), now.get('synced') as Print)) return;
      tx.delete(d.ref);
    }));
}

const twice = <T>(run: () => Promise<T>) => run().catch(run);

/** [run] for each of [all], [AT_ONCE] at a time. */
async function each<T>(all: T[], run: (one: T) => Promise<unknown>) {
  const left = [...all];
  await Promise.all(Array.from({ length: Math.min(AT_ONCE, left.length) }, async () => {
    for (let one = left.shift(); one !== undefined; one = left.shift()) await run(one);
  }));
}
