import { FieldValue, Timestamp, type DocumentSnapshot } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';

import { churchAccess } from './access.js';
import { fail, record, runEach, type Caller, type Deps } from './common.js';
import type { PushDeps } from './push.js';
import { loggable } from './redact.js';
import { FAILED_PRECONDITION, fromOlder, NOT_FOUND, quietUntil, sendTime, type RosterChange } from './heldPushes.js';
import { tellsOf, viaOf, type Scope } from './rosterNews.js';
import { overseers } from './rosterOversight.js';
import { people } from './rosterNewsPeople.js';
import { serviceNames, type ServiceNames } from './rosters.js';
import { earliestDay, timeZoneOf } from './timeZones.js';

/**
 * 服事表異動 waiting to be told: what each roster write leaves for later,
 * and its going out. Two audiences hear of a day: the people put on or
 * taken off (rosterNewsPeople.ts) and who oversees it (rosterOversight.ts).
 * Each has two queues:
 *
 * - `heldPushes`: a change made as it is told (`via` app, calendar) waits
 *   for the editing to settle ([sendTime]), then goes out ([sendHeldPushes]).
 * - `plannedPushes`: a change made in 安排服事 (#90, `via: 'plan'`) waits
 *   for someone who arranges the service to press 通知 ([notifyPlanned]);
 *   one pressed from 22:00 to 7:00 goes at 7:00 ([sendPlannedPushes]).
 *
 * Both audiences share the two collections, apart by `role` (`'overseer'`
 * for who oversees the day, none for the people on it); only this module
 * reads it. Each audience says what a day keeps for it and whom to tell
 * what (an [Audience]); this module holds, takes and presses for both.
 *
 * A held push is taken by deleting it as it was read, so a change that has
 * just held it longer leaves it for the next run. A push to who oversees a
 * day that fails is not tried again; one to the people on it pressed by
 * 通知 still waits, all of it, for the next.
 */

/** Who pressed 通知 for a planned push, uid → the duties it told of (null: all). */
export type Pressers = Map<string, Scope>;

/** What 通知 tells of a planned push: of which duties, and who pressed it. */
export interface Press {
  scope: unknown;
  by: Pressers;
}

/** What a held push keeps of a change for one person, to tell later what changed since. */
export interface Kept {
  /** The day before the first change held; again for a change read late from an older version. */
  base: Record<string, unknown>;
  /** Only when first held. */
  created?: Record<string, unknown>;
  /** Each time held again. */
  updated?: Record<string, unknown>;
}

/** What waits for one audience on the day [RosterChange] is of, and holding more. */
export interface Queue {
  /** Its held pushes, by uid. */
  held(): Promise<Map<string, DocumentSnapshot>>;
  /** Its planned pushes, by uid ('' for who oversees the day: one for all). */
  planned(): Promise<Map<string, DocumentSnapshot>>;
  /**
   * Holds [uid]'s news of the change until the editing settles: what
   * [Audience.keeps], first held now; one held already waits longer.
   */
  hold(uid: string): Promise<void>;
  /** The day is still being edited: held push [h] waits as well. */
  wait(h: DocumentSnapshot): Promise<void>;
}

/** One person's held push of a roster day as read, before it is taken, with the day. */
export interface HeldDay {
  /** The held push: one person's news of the day. */
  held: DocumentSnapshot;
  roster: DocumentSnapshot;
}

/**
 * Presses 通知 at night on planned push [e]: it goes at 7:00, of the duties
 * pressed for; one pressed tonight already, so far wider. [fields] are
 * written with it.
 */
export type PressAtNight = (e: DocumentSnapshot, fields: Record<string, unknown>) => Promise<unknown>;

/**
 * One of those who hear of a 服事表異動 (an adapter): what a change keeps
 * for them, and whom to tell what once it goes out.
 */
