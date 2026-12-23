import { randomUUID } from 'node:crypto';

import { FieldValue, Timestamp, type DocumentSnapshot, type Transaction } from 'firebase-admin/firestore';

import { isChurchOpen } from './access.js';
import {
  addCopies, copyFields, eventsOf, isDeleted, isGoogleId, isKeptId, isUnsent, keepCopy, keptOf, moveJob, newId, ownFields, printOf, read, samePrint, tombstone,
  type Before, type Formerly, type Moving, type Print,
} from './appEvents.js';
import { calendarAccess, clearCache, isGoogleDown, logGoogleFailure, type CalDeps, type CalendarEvent } from './calendar.js';
import { DAY_MS } from './common.js';
import { cancelWithEvent, followEvent, goesById, isCancelled, moveRoster, takeMatch } from './eventRosters.js';
import { matchOf } from './eventSync.js';
import { groupsOf } from './powers.js';
import { loggable } from './redact.js';
import { dateKeyIn, instantOfTime, timeZoneOf } from './timeZones.js';

/**
 * A church's own events (appEvents.ts) into the Google calendar it picked
 * (#228), and our copies of them kept as Google has them from then on.
 * Nobody waits for it, is asked, or is told: until an event is in Google it
 * is read and changed here, after that there, under the same id, so its
 * roster is not touched.
 *
 * The job is calendarMoves/{cid}, made when a calendar is picked by a church
 * that has events of its own, or when the first copy of an event is kept
 * (appEvents.ts, addCopy), and gone with the connection:
 *
 * - `calendarId`; `pending`, some are still to go; `attempts` failed in a
 *   row and `retryAt`, no sooner than when they are tried again (1, 2, 4…
 *   hours, a day at most).
 * - `nextAt`: when there is anything to do. Once an hour while connected,
 *   for what was changed in Google Calendar since `pulledAt`.
 * - `again`: what is to be done was changed. A run at it then may have read
 *   it before, so that one ends by starting over (the next hourly run does,
 *   when no time is left), and does not say what it did itself over it.
 * - `run` and `leaseUntil`: who is at it, longer than an instance can live,
 *   so one cut off is taken over and two are never at it.
 *
 * Any step can be the last one of its instance. An event says where it is
 * going and what was sent (`moving`) before Google is given it, and Google
 * is asked for its id before it is made, so the next run goes on from there:
 * it neither makes it twice nor takes it for one never sent.
 */

const HOUR_MS = 3600e3;
/** Longer than a function lives (9 minutes, index.ts). */
const LEASE_MS = 10 * 60e3;
/** No new event is started after this long, which leaves time to finish one. */
const RUN_MS = 7 * 60e3;
/** So an hourly run a little early still finds what is due that hour. */
const EARLY_MS = 5 * 60e3;
/** Changes in Google are asked for from this long before the last time: its clock is not ours. */
const OVERLAP_MS = 5 * 60e3;
/** Events in a row that failed as if Google were down ([isGoogleDown]): no more are tried now. */
const GIVE_UP_AFTER = 3;
/** How many times one event is gone through again because it was changed meanwhile. */
const TURNS = 5;
/** Longer than Google's trash and a cancelled roster are kept (30 days each). */
export const DELETED_KEEP_DAYS = 60;

const jobOf = (deps: Pick<CalDeps, 'db'>, cid: string) => deps.db.doc(`calendarMoves/${cid}`);
const inMs = (deps: CalDeps, ms: number) => Timestamp.fromMillis(deps.now().getTime() + ms);

/** The run no longer has the job, or time: what is left is another's. */
class Stopped extends Error {}

interface Run {
  deps: CalDeps;
  cid: string;
  calendarId: string;
  token: string;
  id: string;
  startedAt: number;
  /** No event is started after. */
  until: number;
  /** Google is given nothing after. */
  leaseUntil: number;
  changed: boolean;
}

/**
 * The church's calendar settings were written: a calendar picked there
 * gets the church's own events. Throws only when the job could not be kept,
 * for the trigger to be sent again; what fails later the job tries again.
 */
export async function onCalendarPicked(deps: CalDeps, cid: string, before: DocumentSnapshot | undefined, after: DocumentSnapshot | undefined) {
  const calendarId = after?.get('calendarId') as string | null | undefined;
  if (!calendarId) return;
  const pickedAt = (d: DocumentSnapshot | undefined) => (d?.get('updatedAt') as Timestamp | undefined)?.toMillis();
  if (before?.get('calendarId') === calendarId && pickedAt(before) === pickedAt(after)) return;
  // Every church connected since before there were any: nothing to do. With
  // none left, the hourly look at the calendar before goes on with this one.
  if ((await eventsOf(deps, cid).limit(1).get()).empty && !(await jobOf(deps, cid).get()).exists) return;
  const started = await deps.db.runTransaction(async (tx) => {
    const [job, grant] = await tx.getAll(jobOf(deps, cid), deps.db.doc(`calendarTokens/${cid}`));
    // Another picked, or none, since: that has its own trigger.
    if (grant.get('calendarId') !== calendarId) return false;
    tx.set(job.ref, moveJob(job, calendarId, inMs(deps, 0)), { merge: true });
    return true;
  });
  if (started) await runJob(deps, cid, deps.now().getTime() + RUN_MS);
}

