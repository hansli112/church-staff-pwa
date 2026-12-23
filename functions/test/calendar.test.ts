import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { beforeEach, describe, mock, test } from 'node:test';

import {
  calendarAccess,
  calendarAuthUrl,
  calendarCallback,
  calendarDisconnect,
  calendarEvents,
  calendarList,
  calendarSelect,
  calendarWrite,
  checkEventRosterGroup,
  GoogleAuthRevoked,
  GoogleOnlyEvent,
  googleApi,
  monthOf,
  monthsOf,
  releaseCalendarIfConnector,
  type CalendarEvent,
  type GoogleApi,
  type OAuthConfig,
} from '../src/calendar.js';
import { eventRosterDays } from '../src/eventRosters.js';
import { memoryGoogle } from '../src/memoryGoogle.js';
import { seal, unseal } from '../src/sealing.js';
import { notify, webhookSave } from '../src/webhook.js';
import type { ChurchTimeZone } from '../src/timeZones.js';
import { actsOf, caller, clearFirestore, db, deps as plain, fakeFetch, fakePush, rejectsWith, seedChurch, setNow } from './support.js';

const config: OAuthConfig = {
  clientId: 'client',
  clientSecret: 'secret',
  redirectUri: 'https://fn/calendarCallback',
  appUrl: 'https://app.example',
  tokenKey: randomBytes(32).toString('base64'),
};
const TPE: ChurchTimeZone = 'Asia/Taipei';
/** Webhook secrets are sealed with the same key, as the wiring does. */
const deps = { ...plain, secretKey: config.tokenKey };

/** Google with one event, the 10th's 同工會. */
const fakeGoogle = () => memoryGoogle([{ id: 'e1', title: '同工會', start: '2026-10-10', end: '2026-10-11', allDay: true }]);

async function church() {
  await seedChurch('C1', { pastor: 'admin', editor: 'staff', staff: 'staff' });
  await seedChurch('C2', { other: 'admin' });
  await db.doc('churches/C1/members/editor').update({ groups: ['calendar-editors'] });
}

async function connect(g: GoogleApi) {
  const d = { ...deps, google: g, config };
  const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
  const state = new URL(url).searchParams.get('state')!;
  const back = await calendarCallback(d, { state, code: 'good' });
  await calendarSelect(d, caller('pastor'), { churchId: 'C1', calendarId: 'cal-1', calendarName: '教會行事曆' });
  return back;
}

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-10-02T10:00:00+08:00'));
});