export interface Audience {
  /** Its pushes' `role`: none for the people on the day; the only one this module tells apart by. */
  role?: string;
  /** Its held pushes' id after `{cid}_{rosterId}_`. */
  heldId(uid: string): string;
  /** What [uid]'s held push keeps of [c]. */
  keeps(c: RosterChange, uid: string): Kept;
  /** A change told as it is made: its held pushes, and what 通知 tells later leaves it out. */
  now(deps: PushDeps & Pick<Deps, 'now'>, c: RosterChange, q: Queue): Promise<void>;
  /**
   * A change made in 安排服事: kept for 通知, [kept] called once it is
   * (whatever else it does may still fail).
   */
  planned(deps: PushDeps, c: RosterChange, q: Queue, kept: () => void): Promise<void>;
  /** A change told some other way, or not at all: taken as given. */
  given(deps: PushDeps, c: RosterChange, q: Queue): Promise<void>;
  /**
   * Tells one person (of [church]) what changed on [days], each day's held
   * push taken first ([take], false when it was held longer meanwhile):
   * one push for all of them. Returns how many devices it reached.
   */
  tellHeld(deps: PushDeps & Pick<Deps, 'now'>, church: DocumentSnapshot, services: ServiceNames, days: HeldDay[], take: (h: DocumentSnapshot) => Promise<boolean>): Promise<number>;
  /**
   * Tells what 通知 of [entries] (its planned pushes of [church], not
   * pressed or due) tells of, each by [press]. Returns how many it told.
   */
  tellPlanned(deps: PushDeps & Pick<Deps, 'now'>, church: DocumentSnapshot, entries: DocumentSnapshot[], press: (e: DocumentSnapshot) => Press): Promise<number>;
  /** 通知 by [by] of [scopeOf] each in quiet hours, on [entries] (its planned pushes of the services): how many it will tell. */
  pressAtNight(deps: PushDeps & Pick<Deps, 'now'>, church: DocumentSnapshot, entries: DocumentSnapshot[], scopeOf: (e: DocumentSnapshot) => Scope, by: string, press: PressAtNight): Promise<number>;
  /** Set when a push to it that fails is logged as this and not tried again; otherwise the failure is thrown. */
  failed?: { held: string; planned: string };
}

/** The people on the day first, then who oversees it. */
const AUDIENCES: readonly Audience[] = [people, overseers];

const audienceOf = (d: DocumentSnapshot) => (d.get('role') === overseers.role ? overseers : people);

/** [run] for [a]: its failure logged as [what], when [a] is told so ([Audience.failed]). */
async function guarded<T>(a: Audience, what: 'held' | 'planned', cid: unknown, run: () => Promise<T>): Promise<T | 0> {
  if (!a.failed) return run();
  try {
    return await run();
  } catch (e) {
    logger.error(a.failed[what], { cid, error: loggable(e).message });
    return 0;
  }
}

/** [a]'s pushes in [collection] waiting for [c]'s roster, by uid. */
async function waiting(deps: Pick<Deps, 'db'>, collection: 'heldPushes' | 'plannedPushes', c: RosterChange, a: Audience) {
  const q = await deps.db.collection(collection).where('cid', '==', c.church.id).where('rosterId', '==', c.rosterId).get();
  return new Map(q.docs.filter((d) => audienceOf(d) === a).map((d) => [(d.get('uid') as string | undefined) ?? '', d]));
}

/** When push [h] was first held; [now] for one held before that was kept (over quiet hours only). */
function firstAtOf(h: DocumentSnapshot, now: Date) {
  const first = h.get('firstAt');
  return first instanceof Timestamp ? first.toDate() : now;
}

/** [a]'s [Queue] for [c]'s day. */
function queueOf(deps: PushDeps & Pick<Deps, 'now'>, a: Audience, c: RosterChange): Queue {
  return {
    held: () => waiting(deps, 'heldPushes', c, a),
    planned: () => waiting(deps, 'plannedPushes', c, a),
    hold: (uid) => hold(deps, a, c, uid),
    wait: async (h) => {
      const now = deps.now();
      try {
        const firstAt = firstAtOf(h, now);
        await h.ref.update({ firstAt, lastAt: now, sendAt: sendTime(timeZoneOf(c.church), firstAt, now) });
      } catch (e) {
        // Sent meanwhile.
        if ((e as { code?: number }).code !== NOT_FOUND) throw e;
      }
    },
  };
}