/** Every job due, the longest waiting first; those not reached in time are the next run's. */
export async function runDueMoves(deps: CalDeps) {
  const until = deps.now().getTime() + RUN_MS;
  const due = await deps.db.collection('calendarMoves').where('nextAt', '<=', Timestamp.fromDate(deps.now())).orderBy('nextAt').get();
  for (const job of due.docs) {
    if (deps.now().getTime() >= until) return;
    await runJob(deps, job.id, until);
  }
}

async function runJob(deps: CalDeps, cid: string, until: number) {
  try {
    // Out of time, what is to follow is due already: the next hourly run's.
    while ((await runOnce(deps, cid, until)) && deps.now().getTime() < until);
  } catch (e) {
    // The lease runs out and the job is due again.
    console.error(`calendar move ${cid}`, loggable(e));
  }
}

/** One run of the job, when nobody else is at it. True: a calendar was picked meanwhile, this or another, or all is to be looked at again: once more. */
async function runOnce(deps: CalDeps, cid: string, until: number): Promise<boolean> {
  const id = randomUUID();
  const startedAt = deps.now().getTime();
  const claimed = await deps.db.runTransaction(async (tx) => {
    const [job, grant] = await tx.getAll(jobOf(deps, cid), deps.db.doc(`calendarTokens/${cid}`));
    const lease = job.get('leaseUntil') as Timestamp | undefined;
    if (!job.exists || (lease && lease.toMillis() > startedAt)) return null;
    const calendarId = grant.get('calendarId') as string | null | undefined;
    if (!calendarId || calendarId !== job.get('calendarId')) {
      // Connecting again, none picked yet. Picking one starts it.
      tx.update(job.ref, { nextAt: inMs(deps, HOUR_MS - EARLY_MS) });
      return null;
    }
    const leaseUntil = Timestamp.fromMillis(startedAt + LEASE_MS);
    tx.update(job.ref, { run: id, leaseUntil, nextAt: leaseUntil, again: FieldValue.delete() });
    return { calendarId, leaseUntil: leaseUntil.toMillis(), job: job.data()! };
  });
  if (!claimed) return false;
  const { calendarId, job } = claimed;
  const run: Run = { deps, cid, calendarId, token: '', id, startedAt, until, leaseUntil: claimed.leaseUntil, changed: false };
  let left: 'none' | 'failed' | 'more' = job.pending === true ? 'more' : 'none';
  let reached = false;
  // Not all of it ([addCopies]): it is looked at from the same time again.
  let [pulled, unfinished] = [false, false];
  try {
    const access = isChurchOpen(await deps.db.doc(`churches/${cid}`).get()) ? await calendarAccess(deps, cid) : null;
    if (access?.token && access.calendarId === calendarId) {
      run.token = access.token;
      reached = true;
      if (left !== 'none' && ((job.retryAt as Timestamp | undefined)?.toMillis() ?? 0) <= startedAt) left = await moveAll(run);
      else if (left !== 'none') left = 'failed';
      pulled = await pull(run, (job.pulledAt as Timestamp | undefined)?.toDate() ?? null);
      unfinished = !pulled;
      await forgetDeleted(run);
    }
  } catch (e) {
    if (!(e instanceof Stopped)) {
      reached = false;
      logGoogleFailure('warn', `calendar move ${cid}`, e);
    }
  }
  if (run.changed) await clearCache(deps, cid).catch((e: unknown) => console.warn(`calendar move ${cid}: cache`, loggable(e)));
  return deps.db.runTransaction(async (tx) => {
    const now = await tx.get(jobOf(deps, cid));
    if (now.get('run') !== id) return false;
    const released = { run: FieldValue.delete(), leaseUntil: FieldValue.delete() };
    if (now.get('calendarId') !== calendarId || now.get('again') === true) {
      tx.update(now.ref, { ...released, nextAt: inMs(deps, 0) });
      return true;
    }
    // Its hour to be tried again came and it failed, or Google could not be asked at all.
    const tried = !reached || (left === 'failed' && ((now.get('retryAt') as Timestamp | undefined)?.toMillis() ?? 0) <= startedAt);
    const attempts = tried ? ((now.get('attempts') as number | undefined) ?? 0) + 1 : (now.get('attempts') as number | undefined) ?? 0;
    const retryAt = inMs(deps, Math.min(DAY_MS, HOUR_MS * 2 ** Math.min(attempts - 1, 10)) - EARLY_MS);
    const hourly = inMs(deps, HOUR_MS - EARLY_MS);
    tx.update(now.ref, {
      ...released,
      ...(pulled ? { pulledAt: Timestamp.fromMillis(startedAt) } : {}),
      ...(!reached
        ? { attempts, retryAt, nextAt: retryAt }
        : left === 'more'
          ? { attempts: 0, nextAt: inMs(deps, 0) }
          : left === 'failed'
            ? { attempts, ...(tried ? { retryAt } : {}), nextAt: hourly }
            : { pending: false, attempts: 0, nextAt: unfinished ? inMs(deps, 0) : hourly }),
    });
    return false;
  });
}