describe('connecting', () => {
  test("from the app, the browser ends on a page that says to go back, not on the web app", async () => {
    await church();
    const d = { ...deps, google: fakeGoogle().google, config };
    const start = async (data: object) =>
      new URL((await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1', ...data })).url).searchParams.get('state')!;
    assert.equal(await calendarCallback(d, { state: await start({ from: 'app' }), code: 'good' }), 'https://app.example/calendar-done.html?result=connected');
    assert.equal(await calendarCallback(d, { state: await start({ from: 'app' }), code: '' }), 'https://app.example/calendar-done.html?result=denied');
    assert.match(await calendarCallback(d, { state: await start({}), code: 'good' }), /\/me\/calendar\?result=connected$/);
    const used = await start({ from: 'app' });
    await calendarCallback(d, { state: used, code: 'good' });
    assert.equal(await calendarCallback(d, { state: used, code: 'good' }), 'https://app.example/calendar-done.html?result=expired', 'gone, still from the app');
  });

  test('only an admin gets a consent URL, with the calendar scopes and offline access', async () => {
    await church();
    const { google } = fakeGoogle();
    const d = { ...deps, google, config };
    const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
    const u = new URL(url);
    assert.match(u.searchParams.get('scope')!, /calendar\.events/);
    assert.equal(u.searchParams.get('access_type'), 'offline');
    await rejectsWith(calendarAuthUrl(d, caller('editor'), { churchId: 'C1' }), 'permissionDenied');
    await rejectsWith(calendarAuthUrl(d, caller('other'), { churchId: 'C1' }), 'permissionDenied');
  });

  test('Google asks which account every time, so 中斷連接 then 連接 can switch to another one', async () => {
    await church();
    const d = { ...deps, google: fakeGoogle().google, config };
    const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
    const prompt = new URL(url).searchParams.get('prompt')!.split(' ');
    assert.ok(prompt.includes('select_account'), 'a browser signed in to one account would use it without asking');
    assert.ok(prompt.includes('consent'), 'consent still hands over a refresh token every time');
  });

  test('the callback stores the token encrypted, never in the church tree', async () => {
    await church();
    const { google } = fakeGoogle();
    const back = await connect(google);
    assert.equal(back, 'https://app.example/me/calendar?result=connected');
    const token = await db.doc('calendarTokens/C1').get();
    assert.notEqual(token.get('token'), 'refresh-good');
    assert.equal(unseal(token.get('token'), config.tokenKey), 'refresh-good');
    const settings = await db.doc('churches/C1/settings/calendar').get();
    assert.deepEqual(Object.keys(settings.data()!).sort(), ['calendarId', 'calendarName', 'connected', 'connectedBy', 'needsReconnect', 'updatedAt']);
  });

  test('an expired or reused state is refused', async () => {
    await church();
    const { google } = fakeGoogle();
    const d = { ...deps, google, config };
    const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
    const state = new URL(url).searchParams.get('state')!;
    setNow(new Date('2026-10-02T10:30:00+08:00'));
    assert.match(await calendarCallback(d, { state, code: 'good' }), /result=expired/);
    assert.match(await calendarCallback(d, { state, code: 'good' }), /result=expired/);
    assert.equal((await db.doc('calendarTokens/C1').get()).exists, false);
  });

  test('a code Google refuses (used twice, page reloaded) sends the admin back to try again', async () => {
    await church();
    const { google } = fakeGoogle();
    const d = { ...deps, google, config };
    const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
    const state = new URL(url).searchParams.get('state')!;
    assert.match(await calendarCallback(d, { state, code: 'used' }), /result=failed/);
    assert.equal((await db.doc('calendarTokens/C1').get()).exists, false);
  });

  test('a consent with a calendar permission left unticked is not kept: Google forgets it, the admin is told to tick them all', async () => {
    await church();
    const { google, calls } = fakeGoogle();
    const d = { ...deps, google, config };
    const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1', from: 'app' });
    const state = new URL(url).searchParams.get('state')!;
    assert.equal(await calendarCallback(d, { state, code: 'partial' }), 'https://app.example/calendar-done.html?result=scopes');
    assert.equal((await db.doc('calendarTokens/C1').get()).exists, false);
    assert.equal((await db.doc('churches/C1/settings/calendar').get()).exists, false);
    assert.deepEqual(calls.revoked, ['refresh-partial']);
  });

  test('OAuth completion refuses a connector who is no longer an active church admin before exchanging the code', async () => {
    for (const change of ['demoted', 'removed', 'suspended', 'deleted', 'purged']) {
      await clearFirestore();
      await church();
      const { google, calls } = fakeGoogle();
      let exchanges = 0;
      const exchange = google.exchangeCode;
      google.exchangeCode = async (...args) => { exchanges++; return exchange(...args); };
      const d = { ...deps, google, config };
      const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
      const state = new URL(url).searchParams.get('state')!;
      if (change === 'demoted') await db.doc('churches/C1/members/pastor').update({ role: 'staff' });
      else if (change === 'removed') await db.doc('churches/C1/members/pastor').delete();
      else if (change === 'purged') await db.doc('churches/C1').delete();
      else await db.doc('churches/C1').update({ status: change });
      assert.match(await calendarCallback(d, { state, code: 'good' }), /result=denied/, change);
      assert.equal(exchanges, 0, `${change}: no provider exchange`);
      assert.equal((await db.doc(`calendarStates/${state}`).get()).exists, false, 'the refused state is consumed');
      assert.equal((await db.doc('calendarTokens/C1').get()).exists, false);
      assert.equal((await db.doc('churches/C1/settings/calendar').get()).exists, false);
      assert.deepEqual(calls.revoked, [], 'no credential was obtained');
    }
  });

  test('OAuth completion revokes an unused credential when church or admin access changes during the provider exchange', async () => {
    for (const change of ['demoted', 'removed', 'suspended', 'deleted', 'purged']) {
      await clearFirestore();
      await church();
      const { google, calls } = fakeGoogle();
      let entered!: () => void;
      let release!: () => void;
      const exchanging = new Promise<void>((resolve) => { entered = resolve; });
      const gate = new Promise<void>((resolve) => { release = resolve; });
      google.exchangeCode = async () => { entered(); await gate; return { refreshToken: 'unused-refresh' }; };
      const d = { ...deps, google, config };
      const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
      const state = new URL(url).searchParams.get('state')!;
      const pending = calendarCallback(d, { state, code: 'good' });
      await exchanging;
      if (change === 'demoted') await db.doc('churches/C1/members/pastor').update({ role: 'staff' });
      else if (change === 'removed') await db.doc('churches/C1/members/pastor').delete();
      else if (change === 'purged') await db.doc('churches/C1').delete();
      else await db.doc('churches/C1').update({ status: change });
      release();
      assert.match(await pending, /result=denied/, change);
      assert.deepEqual(calls.revoked, ['unused-refresh'], change);
      assert.equal((await db.doc('calendarTokens/C1').get()).exists, false);
      assert.equal((await db.doc('churches/C1/settings/calendar').get()).exists, false);
      assert.equal((await db.doc(`calendarStates/${state}`).get()).exists, false);
    }
  });

  test('disconnecting while OAuth exchange waits cancels completion and revokes the unused credential', async () => {
    await church();
    const { google, calls } = fakeGoogle();
    let entered!: () => void;
    let release!: () => void;
    const exchanging = new Promise<void>((resolve) => { entered = resolve; });
    const gate = new Promise<void>((resolve) => { release = resolve; });
    google.exchangeCode = async () => { entered(); await gate; return { refreshToken: 'cancelled-refresh' }; };
    const d = { ...deps, google, config };
    const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
    const state = new URL(url).searchParams.get('state')!;
    const pending = calendarCallback(d, { state, code: 'good' });
    await exchanging;
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    release();
    assert.match(await pending, /result=denied/);
    assert.deepEqual(calls.revoked, ['cancelled-refresh']);
    assert.equal((await db.doc('calendarTokens/C1').get()).exists, false);
    assert.equal((await db.doc('churches/C1/settings/calendar').get()).exists, false);
    assert.equal((await db.doc(`calendarStates/${state}`).get()).exists, false);
  });

  test('grant persistence errors still surface, while the unused credential and reserved state are cleaned up', async () => {
    await church();
    const { google, calls } = fakeGoogle();
    const d = { ...deps, google, config: { ...config, tokenKey: 'not-a-valid-aes-key' } };
    const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
    const state = new URL(url).searchParams.get('state')!;
    await assert.rejects(calendarCallback(d, { state, code: 'good' }), /key length/i);
    assert.deepEqual(calls.revoked, ['refresh-good']);
    assert.equal((await db.doc('calendarTokens/C1').get()).exists, false);
    assert.equal((await db.doc('churches/C1/settings/calendar').get()).exists, false);
    assert.equal((await db.doc(`calendarStates/${state}`).get()).exists, false);
  });

  test('simultaneous callbacks consume one consent once without cancelling the exchange already in progress', async () => {
    await church();
    const { google } = fakeGoogle();
    let exchanges = 0;
    let entered!: () => void;
    let release!: () => void;
    const exchanging = new Promise<void>((resolve) => { entered = resolve; });
    const gate = new Promise<void>((resolve) => { release = resolve; });
    google.exchangeCode = async () => { exchanges++; entered(); await gate; return { refreshToken: 'refresh-good' }; };
    const d = { ...deps, google, config };
    const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
    const state = new URL(url).searchParams.get('state')!;
    const first = calendarCallback(d, { state, code: 'good' });
    await exchanging;
    try {
      assert.match(await calendarCallback(d, { state, code: 'good' }), /result=expired/);
      assert.equal(exchanges, 1);
    } finally {
      release();
    }
    assert.match(await first, /result=connected/);
    assert.equal((await db.doc(`calendarStates/${state}`).get()).exists, false);
  });

  test('refused grant cleanup leaves another authorized connector’s existing grant intact even if provider revocation fails', async () => {
    await church();
    const { google, calls, signIn } = fakeGoogle();
    signIn('good', 'church@example.com');
    signIn('refused', 'editor@example.com');
    await connect(google);
    await db.doc('churches/C1/members/editor').update({ role: 'admin' });
    const d = { ...deps, google, config };
    const { url } = await calendarAuthUrl(d, caller('editor'), { churchId: 'C1' });
    const state = new URL(url).searchParams.get('state')!;
    google.exchangeCode = async () => {
      await db.doc('churches/C1/members/editor').update({ role: 'staff' });
      return { refreshToken: 'refresh-refused' };
    };
    google.revoke = async (token) => { calls.revoked.push(token); throw new Error('Google unreachable'); };
    assert.match(await calendarCallback(d, { state, code: 'good' }), /result=denied/);
    assert.deepEqual(calls.revoked, ['refresh-refused']);
    const token = await db.doc('calendarTokens/C1').get();
    assert.equal(token.get('connectedBy'), 'pastor');
    assert.equal(unseal(token.get('token'), config.tokenKey), 'refresh-good');
    assert.equal((await db.doc('churches/C1/settings/calendar').get()).get('calendarId'), 'cal-1');
    assert.equal((await db.doc(`calendarStates/${state}`).get()).exists, false);
  });

  test('sealing round-trips and is not deterministic', () => {
    const a = seal('x', config.tokenKey);
    assert.notEqual(a, seal('x', config.tokenKey));
    assert.equal(unseal(a, config.tokenKey), 'x');
    assert.throws(() => unseal(a, randomBytes(32).toString('base64')));
  });
});

describe('reading', () => {
  test('successive calendar calls reuse the same church’s valid Google token', async () => {
    await church();
    await connect(fakeGoogle().google);
    let refreshes = 0;
    const google = googleApi({ now: deps.now, fetch: async (url) => {
      if (url === 'https://oauth2.googleapis.com/token') {
        refreshes++;
        return Response.json({ access_token: 'access', expires_in: 3600 });
      }
      return Response.json({ items: [{ id: 'cal-1', summary: '教會行事曆' }] });
    } });
    const d = { ...deps, google, config };
    assert.equal((await calendarList(d, caller('pastor'), { churchId: 'C1' })).calendars[0].id, 'cal-1');
    await calendarList(d, caller('pastor'), { churchId: 'C1' });
    assert.equal(refreshes, 1);
  });

  test('a disconnect during token refresh cannot continue using the old grant', async () => {
    await church();
    const { google } = fakeGoogle();
    await connect(google);
    let entered!: () => void;
    let release!: () => void;
    const refreshing = new Promise<void>((resolve) => { entered = resolve; });
    const gate = new Promise<void>((resolve) => { release = resolve; });
    google.accessToken = async () => { entered(); await gate; return 'old-access'; };
    let lists = 0;
    google.calendars = async () => { lists++; return []; };
    const d = { ...deps, google, config };
    const pending = calendarList(d, caller('pastor'), { churchId: 'C1' });
    await refreshing;
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    release();
    await rejectsWith(pending, 'unknown');
    assert.equal(lists, 0);
  });

  test('a revoked refresh racing a reconnect reports a changed grant, not a revoked new grant', async () => {
    await church();
    const { google } = fakeGoogle();
    await connect(google);
    let entered!: () => void;
    let release!: () => void;
    const refreshing = new Promise<void>((resolve) => { entered = resolve; });
    const gate = new Promise<void>((resolve) => { release = resolve; });
    google.accessToken = async () => { entered(); await gate; throw new GoogleAuthRevoked(); };
    const d = { ...deps, google, config };
    const pending = calendarList(d, caller('pastor'), { churchId: 'C1' });
    await refreshing;
    await connect(google);
    release();
    const error = await rejectsWith(pending, 'unknown');
    assert.equal((error as { details: { detail: string } }).details.detail, 'calendarChanged');
    google.accessToken = async () => 'new-access';
    google.calendars = async (token) => {
      assert.equal(token, 'new-access');
      return [{ id: 'new-calendar', name: '重新連接', primary: false }];
    };
    assert.equal((await calendarList(d, caller('pastor'), { churchId: 'C1' })).calendars[0].id, 'new-calendar');
  });

  test('warm tokens never replace sign-in, membership, church status, or calendar permissions', async () => {
    await church();
    await connect(fakeGoogle().google);
    let refreshes = 0;
    let requests = 0;
    const google = googleApi({ now: deps.now, fetch: async (url) => {
      if (url === 'https://oauth2.googleapis.com/token') {
        refreshes++;
        return Response.json({ access_token: 'access', expires_in: 3600 });
      }
      requests++;
      return Response.json({ items: [], id: 'created', summary: '活動', start: { date: '2026-10-10' }, end: { date: '2026-10-11' } });
    } });
    const d = { ...deps, google, config };
    const input = { churchId: 'C1', op: 'upsert', event: { title: '活動', start: '2026-10-10', end: '2026-10-11', allDay: true } };
    await calendarList(d, caller('pastor'), { churchId: 'C1' });
    await calendarWrite(d, caller('editor'), input);
    await rejectsWith(calendarList(d, null, { churchId: 'C1' }), 'permissionDenied');
    await rejectsWith(calendarList(d, caller('other'), { churchId: 'C1' }), 'permissionDenied');
    await rejectsWith(calendarWrite(d, caller('staff'), input), 'permissionDenied');
    await db.doc('churches/C1/members/editor').update({ groups: [] });
    await rejectsWith(calendarWrite(d, caller('editor'), input), 'permissionDenied');
    await db.doc('churches/C1').update({ status: 'suspended' });
    await rejectsWith(calendarList(d, caller('pastor'), { churchId: 'C1' }), 'churchClosed');
    await db.doc('churches/C1').update({ status: 'active' });
    await db.doc('churches/C1/members/pastor').delete();
    await rejectsWith(calendarList(d, caller('pastor'), { churchId: 'C1' }), 'permissionDenied');
    assert.equal(refreshes, 1);
    assert.equal(requests, 2);
  });

  test('selecting a calendar or reconnecting cannot reuse the previous grant revision’s token', async () => {
    await church();
    await connect(fakeGoogle().google);
    let refreshes = 0;
    const google = googleApi({ now: deps.now, fetch: async (url) => {
      if (url === 'https://oauth2.googleapis.com/token') {
        return Response.json({ access_token: `access-${++refreshes}`, expires_in: 3600 });
      }
      return Response.json({ items: [] });
    } });
    const d = { ...deps, google, config };
    await calendarList(d, caller('pastor'), { churchId: 'C1' });
    await calendarSelect(d, caller('pastor'), { churchId: 'C1', calendarId: 'cal-2', calendarName: '第二本' });
    await calendarList(d, caller('pastor'), { churchId: 'C1' });
    assert.equal(refreshes, 2);
    await connect(fakeGoogle().google);
    await calendarList(d, caller('pastor'), { churchId: 'C1' });
    assert.equal(refreshes, 3);
  });

  test('members share one cached copy for 10 minutes', async () => {
    await church();
    const { google, calls } = fakeGoogle();
    await connect(google);
    const d = { ...deps, google, config };
    const a = await calendarEvents(d, caller('staff'), { churchId: 'C1', month: '2026-10' });
    const b = await calendarEvents(d, caller('editor'), { churchId: 'C1', month: '2026-10' });
    assert.equal(a.events.length, 1);
    assert.equal(b.cached, true);
    assert.equal(calls.events, 1);
    setNow(new Date('2026-10-02T10:11:00+08:00'));
    await calendarEvents(d, caller('staff'), { churchId: 'C1', month: '2026-10' });
    assert.equal(calls.events, 2);
  });

  test('events without a location or description, as Google sends them, are cached', async () => {
    await church();
    const { google } = fakeGoogle();
    google.events = async () => [
      { id: 'e2', title: '主日', start: '2026-10-11T02:00:00Z', end: '2026-10-11T04:00:00Z', allDay: false, location: undefined, description: undefined, link: undefined },
    ];
    await connect(google);
    const d = { ...deps, google, config };
    const first = await calendarEvents(d, caller('staff'), { churchId: 'C1', month: '2026-10' });
    assert.equal(first.events[0].title, '主日');
    const again = await calendarEvents(d, caller('staff'), { churchId: 'C1', month: '2026-10' });
    assert.equal(again.cached, true);
    assert.deepEqual(Object.keys(again.events[0]).sort(), ['allDay', 'end', 'id', 'start', 'title']);
  });

  test("a day of a recurring event says when it is the series' first (firstOfSeries); unread series and Google's own say nothing", async () => {
    await church();
    const { google } = fakeGoogle();
    const at = (n: number, h: number) => `2026-10-${String(n).padStart(2, '0')}T${h}:00:00+08:00`;
    const day = (series: string, n: number, extra = {}) => ({
      id: `${series}_${n}`, title: '禱告會', recurringEventId: series, originalStart: at(n, 19),
      start: at(n, 19), end: at(n, 20), allDay: false, ...extra,
    });
    const master = (id: string) => ({ id, title: '禱告會', start: '2026-10-07T19:00:00+08:00', end: '2026-10-07T20:00:00+08:00', allDay: false });
    google.events = async () => [
      day('s1', 7), day('s1', 14, { start: '2026-10-14T15:00:00+08:00', end: '2026-10-14T16:00:00+08:00' }),
      day('s2', 7), day('gone', 7), day('b', 7, { googleOnly: true }),
    ];
    google.get = async (_t, _c, id) => (id === 's1' || id === 's2' ? master(id) : null);
    await connect(google);
    const d = { ...deps, google, config };
    const { events } = await calendarEvents(d, caller('staff'), { churchId: 'C1', month: '2026-10' });
    assert.deepEqual(
      events.map((e) => [e.id, e.firstOfSeries]),
      [['s1_7', true], ['s1_14', undefined], ['s2_7', true], ['gone_7', undefined], ['b_7', undefined]],
    );
    // Kept with the month.
    const again = await calendarEvents(d, caller('staff'), { churchId: 'C1', month: '2026-10' });
    assert.equal(again.events[0].firstOfSeries, true);
  });

  test("times go out on the church's clock, for its month; a copy kept for another time zone is read again", async () => {
    await church();
    const { google, calls } = fakeGoogle();
    const asked: [string, string][] = [];
    google.events = async (_t, _c, from, to) => {
      calls.events++;
      asked.push([from.toISOString(), to.toISOString()]);
      return [{ id: 'e2', title: '主日', start: '2026-10-11T17:00:00Z', end: '2026-10-11T19:00:00.000Z', allDay: false }, { id: 'e3', title: '退修會', start: '2026-10-23', end: '2026-10-26', allDay: true }];
    };
    await connect(google);
    const d = { ...deps, google, config };
    const taipei = await calendarEvents(d, caller('staff'), { churchId: 'C1', month: '2026-10' });
    assert.deepEqual(taipei.events.map((e) => [e.start, e.end]), [['2026-10-12T01:00:00+08:00', '2026-10-12T03:00:00+08:00'], ['2026-10-23', '2026-10-26']]);
    assert.deepEqual(asked.at(-1), ['2026-09-30T16:00:00.000Z', '2026-10-31T16:00:00.000Z']);

    await db.doc('churches/C1').update({ timeZone: 'America/Los_Angeles' });
    const la = await calendarEvents(d, caller('staff'), { churchId: 'C1', month: '2026-10' });
    assert.equal(la.cached, false);
    assert.deepEqual(la.events.map((e) => [e.start, e.end])[0], ['2026-10-11T10:00:00-07:00', '2026-10-11T12:00:00-07:00']);
    // October in Los Angeles: summer time throughout.
    assert.deepEqual(asked.at(-1), ['2026-10-01T07:00:00.000Z', '2026-11-01T07:00:00.000Z']);
    assert.equal((await calendarEvents(d, caller('staff'), { churchId: 'C1', month: '2026-10' })).cached, true);
  });

  test("a time from the app is on the church's clock; the event comes back on it, and its roster's days are the church's", async () => {
    await church();
    await db.doc('churches/C1').update({ timeZone: 'America/Los_Angeles' });
    const { google } = fakeGoogle();
    const sent: CalendarEvent[] = [];
    const upsert = google.upsert;
    google.upsert = async (t, c, e) => {
      sent.push(e);
      return upsert(t, c, e);
    };
    await connect(google);
    await db.doc('churches/C1/rosters/ev_e1').set({
      kind: 'event', eventId: 'e1', title: '同工會', dateKey: '2026-10-10', endDateKey: '2026-10-10', duties: [], events: [],
    });
    const d = { ...deps, google, config };
    const { event } = await calendarWrite(d, caller('editor'), {
      churchId: 'C1',
      op: 'upsert',
      event: { id: 'e1', title: '同工會', start: '2026-10-16T19:00', end: '2026-10-16T21:30:00', allDay: false },
    });
    assert.deepEqual([sent[0].start, sent[0].end], ['2026-10-17T02:00:00.000Z', '2026-10-17T04:30:00.000Z']);
    assert.deepEqual([event!.start, event!.end], ['2026-10-16T19:00:00-07:00', '2026-10-16T21:30:00-07:00']);
    const r = (await db.doc('churches/C1/rosters/ev_e1').get()).data()!;
    assert.deepEqual([r.dateKey, r.endDateKey], ['2026-10-16', '2026-10-16']);
    // An older app sends an instant: as it is.
    await calendarWrite(d, caller('editor'), {
      churchId: 'C1',
      op: 'upsert',
      event: { id: 'e1', title: '同工會', start: '2026-10-17T02:00:00.000Z', end: '2026-10-17T04:30:00.000Z', allDay: false },
    });
    assert.equal(sent[1].start, '2026-10-17T02:00:00.000Z');
    await rejectsWith(
      calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event: { title: 'x', start: '2026-02-30T19:00', end: '2026-02-30T20:00', allDay: false } }),
      'unknown',
    );
    // Nor one Google would not read: it is not asked.
    await rejectsWith(
      calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event: { title: 'x', start: '2026-10-17T8:00', end: '2026-10-17T9:00', allDay: false } }),
      'unknown',
    );
    assert.equal(sent.length, 2);
  });

  test('the calendars to pick from say their time zones', async () => {
    await church();
    const { google } = fakeGoogle();
    google.calendars = async () => [{ id: 'cal-1', name: '教會行事曆', primary: false, timeZone: 'America/Chicago' }];
    await connect(google);
    const { calendars } = await calendarList({ ...deps, google, config }, caller('pastor'), { churchId: 'C1' });
    assert.equal(calendars[0].timeZone, 'America/Chicago');
  });

  test('another church cannot read it', async () => {
    await church();
    const { google } = fakeGoogle();
    await connect(google);
    await rejectsWith(
      calendarEvents({ ...deps, google, config }, caller('other'), { churchId: 'C1', month: '2026-10' }),
      'permissionDenied',
    );
  });

  test('a revoked grant marks the church as needing to reconnect', async () => {
    await church();
    const f = fakeGoogle();
    await connect(f.google);
    f.revokeAll();
    const err = await rejectsWith(
      calendarEvents({ ...deps, google: f.google, config }, caller('staff'), { churchId: 'C1', month: '2026-11' }),
      'unknown',
    );
    assert.equal((err as { details: { detail: string } }).details.detail, 'reconnect');
    assert.equal((await db.doc('churches/C1/settings/calendar').get()).get('needsReconnect'), true);
  });

  describe('what the scheduled jobs log when they cannot get access', () => {
    async function logged(run: () => Promise<unknown>) {
      const seen: { level: string; args: unknown[] }[] = [];
      const saved = { warn: console.warn, error: console.error, info: console.info };
      for (const level of ['warn', 'error', 'info'] as const) console[level] = (...args: unknown[]) => void seen.push({ level, args });
      try {
        const result = await run();
        return { result, seen };
      } finally {
        Object.assign(console, saved);
      }
    }
    const errors = (seen: { level: string; args: unknown[] }[]) =>
      seen.filter((l) => l.level !== 'info' || l.args.some((a) => a instanceof Error));

    // Not null, as with none connected: which calendar it is, is known (#228).
    const unreadable = { token: null, calendarId: 'cal-1' };

    test('a revoked grant is told as plain text, not as an error', async () => {
      await church();
      const f = fakeGoogle();
      await connect(f.google);
      f.revokeAll();
      const { result, seen } = await logged(() => calendarAccess({ ...deps, google: f.google, config }, 'C1'));
      // It goes by its own events until it is connected again, as with none.
      assert.equal(result, null);
      assert.equal((await db.doc('churches/C1/settings/calendar').get()).get('needsReconnect'), true);
      assert.deepEqual(errors(seen), []);
      const text = seen.map((l) => l.args.join(' ')).join('\n');
      assert.match(text, /C1/);
      assert.match(text, /reconnect/);
    });

    test('a church without a calendar says nothing', async () => {
      await church();
      const { result, seen } = await logged(() => calendarAccess({ ...deps, config }, 'C1'));
      assert.equal(result, null);
      assert.deepEqual(seen, []);
    });

    test('a grant changed while it was read is not an error either', async () => {
      await church();
      const f = fakeGoogle();
      await connect(f.google);
      const accessToken = f.google.accessToken;
      f.google.accessToken = async (...args) => {
        const token = await accessToken(...args);
        await db.doc('calendarTokens/C1').update({ touched: true });
        return token;
      };
      const { result, seen } = await logged(() => calendarAccess({ ...deps, google: f.google, config }, 'C1'));
      assert.deepEqual(result, unreadable);
      assert.deepEqual(errors(seen), []);
      assert.match(seen.map((l) => l.args.join(' ')).join('\n'), /calendarChanged/);
    });

    test('anything unexpected is still reported as an error', async () => {
      await church();
      const f = fakeGoogle();
      await connect(f.google);
      f.google.accessToken = async () => { throw new Error('Google 503'); };
      const { result, seen } = await logged(() => calendarAccess({ ...deps, google: f.google, config }, 'C1'));
      assert.deepEqual(result, unreadable);
      assert.equal(seen.filter((l) => l.level === 'warn').length, 1);
    });
  });
});

