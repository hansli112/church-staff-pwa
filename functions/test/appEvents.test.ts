import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { beforeEach, describe, test } from 'node:test';

import {
  calendarAuthUrl,
  calendarCallback,
  calendarEvents,
  calendarSelect,
  calendarWrite,
  checkEventRosterGroup,
  type CalendarEvent,
  type OAuthConfig,
} from '../src/calendar.js';
import { calendarFeed, calendarFeedUrl } from '../src/calendarFeed.js';
import { setChurchTimeZone } from '../src/church.js';
import { syncEventRosters } from '../src/eventSync.js';
import { memoryGoogle } from '../src/memoryGoogle.js';
import { webhookSave } from '../src/webhook.js';
import { caller, clearFirestore, db, deps as plain, fakeFetch, rejectsWith, seedChurch, setNow } from './support.js';

const HOOK = 'https://n8n.example/webhook/martha';

const config: OAuthConfig = {
  clientId: 'client',
  clientSecret: 'secret',
  redirectUri: 'https://fn/calendarCallback',
  appUrl: 'https://app.example',
  tokenKey: randomBytes(32).toString('base64'),
};

/** Google with 同工會 on the 10th; nobody connected yet. */
function world(events: CalendarEvent[] = [{ id: 'e1', title: '同工會', start: '2026-10-10', end: '2026-10-11', allDay: true }]) {
  const g = memoryGoogle(events);
  return { ...plain, secretKey: config.tokenKey, appUrl: config.appUrl, config, ...g };
}
type World = ReturnType<typeof world>;

async function consent(d: World) {
  const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
  await calendarCallback(d, { state: new URL(url).searchParams.get('state')!, code: 'good' });
}
async function connect(d: World) {
  await consent(d);
  await calendarSelect(d, caller('pastor'), { churchId: 'C1', calendarId: 'cal-1', calendarName: '教會行事曆' });
}

/** What an app that knows the church's own events sends; [from] another version sends no `appEvents`. */
const read = async (d: World, month = '2026-10', who = 'staff', from: object = { appEvents: true }) =>
  (await calendarEvents(d, caller(who), { churchId: 'C1', month, ...from })).events;
const save = async (d: World, event: Partial<CalendarEvent>, who = 'editor', extra: object = {}) =>
  (await calendarWrite(d, caller(who), { churchId: 'C1', op: 'upsert', event, appEvents: true, ...extra })).event!;
const remove = (d: World, e: CalendarEvent, who = 'editor') =>
  calendarWrite(d, caller(who), { churchId: 'C1', op: 'delete', eventId: e.id, event: { start: e.start, end: e.end }, appEvents: true });

/** Rejects as [reason], with [detail] when it says one. */
async function refused(p: Promise<unknown>, reason: string, detail: string | null = null) {
  const e = await rejectsWith(p, reason);
  assert.equal((e as { details: { detail: unknown } }).details.detail, detail);
}

/** [d] with the church's own events out of reach, and nothing else. */
function oursDown(d: World): World {
  const down = () => Promise.reject(new Error('Firestore is out of reach'));
  const own = (path: string) => path.includes('/calendarEvents');
  const partly = new Proxy(d.db, {
    get(real, key) {
      if (key === 'collection') {
        return (path: string) => (own(path) ? { doc: (id: string) => real.doc(`${path}/${id}`), where: () => ({ get: down }) } : real.collection(path));
      }
      if (key === 'getAll') return (...refs: { path: string }[]) => (refs.some((r) => own(r.path)) ? down() : real.getAll(...(refs as never[])));
      const v = Reflect.get(real, key, real) as unknown;
      return typeof v === 'function' ? v.bind(real) : v;
    },
  });
  return { ...d, db: partly };
}