/**
 * Every event of the church's own into the calendar: those not over yet in
 * order, then the others, the latest first. Those that failed before go
 * after all the rest, the longest ago first, so none is ever in the way.
 */
async function moveAll(run: Run): Promise<'none' | 'failed' | 'more'> {
  const docs = (await eventsOf(run.deps, run.cid).get()).docs;
  const now = run.deps.now().getTime();
  const on = (d: DocumentSnapshot) => Date.parse((d.get('start') as string | undefined) ?? '') || 0;
  const ahead = (d: DocumentSnapshot) => Date.parse((d.get('end') as string | undefined) ?? '') > now;
  const failedAt = (d: DocumentSnapshot) => movingOf(d)?.failedAt?.toMillis() ?? 0;
  const inOrder = [
    ...docs.filter(ahead).sort((a, b) => on(a) - on(b)),
    ...docs.filter((d) => !ahead(d)).sort((a, b) => on(b) - on(a)),
  ].sort((a, b) => failedAt(a) - failedAt(b));
  let [failed, inARow] = [0, 0];
  for (const d of inOrder) {
    if (!toMove(d, run.calendarId)) continue;
    if (run.deps.now().getTime() >= run.until) return 'more';
    try {
      await moveOne(run, d.id, docs);
      inARow = 0;
    } catch (e) {
      if (e instanceof Stopped) throw e;
      logGoogleFailure('warn', `calendar move ${run.cid}/${d.id}`, e);
      failed++;
      await markFailed(run, d.id).catch((e: unknown) => console.warn(`calendar move ${run.cid}/${d.id}`, loggable(e)));
      inARow = isGoogleDown(e) ? inARow + 1 : 0;
      if (inARow >= GIVE_UP_AFTER) break;
    }
  }
  return failed ? 'failed' : 'none';
}

/** Event [id] failed on its way: it goes after the others next time. */
const markFailed = (run: Run, id: string) =>
  run.deps.db.runTransaction(async (tx) => {
    const d = await tx.get(eventsOf(run.deps, run.cid).doc(id));
    if (movingOf(d)?.to === run.calendarId) tx.update(d.ref, { 'moving.failedAt': Timestamp.fromDate(run.deps.now()) });
  });

const movingOf = (d: DocumentSnapshot) => d.get('moving') as Moving | undefined;

/** Whether [d] is still to go into [calendarId], or to be taken out of it. */
function toMove(d: DocumentSnapshot, calendarId: string) {
  if (!d.exists) return false;
  return isUnsent(d, calendarId) || (!isDeleted(d) && d.get('calendarId') !== calendarId);
}

/** The job is still this run's and the calendar still the church's; else [Stopped]. */
async function still(tx: Transaction, run: Run) {
  const [job, grant] = await tx.getAll(jobOf(run.deps, run.cid), run.deps.db.doc(`calendarTokens/${run.cid}`));
  if (job.get('run') !== run.id || grant.get('calendarId') !== run.calendarId) throw new Stopped();
}

/** Before each change in Google: an instance the clock ran out on may still be running. */
function inTime(run: Run) {
  if (run.deps.now().getTime() >= run.leaseUntil) throw new Stopped();
}

/** Event [id] into the calendar, under an id it takes there, as it is once nobody changes it meanwhile. [docs]: all the church had when the run began. */
async function moveOne(run: Run, id: string, docs: DocumentSnapshot[]) {
  for (let turn = 0; turn < TURNS; turn++) {
    const to = await idThere(run, id);
    if (!to) return moveAs(run, id, docs);
    // `again`: changed meanwhile.
    if ((await rename(run, id, to)) === 'renamed') id = to.id;
  }
  throw new Error('changed every time it was given its id');
}

/** What an event goes by in the calendar, and what of it is there already. */
interface IdThere {
  id: string;
  /** What Google has it as, none for one not there yet. */
  was?: Omit<Formerly, 'id'>;
}