describe('a grant Google refuses (#123b)', () => {
  test("Google's reason is kept on the church's calendar settings and logged as plain text", async () => {
    await church();
    const f = fakeGoogle();
    await connect(f.google);
    f.revokeAll('Token has been expired or revoked.');
    const info = mock.method(console, 'info', () => {});
    try {
      assert.equal(await calendarAccess({ ...deps, google: f.google, config }, 'C1'), null);
      const lines = info.mock.calls.map((c) => c.arguments.join(' '));
      assert.ok(lines.some((l) => l.includes('calendar access C1') && l.includes('Token has been expired or revoked.')), lines.join('\n'));
    } finally {
      info.mock.restore();
    }
    const settings = await db.doc('churches/C1/settings/calendar').get();
    assert.equal(settings.get('needsReconnect'), true);
    assert.equal(settings.get('reconnectReason'), 'Token has been expired or revoked.');
    assert.ok(settings.get('reconnectAt'));
    assert.equal(settings.get('connected'), true);
    // Connecting again starts clean.
    await connect(fakeGoogle().google);
    const again = await db.doc('churches/C1/settings/calendar').get();
    assert.equal(again.get('needsReconnect'), false);
    assert.equal(again.get('reconnectReason'), undefined);
  });

  test('a church already needing to reconnect is not sent to Google again', async () => {
    await church();
    const f = fakeGoogle();
    await connect(f.google);
    const d = { ...deps, google: f.google, config };
    f.revokeAll('gone');
    assert.equal(await calendarAccess(d, 'C1'), null);
    const before = f.calls.tokens;
    assert.equal(await calendarAccess(d, 'C1'), null);
    const err = await rejectsWith(calendarList(d, caller('pastor'), { churchId: 'C1' }), 'unknown');
    assert.equal((err as { details: { detail: string } }).details.detail, 'reconnect');
    assert.equal(f.calls.tokens, before, 'no token exchange after the first refusal');
  });

  /** The pastor connects C1 and also C2. */
  async function sameConnector() {
    await church();
    await seedChurch('C2', { other: 'admin', pastor: 'admin' });
    const f = fakeGoogle();
    const d = { ...deps, google: f.google, config };
    await connect(f.google);
    const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C2' });
    await calendarCallback(d, { state: new URL(url).searchParams.get('state')!, code: 'second' });
    assert.equal((await db.doc('calendarTokens/C2').get()).get('connectedBy'), 'pastor');
    return { f, d };
  }

  test('disconnecting one church does not revoke the Google grant while the same person has another church connected', async () => {
    const { f, d } = await sameConnector();
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    assert.deepEqual(f.calls.revoked, []);
    assert.equal((await db.doc('calendarTokens/C1').get()).exists, false);
    assert.equal((await db.doc('calendarTokens/C2').get()).exists, true);
    // The last one goes with the grant.
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C2' });
    assert.deepEqual(f.calls.revoked, ['refresh-second']);
  });

  test('the connector leaving one church keeps the grant for their other church', async () => {
    const { f, d } = await sameConnector();
    assert.equal(await releaseCalendarIfConnector(d, 'C1', 'pastor'), true);
    assert.deepEqual(f.calls.revoked, []);
    assert.equal((await db.doc('calendarTokens/C2').get()).exists, true);
  });

  test('a consent with a permission unticked is not revoked while the same person has another church connected', async () => {
    const { f, d } = await sameConnector();
    const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
    assert.match(await calendarCallback(d, { state: new URL(url).searchParams.get('state')!, code: 'partial' }), /result=scopes/);
    assert.deepEqual(f.calls.revoked, []);
  });
});

