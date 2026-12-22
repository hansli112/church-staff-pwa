import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { calendarAuthUrl, calendarCallback, calendarDisconnect, calendarEvents, calendarWrite, checkEventRosterGroup, GoogleTokenRefused, type CalendarEvent } from '../src/calendar.js';
import { calendarFeed, calendarFeedUrl } from '../src/calendarFeed.js';
import { onCalendarPicked, runDueMoves } from '../src/calendarMove.js';
import { setChurchTimeZone } from '../src/church.js';
import { syncEventRosters } from '../src/eventSync.js';
import { weeklyDetails } from '../src/weeklyRoster.js';
import {
  at, connect, consent, during, failing, freshChurch, googleSays, inGoogle, job, kept, pick, practice, read, remove, rosterAt, rosterFor, save, secondCalendar, settings, titles, triggered,
  world, type World,
} from './calendarWorld.js';
import { webhookSave } from '../src/webhook.js';
import { caller, db, fakeFetch, fakePush, rejectsWith } from './support.js';

/** The grant is refused while a calendar stays picked (#228): the church goes on with what we have of it, until it is connected again. */

beforeEach(freshChurch);

/** Made in Google Calendar itself, on the 12th; nobody serves at it. */
const dentist: CalendarEvent = { id: 'dentist1', title: '看牙醫', start: '2026-10-12T02:00:00Z', end: '2026-10-12T03:00:00Z', allDay: false };
/** Made there too, on the 10th, with a roster. */
const meeting: CalendarEvent = { id: 'meeting1', title: '同工會', start: '2026-10-10T11:00:00Z', end: '2026-10-10T12:00:00Z', allDay: false };
const prayer = { title: '禱告會', start: '2026-10-20T19:00:00', end: '2026-10-20T20:00:00', allDay: false };

/** A connected church with 練唱 added in the App, 同工會 with a roster and 看牙醫, whose grant is refused from now on. */
async function revoked() {
  const push = fakePush();
  const d = { ...world([{ ...meeting }, { ...dentist }]), messaging: push.messaging };
  await db.doc('users/pastor').set({ name: 'pastor', fcm: { phone: 'tok-pastor' } });
  await connect(d);
  const added = await save(d, practice);
  await rosterFor(meeting);
  at(150);
  await syncEventRosters(d);
  d.revokeAll('Token has been expired or revoked.');
  at(200);
  return { d, added, push };
}
/** They consent again and pick calendar [id]. */
async function reconnect(d: World, id = 'cal-1') {
  d.comeBack();
  await consent(d);
  await pick(d, id);
  await triggered(d);
}
/** Whoever consents has no calendar they can write to but [others]. */
const cannotWrite = (d: World, others: { id: string; name: string; primary: boolean }[] = []) => void (d.google.calendars = async () => others);
const detailOf = async (p: Promise<unknown>) => ((await rejectsWith(p, 'unknown')) as { details: { detail?: string } }).details.detail;
const hourly = async (d: World, minutes: number) => {
  at(minutes);
  await runDueMoves(d);
};

