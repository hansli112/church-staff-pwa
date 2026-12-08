import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { beforeEach, describe, test } from 'node:test';

import { calendarAuthUrl, calendarCallback, calendarSelect, calendarWrite, checkEventRosterGroup, type GoogleApi, type OAuthConfig } from '../src/calendar.js';
import { memoryGoogle } from '../src/memoryGoogle.js';
import { caller, clearFirestore, db, deps as plain, rejectsWith, seedChurch, setNow } from './support.js';

/**
 * An event of several groups (#87): who may write it, how it is kept in
 * Google and on its roster, and what an app from before it says. The
 * judging of who may is testdata/church_rules.json (eventWriting) and
 * testdata/event_writes.json; here the calendarWrite that uses it.
 */
const config: OAuthConfig = {
  clientId: 'client',
  clientSecret: 'secret',
  redirectUri: 'https://fn/calendarCallback',
  appUrl: 'https://app.example',
  tokenKey: randomBytes(32).toString('base64'),
};
const deps = { ...plain, secretKey: config.tokenKey };

async function connect(g: GoogleApi) {
  const d = { ...deps, google: g, config };
  const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
  const state = new URL(url).searchParams.get('state')!;
  await calendarCallback(d, { state, code: 'good' });
  await calendarSelect(d, caller('pastor'), { churchId: 'C1', calendarId: 'cal-1', calendarName: '教會行事曆' });
}

/** `staff` leads 敬拜團, `both` leads it and 多媒體, `editor` is 行政. */
async function withLeads() {
  await clearFirestore();
  setNow(new Date('2026-10-02T10:00:00+08:00'));
  await seedChurch('C1', { pastor: 'admin', editor: 'staff', staff: 'staff', both: 'staff' });
  await db.doc('churches/C1/members/editor').update({ groups: ['calendar-editors'] });
  await db.doc('churches/C1/members/staff').update({ leadMinistries: ['worship'] });
  await db.doc('churches/C1/members/both').update({ leadMinistries: ['worship', 'media'] });
  const { google, events } = memoryGoogle([{ id: 'e1', title: '同工會', start: '2026-10-10', end: '2026-10-11', allDay: true }]);
  await connect(google);
  return Object.assign({ ...deps, google, config }, { events });
}

type Setup = Awaited<ReturnType<typeof withLeads>>;
const at = { start: '2026-10-17T19:00:00+08:00', end: '2026-10-17T21:00:00+08:00', allDay: false };
const both = ['ministry:worship', 'ministry:media'];
const write = (d: Setup, who: string, event: Record<string, unknown>, extra: Record<string, unknown> = {}) =>
  calendarWrite(d, caller(who), { churchId: 'C1', op: 'upsert', event: { title: '聯合練習', ...at, ...event }, ...extra });
const googleEvent = (d: Setup, id: string) => d.google.get('t', 'cal-1', id);

