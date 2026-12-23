import { FieldValue, Timestamp, type DocumentSnapshot, type QueryDocumentSnapshot } from 'firebase-admin/firestore';

import { churchAccess, isChurchOpen } from './access.js';
import { meetsOn, weekdayOf } from './attendance.js';
import { withOurs, withOursIfRead } from './appEvents.js';
import { calendarAccess, eventDetails, inZone, logGoogleFailure, type CalDeps, type CalendarEvent } from './calendar.js';
import { fail, type Caller } from './common.js';
import { isEvent } from './eventRosters.js';
import { loggable } from './redact.js';
import { duties as dutiesOf, keptServices } from './rosters.js';
import { dateKeyIn, instantOf, instantOfTime, nextDay, timeZoneOf, wallClock, type ChurchTimeZone } from './timeZones.js';
import { notify, settingsRef, weeklyOf } from './webhook.js';
import { uidsOf, weeklyDay, type WeeklyService } from './weeklyDay.js';

/**
 * 每週服事表 (`roster.weekly`): once a week, on the day and at the hour an
 * admin set (webhook.ts [Weekly]) on the church's clock, the church's
 * webhook gets the next 7 days' rosters of the services ticked, and the
 * calendar's events on those days.
 *
 * Every hour [sendWeeklyRosters] looks at the churches that have it on;
 * one due now is marked sent for the day (`weeklySentOn`, its date on the
 * church's clock) before it goes, so a run repeated, or the hour moved
 * later the same day, sends nothing twice.
 *
 * 立即發送 ([sendWeeklyNow]) sends the same now, from today, and leaves
 * `weeklySentOn` alone: that day's still goes at its hour.
 */

interface ServiceDoc extends WeeklyService {
  weekday?: number;
  weekdays?: number[];
  every?: number;
  startsOn?: string;
  monthWeeks?: number[];
}

/** Every hour: each church whose 每週服事表 is due now gets it. Returns how many went. */
export async function sendWeeklyRosters(deps: CalDeps) {
  const on = await deps.db.collectionGroup('settings').where('events.weekly', '==', true).get();
  let sent = 0;
  for (const settings of on.docs) {
    const church = settings.ref.parent.parent;
    if (settings.id !== 'webhook' || !church || church.parent.id !== 'churches') continue;
    try {
      if (await sendIfDue(deps, church.id, settings)) sent++;
    } catch (e) {
      console.error(`weekly roster for ${church.id} failed`, loggable(e));
    }
  }
  return sent;
}

async function sendIfDue(deps: CalDeps, cid: string, settings: QueryDocumentSnapshot) {
  const church = await deps.db.doc(`churches/${cid}`).get();
  if (!isChurchOpen(church)) return false;
  const timeZone = timeZoneOf(church);
  const now = deps.now();
  const today = dateKeyIn(timeZone, now);
  const { weekday, hour, skip } = weeklyOf(settings);
  if (weekdayOf(today) !== weekday || wallClock(timeZone, now.getTime()).getUTCHours() !== hour) return false;
  if (settings.get('weeklySentOn') === today) return false;
  const details = await weeklyDetails(deps, church, today, skip);
  const claimed = await deps.db.runTransaction(async (tx) => {
    const current = await tx.get(settings.ref);
    if (!current.exists || current.get('events.weekly') !== true || current.get('weeklySentOn') === today) return false;
    tx.update(settings.ref, { weeklySentOn: today });
    return true;
  });
  if (!claimed) return false;
  return (await notify(deps, church, 'roster.weekly', details)) !== null;
}

/** How long one 立即發送 may be on its way: past this, another may go even if it never came back. */
const SENDING_MS = 30_000;

/**
 * 立即發送 (admins): `roster.weekly` now, the 7 days from today on the
 * church's clock with the services set; returns how it went. Refused
 * ([unknown]) with 每週服事表 off or no URL, and ([conflict]) while one
 * is on its way (`weeklyNowAt`, cleared once it is back).
 */
export async function sendWeeklyNow(deps: CalDeps, caller: Caller | null, data: unknown) {
  const { church } = await churchAccess(deps, caller, data, 'admin');
  const ref = settingsRef(deps, church.id);
  const now = deps.now();
  const settings = await deps.db.runTransaction(async (tx) => {
    const current = await tx.get(ref);
    if (!current.get('url') || current.get('events.weekly') !== true) return 'off' as const;
    const since = current.get('weeklyNowAt') as Timestamp | undefined;
    if (since && now.getTime() - since.toMillis() < SENDING_MS) return 'sending' as const;
    tx.update(ref, { weeklyNowAt: Timestamp.fromDate(now) });
    return current;
  });
  if (settings === 'off') fail('failed-precondition', 'unknown');
  if (settings === 'sending') fail('aborted', 'conflict');
  try {
    const details = await weeklyDetails(deps, church, dateKeyIn(timeZoneOf(church), now), weeklyOf(settings).skip);
    const result = await notify(deps, church, 'roster.weekly', details);
    if (!result) fail('failed-precondition', 'unknown');
    return result;
  } finally {
    await ref.update({ weeklyNowAt: FieldValue.delete() }).catch(() => {});
  }
}