/**
 * Keeps [uid]'s news of [c] until the editing settles ([sendTime]): what
 * [a] keeps of the day before the first change held, so later ones add up.
 */
async function hold(deps: PushDeps & Pick<Deps, 'now'>, a: Audience, c: RosterChange, uid: string) {
  const ref = deps.db.doc(`heldPushes/${c.church.id}_${c.rosterId}_${a.heldId(uid)}`);
  const now = deps.now();
  const timeZone = timeZoneOf(c.church);
  const by = c.editor?.uid ?? '';
  const kept = a.keeps(c, uid);
  await deps.db.runTransaction(async (tx) => {
    const h = await tx.get(ref);
    if (!h.exists) {
      tx.create(ref, {
        cid: c.church.id,
        rosterId: c.rosterId,
        uid,
        ...(a.role ? { role: a.role } : {}),
        ...kept.base,
        dateKey: c.movedFrom ?? c.dateKey,
        serviceId: c.serviceId,
        serviceName: c.serviceName,
        event: c.event,
        // The version [kept.base] is read from: triggers come in any order.
        baseAt: c.since,
        firstAt: now,
        lastAt: now,
        sendAt: sendTime(timeZone, now, now),
        // Who made the changes ('' the backend): one alone is not told of them.
        by: [by],
        ...kept.created,
      });
      return;
    }
    // Already held: the first change's "before" stands, but a change written
    // before it and read after starts from an older version, which does. One
    // held before `by` was kept was by someone not known ('').
    const older = fromOlder(h.get('baseAt'), c.since);
    const firstAt = firstAtOf(h, now);
    tx.update(ref, {
      ...(older ? { ...kept.base, baseAt: c.since } : {}),
      ...kept.updated,
      firstAt,
      lastAt: now,
      sendAt: sendTime(timeZone, firstAt, now),
      by: FieldValue.arrayUnion(...(h.get('by') === undefined ? [''] : []), by),
    });
  });
}

/**
 * Takes [c], one roster write read (rosterChange.ts readRosterChange), into
 * what waits for everyone who hears of it, as its `via` tells (rosterNews.ts):
 * held until the editing settles, kept for 通知, or taken as given. [c] null:
 * the write tells nothing. Either way [after], a day saved in 安排服事, then
 * reads as read for 通知 ([readThrough]). The people on the day and who
 * oversees it are kept apart: one failing never stops the other; it throws
 * once both have run. Sends nothing itself: returns 0.
 */
export async function takeRosterChange(deps: Deps & PushDeps, cid: string, c: RosterChange | null, after: DocumentSnapshot | undefined) {
  if (!c) {
    await markRead(deps, cid, after);
    return 0;
  }
  // 改到別天 (#93): told on the day it moved from; here taken as given,
  // as an import's is, and only the webhook hears.
  const tells = c.movedIn ? 'webhook' : tellsOf(c.via);
  // Only the backend writes these, and only on an event's roster, which
  // readRosterChange read as quiet already (eventRosters.ts).
  if (tells === 'nobody') return 0;
  let kept = 0;
  const take = (a: Audience) => {
    const q = queueOf(deps, a, c);
    return tells === 'now' ? a.now(deps, c, q) : tells === 'planned' ? a.planned(deps, c, q, () => kept++) : a.given(deps, c, q);
  };
  const failed = await runEach(`roster news ${cid}/${c.rosterId}`, { people: () => take(people), overseers: () => take(overseers) }).then(
    () => null,
    (e: unknown) => ({ e }),
  );
  // Read once what waits for 通知 is kept, for both: one that failed is
  // not, and 通知 waits for it.
  if (tells === 'planned' && kept === AUDIENCES.length) await markRead(deps, cid, after);
  if (failed) throw failed.e;
  return 0;
}