/**
 * The id event [id] is to have in the calendar, when not its own: the one
 * it had there before, or a new one for a day of a series, whose id Google
 * takes from nobody. A day whose id is gone from the calendar it is of may
 * be there under another.
 */
async function idThere(run: Run, id: string): Promise<IdThere | null> {
  const { deps, cid, calendarId, token } = run;
  const d = await eventsOf(deps, cid).doc(id).get();
  if (!toMove(d, calendarId) || isDeleted(d)) return null;
  const alive = async (at: string) => {
    const seen = await deps.google.look(token, calendarId, at);
    return seen !== null && !seen.event.cancelled ? { ...seen, alive: true as const } : { ...seen, alive: false as const };
  };
  if (d.get('calendarId') !== calendarId) {
    const formerly = d.get('formerly') as Formerly | undefined;
    if (formerly?.calendarId === calendarId && (await alive(formerly.id)).alive) {
      const { id: was, ...rest } = formerly;
      return { id: was, was: rest };
    }
    return isGoogleId(id) ? null : { id: newId() };
  }
  if (isGoogleId(id)) return null;
  const seen = await alive(id);
  if (seen.alive) return null;
  const [synced, syncedAt] = [d.get('synced') as Print, d.get('syncedAt') as Timestamp];
  const [series, originalStart] = ['recurringEventId', 'originalStart'].map((k) => d.get(k) as string | undefined);
  const timeZone = timeZoneOf(await deps.db.doc(`churches/${cid}`).get());
  const match = series && originalStart
    ? await matchOf(deps, token, calendarId, timeZone, { id, series, originalStart, day: dateKeyIn(timeZone, new Date(instantOfTime(timeZone, originalStart))) }, { sameDay: true })
    : null;
  if (match && !((await keptOf(deps, cid, [match.id], calendarId)).has(match.id))) {
    return {
      id: match.id,
      was: {
        calendarId, synced, syncedAt,
        ...(match.recurringEventId ? { recurringEventId: match.recurringEventId } : {}), ...(match.originalStart ? { originalStart: match.originalStart } : {}),
        ...(d.get('forRoster') ? { forRoster: true as const } : {}),
      },
    };
  }
  // Deleted there after it was changed here, it goes ([moveAs]).
  const changedAt = (d.get('updatedAt') as Timestamp | undefined)?.toMillis() ?? 0;
  return seen.updated && seen.updated.getTime() > changedAt ? null : { id: newId() };
}

/**
 * Event [id] goes by [to] from now on, with its roster, as if it always
 * had: nobody is told, and whoever asks for the old id finds it. Nothing
 * is done in Google. `again`: changed meanwhile. Throws while something
 * goes by the roster's id ([goesById]), or both have a roster: until then
 * the event is ours, under the id it has.
 */
async function rename(run: Run, id: string, to: IdThere): Promise<'renamed' | 'again'> {
  const { deps, cid } = run;
  const [ref, there] = [id, to.id].map((x) => eventsOf(deps, cid).doc(x));
  const [from, onto] = [id, to.id].map((x) => deps.db.doc(`churches/${cid}/rosters/ev_${x}`));
  // Before any mark is left on the roster.
  const free = async (tx: Transaction) => {
    const [r, taken] = await tx.getAll(from, onto);
    if (r.exists && (taken.exists || (await goesById(tx, from)))) throw new Error('something goes by its id, or it has a roster under both');
    return r;
  };
  const roster = await deps.db.runTransaction(free, { readOnly: true });
  // So its going from the old id is quiet (eventRosters.ts).
  if (roster.exists) await from.update({ via: 'relink' });
  run.changed = true;
  return deps.db.runTransaction(async (tx) => {
    await still(tx, run);
    const [d, taken] = await tx.getAll(ref, there);
    const r = await free(tx);
    if (!toMove(d, run.calendarId) || isDeleted(d) || (taken.exists && !isDeleted(taken))) return 'again';
    if (r.exists && r.get('via') !== 'relink') return 'again';
    const { calendarId, synced: _s, syncedAt: _at, recurringEventId: _r, originalStart: _o, forRoster: _f, moving: _m, formerly, before: _b, guessed: _g, ...event } = d.data()!;
    const { was } = to;
    tx.set(there, { ...event, ...defined({ formerly }), ...wasIn(d, run.calendarId), ...was });
    tx.set(ref, tombstone(d, { calendarId: calendarId ?? run.calendarId, at: Timestamp.fromDate(deps.now()), mergedInto: to.id }));
    if (r.exists) moveRoster(tx, r, onto, to.id, was ? defined({ calendarId: was.calendarId, recurringEventId: was.recurringEventId, originalStart: was.originalStart }) : {});
    return 'renamed';
  });
}

