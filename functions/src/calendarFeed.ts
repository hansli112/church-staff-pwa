import { createHash, randomBytes } from 'node:crypto';

import { Timestamp, type DocumentReference, type DocumentSnapshot, type Transaction } from 'firebase-admin/firestore';

import { accessIn, churchAccess, isChurchOpen, type ChurchAccess } from './access.js';
import { ourEvents } from './appEvents.js';
import { calendarAccess, type CalDeps, type CalendarEvent } from './calendar.js';
import { DAY_MS, HOUR_MS, strings, type Caller, type Deps } from './common.js';
import { icalendar, type IcalEvent } from './ical.js';
import { languageOf, words, type Words } from './languages.js';
import { loggable } from './redact.js';
import { groupNamesIn, rosterDay, serviceNames, shownDuties, type GroupNames, type RosterDay } from './rosters.js';
import { seal, unseal } from './sealing.js';
import { dateKeyIn, instantOfTime, timeZoneOf, type ChurchTimeZone } from './timeZones.js';

/**
 * 服事加到手機日曆 (#195b): a person's own 服事 in one church, as a
 * calendar their phone's or Google's subscribes to by a private link,
 * `/ical/<token>.ics`. Whoever has the link sees them; nobody signs in.
 *
 * One link per person and church: leaving a church ends only that one's,
 * and its days go by that church's time zone and under its name.
 *
 * - calendarFeeds/{SHA-256 of the token}: `uid`, `cid`, the token itself
 *   sealed (sealing.ts), which the app shows again, `memberSince`: when
 *   their members/{uid} was made, and the calendar as last made (`body`,
 *   `builtAt`, `times`). Backend only; nothing in it opens a link without
 *   the key.
 *
 * A link opens only while the member it was made for is the same one:
 * leaving and joining again before the clearing on leaving
 * (triggers.ts) ran, or after it failed, brings no old link back.
 *
 * What is theirs is what 首頁's 我接下來的服事 shows (myServices in
 * schedule.dart): a saved roster with their uid on a duty, or a duty given
 * to a 小組 they are in; not a deleted service's, a cancelled event's nor a
 * day with no meeting.
 *
 * The token is never logged here.
 */
/** [secretKey] seals the token. */
export type LinkDeps = Deps & { secretKey: string; appUrl: string };

const FEEDS = 'calendarFeeds';
/** How far back it goes: what was just served stays in the calendar a while. */
export const PAST_DAYS = 30;
/** How long the calendar made is given out before it is made again, so being asked often reads little. */
export const KEPT_MS = HOUR_MS;
/** Only this many of their next events' times are asked of Google at a time it is made. */
const TIMES_ASKED = 40;
/** How long their times are waited for from Google, all of them; then the ones it had are used. */
export const GOOGLE_WAIT_MS = 10_000;

const TOKEN = /^\/ical\/([A-Za-z0-9_-]{43})\.ics$/;
const hashOf = (token: string) => createHash('sha256').update(token).digest('hex');
const feedsOf = (deps: Pick<Deps, 'db'>, uid: string, cid: string) =>
  deps.db.collection(FEEDS).where('uid', '==', uid).where('cid', '==', cid);

/** A new link for who [a] is, member since [since], written in [tx]; its URL. */
function makeLink(tx: Transaction, deps: LinkDeps, a: ChurchAccess, since: Timestamp) {
  const token = randomBytes(32).toString('base64url');
  tx.create(deps.db.collection(FEEDS).doc(hashOf(token)), {
    uid: a.caller.uid,
    cid: a.cid,
    token: seal(token, deps.secretKey),
    memberSince: since,
    createdAt: Timestamp.fromDate(deps.now()),
  });
  return urlOf(deps, token);
}
/** Whether [feed] was made for [member] as they are now, not before they left and joined again. */
const madeFor = (feed: DocumentSnapshot, member: DocumentSnapshot) =>
  member.createTime !== undefined && (feed.get('memberSince') as Timestamp | undefined)?.isEqual(member.createTime) === true;