describe('an event of several groups (#87)', () => {
  let d: Setup;
  beforeEach(async () => {
    d = await withLeads();
  });

  test('a 負責人 may give an event only groups they all lead; it keeps them in order, its first the one older apps read', async () => {
    await rejectsWith(write(d, 'staff', { groups: both }), 'permissionDenied');
    const { event } = await write(d, 'both', { groups: both });
    assert.deepEqual(event?.groups, both);
    assert.equal(event?.group, 'ministry:worship');
    assert.deepEqual((await googleEvent(d, event!.id!))?.groups, both);
    // The other way round, the first changes.
    const { event: swapped } = await write(d, 'both', { id: event!.id, groups: [...both].reverse() });
    assert.equal(swapped?.group, 'ministry:media');
  });

  test('a 負責人 of one of its groups neither changes nor deletes it, nor takes a group they do not lead off it', async () => {
    const { event } = await write(d, 'both', { groups: both });
    await rejectsWith(write(d, 'staff', { id: event!.id, title: '改', groups: both }), 'permissionDenied');
    await rejectsWith(write(d, 'staff', { id: event!.id, groups: ['ministry:worship'] }), 'permissionDenied');
    // Saying nothing of groups is judged by the ones it has.
    await rejectsWith(write(d, 'staff', { id: event!.id, title: '改' }), 'permissionDenied');
    await rejectsWith(calendarWrite(d, caller('staff'), { churchId: 'C1', op: 'delete', eventId: event!.id, event: at }), 'permissionDenied');
    // 行政 may do all of it; the church's is on its own.
    await write(d, 'editor', { id: event!.id, title: '改', groups: both });
    const { event: church } = await write(d, 'editor', { id: event!.id, groups: [] });
    assert.equal(church?.groups, undefined);
    assert.equal(church?.group, undefined);
    await rejectsWith(write(d, 'editor', { id: event!.id, groups: ['', 'ministry:worship'] }), 'unknown');
    // It is the church's now, which no 負責人 writes.
    await rejectsWith(calendarWrite(d, caller('both'), { churchId: 'C1', op: 'delete', eventId: event!.id, event: at }), 'permissionDenied');
  });

  test('an app that knows one group sends the first back: the event keeps the others, until it says another', async () => {
    const { event } = await write(d, 'both', { groups: both });
    const kept = await write(d, 'editor', { id: event!.id, title: '舊版存檔', group: 'ministry:worship' });
    assert.deepEqual(kept.event?.groups, both);
    assert.deepEqual((await googleEvent(d, event!.id!))?.groups, both);
    // A 負責人 of one of them saving that way changes what they may not.
    await rejectsWith(write(d, 'staff', { id: event!.id, group: 'ministry:worship' }), 'permissionDenied');
    const moved = await write(d, 'editor', { id: event!.id, group: 'service:sunday' });
    assert.deepEqual(moved.event?.groups, ['service:sunday']);
    const church = await write(d, 'editor', { id: event!.id, group: '' });
    assert.equal(church.event?.groups, undefined);
  });

  test('an event kept before #87, with only `group`, is one group', async () => {
    d.events.push({ id: 'old', title: '舊活動', start: '2026-10-20', end: '2026-10-21', allDay: true, group: 'ministry:worship' });
    // staff leads 敬拜團: the one group it has.
    await write(d, 'staff', { id: 'old', title: '舊活動（改）', groups: ['ministry:worship'], start: '2026-10-20', end: '2026-10-21', allDay: true });
    assert.equal((await googleEvent(d, 'old'))?.title, '舊活動（改）');
    await rejectsWith(write(d, 'staff', { id: 'old', groups: both, start: '2026-10-20', end: '2026-10-21', allDay: true }), 'permissionDenied');
  });

  test("its roster says every group, so each group's 負責人 arranges it; the church's again drops them", async () => {
    await db.doc('churches/C1/rosters/ev_e1').set({
      kind: 'event', eventId: 'e1', title: '同工會', dateKey: '2026-10-10', endDateKey: '2026-10-10', duties: [], events: [],
    });
    await write(d, 'editor', { id: 'e1', title: '同工會', groups: both, start: '2026-10-10', end: '2026-10-11', allDay: true });
    const roster = await db.doc('churches/C1/rosters/ev_e1').get();
    assert.deepEqual(roster.get('groups'), both);
    assert.equal(roster.get('group'), 'ministry:worship');
    await write(d, 'editor', { id: 'e1', title: '同工會', groups: [], start: '2026-10-10', end: '2026-10-11', allDay: true });
    const again = await db.doc('churches/C1/rosters/ev_e1').get();
    assert.equal(again.get('groups'), undefined);
    assert.equal(again.get('group'), undefined);
    // One group: as before #87, `group` alone.
    await write(d, 'editor', { id: 'e1', title: '同工會', groups: ['ministry:media'], start: '2026-10-10', end: '2026-10-11', allDay: true });
    const one = await db.doc('churches/C1/rosters/ev_e1').get();
    assert.equal(one.get('group'), 'ministry:media');
    assert.equal(one.get('groups'), undefined);
  });

  test("a roster a 負責人 made is kept when each group it says is the event's (an older app says the first), else removed", async () => {
    const { event } = await write(d, 'both', { groups: both });
    const make = async (extra: Record<string, unknown>) => {
      const ref = db.doc(`churches/C1/rosters/ev_${event!.id}`);
      await ref.set({ kind: 'event', eventId: event!.id, title: '活動', dateKey: '2026-10-17', endDateKey: '2026-10-17', duties: [], events: [], ...extra });
      return ref.get();
    };
    const exists = async () => (await db.doc(`churches/C1/rosters/ev_${event!.id}`).get()).exists;
    await checkEventRosterGroup(d, 'C1', await make({ group: 'ministry:worship', groups: both }), 'both');
    assert.ok(await exists(), 'all of them');
    await checkEventRosterGroup(d, 'C1', await make({ group: 'ministry:worship' }), 'both');
    assert.ok(await exists(), "an older app's, the first");
    await checkEventRosterGroup(d, 'C1', await make({ group: 'ministry:worship', groups: ['ministry:worship', 'service:sunday'] }), 'both');
    assert.equal(await exists(), false, 'a group the event does not have');
  });

  test('all the days of a series of several groups: only someone who leads every one writes them all', async () => {
    const day = (n: number, extra: Record<string, unknown> = {}) => ({
      id: `r_${n}`, title: '聯合練習', start: `2026-10-${String(n).padStart(2, '0')}`, end: `2026-10-${String(n + 1).padStart(2, '0')}`, allDay: true,
      recurringEventId: 'r', originalStart: `2026-10-${String(n).padStart(2, '0')}`, ...extra,
    });
    const grouped = { group: 'ministry:worship', groups: both };
    d.events.push(
      { id: 'r', title: '聯合練習', start: '2026-10-03', end: '2026-10-04', allDay: true, ...grouped },
      day(3, grouped),
      day(10, grouped),
    );
    // staff leads only 敬拜團: not the day, let alone the series.
    await rejectsWith(write(d, 'staff', { ...day(10), title: '改名', groups: both }, { scope: 'all' }), 'permissionDenied');
    await write(d, 'both', { ...day(10), title: '改名', groups: ['ministry:media'] }, { scope: 'all' });
    const first = await googleEvent(d, 'r_3');
    assert.equal(first?.title, '改名');
    assert.deepEqual(first?.groups, ['ministry:media']);
    assert.equal(first?.group, 'ministry:media');
  });
});