describe('the grant is refused', () => {
  test('its events that are kept here are shown, from the read that finds it out on; the admins are told once', async () => {
    const { d, push } = await revoked();
    assert.deepEqual((await read(d)).map((e) => [e.title, e.start]), [['同工會', '2026-10-10T19:00:00+08:00'], ['練唱', '2026-10-17T19:00:00+08:00']]);
    assert.deepEqual([(await settings.get()).get('needsReconnect'), (await settings.get()).get('calendarId')], [true, 'cal-1']);
    const asked = d.calls.tokens;
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱']);
    assert.equal(d.calls.tokens, asked, 'Google is not asked again');
    assert.deepEqual(push.sent.map((s) => s.title), ['Google 日曆連結已中斷']);
  });

  test('an app that knows of no events of ours is told to connect again, as always', async () => {
    const { d, added } = await revoked();
    const old = { churchId: 'C1', month: '2026-10' };
    for (let i = 0; i < 2; i++) assert.equal(await detailOf(calendarEvents(d, caller('staff'), old)), 'reconnect');
    assert.equal(await detailOf(calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event: prayer })), 'reconnect');
    assert.equal(await detailOf(calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'delete', eventId: added.id })), 'reconnect');
    assert.equal((await kept(added.id!).get()).get('title'), '練唱');
  });

  test('added, changed and deleted here meanwhile, each roster going along; connected again, Google has it all once', async () => {
    const { d, added } = await revoked();
    // The first of them is what finds it out.
    const made = await save(d, prayer);
    await rosterFor(made, { calendarId: 'cal-1' });
    await save(d, { id: 'meeting1', title: '同工會（改）', start: '2026-10-11T19:00:00', end: '2026-10-11T20:00:00', allDay: false });
    const { event: _e, ...roster } = (await rosterAt('meeting1').get()).data()!;
    assert.deepEqual([roster.title, roster.dateKey, roster.cancelledAt], ['同工會（改）', '2026-10-11', undefined]);
    await remove(d, added);
    assert.deepEqual(titles(await read(d)), ['同工會（改）', '禱告會']);
    assert.deepEqual(titles(inGoogle(d)), ['同工會', '看牙醫', '練唱'], 'Google has none of it yet');

    at(300);
    await reconnect(d);
    assert.deepEqual(inGoogle(d).map((e) => [e.id, e.title]).sort(), [['dentist1', '看牙醫'], ['meeting1', '同工會（改）'], [made.id, '禱告會']].sort());
    assert.deepEqual(titles(await read(d)), ['同工會（改）', '看牙醫', '禱告會']);
    assert.equal((await settings.get()).get('needsReconnect'), false);
    for (const id of ['meeting1', made.id!]) assert.deepEqual((await rosterAt(id).get()).get('duties')[0].people, ['staff']);
    await hourly(d, 400);
    await syncEventRosters(d);
    assert.equal(inGoogle(d).length, 3);
    assert.equal((await rosterAt(made.id!).get()).get('cancelledAt'), undefined);
  });

  test('changed in Google meanwhile too: as after a disconnection, the later wins and what only one side touched is its', async () => {
    const { d, added } = await revoked();
    await save(d, { ...practice, id: added.id, title: '練唱（App）' });
    at(210);
    d.edit(added.id!, { location: '副堂' });
    d.edit('meeting1', { title: '同工會（Google）' });
    await remove(d, meeting);
    at(300);
    await reconnect(d);
    const there = inGoogle(d).map((e) => [e.title, e.location]);
    assert.deepEqual(there.sort(), [['看牙醫', undefined], ['同工會（Google）', undefined], ['練唱（App）', '副堂']].sort());
  });

  test('another calendar picked when connecting again: what was kept and what was added go there', async () => {
    const { d } = await revoked();
    const second = secondCalendar(d);
    await save(d, prayer);
    at(300);
    await reconnect(d, 'cal-2');
    assert.deepEqual(titles(second.events).sort(), ['同工會', '禱告會', '練唱'].sort());
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱', '禱告會']);
  });

  test('connected again but none picked yet: still what we have', async () => {
    const { d } = await revoked();
    await save(d, prayer);
    d.comeBack();
    cannotWrite(d);
    await consent(d);
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱', '禱告會']);
    await save(d, { ...prayer, title: '小組長會' });
    await pick(d);
    await triggered(d);
    assert.equal(inGoogle(d).length, 5);
  });

  test('one that is only in Google is neither changed nor deleted, and its roster stays', async () => {
    const { d } = await revoked();
    await rejectsWith(save(d, { ...practice, id: 'dentist1' }), 'notFound');
    await rejectsWith(remove(d, dentist), 'notFound');
    await rosterFor(dentist, { calendarId: 'cal-1' });
    at(510);
    await syncEventRosters(d);
    assert.equal((await rosterAt('dentist1').get()).get('cancelledAt'), undefined);
    assert.equal(inGoogle(d).length, 3);
  });

  test('a month read with Google’s just before is not shown on', async () => {
    const { d } = await revoked();
    d.comeBack();
    assert.deepEqual(titles(await read(d)), ['同工會', '看牙醫', '練唱']);
    d.revokeAll();
    await save(d, { ...prayer, start: '2026-12-01T19:00:00', end: '2026-12-01T20:00:00' });
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱']);
  });
});