/**
 * Sends the held roster pushes that are due ([sendTime]): to each person
 * (and each of the two audiences: the people on a day first, then who
 * oversees it) one push for all their days, each what changed for them
 * since it was held, and with it its one line in their 通知列表; nothing
 * at all when that is nothing. A person's days go together: once all of
 * them have settled, or an hour after the earliest was first held, for
 * someone who keeps editing another. A day that has passed, a cancelled
 * event, or a church no longer open tells nothing. Runs every 5 minutes
 * (index.ts). Returns how many devices it reached.
 */
export async function sendHeldPushes(deps: PushDeps & Pick<Deps, 'now'>) {
  const now = deps.now();
  const due = await deps.db.collection('heldPushes').where('sendAt', '<=', now).get();
  const persons = new Map(AUDIENCES.map((a) => [a, new Map<string, { cid: string; uid: string }>()]));
  for (const d of due.docs) {
    const cid = d.get('cid') as string;
    const uid = (d.get('uid') as string | undefined) ?? '';
    persons.get(audienceOf(d))!.set(`${cid}_${uid}`, { cid, uid });
  }
  const churches = new Map<string, Promise<DocumentSnapshot>>();
  const churchOf = (cid: string) => churches.get(cid) ?? churches.set(cid, deps.db.doc(`churches/${cid}`).get()).get(cid)!;
  const settled = (d: DocumentSnapshot) => {
    const at = d.get('sendAt');
    return at instanceof Timestamp && at.toDate() <= now;
  };
  let sent = 0;
  for (const [a, who] of persons) {
    for (const { cid, uid } of who.values()) {
      sent += await guarded(a, 'held', cid, async () => {
        // All of theirs, due or not: they go together once none is still being edited.
        const all = (await deps.db.collection('heldPushes').where('cid', '==', cid).where('uid', '==', uid).get()).docs.filter((d) => audienceOf(d) === a);
        const church = await churchOf(cid);
        if (!all.length) return 0;
        const earliest = new Date(Math.min(...all.map((d) => firstAtOf(d, now).getTime())));
        // The latest one alone from the earliest is told at (an hour that runs into the night starts again at 7:00).
        const capped = sendTime(timeZoneOf(church), earliest, new Date(8.64e15)) <= now;
        if (!capped && !all.every(settled)) return 0;
        const [rosters, services] = await Promise.all([
          deps.db.getAll(...all.map((d) => deps.db.doc(`churches/${cid}/rosters/${d.get('rosterId') as string}`))),
          serviceNames(deps, cid),
        ]);
        return a.tellHeld(deps, church, services, all.map((held, i) => ({ held, roster: rosters[i] })), take);
      });
    }
  }
  return sent;
}

/** Takes held push [h] as it was read: false when a change has just held it longer, and it waits for that. */
async function take(h: DocumentSnapshot) {
  try {
    await h.ref.delete({ lastUpdateTime: h.updateTime });
    return true;
  } catch (e) {
    if ((e as { code?: number }).code === FAILED_PRECONDITION) return false;
    throw e;
  }
}

/** What 通知 pressed in quiet hours tells of planned push [e], as kept with it. */
function pressedOf(e: DocumentSnapshot): Press {
  const scope = e.get('scope');
  if (audienceOf(e) === people) {
    const by = e.get('by') as string | undefined;
    return { scope, by: new Map(by ? [[by, scope as Scope]] : []) };
  }
  const v = e.get('pressedBy');
  const by: Pressers = !v || typeof v !== 'object' || Array.isArray(v)
    ? new Map()
    : new Map(Object.entries(v as Record<string, unknown>).map(([uid, s]) => [uid, Array.isArray(s) ? s.filter((x): x is string => typeof x === 'string') : null]));
  return { scope, by };
}

/** Of [was], the duties 通知 pressed tonight already told of, and [scope]'s: null all. */
const wider = (was: unknown, scope: Scope): Scope => (!Array.isArray(was) || scope === null ? null : [...new Set([...(was as string[]), ...scope])]);