const practice = { title: '練唱', start: '2026-10-17T19:00:00', end: '2026-10-17T21:00:00', allDay: false };
const camp = { title: '退修會', start: '2026-10-30', end: '2026-11-02', allDay: true };
const titles = (events: CalendarEvent[]) => events.map((e) => e.title);

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-10-02T10:00:00+08:00'));
  await seedChurch('C1', { pastor: 'admin', editor: 'staff', staff: 'staff', lead: 'staff' });
  await seedChurch('C2', { other: 'admin' });
  await db.doc('churches/C1/members/editor').update({ groups: ['calendar-editors'] });
  await db.doc('churches/C1/members/lead').update({ leadMinistries: ['worship'] });
});

describe('a church with no Google Calendar', () => {
  test('keeps its events itself: made, read by every member as one of Google’s, changed and deleted', async () => {
    const d = world();
    const made = await save(d, { ...practice, location: '副堂', description: '帶譜' });
    // Google's rule for an id given to it: base32hex, 5 to 1024 characters.
    assert.match(made.id!, /^[a-v0-9]{5,1024}$/);
    assert.deepEqual(made, {
      id: made.id, title: '練唱', start: '2026-10-17T19:00:00+08:00', end: '2026-10-17T21:00:00+08:00', allDay: false, location: '副堂', description: '帶譜',
    });
    assert.deepEqual(await read(d), [made]);

    // What an edit leaves out is kept, as Google keeps it.
    const moved = await save(d, { id: made.id, title: '練唱（改）', start: '2026-11-01T19:00:00', end: '2026-11-01T20:00:00', allDay: false });
    assert.equal(moved.id, made.id);
    assert.deepEqual(await read(d), []);
    assert.deepEqual(await read(d, '2026-11'), [
      { id: made.id, title: '練唱（改）', start: '2026-11-01T19:00:00+08:00', end: '2026-11-01T20:00:00+08:00', allDay: false, location: '副堂', description: '帶譜' },
    ]);

    await remove(d, moved);
    assert.deepEqual(await read(d, '2026-11'), []);
    await refused(save(d, { ...practice, id: made.id }), 'notFound');
    assert.deepEqual([d.calls.tokens, d.calls.events, d.events.length], [0, 0, 1], 'Google is never asked');
  });

  test('a month has every event that is on in it, in order, on the church’s clock', async () => {
    const d = world();
    await save(d, camp);
    await save(d, practice);
    await save(d, { title: '晨禱', start: '2026-10-17', end: '2026-10-18', allDay: true });
    // Past midnight in Taipei is still October in UTC.
    await save(d, { title: '守夜', start: '2026-11-01T00:00:00', end: '2026-11-01T01:00:00', allDay: false });
    assert.deepEqual(titles(await read(d)), ['晨禱', '練唱', '退修會']);
    assert.deepEqual(titles(await read(d, '2026-11')), ['退修會', '守夜']);
    assert.deepEqual(titles(await read(d, '2026-12')), []);
    // On Los Angeles' clock 守夜 is in October; an all-day event is the same days anywhere.
    await db.doc('churches/C1').update({ timeZone: 'America/Los_Angeles' });
    assert.deepEqual(titles(await read(d)), ['晨禱', '練唱', '退修會', '守夜']);
    assert.deepEqual(titles(await read(d, '2026-11')), ['退修會']);
  });

  test('no time Google would refuse is kept', async () => {
    const d = world();
    for (const at of [
      { start: '2026-02-30', end: '2026-03-01', allDay: true },
      { start: '2026-10-17', end: '2026-10-17', allDay: true },
      { start: '2026-10-17T19:00:00', end: '2026-10-18', allDay: true },
      { start: '2026-10-17T19:00:00', end: '2026-10-17T18:00:00', allDay: false },
      { start: '2026-10-17', end: '2026-10-18', allDay: false },
      { start: 'soon', end: 'later', allDay: false },
    ]) {
      await refused(save(d, { title: '練唱', ...at }), 'unknown');
    }
    assert.deepEqual(await read(d), []);
    // An older way to send one: with its offset.
    assert.equal((await save(d, { ...practice, start: '2026-10-17T11:00:00Z', end: '2026-10-17T21:00:00+08:00' })).start, '2026-10-17T19:00:00+08:00');
  });

  test('one not there is not deleted: its roster stays and nobody is told', async () => {
    const d = world();
    const e = await save(d, practice);
    await remove(d, e);
    // Google's, from a calendar connected before.
    const roster = db.doc('churches/C1/rosters/ev_e1');
    await roster.set({ kind: 'event', eventId: 'e1', title: '同工會', dateKey: '2026-10-10', endDateKey: '2026-10-10', events: [], duties: [] });
    const f = fakeFetch({ [HOOK]: { status: 200 } });
    const told = { ...d, fetch: f.fetch };
    await webhookSave(told, caller('pastor'), { churchId: 'C1', url: HOOK, events: { calendar: true } });
    const deletions = () => f.requests.filter((r) => r.headers['x-martha-event'] === 'calendar.deleted').length;
    for (const gone of [e, { ...e, id: 'e1' }, { ...e, id: 'abcdef' }]) await rejectsWith(remove(told, gone), 'notFound');
    assert.equal((await roster.get()).get('cancelledAt'), undefined);
    assert.equal(deletions(), 0);
    await remove(told, await save(told, practice));
    assert.equal(deletions(), 1, 'one that was there is told');
  });

  test('writing goes by the same powers as Google’s events, by whose the event is now', async () => {
    const d = world();
    await refused(save(d, practice, 'staff'), 'permissionDenied');
    const churchs = await save(d, camp, 'pastor');
    await refused(save(d, practice, 'lead'), 'permissionDenied');
    const theirs = await save(d, { ...practice, groups: ['ministry:worship'] }, 'lead');
    assert.deepEqual([theirs.group, theirs.groups], ['ministry:worship', ['ministry:worship']]);
    await refused(save(d, { ...camp, id: churchs.id, groups: ['ministry:worship'] }, 'lead'), 'permissionDenied');
    await refused(remove(d, churchs, 'lead'), 'permissionDenied');
    await refused(remove(d, theirs, 'staff'), 'permissionDenied');
    // An edit that says no group keeps it theirs; the church's again, it is not.
    assert.deepEqual((await save(d, { ...practice, id: theirs.id }, 'lead')).groups, ['ministry:worship']);
    await refused(save(d, { ...practice, id: theirs.id, groups: [] }, 'lead'), 'permissionDenied');
    const given = await save(d, { ...practice, id: theirs.id, groups: [] }, 'editor');
    assert.deepEqual([given.group, given.groups], [undefined, undefined]);
    await refused(remove(d, theirs, 'lead'), 'permissionDenied');
    assert.deepEqual(titles(await read(d)), ['練唱', '退修會']);
  });

  test('another church neither reads nor changes them', async () => {
    const d = world();
    const e = await save(d, practice);
    await refused(read(d, '2026-10', 'other'), 'permissionDenied');
    await refused(remove(d, e, 'other'), 'permissionDenied');
    assert.deepEqual((await calendarEvents(d, caller('other'), { churchId: 'C2', month: '2026-10', appEvents: true })).events, []);
    await refused(
      calendarWrite(d, caller('other'), { churchId: 'C2', op: 'upsert', event: { ...practice, id: e.id }, appEvents: true }),
      'notFound',
    );
    assert.deepEqual(await read(d), [e]);
  });

  test('to an app from before them it is still not connected, whatever it has', async () => {
    const d = world();
    await save(d, practice);
    await refused(read(d, '2026-10', 'staff', {}), 'unknown', 'notConnected');
    await refused(calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event: practice }), 'unknown', 'notConnected');
    assert.equal((await db.doc('churches/C1/settings/calendar').get()).exists, false);
    await consent(d);
    await refused(read(d, '2026-10', 'staff', {}), 'unknown', 'noCalendar');
    await refused(calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event: practice }), 'unknown', 'noCalendar');
    // Until one is picked, a newer app goes on with the church's own, Google in reach or not.
    d.goDown();
    await save(d, camp);
    assert.deepEqual(titles(await read(d)), ['練唱', '退修會']);
  });
});