/** What runs by itself. */
describe('consenting again after the grant was refused', () => {
  const picked = async () =>
    [(await settings.get()).get('calendarId'), (await settings.get()).get('calendarName'), (await db.doc('calendarTokens/C1').get()).get('calendarId')];

  test('the calendar there was, which they can write to, is picked again, and gets what was done meanwhile', async () => {
    const { d, added } = await revoked();
    const made = await save(d, prayer);
    await remove(d, added);
    const before = await settings.get();
    d.comeBack();
    at(300);
    await consent(d);
    assert.deepEqual(await picked(), ['cal-1', '教會行事曆', 'cal-1']);
    assert.deepEqual([(await settings.get()).get('connected'), (await settings.get()).get('needsReconnect')], [true, false]);
    // Its trigger has not run.
    assert.deepEqual(titles(await read(d)), ['同工會', '看牙醫', '禱告會']);
    await onCalendarPicked(d, 'C1', before, await settings.get());
    assert.deepEqual(inGoogle(d).map((e) => e.id).sort(), ['dentist1', 'meeting1', made.id].sort());
    assert.deepEqual((await rosterAt('meeting1').get()).get('duties')[0].people, ['staff']);
  });

  test('one they cannot write to, or Google does not say: theirs to pick', async () => {
    for (const calendars of [async () => [{ id: 'cal-9', name: '自己的', primary: true }], async () => Promise.reject(googleSays('google 503: try later'))]) {
      await freshChurch();
      const { d } = await revoked();
      await save(d, prayer);
      d.comeBack();
      d.google.calendars = calendars;
      await consent(d);
      assert.deepEqual([await picked(), (await settings.get()).get('connected')], [[null, null, null], true]);
      assert.deepEqual(titles(await read(d)), ['同工會', '練唱', '禱告會']);
      assert.equal(inGoogle(d).length, 3);
    }
  });

  describe('two admins at once', () => {
    const both = async () => {
      const { d } = await revoked();
      await db.doc('churches/C1/members/staff').update({ role: 'admin' });
      // Which finds out that it is refused.
      await read(d);
      d.comeBack();
      const begin = async (uid: string) => {
        const { url } = await calendarAuthUrl(d, caller(uid), { churchId: 'C1' });
        return () => calendarCallback(d, { state: new URL(url).searchParams.get('state')!, code: 'good' });
      };
      return { d, first: await begin('pastor'), second: await begin('staff') };
    };

    test('one after the other: it stays picked', async () => {
      const { first, second } = await both();
      await first();
      await second();
      assert.deepEqual([await picked(), (await db.doc('calendarTokens/C1').get()).get('connectedBy')], [['cal-1', '教會行事曆', 'cal-1'], 'staff']);
    });

    test('one done while the other is being: it stays picked', async () => {
      const { d, first, second } = await both();
      during(d, 'calendars', first);
      await second();
      assert.deepEqual(await picked(), ['cal-1', '教會行事曆', 'cal-1']);
    });

    test('the second cannot write to it: theirs to pick', async () => {
      const { d, first, second } = await both();
      await first();
      d.google.calendars = async () => [{ id: 'cal-9', name: '自己的', primary: true }];
      await second();
      assert.deepEqual(await picked(), [null, null, null]);
    });
  });

  test('disconnected first, or the grant good: theirs to pick, as ever', async () => {
    const { d } = await revoked();
    await save(d, prayer);
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    d.comeBack();
    await consent(d);
    assert.deepEqual(await picked(), [null, null, null]);
    await pick(d);
    await consent(d);
    assert.deepEqual(await picked(), [null, null, null]);
  });
});