/** `formerly` of what [d], which another calendar than [calendarId] has, is in this one by another id. */
function wasIn(d: DocumentSnapshot, calendarId: string): { formerly?: Formerly } {
  const { calendarId: there, synced, syncedAt, recurringEventId, originalStart, forRoster } = d.data() as Partial<Formerly>;
  if (!there || there === calendarId || !synced || !syncedAt) return {};
  return { formerly: { calendarId: there, id: d.id, synced, syncedAt, ...defined({ recurringEventId, originalStart, forRoster }) } };
}

/** `before` of [d], which goes from the calendar it is in to another under the same id. */
function beforeOf(d: DocumentSnapshot): { before?: Before } {
  const { calendarId, synced } = d.data() as Partial<Before>;
  return calendarId && synced ? { before: { calendarId, synced } } : {};
}

const defined = <T extends object>(o: T) => Object.fromEntries(Object.entries(o).filter(([, v]) => v !== undefined)) as T;

/** [moveOne] under the id it has. */
async function moveAs(run: Run, id: string, docs: DocumentSnapshot[]) {
  const { deps, cid, calendarId, token } = run;
  const { db, google } = deps;
  const ref = eventsOf(deps, cid).doc(id);
  const now = () => Timestamp.fromDate(deps.now());
  let taken = false;
  for (let turn = 0; turn < TURNS; turn++) {
    const d = await db.runTransaction(async (tx) => {
      await still(tx, run);
      const d = await tx.get(ref);
      if (!toMove(d, calendarId)) return null;
      if (movingOf(d)?.to === calendarId) return { ...asDoc(d), moving: movingOf(d)! };
      if (isDeleted(d)) {
        const moving: Moving = { to: calendarId, at: d.get('syncedAt') as Timestamp, sent: d.get('synced') as Print, deleted: true };
        tx.update(ref, { moving });
        return { ...asDoc(d), moving };
      }
      const there = d.get('calendarId') as string | undefined;
      // What Google was last given or had: of one from another calendar
      // that may have been in this one before, nothing is known.
      const sent = there === calendarId ? (d.get('synced') as Print) : there ? undefined : printOf(read(d).event);
      const moving: Moving = { to: calendarId, at: now(), ...(sent ? { sent } : {}) };
      tx.update(ref, { moving });
      return { ...asDoc(d), moving };
    });
    if (!d) return;
    const seen = await google.look(token, calendarId, id);
    if (d.deleted) {
      // Google's own, or a series by now: only Google Calendar deletes it.
      if (seen && !seen.event.cancelled && (notOurs(seen.event) || changedThere(d.moving, d.synced, seen.event))) return putBack(run, id, seen.event);
      inTime(run);
      if (seen && !seen.event.cancelled) await google.remove(token, calendarId, id);
      run.changed = true;
      await db.runTransaction(async (tx) => {
        const last = await tx.get(ref);
        if (isDeleted(last) && movingOf(last)?.to === calendarId) tx.set(ref, tombstone(last, { calendarId, at: now() }));
      });
      return;
    }
    const { event, moving, changedAt } = d;
    const print = printOf(event);
    let saved: CalendarEvent;
    if (seen && !seen.event.cancelled && notOurs(seen.event)) saved = seen.event;
    else if (seen && !seen.event.cancelled) {
      const want = settled(event, seen.event, moving.sent, changedAt > (seen.updated?.getTime() ?? 0));
      if (samePrint(printOf(want), printOf(seen.event))) saved = seen.event;
      else {
        const told = await db.runTransaction(async (tx) => {
          const last = await tx.get(ref);
          if (isDeleted(last) || movingOf(last)?.to !== calendarId) return false;
          tx.update(ref, { 'moving.giving': printOf(want) });
          return true;
        });
        if (!told) continue;
        inTime(run);
        saved = await google.upsert(token, calendarId, { ...want, id });
      }
    } else if (seen?.updated && seen.updated.getTime() > Math.max(moving.at.toMillis(), changedAt)) {
      // Deleted in Google after it got there.
      const gone = await db.runTransaction(async (tx) => {
        const last = await tx.get(ref);
        if (!last.exists || isDeleted(last) || !samePrint(printOf(read(last).event), print)) return false;
        tx.set(ref, tombstone(last, { calendarId, at: now(), goneFromGoogle: true }));
        return true;
      });
      if (!gone) continue;
      run.changed = true;
      await cancelWithEvent(deps, cid, id, calendarId);
      return;
    } else if (seen?.event.repeats) {
      // Putting it on again would bring back every day of the series it had become.
      const to = { id: newId() };
      if ((await rename(run, id, to)) === 'again') continue;
      return moveAs(run, to.id, docs);
    } else {
      if (!seen && !taken) {
        const twin = await twinOf(run, event, docs);
        const joined = twin ? await joinTwin(run, id, print, twin) : 'apart';
        if (joined === 'joined') return;
        if (joined === 'again') continue;
      }
      if (!moving.sent || !samePrint(moving.sent, print)) {
        const told = await db.runTransaction(async (tx) => {
          const last = await tx.get(ref);
          if (!last.exists || isDeleted(last) || movingOf(last)?.to !== calendarId || !samePrint(printOf(read(last).event), print)) return false;
          tx.update(ref, { moving: { to: calendarId, at: now(), sent: print } satisfies Moving });
          return true;
        });
        if (!told) continue;
      }
      inTime(run);
      if (!seen && !taken) {
        const made = await google.insert(token, calendarId, event);
        if (!made) {
          // There after all, or it was: looked for again, and put on if not found.
          taken = true;
          continue;
        }
        saved = made;
      } else {
        saved = await google.upsert(token, calendarId, { ...event, id, cancelled: false });
        if (saved.cancelled) throw new Error('Google keeps it cancelled');
      }
    }
    run.changed = true;
    const done = await db.runTransaction(async (tx) => {
      const [last, roster] = await tx.getAll(ref, db.doc(`churches/${cid}/rosters/ev_${id}`));
      if (!last.exists) return true;
      if (movingOf(last)?.to !== calendarId) throw new Stopped();
      // Deleted meanwhile: the next turn takes it out again.
      if (isDeleted(last)) return false;
      if (!samePrint(printOf(read(last).event), print)) {
        tx.update(ref, { moving: { to: calendarId, at: now(), sent: printOf(saved) } });
        return false;
      }
      tx.set(ref, { ...copyFields(saved, { calendarId, at: now() }), ...(last.get('calendarId') === calendarId ? ownFields(last) : { ...madeAt(last), ...beforeOf(last) }) });
      // Made on another calendar, its roster is on this one now, or no sync
      // would look at it (eventSync.ts). Nothing on it changed: nobody is told.
      if ((roster.get('calendarId') ?? calendarId) !== calendarId) tx.update(roster.ref, { calendarId });
      return true;
    });
    if (done) return;
  }
  throw new Error('changed every time it was moved');
}