/** How long 通知同工 waits for days just saved to be read ([readThrough]). */
const READ_WAIT_MS = 20_000;

/**
 * Waits until the trigger has read each of [ids], days 安排服事's 完成 has
 * just saved (`via: 'plan'`) and then tells of at once: what waits for
 * 通知同工 is what the trigger leaves (`plannedSeen`, [markRead]). Gives
 * up after [READ_WAIT_MS]: what is read later waits for the next time.
 */
async function readThrough(deps: Pick<Deps, 'db'>, cid: string, ids: string[]) {
  const until = Date.now() + READ_WAIT_MS;
  let unread = ids;
  while (unread.length) {
    const [rosters, seen] = await Promise.all([
      deps.db.getAll(...unread.map((id) => deps.db.doc(`churches/${cid}/rosters/${id}`))),
      deps.db.getAll(...unread.map((id) => deps.db.doc(`plannedSeen/${cid}_${id}`))),
    ]);
    // Only those still to read are read again.
    unread = unread.filter(
      (_, i) => rosters[i].exists && viaOf(rosters[i].get('via')) === 'plan' && !readSince(seen[i].get('updatedAt'), rosters[i].get('updatedAt')),
    );
    if (!unread.length || Date.now() > until) return;
    await new Promise((r) => setTimeout(r, 300));
  }
}

/** Whether a day read as written at [seen] is read as of [written]: then, or later. */
const readSince = (seen: unknown, written: unknown) =>
  written == null || (seen instanceof Timestamp && written instanceof Timestamp && seen.toMillis() >= written.toMillis());

/**
 * Notes that the trigger has read [after], a day saved in 安排服事, for
 * [readThrough]: never back to an earlier write, as triggers come in any
 * order.
 */
async function markRead(deps: Deps, cid: string, after: DocumentSnapshot | undefined) {
  if (!after?.exists || viaOf(after.get('via')) !== 'plan') return;
  const written = after.get('updatedAt') ?? null;
  const ref = deps.db.doc(`plannedSeen/${cid}_${after.id}`);
  await deps.db.runTransaction(async (tx) => {
    const seen = await tx.get(ref);
    if (seen.exists && readSince(seen.get('updatedAt'), written)) return;
    tx.set(ref, { cid, updatedAt: written, at: deps.now() });
  });
}

/**
 * 通知同工 in 安排服事 (#90), by anyone who arranges the services
 * `data.serviceIds` (or the one `data.serviceId`, as older apps send it):
 * everyone but them whose days of them changed there since the last time
 * hears, one push each however many services it spans, of the duties they
 * arrange: all of them (admin, 行政, its 負責人), or a duty's 負責人 only
 * theirs; the rest still waits. Who oversees the days hears with them,
 * also one push each. In quiet hours they wait until 7:00
 * ([sendPlannedPushes]). Returns how many people (not who oversees the
 * days), and whether later.
 */
export async function notifyPlanned(deps: Deps & PushDeps, caller: Caller | null, data: unknown) {
  const { cid, church, caller: c, services, rosterIds, scopeOf } = await arrangedServices(deps, caller, data);
  await readThrough(deps, cid, rosterIds);
  const q = await deps.db
    .collection('plannedPushes')
    .where('cid', '==', cid)
    .where('serviceId', 'in', services)
    .get();
  const of = (a: Audience) => q.docs.filter((d) => audienceOf(d) === a);
  const until = quietUntil(timeZoneOf(church), deps.now());
  if (until) {
    const press: PressAtNight = (e, fields) =>
      e.ref.update(e.get('sendAt') != null ? { scope: wider(e.get('scope'), scopeOf(e)), ...fields } : { sendAt: until, scope: scopeOf(e), ...fields });
    await guarded(overseers, 'planned', cid, () => overseers.pressAtNight(deps, church, of(overseers), scopeOf, c.uid, press));
    const told = await people.pressAtNight(deps, church, of(people), scopeOf, c.uid, press);
    return { people: told, later: true };
  }
  // Those pressed tonight already go at 7:00.
  const unpressed = (a: Audience) => of(a).filter((d) => d.get('sendAt') == null);
  const now = (e: DocumentSnapshot): Press => ({ scope: scopeOf(e), by: new Map([[c.uid, scopeOf(e)]]) });
  const told = await people.tellPlanned(deps, church, unpressed(people), now);
  await guarded(overseers, 'planned', cid, () => overseers.tellPlanned(deps, church, unpressed(overseers), now));
  return { people: told, later: false };
}