describe('the grant is refused: what goes on by itself', () => {
  test('服事加到手機日曆 takes the time from what we have', async () => {
    const { d, added } = await revoked();
    await rosterFor(added);
    await save(d, { ...practice, id: added.id, start: '2026-10-18T14:00:00', end: '2026-10-18T15:00:00' });
    const { url } = await calendarFeedUrl(d, caller('staff'), { churchId: 'C1' });
    const { body } = await calendarFeed(d, { method: 'GET', path: new URL(url).pathname });
    assert.match(body, /DTSTART[^\r]*:20261018T(060000Z|140000)\r/);
    assert.match(body, /DTSTART[^\r]*:20261010T(110000Z|190000)\r/);
  });

  test('the church’s webhook hears of each change', async () => {
    const { d, added } = await revoked();
    const url = 'https://n8n.example/webhook/martha';
    const f = fakeFetch({ [url]: { status: 200 } });
    const told = { ...d, fetch: f.fetch };
    await webhookSave(told, caller('pastor'), { churchId: 'C1', url, events: { calendar: true } });
    await save(told, prayer);
    await save(told, { ...practice, id: added.id, title: '練唱（改）' });
    await remove(told, meeting);
    assert.deepEqual(f.requests.map((r) => r.headers['x-martha-event']).filter((e) => e?.startsWith('calendar.')), ['calendar.created', 'calendar.updated', 'calendar.deleted']);
  });

  test('每週服事表 has what we have', async () => {
    const { d } = await revoked();
    const { calendar } = await weeklyDetails(d, await db.doc('churches/C1').get(), '2026-10-10', []);
    assert.deepEqual((calendar as { title: string }[]).map((e) => e.title), ['同工會']);
  });

  test('a roster saved from an old screen after its event was deleted is cancelled, and a new time zone moves one', async () => {
    const { d, added } = await revoked();
    await remove(d, added);
    await rosterFor(added);
    at(510);
    await syncEventRosters(d);
    assert.ok((await rosterAt(added.id!).get()).get('cancelledAt'));
    const late = await save(d, { ...prayer, start: '2026-10-20T08:00:00', end: '2026-10-20T09:00:00' });
    await rosterFor(late);
    await setChurchTimeZone(d, caller('pastor'), { churchId: 'C1', timeZone: 'America/Los_Angeles' });
    assert.equal((await rosterAt(late.id!).get()).get('dateKey'), '2026-10-19');
  });
});

/** What a roster was told of its event before the grant went. */
describe('the grant is refused after a roster took what was changed in Google', () => {
  test('what we have is the same, though the hourly look was put off: the roster stays as it is', async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting, { calendarId: 'cal-1' });
    at(150);
    await syncEventRosters(d);
    d.edit('meeting1', { title: '同工會（Google）', start: '2026-10-11T11:00:00Z', end: '2026-10-11T12:00:00Z' });
    at(510);
    await syncEventRosters(d);
    d.revokeAll();
    assert.deepEqual((await read(d)).map((e) => [e.title, e.start]), [['同工會（Google）', '2026-10-11T19:00:00+08:00']]);
    const before = (await rosterAt('meeting1').get()).data()!;
    assert.equal(before.dateKey, '2026-10-11');
    at(150 + 24 * 60);
    await syncEventRosters(d);
    assert.deepEqual((await rosterAt('meeting1').get()).data(), before);
  });
});