describe('an event roster’s days (testdata/event_days.json, which the app runs too)', () => {
  const data = JSON.parse(readFileSync(new URL('../../testdata/event_days.json', import.meta.url), 'utf8')) as {
    cases: { name: string; timeZone?: ChurchTimeZone; event: { start: string; end: string; allDay: boolean }; dateKey: string; endDateKey: string }[];
  };
  for (const c of data.cases) {
    test(c.name, () => {
      assert.deepEqual(eventRosterDays(c.event, c.timeZone ?? 'Asia/Taipei'), { dateKey: c.dateKey, endDateKey: c.endDateKey });
    });
  }
});

describe('an event’s roster follows its event', () => {
  const roster = (extra: Record<string, unknown> = {}) => ({
    kind: 'event',
    eventId: 'e1',
    title: '同工會',
    dateKey: '2026-10-10',
    endDateKey: '2026-10-10',
    duties: [{ role: '主持', people: ['美玉'], uids: { 美玉: 'mei' } }],
    events: [],
    ...extra,
  });

  test("a new title and days are copied to it, the days the church's; a calendar editor needs no roster rights", async () => {
    await church();
    const { google } = fakeGoogle();
    await connect(google);
    await db.doc('churches/C1/rosters/ev_e1').set(roster());
    const d = { ...deps, google, config };
    await calendarWrite(d, caller('editor'), {
      churchId: 'C1',
      op: 'upsert',
      event: { id: 'e1', title: '同工會（改期）', start: '2026-10-16T23:00:00+08:00', end: '2026-10-17T01:00:00+08:00', allDay: false },
    });
    const r = (await db.doc('churches/C1/rosters/ev_e1').get()).data()!;
    assert.deepEqual([r.title, r.dateKey, r.endDateKey], ['同工會（改期）', '2026-10-16', '2026-10-17']);
    assert.deepEqual(r.duties, roster().duties, 'the people stay');
    assert.equal(r.movedBy, 'editor', 'so the trigger does not tell them of their own move');

    await calendarWrite(d, caller('editor'), {
      churchId: 'C1',
      op: 'upsert',
      event: { id: 'e1', title: '退修會', start: '2026-10-23', end: '2026-10-26', allDay: true },
    });
    const all = (await db.doc('churches/C1/rosters/ev_e1').get()).data()!;
    assert.deepEqual([all.dateKey, all.endDateKey], ['2026-10-23', '2026-10-25'], 'an all-day end is exclusive');
  });

  test('an event with no roster gets none', async () => {
    await church();
    const { google } = fakeGoogle();
    await connect(google);
    await calendarWrite({ ...deps, google, config }, caller('editor'), {
      churchId: 'C1',
      op: 'upsert',
      event: { id: 'e1', title: '同工會', start: '2026-10-10', end: '2026-10-11', allDay: true },
    });
    assert.equal((await db.doc('churches/C1/rosters/ev_e1').get()).exists, false);
  });

  test('deleting the event cancels its roster; undoing moves it onto the event made again', async () => {
    await church();
    const { google } = fakeGoogle();
    await connect(google);
    await db.doc('churches/C1/rosters/ev_e1').set(roster());
    const d = { ...deps, google, config };
    await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'delete', eventId: 'e1', event: { start: '2026-10-10' } });
    await db.doc('churches/C1/rosters/ev_e1').update({ calendarId: 'cal-1' });
    const cancelled = await db.doc('churches/C1/rosters/ev_e1').get();
    assert.ok(cancelled.get('cancelledAt'), 'kept, cancelled');

    const { event } = await calendarWrite(d, caller('editor'), {
      churchId: 'C1',
      op: 'upsert',
      event: { title: '同工會', start: '2026-10-10', end: '2026-10-11', allDay: true },
      restoreRosterOf: 'e1',
    });
    assert.equal(event?.id, 'new-1');
    assert.equal((await db.doc('churches/C1/rosters/ev_e1').get()).exists, false);
    const back = (await db.doc('churches/C1/rosters/ev_new-1').get()).data()!;
    assert.deepEqual(
      [back.kind, back.eventId, back.title, back.dateKey, back.via, back.cancelledAt],
      ['event', 'new-1', '同工會', '2026-10-10', 'restore', undefined],
    );
    assert.deepEqual(back.duties, roster().duties);
    assert.equal(back.calendarId, 'cal-1', 'where it is, kept');
  });

  test('undo only moves a cancelled roster of the same church', async () => {
    await church();
    const { google } = fakeGoogle();
    await connect(google);
    await db.doc('churches/C1/rosters/ev_live').set(roster({ eventId: 'live' }));
    await db.doc('churches/C2/rosters/ev_other').set(roster({ eventId: 'other', cancelledAt: new Date() }));
    const d = { ...deps, google, config };
    const event = { title: 'x', start: '2026-10-10', end: '2026-10-11', allDay: true };
    await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event, restoreRosterOf: 'live' });
    await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event, restoreRosterOf: 'other' });
    await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event, restoreRosterOf: '../x' });
    assert.equal((await db.doc('churches/C1/rosters/ev_live').get()).exists, true);
    assert.equal((await db.doc('churches/C2/rosters/ev_other').get()).exists, true);
    assert.equal((await db.doc('churches/C1/rosters/ev_new-1').get()).exists, false);
  });
});

