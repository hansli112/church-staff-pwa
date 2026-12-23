import { randomBytes } from 'node:crypto';
import { mock } from 'node:test';

import {
  calendarAuthUrl,
  calendarCallback,
  calendarEvents,
  calendarSelect,
  calendarWrite,
  GoogleRefused,
  releaseCalendarIfConnector,
  type CalDeps,
  type CalendarEvent,
  type GoogleApi,
  type OAuthConfig,
} from '../src/calendar.js';
import { onCalendarPicked } from '../src/calendarMove.js';
import { memoryGoogle } from '../src/memoryGoogle.js';
import { caller, clearFirestore, db, deps as plain, seedChurch, setNow } from './support.js';

/** One church, C1, with a Google Calendar in memory, for the tests of its events going in (calendarMove) and staying when it goes (calendarKeep). */

export const config: OAuthConfig = {
  clientId: 'client',
  clientSecret: 'secret',
  redirectUri: 'https://fn/calendarCallback',
  appUrl: 'https://app.example',
  tokenKey: randomBytes(32).toString('base64'),
};

export const NOW = new Date('2026-10-02T10:00:00+08:00');
/** The clock [minutes] after [NOW]. */
export const at = (minutes: number) => setNow(new Date(NOW.getTime() + minutes * 60e3));

export function world(events: CalendarEvent[] = []) {
  // Ids as Google makes them, which another calendar takes too.
  const g = memoryGoogle(events, plain.now, (n) => `made${n}`);
  return { ...plain, secretKey: config.tokenKey, appUrl: config.appUrl, config, ...g };
}
export type World = ReturnType<typeof world>;

export const settings = db.doc('churches/C1/settings/calendar');
export const job = db.doc('calendarMoves/C1');
export const kept = (id: string) => db.doc(`churches/C1/calendarEvents/${id}`);
export const rosterAt = (id: string) => db.doc(`churches/C1/rosters/ev_${id}`);

export async function pick(d: World, calendarId = 'cal-1') {
  await calendarSelect(d, caller('pastor'), { churchId: 'C1', calendarId, calendarName: '教會行事曆' });
}
export async function consent(d: World) {
  const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
  await calendarCallback(d, { state: new URL(url).searchParams.get('state')!, code: 'good' });
}
/** What the trigger on the church's calendar settings does. */
export const triggered = async (d: World) => onCalendarPicked(d, 'C1', undefined, await settings.get());
export async function connect(d: World) {
  await consent(d);
  await pick(d);
  await triggered(d);
}

/** [uid] leaves C1, and what the trigger on that does with the calendar. */
export async function leaves(d: CalDeps, uid: string) {
  await db.doc(`churches/C1/members/${uid}`).delete();
  return releaseCalendarIfConnector(d, 'C1', uid);
}
/** They are in it again. */
export const isBack = (uid: string, role = 'admin') => db.doc(`churches/C1/members/${uid}`).set({ uid, name: uid, role, groups: [] });

export const read = async (d: World, month = '2026-10') =>
  (await calendarEvents(d, caller('staff'), { churchId: 'C1', month, appEvents: true })).events;
export const save = async (d: World, event: Partial<CalendarEvent>) =>
  (await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event, appEvents: true })).event!;
export const remove = (d: World, e: CalendarEvent) =>
  calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'delete', eventId: e.id, event: { start: e.start, end: e.end }, appEvents: true });
export const titles = (events: CalendarEvent[]) => events.map((e) => e.title);
export const inGoogle = (d: World) => d.events.filter((e) => !e.cancelled);

export async function rosterFor(e: CalendarEvent, extra: object = {}) {
  const dateKey = e.start.slice(0, 10);
  await rosterAt(e.id!).set({
    kind: 'event', eventId: e.id, title: e.title, dateKey, endDateKey: dateKey, events: [],
    duties: [{ role: '司琴', people: ['staff'], uids: { staff: 'staff' } }], ...extra,
  });
}

/** The error [GoogleApi] throws of [says]: `google 503: …` is an answer, anything else is none. */
export function googleSays(says: string) {
  const status = /^google (\d{3})/.exec(says)?.[1];
  return status ? new GoogleRefused(Number(status), says, /"reason":\s*"(\w+)"/.exec(says)?.[1]) : new Error(says);
}

/** What Google fails at once with, once or [times], before ([after]: only after) it has done it. */
export function failing(d: World, method: 'insert' | 'upsert' | 'remove', o: { times?: number; after?: boolean; id?: string; ids?: string[]; says?: string } = {}) {
  const real = d.google[method] as (...args: unknown[]) => Promise<unknown>;
  let left = o.times ?? 1;
  Object.assign(d.google, {
    [method]: async (...args: unknown[]) => {
      const id = (args[2] as { id?: string }).id ?? args[2];
      if (left > 0 && (!o.id || o.id === id) && (!o.ids || o.ids.includes(id as string))) {
        left--;
        if (o.after) await real(...args);
        throw googleSays(o.says ?? 'google 503: try later');
      }
      return real(...args);
    },
  });
}

/** Runs [then] the first time Google has been asked to [method], before the answer is back. */
export function during(d: World, method: 'events' | 'insert' | 'look' | 'upsert' | 'changes' | 'calendars', then: () => Promise<unknown>) {
  const real = d.google[method] as (...args: unknown[]) => Promise<unknown>;
  let done = false;
  Object.assign(d.google, {
    [method]: async (...args: unknown[]) => {
      const answer = await real(...args);
      if (!done) {
        done = true;
        await then();
      }
      return answer;
    },
  });
}

export const practice = { title: '練唱', start: '2026-10-17T19:00:00', end: '2026-10-17T21:00:00', allDay: false };
export const camp = { title: '退修會', start: '2026-10-30', end: '2026-11-02', allDay: true };
export const past = { title: '開學禮拜', start: '2026-09-06', end: '2026-09-07', allDay: true };

/** Calendar 'cal-2' beside the one [d] has, with [events] of its own: what is asked of either is answered by it. */
export function secondCalendar(d: World, events: CalendarEvent[] = []) {
  const second = memoryGoogle(events, plain.now);
  const first = { ...d.google } as unknown as Record<string, (...args: unknown[]) => unknown>;
  const other = second.google as unknown as Record<string, (...args: unknown[]) => unknown>;
  for (const method of ['events', 'upsert', 'get', 'remove', 'insert', 'look', 'changes', 'patchSeries', 'endSeries', 'splitSeries'] satisfies (keyof GoogleApi)[]) {
    Object.assign(d.google, { [method]: (...args: unknown[]) => (args[1] === 'cal-2' ? other : first)[method](...args) });
  }
  return second;
}

/** A church again with an admin, a 行政 and a 同工, at [NOW]. */
export async function freshChurch() {
  mock.restoreAll();
  for (const level of ['info', 'warn', 'error'] as const) mock.method(console, level, () => {});
  await clearFirestore();
  setNow(NOW);
  await seedChurch('C1', { pastor: 'admin', editor: 'staff', staff: 'staff' });
  await db.doc('churches/C1/members/editor').update({ groups: ['calendar-editors'] });
}