/**
 * What 通知同工 and what is asked before it (notificationsOff.ts) are given:
 * the services `data.serviceIds` (or one `data.serviceId`), every one of
 * which the caller must arrange, and the days just saved (`data.rosterIds`;
 * notificationsOff does not use them, but older apps still send them).
 * [more]: the other fields [data] may have. With [scopeOf], the duties the
 * caller arranges of a waiting push's service (null: all).
 */
export async function arrangedServices(deps: Deps, caller: Caller | null, data: unknown, more: string[] = []) {
  const input = record(data);
  const rosterIds = input.rosterIds ?? [];
  const one = input.serviceId;
  const many = input.serviceIds;
  const named = (id: unknown) => typeof id === 'string' && /^[A-Za-z0-9_-]{1,64}$/.test(id);
  const serviceIds = many === undefined ? [one] : many;
  if (!Array.isArray(serviceIds) || serviceIds.length < 1 || serviceIds.length > 30 || !serviceIds.every(named)
      || (many !== undefined && one !== undefined)
      || !Array.isArray(rosterIds) || rosterIds.length > 500
      || rosterIds.some((id) => typeof id !== 'string' || !/^[A-Za-z0-9_-]{1,100}$/.test(id))
      || Object.keys(input).some((k) => !['churchId', 'serviceId', 'serviceIds', 'rosterIds', ...more].includes(k))) fail('invalid-argument', 'unknown');
  const services = [...new Set(serviceIds as string[])];
  // The caller must arrange every one of them.
  let access = await churchAccess(deps, caller, data, { arranges: services[0] });
  for (const id of services.slice(1)) access = await churchAccess(deps, caller, data, { arranges: id });
  const { cid, church, caller: c, powers } = access;
  const scopes = new Map<string, Scope>(services.map((id) => [id, powers.editsRosters(id) ? null : [...powers.ledDuties(id)]]));
  // Only of the services asked for ([q]).
  const scopeOf = (e: DocumentSnapshot) => scopes.get(e.get('serviceId') as string) as Scope;
  return { cid, church, caller: c, services, rosterIds: rosterIds as string[], scopeOf };
}

/**
 * Forgets what waits for days past everywhere, unpressed, and what
 * 通知同工 waited on, long read; then sends what 通知同工 left for after
 * quiet hours, once due. Runs every hour (index.ts). Returns how many
 * people it told.
 */
export async function sendPlannedPushes(deps: PushDeps & Pick<Deps, 'now'>) {
  const past = await deps.db.collection('plannedPushes').where('dateKey', '<', earliestDay(deps.now())).get();
  for (const p of past.docs) await p.ref.delete();
  const read = await deps.db.collection('plannedSeen').where('at', '<', new Date(deps.now().getTime() - 86_400_000)).get();
  for (const r of read.docs) await r.ref.delete();
  const due = await deps.db.collection('plannedPushes').where('sendAt', '<=', deps.now()).get();
  const byChurch = new Map<string, DocumentSnapshot[]>();
  for (const d of due.docs) byChurch.set(d.get('cid') as string, [...(byChurch.get(d.get('cid') as string) ?? []), d]);
  let told = 0;
  for (const [cid, all] of byChurch) {
    const church = await deps.db.doc(`churches/${cid}`).get();
    for (const a of AUDIENCES) {
      const n = await guarded(a, 'planned', cid, () => a.tellPlanned(deps, church, all.filter((d) => audienceOf(d) === a), pressedOf));
      if (a === people) told += n;
    }
  }
  return told;
}