/** Google goes on taking no token it gave before the grant was revoked, which we still hold. */
describe('the grant is refused while a token from before is held', () => {
  const held = async () => {
    const all = await revoked();
    const { d } = all;
    d.comeBack();
    const { accessToken, ...rest } = { ...d.google };
    let first = true;
    const tried: string[] = [];
    for (const [k, real] of Object.entries(rest)) {
      if (k === 'exchangeCode' || k === 'revoke') continue;
      Object.assign(d.google, { [k]: async (...args: unknown[]) => {
        if (first) return (real as (...a: unknown[]) => unknown)(...args);
        tried.push(k);
        throw new GoogleTokenRefused('google 401: {"error":{"code":401}}');
      } });
    }
    const cut = () => {
      first = false;
      let left = 1;
      d.google.accessToken = async (...args) => {
        if (left-- > 0) return 'held';
        d.revokeAll();
        return accessToken(...args);
      };
    };
    return { ...all, cut, tried };
  };

  test('a read has what we have at once', async () => {
    const { d, cut } = await held();
    cut();
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱']);
  });

  test('a new event is made once, here; one changed is changed here', async () => {
    const { d, cut, added, tried } = await held();
    cut();
    await save(d, prayer);
    await save(d, { ...practice, id: added.id, title: '練唱（改）' });
    assert.deepEqual(tried, ['upsert']);
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱（改）', '禱告會']);
  });

  test('an older app is told to connect again', async () => {
    const { d, cut } = await held();
    cut();
    assert.equal(await detailOf(calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event: prayer })), 'reconnect');
  });

  test('每週服事表, sent once a week, has what we have', async () => {
    const { d, cut } = await held();
    cut();
    const { calendar } = await weeklyDetails(d, await db.doc('churches/C1').get(), '2026-10-10', []);
    assert.deepEqual((calendar as { title: string }[]).map((e) => e.title), ['同工會']);
  });
});

describe('Google is out of reach or slow, the grant good', () => {
  test('nobody is told and nothing is marked; what is to go there does once it is back', async () => {
    const push = fakePush();
    const d = { ...world(), messaging: push.messaging };
    await save(d, practice);
    await consent(d);
    await pick(d);
    d.goDown();
    await triggered(d);
    for (const minutes of [60, 120, 180, 240]) await hourly(d, minutes);
    assert.deepEqual([(await settings.get()).get('needsReconnect'), push.sent.length, inGoogle(d).length], [false, 0, 0]);
    assert.equal((await job.get()).get('pending'), true);
    d.comeBack();
    await hourly(d, 60 * 9);
    assert.deepEqual(titles(inGoogle(d)), ['練唱']);
    assert.equal(push.sent.length, 0);
  });

  test('an event is not taken for ours: a change is refused, and none is made here', async () => {
    const d = world();
    await connect(d);
    const e = await save(d, practice);
    d.goDown();
    await assert.rejects(save(d, { ...practice, id: e.id, title: '練唱（改）' }), /unreachable/);
    await assert.rejects(save(d, prayer), /unreachable/);
    await assert.rejects(read(d), /unreachable/);
    d.comeBack();
    assert.deepEqual(titles(await read(d)), ['練唱']);
  });
});

/** The 17th of a weekly series, by the id Google gives it, with a roster; kept here since a sync. */
const sunday: CalendarEvent = {
  id: 'ser_20261017T110000Z', title: '晨禱', start: '2026-10-17T11:00:00Z', end: '2026-10-17T12:00:00Z', allDay: false,
  recurringEventId: 'ser', originalStart: '2026-10-17T11:00:00Z',
};
/** The same day after "this and following" was changed in Google. */
const sundayNow: CalendarEvent = {
  ...sunday, id: 'ser_R20261017T110000_20261017T120000Z', start: '2026-10-17T12:00:00Z', end: '2026-10-17T13:00:00Z',
  recurringEventId: 'ser_R20261017T110000', originalStart: '2026-10-17T12:00:00Z',
};
async function withSeries() {
  const main = { ...sunday, id: 'ser', start: '2026-10-10T11:00:00Z', end: '2026-10-10T12:00:00Z', recurringEventId: undefined, originalStart: undefined, repeats: true };
  const d = world([{ ...sunday }, main]);
  await connect(d);
  await rosterFor(sunday, { calendarId: 'cal-1', recurringEventId: 'ser', originalStart: sunday.start });
  at(150);
  await syncEventRosters(d);
  return d;
}
const NEXT_DAY = 24 * 60;

