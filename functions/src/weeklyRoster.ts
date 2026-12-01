import type { DocumentSnapshot, QueryDocumentSnapshot } from 'firebase-admin/firestore';

import { isChurchOpen } from './access.js';
import { onWeeks, weekdayOf } from './attendance.js';
import { calendarAccess, eventDetails, inZone, type CalDeps } from './calendar.js';
import { isEvent } from './eventRosters.js';
import { loggable } from './redact.js';
import { duties as dutiesOf, keptServices, names } from './rosters.js';
import { dateKeyIn, instantOf, instantOfTime, nextDay, timeZoneOf, wallClock, type ChurchTimeZone } from './timeZones.js';
import { notify, weeklyOf } from './webhook.js';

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
 */

interface ServiceDoc {
  id: string;
  name?: string;
  weekday?: number;
  weekdays?: number[];
  every?: number;
  startsOn?: string;
  monthWeeks?: number[];
  duties?: unknown;
}

/** One name on a duty: a uid when it is someone with an account, else null (no account, a 小組, a name typed). */
interface Person {
  name: string;
  uid: string | null;
}

/** A name in a shared picture (shareSnapshots), as the app writes it. */
interface SharedName {
  name: string;
  id?: string;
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
    services: shown.map(({ day, service, roster }) => {
      const noService = roster?.get('noService') === true;
      // Why, written with 沒有聚會; only while it has none.
      const reason = noService ? roster?.get('noServiceReason') : undefined;
      const noServiceReason = typeof reason === 'string' && reason.trim() ? reason.trim() : undefined;
      const onRoster = dutiesOf(roster?.get('duties'));
      const listed = Array.isArray(service.duties) ? service.duties.filter((d): d is string => typeof d === 'string') : [];
      // A duty on the roster no longer the service's, while someone is on it.
      const extra = onRoster.map((d) => d.role as string).filter((r, i, all) => !listed.includes(r) && all.indexOf(r) === i);
      const snapshot = noService ? undefined : snapshots.get(`${service.id}_${day.slice(0, 7)}`);
      return {
        date: day,
        serviceId: service.id,
        serviceName: service.name ?? '',
        noService,
        ...(noServiceReason ? { noServiceReason } : {}),
        events: tagsOf(roster?.get('events')),
        duties: [...listed, ...extra]
          .map((role) => {
            const duty = onRoster.find((d) => d.role === role);
            const people = duty ? names(duty.people) : [];
            if (!listed.includes(role) && people.length === 0) return null;
            const uids = duty ? uidsOf(duty) : {};
            const groups = duty ? groupsOf(duty) : {};
            return {
              duty: role,
              people: people.map((name): Person => ({ name, uid: !groups[name] && members.has(uids[name]) ? uids[name] : null })),
              ...(snapshot && changedSince(snapshot, day, role, people.map((name) => ({
                name,
                id: groups[name] ? `group:${groups[name]}` : uids[name],
              })))
                ? { changed: true }
                : {}),
            };
          })
          .filter((d) => d !== null),
      };
    }),
    calendar: await calendarOn(deps, cid, timeZone, from, to),
  };
}

/** Whether [service] meets on [day] by its days and weeks (聚會時間). */
function meetsOn(service: ServiceDoc, day: string) {
  const weekdays = Array.isArray(service.weekdays) && service.weekdays.length ? service.weekdays : [service.weekday];
  return weekdays.includes(weekdayOf(day)) && onWeeks(service, day);
}

const uidsOf = (d: { uids?: unknown }): Record<string, string> =>
  d.uids && typeof d.uids === 'object' && !Array.isArray(d.uids)
    ? Object.fromEntries(Object.entries(d.uids as Record<string, unknown>).filter((e): e is [string, string] => typeof e[1] === 'string' && e[1] !== ''))
    : {};

const groupsOf = (d: { groups?: unknown }): Record<string, string> =>
  d.groups && typeof d.groups === 'object' && !Array.isArray(d.groups)
    ? Object.fromEntries(Object.entries(d.groups as Record<string, unknown>).filter((e): e is [string, string] => typeof e[1] === 'string'))
    : {};

/** A roster's 特別活動, by name. */
const tagsOf = (v: unknown) =>
  (Array.isArray(v) ? v : []).map((e) => (e as { name?: unknown })?.name).filter((n): n is string => typeof n === 'string');

/**
 * Whether [role] on [day] is not as the picture [snapshot] showed it: someone
 * on it then is not now, as 分享成圖片 marks 換人 and 拿掉
 * (app/lib/domain/share_changes.dart). A cell filled in or someone added
 * beside is no change; a day or duty the picture did not have is not
 * compared.
 */
function changedSince(snapshot: DocumentSnapshot, day: string, role: string, now: SharedName[]) {
  const duties = snapshot.get('duties');
  if (!Array.isArray(duties) || !duties.includes(role)) return false;
  const days = snapshot.get('days');
  const shared = (Array.isArray(days) ? days : []).find((d) => d?.date === day);
  if (!shared) return false;
  const cell = (Array.isArray(shared.duties) ? shared.duties : []).find((d: { role?: unknown }) => d?.role === role);
  const then = (Array.isArray(cell?.people) ? cell.people : []).filter((p: SharedName) => typeof p?.name === 'string') as SharedName[];
  const who = (p: SharedName) => (typeof p.id === 'string' ? p.id : `name:${p.name}`);
  return then.some((p) => !now.some((q) => who(q) === who(p) || q.name === p.name));
}

/** The calendar's events on [from] to [to] in order, as calendar notices give them; none without a calendar. */
async function calendarOn(deps: CalDeps, cid: string, timeZone: ChurchTimeZone, from: string, to: string) {
  try {
    const access = await calendarAccess(deps, cid);
    if (!access?.calendarId) return [];
    const events = await deps.google.events(
      access.token,
      access.calendarId,
      new Date(instantOf(timeZone, from)),
      new Date(instantOf(timeZone, nextDay(to))),
    );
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