/** The caller's links in [a]'s church, and their members/{uid} (checked by [accessIn]). */
async function linksIn(tx: Transaction, deps: LinkDeps, a: ChurchAccess) {
  const there = await tx.get(feedsOf(deps, a.caller.uid, a.cid));
  const member = await tx.get(deps.db.doc(`churches/${a.cid}/members/${a.caller.uid}`));
  await accessIn(tx, deps, a);
  return { there: there.docs, member, since: member.createTime! };
}
const urlOf = (deps: LinkDeps, token: string) => `${deps.appUrl}/ical/${token}.ics`;

/** The caller's link in church `churchId`, made the first time it is asked for (any member). */
export async function calendarFeedUrl(deps: LinkDeps, caller: Caller | null, data: unknown) {
  const a = await churchAccess(deps, caller, data, 'member');
  const url = await deps.db.runTransaction(async (tx) => {
    const { there, member, since } = await linksIn(tx, deps, a);
    const kept = there.find((d) => madeFor(d, member));
    if (kept) return urlOf(deps, unseal(kept.get('token') as string, deps.secretKey));
    // One of before they left and joined again.
    for (const d of there) tx.delete(d.ref);
    return makeLink(tx, deps, a, since);
  });
  return { url };
}

/** 重設連結: a new link for the caller; the old one opens nothing from now on. */
export async function calendarFeedReset(deps: LinkDeps, caller: Caller | null, data: unknown) {
  const a = await churchAccess(deps, caller, data, 'member');
  const url = await deps.db.runTransaction(async (tx) => {
    const { there, since } = await linksIn(tx, deps, a);
    for (const d of there) tx.delete(d.ref);
    return makeLink(tx, deps, a, since);
  });
  return { url };
}

/** Forgets links: [uid]'s in [cid], all of [uid]'s, or everyone's in [cid]. */
export async function forgetCalendarFeeds(deps: Pick<Deps, 'db'>, of: { uid?: string; cid?: string }) {
  const { uid, cid } = of;
  const all = deps.db.collection(FEEDS);
  if (uid === undefined && cid === undefined) return;
  const query =
    uid !== undefined && cid !== undefined ? feedsOf(deps, uid, cid) : uid !== undefined ? all.where('uid', '==', uid) : all.where('cid', '==', cid);
  const writer = deps.db.bulkWriter();
  for (const d of (await query.get()).docs) void writer.delete(d.ref);
  await writer.close();
}

export interface FeedRequest {
  method: string;
  path: string;
  ifNoneMatch?: string;
}

/**
 * `private`: no shared cache keeps it. firebase.json gives the path the
 * same one, a missing link's too, which says nothing: links never come back.
 */
export const FEED_CACHE = `private, max-age=${KEPT_MS / 1000}`;
const always = { 'Cache-Control': FEED_CACHE, 'X-Robots-Tag': 'noindex, nofollow', 'X-Content-Type-Options': 'nosniff' };
/** Every link that opens nothing, and whatever the reason: the same answer. */
const missing = () => ({ status: 404, headers: { ...always, 'Content-Type': 'text/plain; charset=utf-8' } as Record<string, string>, body: 'Not found\n' });

/** [googleWaitMs]: for tests; [GOOGLE_WAIT_MS] otherwise. */
export type FeedDeps = CalDeps & { googleWaitMs?: number };