describe('the grant is refused after a day of a series got another id in Google', () => {
  const split = async () => {
    const d = await withSeries();
    d.edit(sunday.id!, { cancelled: true });
    d.events.push({ ...sundayNow });
    await hourly(d, 210);
    assert.equal((await kept(sunday.id!).get()).get('goneFromGoogle'), true);
    d.revokeAll();
    return d;
  };

  test('its roster stays on, and is on the new id once connected again', async () => {
    const d = await split();
    at(510);
    await syncEventRosters(d);
    assert.equal((await rosterAt(sunday.id!).get()).get('cancelledAt'), undefined);
    at(520);
    await reconnect(d);
    at(NEXT_DAY + 150);
    await syncEventRosters(d);
    const now = await rosterAt(sundayNow.id!).get();
    assert.deepEqual([now.get('duties')?.[0].people, now.get('cancelledAt')], [['staff'], undefined]);
    assert.equal((await rosterAt(sunday.id!).get()).exists, false);
  });

  test('so does one saved to an id it had before that', async () => {
    const d = await split();
    const { deletedAt, calendarId, syncedAt } = (await kept(sunday.id!).get()).data()!;
    await kept('before1').set({ deletedAt, calendarId, syncedAt, mergedInto: sunday.id });
    await rosterFor({ ...sunday, id: 'before1' });
    at(510);
    await syncEventRosters(d);
    assert.equal((await rosterAt('before1').get()).get('cancelledAt'), undefined);
  });

  test('deleted in the App, its roster is cancelled as ever', async () => {
    const d = await withSeries();
    d.revokeAll();
    await remove(d, sunday);
    await rosterFor(sunday, { calendarId: 'cal-1', recurringEventId: 'ser' });
    at(510);
    await syncEventRosters(d);
    assert.ok((await rosterAt(sunday.id!).get()).get('cancelledAt'));
  });
});