describe('a church with a Google Calendar', () => {
  test('reads and writes in Google as before: of its events only those added in the App are kept here', async () => {
    const d = world();
    await connect(d);
    const old = {};
    assert.deepEqual(await read(d, '2026-10', 'staff', old), [{ id: 'e1', title: '同工會', start: '2026-10-10', end: '2026-10-11', allDay: true }]);
    const made = await save(d, practice);
    assert.equal(made.id, 'new-1', 'the id is Google’s');
    await save(d, { ...practice, id: made.id, title: '練唱（改）' });
    assert.deepEqual(titles(await read(d, '2026-10', 'staff', old)), ['同工會', '練唱（改）']);
    assert.deepEqual(await read(d, '2026-10'), await read(d, '2026-10', 'staff', old));
    const kept = async () => (await db.collection('churches/C1/calendarEvents').get()).docs.map((e) => [e.id, e.get('title')]);
    assert.deepEqual(await kept(), [['new-1', '練唱（改）']]);
    await remove(d, made);
    assert.deepEqual(titles(await read(d)), ['同工會']);
    assert.deepEqual(await kept(), [['new-1', undefined]]);
  });

  test('shows the events it had before along with Google’s, to older apps too, and changes each where it is', async () => {
    const d = world([
      { id: 'e2', title: '主日', start: '2026-10-17T18:00:00+08:00', end: '2026-10-17T19:00:00+08:00', allDay: false },
      { id: 'e1', title: '同工會', start: '2026-10-20', end: '2026-10-21', allDay: true },
    ]);
    const before = await save(d, practice);
    await connect(d);
    assert.deepEqual(titles(await read(d, '2026-10', 'staff', {})), ['主日', '練唱', '同工會']);
    const write = (data: object) => calendarWrite(d, caller('editor'), { churchId: 'C1', ...data });
    await write({ op: 'upsert', event: { ...practice, id: before.id, title: '練唱（改）' } });
    assert.deepEqual(titles(await read(d, '2026-10', 'staff', {})), ['主日', '練唱（改）', '同工會']);
    assert.equal(d.events.length, 2, 'not made in Google');
    await write({ op: 'delete', eventId: before.id, event: { start: before.start, end: before.end } });
    assert.deepEqual(titles(await read(d, '2026-10', 'staff', {})), ['主日', '同工會']);
    assert.deepEqual(d.calls.removed, []);
  });

  test('its own events out of reach: Google’s are still read, and that is not kept for the next', async () => {
    const d = world();
    await save(d, practice);
    await connect(d);
    assert.deepEqual(titles(await read(oursDown(d))), ['同工會']);
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱']);
  });

  test('an event in both, not yet said to be in this calendar, is shown once: as ours, which a change goes to', async () => {
    const d = world();
    const { id } = await save(d, practice);
    await connect(d);
    d.events.push({ id, title: '練唱（Google）', start: '2026-10-17T11:00:00Z', end: '2026-10-17T13:00:00Z', allDay: false });
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱']);
    await save(d, { ...practice, id, title: '練唱（改）' });
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱（改）']);
  });

  test('one said to be in this calendar is Google’s: moved or deleted there, it does not come back here', async () => {
    const d = world();
    const { id } = await save(d, practice);
    await connect(d);
    await db.doc(`churches/C1/calendarEvents/${id}`).update({ calendarId: 'cal-1' });
    assert.deepEqual(titles(await read(d)), ['同工會']);
    d.events.push({ id, title: '練唱', start: '2026-10-18T11:00:00Z', end: '2026-10-18T13:00:00Z', allDay: false });
    await save(d, { ...practice, id, title: '練唱（改）' });
    assert.equal(d.events.find((e) => e.id === id)?.title, '練唱（改）');
    // Another calendar than the one it is in: the church's own again, as last changed.
    await db.doc(`churches/C1/calendarEvents/${id}`).update({ calendarId: 'cal-0' });
    d.events.pop();
    setNow(new Date('2026-10-02T11:00:00+08:00'));
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱（改）']);
  });
});

