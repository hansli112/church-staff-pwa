import type { DocumentSnapshot, Firestore } from 'firebase-admin/firestore';

import type { CalendarEvent } from './calendar.js';
import { eventRosterDays } from './eventRosters.js';
import { notifyMembers, type PushDeps } from './push.js';
import { dutiesByUid, groupMembersOn } from './rosters.js';
import { timeZoneOf } from './timeZones.js';

/**
 * 活動推播 (2026-12-04): a new event of a ministry (`ministry:<id>`) tells
 * that ministry's people, and cancelling one also tells the people with
 * an account on its roster; each hears it once, and never the one who made
 * the change. No other events yet, and no push for a move or the day before.
 * One setting, 活動 (kind `event`); a night's pushes wait for 7:00 (push.ts).
 */

/** The ministry an event of [group] belongs to, if it is a ministry's. */
export const ministryOf = (group: string | undefined) => (group?.startsWith('ministry:') ? group.slice('ministry:'.length) : null);

/**
 * Who is in ministry [ministryId] of church [cid]: its 同工 and its 負責人
 * (uids; those without an account are not told). This is the one place that
 * reads the ministry's 同工 (#22): `members/{uid}.ministries` (ministry IDs,
 * as `smallGroups` is for a 小組) and `leadMinistries`. Change it when the
 * field is somewhere else.
 */
export async function ministryPeople(db: Firestore, cid: string, ministryId: string): Promise<string[]> {
  const members = db.collection(`churches/${cid}/members`);
  const found = await Promise.all([
    members.where('ministries', 'array-contains', ministryId).get(),
    members.where('leadMinistries', 'array-contains', ministryId).get(),
  ]);
  return [...new Set(found.flatMap((q) => q.docs.map((d) => d.id)))];
}

const dayOf = (church: DocumentSnapshot, event: Partial<CalendarEvent>) =>
  eventRosterDays({ start: event.start ?? '', end: event.end, allDay: event.allDay }, timeZoneOf(church)).dateKey;

/** [event] was just made by [by] in the app: its ministry's people, but [by], are told. Returns devices reached. */
export async function tellEventAdded(deps: PushDeps, church: DocumentSnapshot, event: Partial<CalendarEvent>, by: string) {
  const ministry = ministryOf(event.group);
  if (!ministry || !event.title) return 0;
  const people = (await ministryPeople(deps.db, church.id, ministry)).filter((u) => u !== by);
  const day = dayOf(church, event);
  return notifyMembers(deps, church.id, people, 'event', (w) => ({
    title: church.get('name') as string,
    body: w.eventAdded(event.title!, w.shortDate(day)),
    link: '/calendar',
  }));
}

/**
 * [event] was just deleted by [by] in the app: its ministry's people and
 * those with an account on its roster ([roster], read before it was
 * cancelled; their 小組 count too), but [by], are told. Returns devices reached.
 */
export async function tellEventCancelled(
  deps: PushDeps,
  church: DocumentSnapshot,
  event: Partial<CalendarEvent>,
  roster: DocumentSnapshot | null,
  by: string,
) {
  const ministry = ministryOf(event.group);
  if (!ministry || !event.title) return 0;
  const duties = roster?.exists ? roster.get('duties') : undefined;
  const served = [...dutiesByUid(duties, await groupMembersOn(deps, church.id, duties)).keys()];
  const people = [...(await ministryPeople(deps.db, church.id, ministry)), ...served].filter((u) => u !== by);
  const day = roster?.exists && roster.get('dateKey') ? (roster.get('dateKey') as string) : dayOf(church, event);
  return notifyMembers(deps, church.id, people, 'event', (w) => ({
    title: church.get('name') as string,
    body: w.eventCancelled(event.title!, w.shortDate(day)),
    link: '/calendar',
  }));
}