describe('connected again, and Google has not got all of it yet', () => {
  const busy = (d: World) => {
    const real = { ...d.google };
    for (const method of ['insert', 'upsert', 'remove'] as const) failing(d, method, { times: Infinity, says: 'google 429: rate limit' });
    return () => void Object.assign(d.google, real);
  };
  const endings: Record<string, (d: World) => Promise<unknown>> = {
    'the grant was refused': async (d) => d.revokeAll(),
    'it was disconnected': (d) => calendarDisconnect(d, caller('pastor'), { churchId: 'C1' }),
  };
  for (const [how, end] of Object.entries(endings)) {
    const begin = async () => {
      const d = world([{ ...dentist }, { ...meeting }]);
      await connect(d);
      const added = await save(d, practice);
      await rosterFor(meeting, { calendarId: 'cal-1' });
      await rosterFor(added, { calendarId: 'cal-1' });
      at(150);
      await syncEventRosters(d);
      await end(d);
      at(200);
      await save(d, { id: 'meeting1', title: '同工會', start: '2026-10-14T19:00:00', end: '2026-10-14T20:00:00', allDay: false });
      await remove(d, added);
      at(300);
      return { d, added };
    };

    test(`${how}: what was changed and deleted here is so everywhere until it has`, async () => {
      const { d, added } = await begin();
      const over = busy(d);
      await reconnect(d);
      const shown = [['看牙醫', '2026-10-12T10:00:00+08:00'], ['同工會', '2026-10-14T19:00:00+08:00']];
      assert.deepEqual((await read(d)).map((e) => [e.title, e.start]), shown);
      at(510);
      await syncEventRosters(d);
      assert.equal((await rosterAt('meeting1').get()).get('dateKey'), '2026-10-14');
      assert.ok((await rosterAt(added.id!).get()).get('cancelledAt'));
      const { url } = await calendarFeedUrl(d, caller('staff'), { churchId: 'C1' });
      const { body } = await calendarFeed(d, { method: 'GET', path: new URL(url).pathname });
      assert.match(body, /DTSTART[^\r]*:20261014T(110000Z|190000)\r/);
      const { calendar } = await weeklyDetails(d, await db.doc('churches/C1').get(), '2026-10-10', []);
      assert.deepEqual((calendar as { title: string }[]).map((e) => e.title), ['看牙醫', '同工會']);

      over();
      await hourly(d, NEXT_DAY + 60);
      assert.deepEqual(inGoogle(d).map((e) => [e.title, Date.parse(e.start)]).sort(), shown.map(([t, s]) => [t, Date.parse(s)]).sort());
      assert.deepEqual((await read(d)).map((e) => [e.title, e.start]), shown);
    });

    test(`${how}: changed and deleted again meanwhile, it is done to ours, and Google has it in the end`, async () => {
      const { d, added } = await begin();
      const over = busy(d);
      await reconnect(d);
      await save(d, { id: 'meeting1', title: '同工會（改）', start: '2026-10-15T19:00:00', end: '2026-10-15T20:00:00', allDay: false });
      await rejectsWith(remove(d, added), 'notFound');
      assert.deepEqual(titles(await read(d)), ['看牙醫', '同工會（改）']);
      over();
      await hourly(d, NEXT_DAY + 60);
      assert.deepEqual(inGoogle(d).map((e) => [e.title, e.start.slice(0, 10)]).sort(), [['同工會（改）', '2026-10-15'], ['看牙醫', '2026-10-12']].sort());
    });
  }

  test('one moved here to another month is not shown where Google still has it, whether or not anything was sent', async () => {
    const d = world();
    await connect(d);
    const e = await save(d, { ...practice, start: '2026-11-05T19:00:00', end: '2026-11-05T21:00:00' });
    d.revokeAll();
    await save(d, { ...practice, id: e.id });
    d.comeBack();
    await consent(d);
    await pick(d);
    // Its trigger has not run.
    assert.deepEqual([titles(await read(d, '2026-11')), titles(await read(d))], [[], ['練唱']]);
    await triggered(d);
    assert.deepEqual([titles(await read(d, '2026-11')), titles(await read(d))], [[], ['練唱']]);
  });
});

describe('an event the roster sync found deleted in Google', () => {
  test('is deleted here too: the grant refused right after, neither it nor its roster is back', async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting, { calendarId: 'cal-1' });
    at(150);
    await syncEventRosters(d);
    d.edit('meeting1', { cancelled: true });
    at(510);
    await syncEventRosters(d);
    assert.ok((await rosterAt('meeting1').get()).get('cancelledAt'));
    d.revokeAll();
    assert.deepEqual(await read(d), []);
    at(NEXT_DAY + 150);
    await syncEventRosters(d);
    assert.ok((await rosterAt('meeting1').get()).get('cancelledAt'));
  });
});

describe('an event of its own, no day of a series, deleted in Google, and the grant refused before the roster sync saw it', () => {
  const gone = async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting, { calendarId: 'cal-1' });
    at(150);
    await syncEventRosters(d);
    d.edit('meeting1', { cancelled: true });
    await hourly(d, 210);
    assert.equal((await kept('meeting1').get()).get('goneFromGoogle'), true);
    return d;
  };

  test('its roster is cancelled: it can be under no other id', async () => {
    const d = await gone();
    d.revokeAll();
    at(510);
    await syncEventRosters(d);
    assert.ok((await rosterAt('meeting1').get()).get('cancelledAt'));
  });

  test('so is it once disconnected, and one saved to an id it had before', async () => {
    const d = await gone();
    const { deletedAt, calendarId, syncedAt } = (await kept('meeting1').get()).data()!;
    await kept('before1').set({ deletedAt, calendarId, syncedAt, mergedInto: 'meeting1' });
    await rosterFor({ ...meeting, id: 'before1' });
    d.revokeAll();
    await read(d);
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    at(510);
    await syncEventRosters(d);
    for (const id of ['meeting1', 'before1']) assert.ok((await rosterAt(id).get()).get('cancelledAt'), id);
  });
});