describe('writing', () => {
  test('calendar-editors and admins write; staff are refused', async () => {
    await church();
    const { google } = fakeGoogle();
    await connect(google);
    const d = { ...deps, google, config };
    const event = { title: '禱告會', start: '2026-10-14T19:30:00+08:00', end: '2026-10-14T21:00:00+08:00', allDay: false };
    const r = await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event });
    assert.equal(r.event?.id, 'new-1');
    await rejectsWith(calendarWrite(d, caller('staff'), { churchId: 'C1', op: 'upsert', event }), 'permissionDenied');
  });

  test('a write drops that month from the cache', async () => {
    await church();
    const { google, calls } = fakeGoogle();
    await connect(google);
    const d = { ...deps, google, config };
    await calendarEvents(d, caller('staff'), { churchId: 'C1', month: '2026-10' });
    await calendarWrite(d, caller('pastor'), {
      churchId: 'C1',
      op: 'delete',
      eventId: 'e1',
      event: { start: '2026-10-10' },
    });
    assert.deepEqual(calls.removed, ['e1']);
    await calendarEvents(d, caller('staff'), { churchId: 'C1', month: '2026-10' });
    assert.equal(calls.events, 2);
  });

  test('a birthday (or an event Gmail made) is changed only in Google: the app is told so', async () => {
    await church();
    const { google } = memoryGoogle([
      { id: 'b1', title: '王小明生日', start: '2026-10-10', end: '2026-10-11', allDay: true, recurringEventId: 'b', googleOnly: true },
    ]);
    await connect(google);
    const d = { ...deps, google, config };
    const listed = await calendarEvents(d, caller('staff'), { churchId: 'C1', month: '2026-10' });
    assert.equal(listed.events[0].googleOnly, true);
    const googleOnly = (e: { details?: { detail?: string } }) => e.details?.detail === 'googleOnly';
    const event = { id: 'b1', title: '小明生日', start: '2026-10-10', end: '2026-10-11', allDay: true };
    await assert.rejects(calendarWrite(d, caller('pastor'), { churchId: 'C1', op: 'upsert', event }), googleOnly);
    await assert.rejects(calendarWrite(d, caller('pastor'), { churchId: 'C1', op: 'delete', eventId: 'b1', event }), googleOnly);
  });

  test("Google's own: read from its event type, and its refusal to change one", async () => {
    const google = googleApi({ now: deps.now, fetch: async (url, init) => {
      if (url === 'https://oauth2.googleapis.com/token') return Response.json({ access_token: 'access', expires_in: 3600 });
      if (init?.method === 'PATCH') {
        return Response.json(
          { error: { code: 400, errors: [{ reason: 'eventTypeRestriction', message: "'birthday' event type must have an annual recurrence." }] } },
          { status: 400 },
        );
      }
      return Response.json({ items: [
        { id: 'b1', summary: '生日', eventType: 'birthday', start: { date: '2026-10-10' }, end: { date: '2026-10-11' } },
        { id: 'e1', summary: '同工會', eventType: 'default', start: { date: '2026-10-10' }, end: { date: '2026-10-11' } },
      ] });
    } });
    const [birthday, meeting] = await google.events('access', 'cal-1', new Date('2026-10-01'), new Date('2026-11-01'));
    assert.equal(birthday.googleOnly, true);
    assert.equal(meeting.googleOnly, undefined);
    await assert.rejects(google.upsert('access', 'cal-1', { ...birthday, title: '小明生日' }), GoogleOnlyEvent);
  });

  describe("Google's own, for moving a church's events there (#228)", () => {
    const answering = (answer: (url: URL, init?: RequestInit) => Response) => {
      const asked: { method: string; url: URL; body: Record<string, unknown> | undefined }[] = [];
      const google = googleApi({ now: deps.now, fetch: async (url, init) => {
        const at = new URL(String(url));
        asked.push({ method: init?.method ?? 'GET', url: at, body: init?.body ? (JSON.parse(String(init.body)) as Record<string, unknown>) : undefined });
        return answer(at, init);
      } });
      return { google, asked };
    };
    const event = { id: 'abc12345', title: '練唱', start: '2026-10-10', end: '2026-10-11', allDay: true, groups: ['ministry:worship'] };

    test('an event is made under the id it is given; one taken is told apart from a failure', async () => {
      const { google, asked } = answering(() => Response.json({ id: event.id, summary: '練唱', start: { date: event.start }, end: { date: event.end } }));
      assert.equal((await google.insert('access', 'cal-1', event))?.id, event.id);
      const { method, url, body } = asked[0];
      assert.deepEqual([method, url.pathname], ['POST', '/calendar/v3/calendars/cal-1/events']);
      assert.deepEqual([body!.id, body!.summary, body!.start, body!.end], [event.id, '練唱', { date: '2026-10-10' }, { date: '2026-10-11' }]);
      const taken = answering(() => Response.json({ error: { code: 409, message: 'The requested identifier already exists.' } }, { status: 409 }));
      assert.equal(await taken.google.insert('access', 'cal-1', event), null);
      const down = answering(() => new Response('later', { status: 503 }));
      await assert.rejects(down.google.insert('access', 'cal-1', event), /google 503/);
    });

    test('a deleted one is put on again only when asked to', async () => {
      const { google, asked } = answering(() => Response.json({ id: event.id, status: 'confirmed', start: { date: event.start }, end: { date: event.end } }));
      await google.upsert('access', 'cal-1', { ...event, cancelled: false });
      await google.upsert('access', 'cal-1', event);
      assert.deepEqual(asked.map((a) => [a.method, a.body!.status]), [['PATCH', 'confirmed'], ['PATCH', undefined]]);
    });

    test('an event with when it was changed; a deleted one may have only its id', async () => {
      const { google } = answering((url) =>
        url.pathname.endsWith('/gone') ? new Response('', { status: 410 })
          : url.pathname.endsWith('/bare') ? Response.json({ id: 'bare', status: 'cancelled' })
            : Response.json({ id: event.id, updated: '2026-10-02T03:04:05.000Z', start: { date: event.start }, end: { date: event.end } }));
      assert.equal((await google.look('access', 'cal-1', event.id))?.updated?.toISOString(), '2026-10-02T03:04:05.000Z');
      const bare = await google.look('access', 'cal-1', 'bare');
      assert.deepEqual([bare?.event.cancelled, bare?.updated], [true, undefined]);
      assert.equal(await google.look('access', 'cal-1', 'gone'), null);
    });

    test('what changed since: every page, the deleted ones too; null when too long ago', async () => {
      const { google, asked } = answering((url) =>
        url.searchParams.get('pageToken') ? Response.json({ items: [{ id: 'c' }] }) : Response.json({ items: [{ id: 'a' }, { id: 'b' }], nextPageToken: 'p2' }));
      assert.deepEqual((await google.changes('access', 'cal-1', new Date('2026-10-02T00:00:00Z')))?.ids, ['a', 'b', 'c']);
      const q = asked[0].url.searchParams;
      assert.deepEqual([q.get('updatedMin'), q.get('showDeleted'), q.get('singleEvents')], ['2026-10-02T00:00:00.000Z', 'true', 'false']);
      const old = answering(() => new Response('', { status: 410 }));
      assert.equal(await old.google.changes('access', 'cal-1', new Date('2026-01-01')), null);
      const unshared = answering(() => new Response('', { status: 404 }));
      await assert.rejects(unshared.google.changes('access', 'cal-1', new Date('2026-10-01')), /google 404/);
    });

    test('which are the App’s: those it added or gave a team, neither a series nor one deleted', async () => {
      const day = { summary: '練唱', start: { date: '2026-10-10' }, end: { date: '2026-10-11' } };
      const own = (p: object) => ({ extendedProperties: { private: p } });
      const { google, asked } = answering(() => Response.json({ items: [
        { id: 'team', ...day, ...own({ marthaGroup: 'ministry:a' }) },
        { id: 'added', ...day, ...own({ marthaGroup: '', marthaGroups: '[]', marthaAdded: '1' }) },
        { id: 'church', ...day, ...own({ marthaGroup: '', marthaGroups: '[]' }) },
        { id: 'plain', ...day },
        { id: 'series', ...day, recurrence: ['RRULE:FREQ=WEEKLY'], ...own({ marthaAdded: '1' }) },
        { id: 'gone', ...day, status: 'cancelled', ...own({ marthaAdded: '1' }) },
      ] }));
      const all = await google.changes('access', 'cal-1', null);
      assert.deepEqual([all?.ids.length, all?.marked.map((e) => [e.id, e.added])], [6, [['team', undefined], ['added', true]]]);
      assert.equal(asked[0].url.searchParams.has('updatedMin'), false);
    });

    test('a new event is marked as added in the App; a change to one says nothing of it', async () => {
      const { google, asked } = answering(() => Response.json({ id: event.id, start: { date: event.start }, end: { date: event.end } }));
      await google.upsert('access', 'cal-1', { ...event, id: undefined });
      await google.upsert('access', 'cal-1', { ...event, groups: ['ministry:a'] });
      assert.deepEqual(asked.map((a) => (a.body!.extendedProperties as { private: Record<string, string> } | undefined)?.private.marthaAdded), ['1', undefined]);
    });

    test('a series says so when looked at', async () => {
      const { google } = answering(() => Response.json({ id: event.id, recurrence: ['RRULE:FREQ=WEEKLY'], start: { date: event.start }, end: { date: event.end } }));
      assert.equal((await google.look('access', 'cal-1', event.id))?.event.repeats, true);
    });
  });

  test('disconnecting revokes and forgets the token', async () => {
    await church();
    const { google, calls } = fakeGoogle();
    await connect(google);
    await calendarDisconnect({ ...deps, google, config }, caller('pastor'), { churchId: 'C1' });
    assert.deepEqual(calls.revoked, ['refresh-good']);
    assert.equal((await db.doc('calendarTokens/C1').get()).exists, false);
    assert.equal((await db.doc('churches/C1/settings/calendar').get()).exists, false);
  });
});

describe('releasing the grant', () => {
  test('when the admin who connected it leaves, the grant is revoked; another admin leaving changes nothing', async () => {
    await church();
    await db.doc('churches/C1/members/editor').update({ role: 'admin' });
    const { google, calls } = fakeGoogle();
    await connect(google);
    const d = { ...deps, google, config };
    assert.equal(await releaseCalendarIfConnector(d, 'C1', 'editor'), false);
    assert.equal(await releaseCalendarIfConnector(d, 'C1', 'pastor'), true);
    assert.deepEqual(calls.revoked, ['refresh-good']);
    assert.equal((await db.doc('calendarTokens/C1').get()).exists, false);
  });

  test('a reconnect while old-grant revocation waits is not deleted by the earlier disconnect', async () => {
    await church();
    const { google, calls } = fakeGoogle();
    await connect(google);
    let entered!: () => void;
    let release!: () => void;
    const revoking = new Promise<void>((resolve) => { entered = resolve; });
    const gate = new Promise<void>((resolve) => { release = resolve; });
    google.revoke = async (token) => { calls.revoked.push(token); entered(); await gate; };
    const d = { ...deps, google, config };
    const disconnecting = calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    await revoking;
    google.exchangeCode = async () => ({ refreshToken: 'new-refresh' });
    const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
    assert.match(await calendarCallback(d, { state: new URL(url).searchParams.get('state'), code: 'new' }), /result=connected/);
    release();
    await disconnecting;
    const token = await db.doc('calendarTokens/C1').get();
    assert.equal(token.exists, true, 'the newer grant remains installed');
    assert.equal(unseal(token.get('token'), config.tokenKey), 'new-refresh');
    assert.equal((await db.doc('churches/C1/settings/calendar').get()).get('connected'), true);
    assert.deepEqual(calls.revoked, ['refresh-good']);
  });

  test("cache months are the church's, and a moved event clears both months", async () => {
    assert.equal(monthOf('2026-10-31T17:00:00.000Z', 'Asia/Taipei'), '2026-11');
    assert.equal(monthOf('2026-10-31T17:00:00.000Z', 'America/Los_Angeles'), '2026-10');
    assert.equal(monthOf('2026-10-31T23:00', 'America/Los_Angeles'), '2026-10');
    assert.equal(monthOf('2026-10-31', 'Asia/Taipei'), '2026-10');
    await church();
    const { google } = fakeGoogle();
    await connect(google);
    const d = { ...deps, google, config };
    await db.doc('calendarCache/C1_2026-10').set({ cid: 'C1', month: '2026-10', events: [] });
    await db.doc('calendarCache/C1_2026-11').set({ cid: 'C1', month: '2026-11', events: [] });
    await calendarWrite(d, caller('pastor'), {
      churchId: 'C1',
      op: 'upsert',
      previousStart: '2026-10-10',
      event: { id: 'e1', title: 'x', start: '2026-11-07', end: '2026-11-08', allDay: true },
    });
    assert.equal((await db.doc('calendarCache/C1_2026-10').get()).exists, false);
    assert.equal((await db.doc('calendarCache/C1_2026-11').get()).exists, false);
  });
});

describe('the months an event is cached in', () => {
  test('one month, or each month it spans', () => {
    assert.deepEqual(monthsOf('2026-10-10', '2026-10-11', TPE), ['2026-10']);
    assert.deepEqual(monthsOf('2026-09-30', '2026-10-03', TPE), ['2026-09', '2026-10']);
    assert.deepEqual(monthsOf('2026-12-30', '2027-02-02', TPE), ['2026-12', '2027-01', '2027-02']);
  });

  test('an all-day event ending on the 1st (exclusive) is not in that month', () => {
    assert.deepEqual(monthsOf('2026-10-30', '2026-11-01', TPE), ['2026-10']);
  });

  test("a timed event crossing the church's midnight into a new month is in both", () => {
    // 22:00 on 10/31 to 01:00 on 11/1, Taipei.
    assert.deepEqual(monthsOf('2026-10-31T14:00:00Z', '2026-10-31T17:00:00Z', TPE), ['2026-10', '2026-11']);
    assert.deepEqual(monthsOf('2026-10-31T22:00:00+08:00', '2026-11-01T00:00:00+08:00', TPE), ['2026-10'], 'ends at midnight');
    assert.deepEqual(monthsOf('2026-10-31T22:00', '2026-11-01T01:00', 'America/New_York'), ['2026-10', '2026-11'], 'on its clock');
  });

  test('without a usable end, the start month', () => {
    assert.deepEqual(monthsOf('2026-10-10', undefined, TPE), ['2026-10']);
    assert.deepEqual(monthsOf('2026-10-10', 'soon', TPE), ['2026-10']);
    assert.deepEqual(monthsOf('2026-10-10', '2026-09-01', TPE), ['2026-10']);
  });
});