/** What `roster.weekly` says: [from] and the 6 days after it, the services but [skip]. */
export async function weeklyDetails(deps: CalDeps, church: DocumentSnapshot, from: string, skip: string[]) {
  const cid = church.id;
  const timeZone = timeZoneOf(church);
  const days = [from];
  while (days.length < 7) days.push(nextDay(days.at(-1)!));
  const to = days[6];

  const services = keptServices<ServiceDoc>(await deps.db.doc(`churches/${cid}/settings/services`).get()).filter(
    (s) => typeof s?.id === 'string' && !skip.includes(s.id),
  );
  const rosters = await deps.db.collection(`churches/${cid}/rosters`).where('dateKey', '>=', from).where('dateKey', '<=', to).get();
  const rosterOf = new Map(
    rosters.docs.filter((r) => !isEvent(r)).map((r) => [`${r.get('dateKey')}_${r.get('type')}`, r] as const),
  );

  // Each service on each day it meets, or has a roster for.
  const shown: { day: string; service: ServiceDoc; roster: DocumentSnapshot | undefined }[] = [];
  for (const day of days) {
    for (const service of services) {
      const roster = rosterOf.get(`${day}_${service.id}`);
      if (roster || meetsOn(service, day)) shown.push({ day, service, roster });
    }
  }

  // Who has an account: a name bound to one of the members.
  const ids = new Set<string>();
  for (const { roster } of shown) {
    for (const d of dutiesOf(roster?.get('duties'))) for (const id of Object.values(uidsOf(d))) ids.add(id);
  }
  const found = ids.size ? await deps.db.getAll(...[...ids].map((id) => deps.db.doc(`churches/${cid}/members/${id}`))) : [];
  const members = new Set(found.filter((m) => m.exists).map((m) => m.id));

  // The month's picture last shared of each service (分享成圖片).
  const snapshotIds = [...new Set(shown.map(({ day, service }) => `${service.id}_${day.slice(0, 7)}`))];
  const snapshotDocs = snapshotIds.length
    ? await deps.db.getAll(...snapshotIds.map((id) => deps.db.doc(`churches/${cid}/shareSnapshots/${id}`)))
    : [];
  const snapshots = new Map(snapshotDocs.filter((s) => s.exists).map((s) => [s.id, s] as const));

  return {
    from,
    to,
    services: shown.map(({ day, service, roster }) =>
      weeklyDay({ service, day, roster: roster?.data(), shared: snapshots.get(`${service.id}_${day.slice(0, 7)}`)?.data(), members }),
    ),
    calendar: await calendarOn(deps, cid, timeZone, from, to),
  };
}

/** The calendar's events and the church's own (appEvents.ts) on [from] to [to] in order, as calendar notices give them. */
async function calendarOn(deps: CalDeps, cid: string, timeZone: ChurchTimeZone, from: string, to: string) {
  try {
    const [start, end] = [new Date(instantOf(timeZone, from)), new Date(instantOf(timeZone, nextDay(to)))];
    const on = { timeZone, from: start, to: end };
    let calendarId: string | null = null;
    let google: CalendarEvent[] | null = null;
    const asked = deps.now();
    // It goes once a week, so what fails is asked for again; a grant refused is found out by then.
    for (let turn = 0; turn < 2 && !google; turn++) {
      const access = await calendarAccess(deps, cid);
      calendarId = access?.calendarId ?? null;
      if (!calendarId) break;
      if (!access?.token) continue;
      google = await deps.google.events(access.token, calendarId, start, end).catch((e: unknown) => {
        logGoogleFailure('warn', `weekly roster calendar for ${cid}`, e);
        return null;
      });
    }
    // One that cannot be read now has only ours to show, not our copies of its events.
    const events = google && calendarId
      ? (await withOursIfRead(deps, cid, google, calendarId, { ...on, asked })).events
      : await withOurs(deps, cid, [], calendarId, on);
    return events
      .filter((e) => !e.cancelled)
      .map((e) => inZone(e, timeZone))
      .sort((a, b) => instantOfTime(timeZone, a.start) - instantOfTime(timeZone, b.start))
      .map((e) => {
        const { actorUid: _uid, actorName: _name, ...shown } = eventDetails(e, { actorUid: '', actorName: null });
        return shown;
      });
  } catch (e) {
    console.warn(`weekly roster calendar for ${cid}`, loggable(e));
    return [];
  }
}