describe('a roster a 負責人 makes while the grant is refused', () => {
  const made = async (d: World) => {
    await rosterFor(meeting, { group: 'ministry:worship' });
    await checkEventRosterGroup(d, 'C1', await rosterAt('meeting1').get(), 'staff');
    return (await rosterAt('meeting1').get()).exists;
  };

  test('is not judged by what we last had of Google’s, but is by what was said here since', async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting);
    at(150);
    await syncEventRosters(d);
    // Theirs since then in Google, which our copy does not say.
    d.edit('meeting1', { group: 'ministry:worship', groups: ['ministry:worship'] });
    d.revokeAll();
    assert.equal(await made(d), true);
    await save(d, { ...meeting, groups: ['ministry:media'] });
    assert.equal(await made(d), false);
  });
});

describe('another calendar picked by a church with none of its own events left', () => {
  test('the hourly look goes on with that one', async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting, { calendarId: 'cal-1' });
    at(150);
    await syncEventRosters(d);
    await rosterAt('meeting1').delete();
    const second = secondCalendar(d);
    await pick(d, 'cal-2');
    assert.ok((await db.collection('churches/C1/calendarEvents').get()).empty);
    await triggered(d);
    const e = await save(d, practice);
    await hourly(d, 300);
    second.edit(e.id!, { title: '練唱（Google）' });
    await hourly(d, 400);
    d.revokeAll();
    assert.deepEqual(titles(await read(d)), ['練唱（Google）']);
  });

  test('one left on the calendar before goes on with the one connected at the next event added', async () => {
    const d = world();
    await connect(d);
    await job.set({ calendarId: 'cal-old', pending: false, attempts: 0, nextAt: new Date('2026-10-02'), retryAt: new Date('2026-10-02'), pulledAt: new Date('2026-10-01') });
    await save(d, practice);
    assert.deepEqual([(await job.get()).get('calendarId'), (await job.get()).get('pulledAt')], ['cal-1', undefined]);
  });
});

describe('a series, from a screen opened before the grant was refused', () => {
  const write = (d: World, data: object) => calendarWrite(d, caller('editor'), { churchId: 'C1', appEvents: true, ...data });
  const day = { start: sunday.start, end: sunday.end };

  test('is neither deleted nor changed for one day only: refused, nothing done; the day alone can be', async () => {
    const d = await withSeries();
    d.revokeAll();
    for (const scope of ['following', 'all']) {
      assert.equal(await detailOf(write(d, { op: 'delete', eventId: sunday.id, event: day, scope })), 'calendarChanged');
      assert.equal(await detailOf(write(d, { op: 'upsert', event: { ...sunday, title: '改過' }, scope })), 'calendarChanged');
    }
    assert.deepEqual(titles(await read(d)), ['晨禱']);
    assert.equal((await rosterAt(sunday.id!).get()).get('cancelledAt'), undefined);
    await write(d, { op: 'delete', eventId: sunday.id, event: day });
    assert.deepEqual(await read(d), []);
  });

  test('the token refused half way through: not done over again to what we have', async () => {
    const d = await withSeries();
    Object.assign(d.google, { splitSeries: async () => {
      d.revokeAll();
      throw new GoogleTokenRefused('google 401: half way');
    } });
    assert.equal(await detailOf(write(d, { op: 'upsert', event: { ...sunday, title: '改過' }, scope: 'following' })), 'calendarChanged');
    assert.deepEqual(titles(await read(d)), ['晨禱']);
  });
});