describe('writing clears every month an event was or is in', () => {
  async function cached() {
    for (const m of ['2026-09', '2026-10', '2026-11', '2026-12']) {
      await db.doc(`calendarCache/C1_${m}`).set({ cid: 'C1', month: m, events: [] });
    }
  }
  const left = async () =>
    (await db.collection('calendarCache').get()).docs.map((x) => x.get('month') as string).sort();

  test('editing an event spanning Sep 30–Oct 2 clears both months', async () => {
    await church();
    const { google } = fakeGoogle();
    await connect(google);
    await cached();
    await calendarWrite({ ...deps, google, config }, caller('pastor'), {
      churchId: 'C1',
      op: 'upsert',
      previous: { start: '2026-09-30', end: '2026-10-03' },
      event: { id: 'e1', title: '退修會', start: '2026-09-30', end: '2026-10-03', allDay: true },
    });
    assert.deepEqual(await left(), ['2026-11', '2026-12']);
  });

  test('moving a spanning event clears where it was and where it is', async () => {
    await church();
    const { google } = fakeGoogle();
    await connect(google);
    await cached();
    await calendarWrite({ ...deps, google, config }, caller('pastor'), {
      churchId: 'C1',
      op: 'upsert',
      previous: { start: '2026-09-30T20:00:00+08:00', end: '2026-10-01T02:00:00+08:00' },
      event: { id: 'e1', title: '守夜禱告', start: '2026-12-01T20:00:00+08:00', end: '2026-12-01T22:00:00+08:00', allDay: false },
    });
    assert.deepEqual(await left(), ['2026-11']);
  });

  test('deleting an event spanning Sep 30–Oct 2 clears both months', async () => {
    await church();
    const { google } = fakeGoogle();
    await connect(google);
    await cached();
    await calendarWrite({ ...deps, google, config }, caller('pastor'), {
      churchId: 'C1',
      op: 'delete',
      eventId: 'gone',
      event: { start: '2026-09-30', end: '2026-10-03' },
    });
    assert.deepEqual(await left(), ['2026-11', '2026-12']);
  });

  test('a delete also clears where Google says the event was', async () => {
    await church();
    const { google } = fakeGoogle();
    await connect(google);
    await cached();
    // e1 is 10/10 on Google; an older client sends no event at all.
    await calendarWrite({ ...deps, google, config }, caller('pastor'), { churchId: 'C1', op: 'delete', eventId: 'e1' });
    assert.deepEqual(await left(), ['2026-09', '2026-11', '2026-12']);
  });
});

describe('calendar webhooks', () => {
  const HOOK = 'https://n8n.example/hook';

  async function withHook(events = { calendar: true, roster: false }) {
    await church();
    const { google } = fakeGoogle();
    await connect(google);
    const f = fakeFetch({ [HOOK]: { status: 200 } });
    const d = { ...deps, fetch: f.fetch, google, config };
    await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK, events });
    await db.doc('churches/C1').update({ name: '恩典堂' });
    await db.doc('churches/C1/members/editor').update({ name: '林同工' });
    const sent = () => f.requests.map((r) => ({ event: r.headers['x-martha-event'], body: JSON.parse(r.body) }));
    return { d, sent };
  }

  test('created and updated, after Google has them, with the editor’s name', async () => {
    const { d, sent } = await withHook();
    const event = { title: '小組聚會', start: '2026-10-20T19:00:00+08:00', end: '2026-10-20T21:00:00+08:00', allDay: false, location: '2F' };
    await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event });
    await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event: { ...event, id: 'new-1', title: '小組聚會（改時間）' } });
    assert.deepEqual(sent()[0], {
      event: 'calendar.created',
      body: {
        action: 'created',
        source: 'martha',
        churchId: 'C1',
        churchName: '恩典堂',
        timeZone: 'Asia/Taipei',
        id: 'new-1',
        title: '小組聚會',
        allDay: false,
        start: '2026-10-20T19:00:00+08:00',
        end: '2026-10-20T21:00:00+08:00',
        location: '2F',
        description: '',
        groups: [{ key: 'church', name: '恩典堂' }],
        link: 'https://calendar.google.com/event?eid=new-1',
        actorUid: 'editor',
        actorName: '林同工',
      },
    });
    assert.equal(sent()[1].event, 'calendar.updated');
    assert.equal(sent()[1].body.action, 'updated');
    assert.equal(sent()[1].body.title, '小組聚會（改時間）');
  });

  test('an all-day event ends on its last day', async () => {
    const { d, sent } = await withHook();
    await calendarWrite(d, caller('pastor'), {
      churchId: 'C1',
      op: 'upsert',
      event: { title: '退修會', start: '2026-10-10', end: '2026-10-13', allDay: true },
    });
    assert.equal(sent()[0].body.start, '2026-10-10');
    assert.equal(sent()[0].body.end, '2026-10-12');
  });

  test('deleted sends what the event was before', async () => {
    const { d, sent } = await withHook();
    await calendarWrite(d, caller('pastor'), { churchId: 'C1', op: 'delete', eventId: 'e1', event: { start: '2026-10-10' } });
    assert.equal(sent()[0].event, 'calendar.deleted');
    assert.equal(sent()[0].body.action, 'deleted');
    assert.equal(sent()[0].body.title, '同工會');
    assert.equal(sent()[0].body.allDay, true);
    assert.equal(sent()[0].body.end, '2026-10-10');
  });

  test('nothing is sent when calendar notices are off', async () => {
    const { d, sent } = await withHook({ calendar: false, roster: true });
    await calendarWrite(d, caller('pastor'), { churchId: 'C1', op: 'upsert', event: { title: 'x', start: '2026-10-10', end: '2026-10-11', allDay: true } });
    assert.equal(sent().length, 0);
  });

  test('a failing webhook does not fail the edit', async () => {
    await church();
    const { google } = fakeGoogle();
    await connect(google);
    const f = fakeFetch({ [HOOK]: { status: 500 } });
    const d = { ...deps, fetch: f.fetch, google, config };
    await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK, events: { calendar: true } });
    const r = await calendarWrite(d, caller('pastor'), { churchId: 'C1', op: 'upsert', event: { title: 'x', start: '2026-10-10', end: '2026-10-11', allDay: true } });
    assert.equal(r.event!.id, 'new-1');
    assert.equal((await db.doc('churches/C1/settings/webhook').get()).get('lastDelivery.status'), 500);
  });

  test('a suspended church sends nothing', async () => {
    const { d, sent } = await withHook();
    await db.doc('churches/C1').update({ status: 'suspended' });
    await rejectsWith(
      calendarWrite(d, caller('pastor'), { churchId: 'C1', op: 'upsert', event: { title: 'x', start: '2026-10-10', end: '2026-10-11', allDay: true } }),
      'churchClosed',
    );
    assert.equal(await notify(d, 'C1', 'calendar.created', {}), null);
    assert.equal(sent().length, 0);
  });
});