/** Whether [e] is not one to change or delete there for one event of ours: one of Google's own, or the whole of a series. */
const notOurs = (e: CalendarEvent) => e.googleOnly === true || e.repeats === true;

/**
 * Whether [e], what Google has of an event on its way, is none of what we
 * know it was given, so changed there, whenever that was: the move may have
 * begun since. Not known what it was given, [synced] is how it was last.
 */
const changedThere = ({ sent, giving }: Moving, synced: Print | undefined, e: CalendarEvent) =>
  ![sent ?? synced, giving].some((p) => p && samePrint(p, printOf(e)));

/** Event [id], deleted here while the calendar was not connected or it was on its way, was changed there since: it stays, as [e], and its roster with it. */
async function putBack(run: Run, id: string, e: CalendarEvent) {
  const { deps, cid, calendarId } = run;
  const at = Timestamp.fromDate(deps.now());
  run.changed = true;
  const back = await deps.db.runTransaction(async (tx) => {
    const d = await tx.get(eventsOf(deps, cid).doc(id));
    if (!isDeleted(d) || movingOf(d)?.to !== calendarId) return false;
    tx.set(d.ref, { ...copyFields(e, { calendarId, at }), createdAt: at, ...ownFields(d), updatedAt: at });
    return true;
  });
  if (!back) return;
  const [roster, church] = await deps.db.getAll(deps.db.doc(`churches/${cid}/rosters/ev_${id}`), deps.db.doc(`churches/${cid}`));
  // Failing, it is left to the roster sync.
  if (isCancelled(roster)) {
    await followEvent(roster, { ...e, id }, calendarId, timeZoneOf(church)).catch((err: unknown) => console.warn(`calendar move ${cid}/${id}`, loggable(err)));
  }
}

/** When a kept event was made and changed, for a document written whole in another calendar, and what it was before. */
const madeAt = (d: DocumentSnapshot) =>
  Object.fromEntries(['createdAt', 'updatedAt', 'formerly'].flatMap((k) => (d.get(k) === undefined ? [] : [[k, d.get(k) as unknown]])));

const asDoc = (d: DocumentSnapshot) => ({
  deleted: isDeleted(d),
  event: read(d).event,
  synced: d.get('synced') as Print | undefined,
  changedAt: (d.get('updatedAt') as Timestamp | undefined)?.toMillis() ?? 0,
});

/**
 * An event as it is to be, ours and Google's both there: what only one side
 * changed since [sent] is that side's, what both did the later's.
 */