describe('what goes by the church’s own events', () => {
  const rosterOf = async (id: string) => (await db.doc(`churches/C1/rosters/ev_${id}`).get()).data();
  /** The roster the app makes for [e], with [extra]. */
  async function rosterFor(e: CalendarEvent, extra: object = {}) {
    const at = db.doc(`churches/C1/rosters/ev_${e.id}`);
    const dateKey = e.start.slice(0, 10);
    await at.set({
      kind: 'event', eventId: e.id, title: e.title, dateKey, endDateKey: dateKey, events: [],
      duties: [{ role: '司琴', people: ['staff'], uids: { staff: 'staff' } }], ...extra,
    });
    return at.get();
  }

  test('its roster takes an edit, goes with a delete and comes back with its undoing', async () => {
    const d = world();
    const e = await save(d, practice);
    await rosterFor(e);
    await save(d, { ...practice, id: e.id, title: '練唱（改）', start: '2026-10-18T19:00:00', end: '2026-10-18T21:00:00' });
    const moved = (await rosterOf(e.id!))!;
    assert.deepEqual([moved.title, moved.dateKey, moved.endDateKey], ['練唱（改）', '2026-10-18', '2026-10-18']);
    await remove(d, e);
    assert.ok((await rosterOf(e.id!))!.cancelledAt);
    const again = await save(d, practice, 'editor', { restoreRosterOf: e.id });
    assert.notEqual(again.id, e.id);
    const back = (await rosterOf(again.id!))!;
    assert.deepEqual([back.eventId, back.dateKey, back.cancelledAt, back.duties[0].people], [again.id, '2026-10-17', undefined, ['staff']]);
    assert.equal(await rosterOf(e.id!), undefined);
  });

  test('a roster a 負責人 made saying their group, for an event of another, is removed', async () => {
    const d = world();
    const [theirs, churchs] = [await save(d, { ...practice, groups: ['ministry:worship'] }), await save(d, practice)];
    for (const e of [theirs, churchs]) await checkEventRosterGroup(d, 'C1', await rosterFor(e, { group: 'ministry:worship' }), 'lead');
    assert.ok(await rosterOf(theirs.id!));
    assert.equal(await rosterOf(churchs.id!), undefined);
  });

  test('a new time zone: its roster takes its days on the new clock', async () => {
    const d = world();
    // 10:00 on the 17th in Taipei is 19:00 on the 16th in Los Angeles.
    const e = await save(d, { ...practice, start: '2026-10-17T10:00:00', end: '2026-10-17T11:00:00' });
    await rosterFor(e);
    await setChurchTimeZone(d, caller('pastor'), { churchId: 'C1', timeZone: 'America/Los_Angeles' });
    const r = (await rosterOf(e.id!))!;
    assert.deepEqual([r.dateKey, r.endDateKey, r.via], ['2026-10-16', '2026-10-16', 'timeZone']);
  });

  test('with a calendar connected, its event not being in Google does not cancel its roster', async () => {
    const d = world();
    const e = await save(d, { ...practice, start: '2026-10-17T10:00:00', end: '2026-10-17T11:00:00' });
    await connect(d);
    // An older app says the calendar connected on every roster it makes.
    await rosterFor(e, { calendarId: 'cal-1' });
    setNow(new Date('2026-10-02T12:30:00+08:00'));
    assert.equal((await syncEventRosters(d)).cancelled, 0);
    assert.equal((await rosterOf(e.id!))!.cancelledAt, undefined);
    await setChurchTimeZone(d, caller('pastor'), { churchId: 'C1', timeZone: 'America/Los_Angeles' });
    assert.equal((await rosterOf(e.id!))!.via, 'timeZone');
  });

  test('服事加到手機日曆 has its time, connected or not', async () => {
    const d = world();
    const e = await save(d, practice);
    await rosterFor(e);
    const { url } = await calendarFeedUrl({ ...d }, caller('staff'), { churchId: 'C1' });
    const open = async () => (await calendarFeed(d, { method: 'GET', path: new URL(url).pathname })).body;
    assert.match(await open(), /DTSTART[^\r]*:20261017T(110000Z|190000)\r/);
    await connect(d);
    await save(d, { ...practice, id: e.id, start: '2026-10-17T20:00:00' });
    setNow(new Date('2026-10-02T12:00:00+08:00'));
    assert.match(await open(), /DTSTART[^\r]*:20261017T(120000Z|200000)\r/);
  });

  test('its time in the feed stays as last known while the church’s own are out of reach', async () => {
    const d = world();
    await rosterFor(await save(d, practice));
    const { url } = await calendarFeedUrl({ ...d }, caller('staff'), { churchId: 'C1' });
    const open = (from: World) => calendarFeed(from, { method: 'GET', path: new URL(url).pathname });
    await open(d);
    setNow(new Date('2026-10-02T12:00:00+08:00'));
    const { status, body } = await open(oursDown(d));
    assert.equal(status, 200);
    assert.match(body, /DTSTART[^\r]*:20261017T(110000Z|190000)\r/);
  });

  for (const connected of [false, true]) {
    describe(`the sync, ${connected ? 'a calendar connected' : 'none connected'}`, () => {
      const withOne = async () => {
        const d = world();
        const e = await save(d, practice);
        if (connected) await connect(d);
        setNow(new Date('2026-10-02T12:30:00+08:00'));
        return { d, e };
      };

      test('a roster saved from an old screen after its event was deleted is cancelled', async () => {
        const { d, e } = await withOne();
        await remove(d, e);
        await rosterFor(e);
        assert.equal((await syncEventRosters(d)).cancelled, 1);
        assert.ok((await rosterOf(e.id!))!.cancelledAt);
        assert.equal((await syncEventRosters(d)).cancelled, 0);
      });

      test('a roster that missed an edit takes it', async () => {
        const { d, e } = await withOne();
        await save(d, { ...practice, id: e.id, title: '練唱（改）', start: '2026-10-18T19:00:00', end: '2026-10-18T21:00:00' });
        await rosterFor(e);
        assert.equal((await syncEventRosters(d)).updated, 1);
        const r = (await rosterOf(e.id!))!;
        assert.deepEqual([r.title, r.dateKey, r.calendarId], ['練唱（改）', '2026-10-18', undefined]);
        assert.equal((await syncEventRosters(d)).updated, 0);
      });

      test('a roster of an event Google had, on a calendar no longer connected, stays', async () => {
        const { d } = await withOne();
        // Google's own ids and one like ours, which we never had.
        const ids = ['gone1', '0123456789abcdef0123456789abcdef', 'abc123_20261017T110000Z'];
        for (const id of ids) await rosterFor({ ...practice, id }, { calendarId: 'cal-0' });
        assert.equal((await syncEventRosters(d)).cancelled, 0);
        for (const id of ids) assert.equal((await rosterOf(id))!.cancelledAt, undefined);
      });

      test('nothing is cancelled while the church’s own are out of reach', async () => {
        const { d, e } = await withOne();
        await rosterFor(e, { calendarId: 'cal-1' });
        assert.equal((await syncEventRosters(oursDown(d))).cancelled, 0);
        assert.equal((await rosterOf(e.id!))!.cancelledAt, undefined);
      });
    });
  }
});