describe("a group's events (#84)", () => {
  async function withLead() {
    await church();
    await db.doc('churches/C1/members/staff').update({ leadMinistries: ['worship'] });
    const { google, events } = fakeGoogle();
    await connect(google);
    return Object.assign({ ...deps, google, config }, { events });
  }
  const at = { start: '2026-10-17T19:00:00+08:00', end: '2026-10-17T21:00:00+08:00', allDay: false };

  test("its 負責人 makes, changes and deletes the group's events, kept in Google with the event", async () => {
    const d = await withLead();
    const { event } = await calendarWrite(d, caller('staff'), {
      churchId: 'C1', op: 'upsert', event: { title: '敬拜團練習', group: 'ministry:worship', ...at },
    });
    assert.equal(event?.group, 'ministry:worship');
    const id = event!.id!;
    await calendarWrite(d, caller('staff'), {
      churchId: 'C1', op: 'upsert', event: { id, title: '敬拜團練習（改）', group: 'ministry:worship', ...at },
    });
    assert.equal((await d.google.get('t', 'cal-1', id))?.title, '敬拜團練習（改）');
    await calendarWrite(d, caller('staff'), { churchId: 'C1', op: 'delete', eventId: id, event: at });
    assert.equal((await d.google.get('t', 'cal-1', id))?.cancelled, true);
  });

  test("not the church's events, nor giving theirs to the church", async () => {
    const d = await withLead();
    await rejectsWith(
      calendarWrite(d, caller('staff'), { churchId: 'C1', op: 'upsert', event: { title: '聖誕晚會', ...at } }),
      'permissionDenied',
    );
    // e1 is the church's: made in Google, with no group.
    await rejectsWith(
      calendarWrite(d, caller('staff'), {
        churchId: 'C1', op: 'upsert', event: { id: 'e1', title: '同工會', group: 'ministry:worship', start: '2026-10-10', end: '2026-10-11', allDay: true },
      }),
      'permissionDenied',
    );
    await rejectsWith(calendarWrite(d, caller('staff'), { churchId: 'C1', op: 'delete', eventId: 'e1', event: at }), 'permissionDenied');
    const { event } = await calendarWrite(d, caller('staff'), {
      churchId: 'C1', op: 'upsert', event: { title: '敬拜團練習', group: 'ministry:worship', ...at },
    });
    await rejectsWith(
      calendarWrite(d, caller('staff'), { churchId: 'C1', op: 'upsert', event: { id: event!.id, title: '敬拜團練習', group: '', ...at } }),
      'permissionDenied',
    );
    // 行政 may.
    await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event: { id: event!.id, title: '全教會練習', group: '', ...at } });
    assert.equal((await d.google.get('t', 'cal-1', event!.id!))?.group || '', '');
  });

  test("an event's color is Google's colorId, kept by an edit that sends none and cleared by null", async () => {
    const d = await withLead();
    const { event } = await calendarWrite(d, caller('editor'), {
      churchId: 'C1', op: 'upsert', event: { title: '同工會', colorId: '7', ...at },
    });
    assert.equal(event?.colorId, '7');
    const id = event!.id!;
    await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event: { id, title: '同工會（改）', ...at } });
    assert.equal((await d.google.get('t', 'cal-1', id))?.colorId, '7', 'an older app keeps it');
    const { event: grey } = await calendarWrite(d, caller('editor'), {
      churchId: 'C1', op: 'upsert', event: { id, title: '同工會', colorId: null, ...at },
    });
    assert.equal(grey?.colorId, undefined);
    await rejectsWith(
      calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event: { id, title: '同工會', colorId: 'red' as never, ...at } }),
      'unknown',
    );
  });

  test('an edit from an older app, which sends no group, keeps whose the event is', async () => {
    const d = await withLead();
    const { event } = await calendarWrite(d, caller('staff'), {
      churchId: 'C1', op: 'upsert', event: { title: '敬拜團練習', group: 'ministry:worship', ...at },
    });
    await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event: { id: event!.id, title: '敬拜團練習（改）', ...at } });
    assert.equal((await d.google.get('t', 'cal-1', event!.id!))?.group, 'ministry:worship');
    // Nor does it let a 負責人 give theirs away.
    await calendarWrite(d, caller('staff'), { churchId: 'C1', op: 'upsert', event: { id: event!.id, title: '敬拜團練習', ...at } });
    assert.equal((await d.google.get('t', 'cal-1', event!.id!))?.group, 'ministry:worship');
    // A new one with none is the church's, which a 負責人 may not make.
    const { event: made } = await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event: { title: '聖誕晚會', ...at } });
    assert.equal(made?.group, undefined);
  });

  test('a day of a recurring event given to a group stays that day alone, unless the person asks for all its days', async () => {
    const d = await withLead();
    const day = (n: number) => ({
      id: `s1_202610${n}`, title: '禱告會', recurringEventId: 's1',
      start: `2026-10-${n}T19:00:00+08:00`, end: `2026-10-${n}T20:00:00+08:00`, allDay: false,
    });
    d.events.push({ id: 's1', title: '禱告會', start: '2026-10-07T19:00:00+08:00', end: '2026-10-07T20:00:00+08:00' }, day(14), day(21));
    // No scope (an older app), or this day: the series is left as it is.
    await calendarWrite(d, caller('editor'), {
      churchId: 'C1', op: 'upsert', event: { ...day(14), group: 'ministry:worship' },
    });
    assert.equal((await d.google.get('t', 'cal-1', 's1'))?.group, undefined);
    assert.equal((await d.google.get('t', 'cal-1', 's1_20261014'))?.group, 'ministry:worship');
    assert.equal((await d.google.get('t', 'cal-1', 's1_20261021'))?.group, undefined);
    await calendarWrite(d, caller('editor'), {
      churchId: 'C1', op: 'upsert', scope: 'this', event: { ...day(21), group: 'ministry:youth' },
    });
    assert.equal((await d.google.get('t', 'cal-1', 's1'))?.group, undefined);
    // All its days: the series, and the days that were not changed on their own.
    await calendarWrite(d, caller('editor'), {
      churchId: 'C1', op: 'upsert', scope: 'all', event: { ...day(21), group: 'ministry:worship' },
    });
    assert.equal((await d.google.get('t', 'cal-1', 's1'))?.group, 'ministry:worship');
    assert.equal((await d.google.get('t', 'cal-1', 's1_20261021'))?.group, 'ministry:worship', 'the day asked for, changed on its own before');
    // Its 負責人 gives it back to the church? Not theirs to give.
    await rejectsWith(
      calendarWrite(d, caller('staff'), { churchId: 'C1', op: 'upsert', scope: 'all', event: { ...day(21), group: '' } }),
      'permissionDenied',
    );
  });

  test('all the days of a recurring event: name, location and time change on the series; a day changed on its own keeps what it has', async () => {
    const d = await withLead();
    const day = (n: number, extra = {}) => ({
      id: `s1_202610${n}`, title: '禱告會', recurringEventId: 's1', originalStart: `2026-10-${n}T19:00:00+08:00`,
      start: `2026-10-${n}T19:00:00+08:00`, end: `2026-10-${n}T20:00:00+08:00`, allDay: false, ...extra,
    });
    d.events.push({ id: 's1', title: '禱告會', start: '2026-10-07T19:00:00+08:00', end: '2026-10-07T20:00:00+08:00', allDay: false }, day(14), day(21), day(28));
    // 10/21 was moved to the afternoon on its own.
    await calendarWrite(d, caller('editor'), {
      churchId: 'C1', op: 'upsert', event: { ...day(21), start: '2026-10-21T15:00:00', end: '2026-10-21T16:00:00' },
    });
    // 10/14 asked to be 20:00–21:30, 晨禱, for all its days.
    const { event } = await calendarWrite(d, caller('editor'), {
      churchId: 'C1', op: 'upsert', scope: 'all',
      event: { ...day(14), title: '晨禱', location: '副堂', start: '2026-10-14T20:00:00', end: '2026-10-14T21:30:00' },
    });
    assert.equal(event?.title, '晨禱');
    assert.equal(event?.start, '2026-10-14T20:00:00+08:00');
    assert.equal(event?.id, 's1_20261014', 'the day itself, not a new one');
    const main = await d.google.get('t', 'cal-1', 's1');
    const ms = (t: string | undefined) => Date.parse(t!);
    assert.deepEqual([main?.title, main?.location, ms(main?.start)], ['晨禱', '副堂', ms('2026-10-07T20:00:00+08:00')]);
    const later = await d.google.get('t', 'cal-1', 's1_20261028');
    assert.deepEqual(
      [later?.title, later?.location, ms(later?.start), ms(later?.end)],
      ['晨禱', '副堂', ms('2026-10-28T20:00:00+08:00'), ms('2026-10-28T21:30:00+08:00')],
    );
    const alone = await d.google.get('t', 'cal-1', 's1_20261021');
    assert.deepEqual([alone?.title, ms(alone?.start)], ['禱告會', ms('2026-10-21T15:00:00+08:00')], 'changed on its own: kept');
  });

  test('a 負責人 asking for all the days of a series that is not theirs gets only the day', async () => {
    const d = await withLead();
    const day = (n: number) => ({
      id: `s1_202610${n}`, title: '禱告會', recurringEventId: 's1', group: 'ministry:worship',
      start: `2026-10-${n}T19:00:00+08:00`, end: `2026-10-${n}T20:00:00+08:00`, allDay: false,
    });
    // The series is the youth's, a day of it worship's.
    d.events.push({ id: 's1', title: '禱告會', group: 'ministry:youth', start: '2026-10-07T19:00:00+08:00', end: '2026-10-07T20:00:00+08:00' }, day(14), day(21));
    const { event } = await calendarWrite(d, caller('staff'), {
      churchId: 'C1', op: 'upsert', scope: 'all', event: { ...day(14), title: '敬拜禱告會', group: 'ministry:worship' },
    });
    assert.equal(event?.title, '敬拜禱告會');
    assert.equal((await d.google.get('t', 'cal-1', 's1'))?.title, '禱告會', 'the series is not theirs');
    assert.equal((await d.google.get('t', 'cal-1', 's1_20261021'))?.title, '禱告會');
    // Nor may they delete all of it.
    await calendarWrite(d, caller('staff'), { churchId: 'C1', op: 'delete', scope: 'all', eventId: 's1_20261014', event: { ...day(14) } });
    assert.equal((await d.google.get('t', 'cal-1', 's1_20261014'))?.cancelled, true);
    assert.equal((await d.google.get('t', 'cal-1', 's1'))?.cancelled, undefined);
    assert.equal((await d.google.get('t', 'cal-1', 's1_20261021'))?.cancelled, undefined);
  });

  /** A weekly 禱告會 (s1) on 10/7, with its days [days] in October, all of [group]; each day with a roster. */
  async function prayerSeries(d: Awaited<ReturnType<typeof withLead>>, group: string, days: number[]) {
    const day = (n: number) => ({
      id: `s1_202610${n}`, title: '禱告會', recurringEventId: 's1', group,
      start: `2026-10-${n}T19:00:00+08:00`, end: `2026-10-${n}T20:00:00+08:00`, allDay: false,
    });
    d.events.push({ id: 's1', title: '禱告會', group, start: '2026-10-07T19:00:00+08:00', end: '2026-10-07T20:00:00+08:00', allDay: false });
    for (const n of days) {
      d.events.push(day(n));
      await db.doc(`churches/C1/rosters/ev_s1_202610${n}`).set({
        kind: 'event', eventId: `s1_202610${n}`, title: '禱告會', dateKey: `2026-10-${n}`, endDateKey: `2026-10-${n}`,
        duties: [], events: [], group, calendarId: 'cal-1', recurringEventId: 's1', originalStart: day(n).start,
      });
    }
    return day;
  }
  const rosterGroup = async (n: number) => (await db.doc(`churches/C1/rosters/ev_s1_202610${n}`).get()).get('group') as string | undefined;

  test("all the days of a recurring event given to another group takes the rosters of its other days along at once", async () => {
    const d = await withLead();
    const day = await prayerSeries(d, 'ministry:worship', [14, 21, 28]);
    // 10/14 only: its roster, not the others.
    await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', event: { ...day(14), group: 'ministry:youth' } });
    assert.equal(await rosterGroup(14), 'ministry:youth');
    assert.equal(await rosterGroup(28), 'ministry:worship', 'this day alone');
    // 10/14 asked again for all its days: the series goes with it.
    await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', scope: 'all', event: { ...day(14), group: 'ministry:youth' } });
    assert.equal(await rosterGroup(28), 'ministry:youth', 'before any sync, so worship no longer arranges 10/28');
    // 10/21 given to the church's prayer team, all its days.
    await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', scope: 'all', event: { ...day(21), group: 'ministry:prayer' } });
    assert.equal(await rosterGroup(21), 'ministry:prayer');
    assert.equal(await rosterGroup(28), 'ministry:prayer');
    assert.equal(await rosterGroup(14), 'ministry:youth', 'changed on its own, it stays as Google has it');
    assert.equal((await d.google.get('t', 'cal-1', 's1_20261014'))?.group, 'ministry:youth');
  });

  test('all the days renamed: every roster still to come takes the new title', async () => {
    const d = await withLead();
    const day = await prayerSeries(d, 'ministry:worship', [14, 28]);
    await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'upsert', scope: 'all', event: { ...day(14), title: '晨禱' } });
    const title = async (n: number) => (await db.doc(`churches/C1/rosters/ev_s1_202610${n}`).get()).get('title');
    assert.equal(await title(14), '晨禱');
    assert.equal(await title(28), '晨禱');
  });

  test("a 負責人 of two groups giving all the days to another group of theirs takes the series and its rosters along", async () => {
    const d = await withLead();
    await db.doc('churches/C1/members/staff').update({ leadMinistries: ['worship', 'youth'] });
    const day = await prayerSeries(d, 'ministry:worship', [14, 28]);
    await calendarWrite(d, caller('staff'), { churchId: 'C1', op: 'upsert', scope: 'all', event: { ...day(14), group: 'ministry:youth' } });
    assert.equal((await d.google.get('t', 'cal-1', 's1'))?.group, 'ministry:youth');
    assert.equal(await rosterGroup(28), 'ministry:youth');
  });

  test('this day and the following: the series ends before it and a new one goes on, with the rosters', async () => {
    const d = await withLead();
    const day = await prayerSeries(d, 'ministry:worship', [14, 21, 28]);
    const first = (e: Record<string, unknown>) => ({ ...e, originalStart: e.start });
    const { event } = await calendarWrite(d, caller('editor'), {
      churchId: 'C1', op: 'upsert', scope: 'following',
      event: first({ ...day(21), title: '晨禱', start: '2026-10-21T20:00:00', end: '2026-10-21T21:00:00' }),
    });
    assert.match(event!.id!, /^s1_R/);
    assert.equal(event?.title, '晨禱');
    assert.equal(event?.start, '2026-10-21T20:00:00+08:00');
    assert.notEqual(event?.recurringEventId, 's1');
    assert.equal((await d.google.get('t', 'cal-1', 's1_20261014'))?.title, '禱告會', 'before it: as it was');
    assert.equal((await d.google.get('t', 'cal-1', 's1_20261021'))?.cancelled, true, 'of the old series');
    const moved = d.events.find((e) => e.recurringEventId === event?.recurringEventId && e.start.startsWith('2026-10-28'));
    assert.equal(moved?.title, '晨禱', 'a day after it follows the new series');
    const titles = async () =>
      (await db.collection('churches/C1/rosters').get()).docs.map((r) => `${r.get('dateKey')} ${r.get('title')} ${r.get('recurringEventId')}`).sort();
    assert.deepEqual(await titles(), [
      '2026-10-14 禱告會 s1',
      `2026-10-21 晨禱 ${event?.recurringEventId}`,
      `2026-10-28 晨禱 ${event?.recurringEventId}`,
    ]);
  });

  test('deleting all the days of a series cancels it and its rosters; this and the following ends it before the day', async () => {
    const d = await withLead();
    const day = await prayerSeries(d, 'ministry:worship', [14, 21, 28]);
    await calendarWrite(d, caller('editor'), {
      churchId: 'C1', op: 'delete', scope: 'following', eventId: 's1_20261021', event: { ...day(21), originalStart: day(21).start },
    });
    assert.equal((await d.google.get('t', 'cal-1', 's1_20261014'))?.cancelled, undefined);
    assert.equal((await d.google.get('t', 'cal-1', 's1_20261021'))?.cancelled, true);
    assert.equal((await d.google.get('t', 'cal-1', 's1_20261028'))?.cancelled, true);
    const cancelled = async (n: number) => (await db.doc(`churches/C1/rosters/ev_s1_202610${n}`).get()).get('cancelledAt') !== undefined;
    assert.deepEqual([await cancelled(14), await cancelled(21), await cancelled(28)], [false, true, true]);
    await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'delete', scope: 'all', eventId: 's1_20261014', event: day(14) });
    assert.equal((await d.google.get('t', 'cal-1', 's1'))?.cancelled, true);
    assert.equal(await cancelled(14), true);
  });

  test('deleting with no scope, or this day, deletes the day only', async () => {
    const d = await withLead();
    const day = await prayerSeries(d, 'ministry:worship', [14, 21]);
    await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'delete', eventId: 's1_20261014', event: day(14) });
    assert.equal((await d.google.get('t', 'cal-1', 's1_20261014'))?.cancelled, true);
    assert.equal((await d.google.get('t', 'cal-1', 's1_20261021'))?.cancelled, undefined);
    assert.equal((await d.google.get('t', 'cal-1', 's1'))?.cancelled, undefined);
  });

  test("a 負責人 undoing a delete takes back only their group's roster", async () => {
    const d = await withLead();
    await db.doc('churches/C1/rosters/ev_gone').set({
      kind: 'event', eventId: 'gone', title: '同工會', dateKey: '2026-10-17', endDateKey: '2026-10-17', duties: [], events: [],
      cancelledAt: new Date(),
    });
    await rejectsWith(
      calendarWrite(d, caller('staff'), {
        churchId: 'C1', op: 'upsert', event: { title: '同工會', group: 'ministry:worship', ...at }, restoreRosterOf: 'gone',
      }),
      'permissionDenied',
    );
    assert.ok((await db.doc('churches/C1/rosters/ev_gone').get()).exists, 'still there for the admin to undo');
    await db.doc('churches/C1/rosters/ev_gone').update({ group: 'ministry:worship' });
    const { event } = await calendarWrite(d, caller('staff'), {
      churchId: 'C1', op: 'upsert', event: { title: '敬拜團練習', group: 'ministry:worship', ...at }, restoreRosterOf: 'gone',
    });
    assert.ok((await db.doc(`churches/C1/rosters/ev_${event!.id}`).get()).exists);
  });

  test("a roster a 負責人 made saying their group, for an event that is not, is removed", async () => {
    const d = await withLead();
    const make = async (id: string, eventId: string) => {
      const at = db.doc(`churches/C1/rosters/${id}`);
      await at.set({ kind: 'event', eventId, title: '活動', dateKey: '2026-10-10', endDateKey: '2026-10-10', duties: [], events: [], group: 'ministry:worship' });
      return at.get();
    };
    // e1 is the church's.
    await checkEventRosterGroup(d, 'C1', await make('ev_e1', 'e1'), 'staff');
    assert.equal((await db.doc('churches/C1/rosters/ev_e1').get()).exists, false);

    const { event } = await calendarWrite(d, caller('staff'), {
      churchId: 'C1', op: 'upsert', event: { title: '敬拜團練習', group: 'ministry:worship', ...at },
    });
    await checkEventRosterGroup(d, 'C1', await make(`ev_${event!.id}`, event!.id!), 'staff');
    assert.ok((await db.doc(`churches/C1/rosters/ev_${event!.id}`).get()).exists, 'their own');
    // 行政, and the backend, may say any group.
    await checkEventRosterGroup(d, 'C1', await make('ev_e1', 'e1'), 'editor');
    await checkEventRosterGroup(d, 'C1', await make('ev_e1', 'e1'), undefined);
    assert.ok((await db.doc('churches/C1/rosters/ev_e1').get()).exists);

    // Its trigger is retried: a calendar no longer connected has nothing to
    // check it against, and must not fail it again and again.
    await db.doc('calendarTokens/C1').delete();
    await checkEventRosterGroup(d, 'C1', await make('ev_e1', 'e1'), 'staff');
    assert.ok((await db.doc('churches/C1/rosters/ev_e1').get()).exists);
  });

  test("its roster carries the group, so the group's 負責人 may arrange it", async () => {
    const d = await withLead();
    await db.doc('churches/C1/rosters/ev_e1').set({
      kind: 'event', eventId: 'e1', title: '同工會', dateKey: '2026-10-10', endDateKey: '2026-10-10', duties: [], events: [],
    });
    await calendarWrite(d, caller('editor'), {
      churchId: 'C1', op: 'upsert', event: { id: 'e1', title: '同工會', group: 'service:sunday', start: '2026-10-10', end: '2026-10-11', allDay: true },
    });
    assert.equal((await db.doc('churches/C1/rosters/ev_e1').get()).get('group'), 'service:sunday');
    await calendarWrite(d, caller('editor'), {
      churchId: 'C1', op: 'upsert', event: { id: 'e1', title: '同工會', group: '', start: '2026-10-10', end: '2026-10-11', allDay: true },
    });
    assert.equal((await db.doc('churches/C1/rosters/ev_e1').get()).get('group'), undefined, "the church's again");
  });
});