function settled(ours: CalendarEvent & { id: string }, google: CalendarEvent, sent: Print | undefined, oursLater: boolean): CalendarEvent & { id: string } {
  const [a, b] = [printOf(ours), printOf(google)];
  const from = (part: keyof Print) => {
    if (a[part] === b[part] || (sent && sent[part] === a[part])) return google;
    if (sent && sent[part] === b[part]) return ours;
    return oursLater ? ours : google;
  };
  const time = from('time');
  return {
    id: ours.id,
    title: from('title').title,
    start: time.start,
    end: time.end,
    allDay: time.allDay,
    // Said even when there is none, so Google's goes.
    location: from('location').location ?? '',
    description: from('description').description ?? '',
    groups: groupsOf(from('groups')),
  };
}

/** Whether [a] and [b] are called the same and start at the same time. */
const alike = (a: CalendarEvent, b: CalendarEvent) =>
  a.title.trim() === b.title.trim() && a.allDay === b.allDay && (a.allDay ? a.start === b.start : Date.parse(a.start) === Date.parse(b.start));

/** As many as Google lists at once (calendar.ts, events): there may be more. */
const LISTED = 250;

/**
 * The event of Google's that [event] of ours is: the only one there with
 * its name and start, and [event] the only one here. Null when there is
 * none or it is not sure, and then both stay.
 */
async function twinOf(run: Run, event: CalendarEvent, docs: DocumentSnapshot[]) {
  const start = Date.parse(event.start);
  // A date is on every clock's day.
  const [before, after] = event.allDay ? [DAY_MS, 2 * DAY_MS] : [1000, 1000];
  const near = await run.deps.google.events(run.token, run.calendarId, new Date(start - before), new Date(start + after));
  const there = near.filter((e) => !e.cancelled && alike(e, event));
  if (near.length >= LISTED || there.length !== 1 || !there[0].id || there[0].googleOnly || !isKeptId(there[0].id)) return null;
  if (docs.filter((d) => !isDeleted(d) && alike(read(d).event, event)).length !== 1) return null;
  if ((await eventsOf(run.deps, run.cid).doc(there[0].id).get()).exists) return null;
  return { ...there[0], id: there[0].id };
}

/**
 * Event [id] of ours is [twin] in Google from now on: [twin] gets what it
 * lacks and the roster, and [id] leaves a mark that says where it went.
 * `apart`: each has a roster, or something else goes by the roster's id,
 * and both events stay. `again`: changed meanwhile.
 */
async function joinTwin(run: Run, id: string, print: Print, twin: CalendarEvent & { id: string }): Promise<'joined' | 'apart' | 'again'> {
  const { deps, cid, calendarId, token } = run;
  const church = deps.db.doc(`churches/${cid}`);
  const [ref, copy] = [eventsOf(deps, cid).doc(id), eventsOf(deps, cid).doc(twin.id)];
  const rosters = async (tx: Transaction) => {
    const [from, to] = await tx.getAll(church.collection('rosters').doc(`ev_${id}`), church.collection('rosters').doc(`ev_${twin.id}`));
    return { from, to, apart: (await goesById(tx, from.ref)) || (from.exists && to.exists) };
  };
  const first = await deps.db.runTransaction(rosters, { readOnly: true });
  if (first.apart) return 'apart';
  const ours = await ref.get();
  if (!ours.exists || isDeleted(ours) || !samePrint(printOf(read(ours).event), print)) return 'again';
  const { event } = read(ours);
  const lacks = {
    ...(groupsOf(twin).length === 0 && groupsOf(event).length > 0 ? { groups: groupsOf(event) } : {}),
    ...(!twin.location && event.location ? { location: event.location } : {}),
    ...(!twin.description && event.description ? { description: event.description } : {}),
  };
  inTime(run);
  if (Object.keys(lacks).length) await deps.google.patchSeries(token, calendarId, twin.id, lacks);
  const whole = { ...twin, ...lacks };
  run.changed = true;
  // So its going from the old id is quiet (eventRosters.ts).
  if (first.from.exists) await first.from.ref.update({ via: 'relink' });
  const joined = await deps.db.runTransaction(async (tx) => {
    await still(tx, run);
    const [last, there] = await tx.getAll(ref, copy);
    const { from, to, apart } = await rosters(tx);
    if (apart) return 'apart' as const;
    if (!last.exists || isDeleted(last) || there.exists || !samePrint(printOf(read(last).event), print)) return 'again' as const;
    if (from.exists && from.get('via') !== 'relink') return 'again' as const;
    const at = Timestamp.fromDate(deps.now());
    if (from.exists) moveRoster(tx, from, to.ref, twin.id);
    tx.set(ref, tombstone(last, { calendarId, at, mergedInto: twin.id }));
    tx.set(copy, { ...copyFields(whole, { calendarId, at }), ...madeAt(last), ...wasIn(last, calendarId) });
    return from.exists ? to.ref : ('joined' as const);
  });
  if (typeof joined === 'string') return joined;
  await takeMatch(joined, whole, calendarId, timeZoneOf(await church.get()));
  return 'joined';
}