/** The HTTP function: the calendar of the link [req] asks for. */
export async function calendarFeed(deps: FeedDeps, req: FeedRequest) {
  const token = TOKEN.exec(req.path)?.[1];
  if (!token || (req.method !== 'GET' && req.method !== 'HEAD')) return missing();
  const feed = await deps.db.collection(FEEDS).doc(hashOf(token)).get();
  if (!feed.exists) return missing();
  const { uid, cid } = feed.data() as { uid: string; cid: string };
  // Asked every time, whatever is kept: they left, or the church closed.
  const church = deps.db.doc(`churches/${cid}`);
  const [c, member] = await deps.db.getAll(church, church.collection('members').doc(uid));
  if (!isChurchOpen(c) || !member.exists || !madeFor(feed, member)) return missing();

  const body = await bodyOf(deps, feed, c, member);
  const etag = `"${hashOf(body).slice(0, 32)}"`;
  const headers: Record<string, string> = { ...always, 'Content-Type': 'text/calendar; charset=utf-8', ETag: etag };
  // A proxy on the way may have made it weak (W/).
  const known = (req.ifNoneMatch ?? '').split(',').map((t) => t.trim().replace(/^W\//, ''));
  if (known.includes(etag)) return { status: 304, headers, body: '' };
  return { status: 200, headers, body };
}

/**
 * An event's time as Google last said it, none if all day, and the day its
 * roster was on then; [changed]: when it was first seen other than before
 * (ms), 0 if never.
 */
interface KnownTime {
  dateKey: string;
  start?: string;
  end?: string;
  changed: number;
}

/** The calendar of [feed]: the one kept, or, once that is [KEPT_MS] old, made again. */
async function bodyOf(deps: FeedDeps, feed: DocumentSnapshot, church: DocumentSnapshot, member: DocumentSnapshot) {
  const now = deps.now();
  const kept = feed.get('body') as string | undefined;
  const builtAt = feed.get('builtAt') as Timestamp | undefined;
  if (kept !== undefined && builtAt && now.getTime() - builtAt.toMillis() < KEPT_MS) return kept;
  const { body, times } = await make(deps, church, member, (feed.get('times') as Record<string, KnownTime> | undefined) ?? {});
  await keep(feed.ref, { body, times, builtAt: Timestamp.fromDate(now) });
  return body;
}

/** Keeps what was made, unless the link was reset meanwhile: an update never brings it back. */
async function keep(ref: DocumentReference, made: { body: string; times: Record<string, KnownTime>; builtAt: Timestamp }) {
  try {
    await ref.update(made);
  } catch (e) {
    // Made again next time.
    console.warn('calendar feed not kept', loggable(e));
  }
}

async function make(deps: FeedDeps, church: DocumentSnapshot, member: DocumentSnapshot, known: Record<string, KnownTime>) {
  const cid = church.id;
  const uid = member.id;
  const timeZone = timeZoneOf(church);
  const today = dateKeyIn(timeZone, deps.now());
  const from = new Date(Date.parse(`${today}T00:00:00Z`) - PAST_DAYS * DAY_MS).toISOString().slice(0, 10);
  const all = deps.db.collection(`churches/${cid}/rosters`);
  // Begun before [from] and not yet over too, as the app's rosters() does.
  const [starting, ending, services, user] = await Promise.all([
    all.where('dateKey', '>=', from).get(),
    all.where('endDateKey', '>=', from).get(),
    serviceNames(deps, cid),
    deps.db.doc(`users/${uid}`).get(),
  ]);
  const byDay = (d: DocumentSnapshot) => `${d.get('dateKey') as string}/${d.id}`;
  const rosters = {
    docs: [...new Map([...starting.docs, ...ending.docs].map((d) => [d.id, d])).values()].sort((a, b) => byDay(a).localeCompare(byDay(b))),
  };
  // Only the 小組 they are in matter, and who else is in them does not.
  const groups = new Map(strings(member.get('smallGroups')).map((id) => [id, [uid]]));
  const mine = rosters.docs.flatMap((doc) => {
    const day = rosterDay(doc, groups);
    const roles = day?.holders.get(uid);
    if (!day || !roles || day.cancelled || doc.get('noService') === true) return [];
    if (!day.event && !services(day.serviceId!)) return [];
    return [{ doc, day, roles }];
  });
  const w = words(languageOf(user.get('appLocale')));
  const [names, times] = await Promise.all([
    groupNamesIn(deps, cid, mine.flatMap((m) => m.roles)),
    timesOf(deps, cid, today, mine.map((m) => m.day), known),
  ]);
  const movedFrom = new Map(rosters.docs.map((d) => [d.id, d.get('movedFrom') as unknown]));
  const body = icalendar({
    name: `${w.appName} · ${church.get('name') as string}`,
    timeZone,
    refresh: KEPT_MS / HOUR_MS,
    events: mine.map(({ doc, day, roles }) => ({
      uid: uidOf(cid, day, movedFrom),
      title: titleOf(w, day.name(services), roles, names),
      when: whenOf(day, day.event ? times[day.event.id] : undefined, timeZone),
      changed: new Date(Math.max(doc.updateTime.toMillis(), day.event ? (times[day.event.id]?.changed ?? 0) : 0)),
    })),
  });
  return { body, times };
}

const titleOf = (w: Words, name: string, roles: string[], names: GroupNames) => w.calendarEntry(name, shownDuties(w, roles, names));

/**
 * The same for the same meeting or event: an event's is its id, a
 * service's its first day, before it was moved (改到別天), however often.
 * Hashed, so it says nothing of the church.
 */
function uidOf(cid: string, day: RosterDay, movedFrom: ReadonlyMap<string, unknown>) {
  let of = `ev_${day.event?.id}`;
  if (!day.event) {
    const id = (dateKey: string) => `${dateKey}_${day.serviceId}`;
    const seen = new Set<string>();
    of = id(day.dateKey);
    for (let before = movedFrom.get(of); typeof before === 'string' && !seen.has(of); before = movedFrom.get(of)) {
      seen.add(of);
      of = id(before);
    }
  }
  return `${hashOf(`${cid}/${of}`).slice(0, 32)}@marthasit.com`;
}

/** All day on [day]'s days, or from and to the time its event has. */
function whenOf(day: RosterDay, time: KnownTime | undefined, timeZone: ChurchTimeZone): IcalEvent['when'] {
  const allDay = { allDay: true, first: day.dateKey, last: day.lastDay < day.dateKey ? day.dateKey : day.lastDay } as const;
  if (!time?.start || !time.end) return allDay;
  const start = instantOfTime(timeZone, time.start);
  const end = instantOfTime(timeZone, time.end);
  if (Number.isNaN(start)) return allDay;
  return { allDay: false, start, ...(end > start ? { end } : {}) };
}

/**
 * The times of [days]' events, by event id: Google's, or ours for one kept
 * with us (appEvents.ts). Those from [today] on are asked again, for no
 * longer than [GOOGLE_WAIT_MS] in all; a past one, or any not answered for,
 * keeps the time [known], as long as its day is still the same.
 */
async function timesOf(deps: FeedDeps, cid: string, today: string, days: RosterDay[], known: Record<string, KnownTime>) {
  const events = days.flatMap((d) => (d.event ? [{ id: d.event.id, dateKey: d.dateKey, lastDay: d.lastDay }] : []));
  const out: Record<string, KnownTime> = {};
  for (const { id, dateKey } of events) if (known[id]?.dateKey === dateKey) out[id] = known[id];
  const ask = events
    .filter((e) => e.lastDay >= today)
    .sort((a, b) => a.dateKey.localeCompare(b.dateKey))
    .slice(0, TIMES_ASKED);
  if (ask.length === 0) return out;
  // What was answered, until no longer waited for.
  const said = new Map<string, Pick<KnownTime, 'start' | 'end'>>();
  const saw = (id: string, e: CalendarEvent) => said.set(id, e.allDay || !e.start.includes('T') ? {} : { start: e.start, end: e.end });
  const asking = (async () => {
    let access: Awaited<ReturnType<typeof calendarAccess>>;
    try {
      access = await calendarAccess(deps, cid);
    } catch (error) {
      console.error(`calendar feed ${cid}: which calendar`, loggable(error));
      return;
    }
    const token = access?.token;
    const calendarId = access?.calendarId;
    const ours = await ourEvents(deps, cid, ask.map((e) => e.id), calendarId ?? null).catch((error: unknown) => {
      console.error(`calendar feed ${cid}: the church's own events`, loggable(error));
      return new Map<string, CalendarEvent>();
    });
    for (const [id, e] of ours) saw(id, e);
    if (!token || !calendarId) return;
    await Promise.all(
      ask.filter((e) => !ours.has(e.id)).map(async ({ id }) => {
        let e: CalendarEvent | null;
        try {
          e = await deps.google.get(token, calendarId, id);
        } catch (error) {
          console.warn(`calendar feed ${cid}: event time`, loggable(error));
          return;
        }
        // Gone from this calendar: the sync sees to its roster.
        if (!e || e.cancelled) return;
        saw(id, e);
      }),
    );
  })();
  let timer: NodeJS.Timeout | undefined;
  const waited = new Promise<void>((resolve) => (timer = setTimeout(resolve, deps.googleWaitMs ?? GOOGLE_WAIT_MS)));
  await Promise.race([asking, waited]);
  clearTimeout(timer);
  const now = deps.now().getTime();
  for (const { id, dateKey } of ask) {
    const time = said.get(id);
    if (!time) continue;
    const was = out[id];
    const same = was !== undefined && was.start === time.start && was.end === time.end;
    out[id] = { dateKey, ...time, changed: same ? was.changed : was ? now : 0 };
  }
  return out;
}