describe('the admins hear the calendar link broke (#122c)', () => {
  async function adminsWithPhones() {
    await church();
    await db.doc('users/pastor').set({ name: 'pastor', fcm: { phone: 'tok-pastor' } });
    await db.doc('users/staff').set({ name: 'staff', fcm: { phone: 'tok-staff' } });
    await db.doc('users/other').set({ name: 'other', fcm: { phone: 'tok-other' } });
    const p = fakePush();
    const f = fakeGoogle();
    return { f, sent: p.sent, d: { ...deps, google: f.google, config, messaging: p.messaging, appUrl: 'https://app.example' } };
  }
  const notified = async (uid: string) => (await db.collection(`users/${uid}/notifications`).get()).docs.map((n) => n.data());

  test("this church's admins only, once, with the page to reconnect on", async () => {
    const { f, sent, d } = await adminsWithPhones();
    await connect(f.google);
    f.revokeAll();
    assert.equal(await calendarAccess(d, 'C1'), null);
    assert.deepEqual(
      sent.map((s) => [s.tokens, s.title, s.body, s.link]),
      [[['tok-pastor'], 'Google 日曆連結已中斷', '點一下重新連結', '/c/C1?to=%2Fme%2Fcalendar']],
    );
    const [item] = await notified('pastor');
    assert.deepEqual([item.cid, item.kind, item.title, item.link], ['C1', 'calendar', 'Google 日曆連結已中斷', '/me/calendar']);
    assert.deepEqual(await notified('staff'), []);

    // Every later sync, and someone opening the calendar, finds it still broken: nothing more.
    await calendarAccess(d, 'C1');
    await rejectsWith(calendarList(d, caller('pastor'), { churchId: 'C1' }), 'unknown');
    assert.equal(sent.length, 1);
  });

  test('two runs finding it broken at the same moment tell once', async () => {
    const { f, sent, d } = await adminsWithPhones();
    await connect(f.google);
    f.revokeAll();
    await Promise.all([calendarAccess(d, 'C1'), calendarAccess(d, 'C1'), calendarAccess(d, 'C1')]);
    assert.equal(sent.length, 1);
  });

  test('connecting again and breaking again tells again', async () => {
    const { f, sent, d } = await adminsWithPhones();
    await connect(f.google);
    f.revokeAll();
    await calendarAccess(d, 'C1');
    const g = fakeGoogle();
    await connect(g.google);
    g.revokeAll();
    await calendarAccess({ ...d, google: g.google }, 'C1');
    assert.equal(sent.length, 2);
  });

  test('an admin who muted it gets it in the list only', async () => {
    const { f, sent, d } = await adminsWithPhones();
    await db.doc('churches/C1/members/pastor').update({ 'notificationPrefs.muted': ['calendar'] });
    await connect(f.google);
    f.revokeAll();
    await calendarAccess(d, 'C1');
    assert.equal(sent.length, 0);
    assert.equal((await notified('pastor')).length, 1);
  });

  test('without a way to push, the church is still marked and nothing breaks', async () => {
    const { f } = await adminsWithPhones();
    await connect(f.google);
    f.revokeAll();
    assert.equal(await calendarAccess({ ...deps, google: f.google, config }, 'C1'), null);
    assert.equal((await db.doc('churches/C1/settings/calendar').get()).get('needsReconnect'), true);
  });
});

describe('每人每週紀錄', () => {
  test('making or changing an event is recorded for who wrote it', async () => {
    await church();
    const { google } = fakeGoogle();
    await connect(google);
    await db.doc('churches/C1/rosters/ev_e1').set({
      kind: 'event', eventId: 'e1', title: '同工會', dateKey: '2026-10-10', endDateKey: '2026-10-10', duties: [], events: [],
    });
    const d = { ...deps, google, config };
    await calendarWrite(d, caller('editor'), {
      churchId: 'C1', op: 'upsert', event: { id: 'e1', title: '同工會', start: '2026-10-16T19:00', end: '2026-10-16T21:30', allDay: false },
    });
    assert.deepEqual(await actsOf('editor'), { edit: ['C1'] });
  });
});