type Pulling = Pick<Run, 'deps' | 'cid' | 'calendarId' | 'token' | 'startedAt' | 'until' | 'leaseUntil' | 'changed'>;

/** [lookAt] for each of [docs]. */
export type LookAll = (docs: DocumentSnapshot[], lookAt: (d: DocumentSnapshot) => Promise<void>) => Promise<void>;

/** One after another, as long as the run has time. */
const inTurn = (run: Pulling): LookAll => async (docs, lookAt) => {
  for (const d of docs) {
    if (run.deps.now().getTime() >= run.leaseUntil) throw new Stopped();
    await lookAt(d);
  }
};

/**
 * Our copies of what was changed in Google Calendar itself since [since]
 * (null: not known, so all of them), and one of each event of the App's
 * there that has none. Now rather than when the connection
 * ends: by then it may no longer be readable. False: time was up before
 * each had one. [lookAll]: how the copies are gone through.
 */
async function pull(run: Pulling, since: Date | null, lookAll: LookAll = inTurn(run)) {
  const { deps, cid, calendarId, token } = run;
  const events = eventsOf(deps, cid);
  const began = deps.now();
  const changed = since && (await deps.google.changes(token, calendarId, new Date(since.getTime() - OVERLAP_MS)));
  const ids = changed?.ids;
  let docs: DocumentSnapshot[] = [];
  if (ids) {
    const known = [...new Set(ids)].filter(isKeptId);
    for (let i = 0; i < known.length; i += 300) docs.push(...(await deps.db.getAll(...known.slice(i, i + 300).map((id) => events.doc(id)))));
    // A day that follows its series changes with it.
    for (let i = 0; i < known.length; i += 30) docs.push(...(await events.where('recurringEventId', 'in', known.slice(i, i + 30)).get()).docs);
  } else {
    // But for those this run has just put there.
    docs = (await events.where('calendarId', '==', calendarId).get()).docs
      .filter((d) => !(((d.get('syncedAt') as Timestamp | undefined)?.toMillis() ?? 0) >= run.startedAt));
    // One no longer shared with us says every event is gone.
    if (docs.length > 0) await deps.google.events(token, calendarId, deps.now(), new Date(deps.now().getTime() + DAY_MS));
  }
  // First: looking at each that has one must not take the time of those that have none.
  let failed: unknown;
  const { marked } = changed ?? (await deps.google.changes(token, calendarId, null).catch((e: unknown) => void (failed = e))) ?? { marked: [] };
  const whole = await addCopies(deps, cid, calendarId, marked, began, run.until);
  const seen = new Set<string>();
  const toLook = docs.filter((d) => {
    if (!d.exists || seen.has(d.id) || d.get('calendarId') !== calendarId || d.get('moving') || d.get('mergedInto')) return false;
    seen.add(d.id);
    return true;
  });
  await lookAll(toLook, async (d) => {
    const asked = deps.now();
    const there = await deps.google.look(token, calendarId, d.id);
    if (await keepCopy(deps, cid, calendarId, d.id, there && !there.event.cancelled ? there.event : null, asked)) run.changed = true;
  });
  if (failed) throw failed;
  return whole;
}

/** [pull] for a calendar about to be left (calendarKeep.ts), as far as [lookAll] gets; every copy is made, as no later look will. */
export async function pullLast(deps: CalDeps, cid: string, calendarId: string, token: string, lookAll: LookAll) {
  const job = await jobOf(deps, cid).get();
  const since = job.get('calendarId') === calendarId ? (job.get('pulledAt') as Timestamp | undefined)?.toDate() : undefined;
  await pull({ deps, cid, calendarId, token, startedAt: deps.now().getTime(), until: Infinity, leaseUntil: Infinity, changed: false }, since ?? null, lookAll);
}

/** Marks of events deleted over [DELETED_KEEP_DAYS] ago go, but for those that still have something to do in a calendar. */
async function forgetDeleted(run: Run) {
  const before = Timestamp.fromMillis(run.deps.now().getTime() - DELETED_KEEP_DAYS * DAY_MS);
  const old = await eventsOf(run.deps, run.cid).where('deletedAt', '<', before).get();
  await Promise.all(old.docs.map(async (d) => {
    const synced = d.get('syncedAt') as Timestamp | undefined;
    const inGoogle = d.get('calendarId') as string | undefined;
    const settledThere = inGoogle === run.calendarId && synced !== undefined && synced.toMillis() >= (d.get('deletedAt') as Timestamp).toMillis();
    if (settledThere || (!inGoogle && !movingOf(d))) await d.ref.delete({ lastUpdateTime: d.updateTime });
  }));
}
