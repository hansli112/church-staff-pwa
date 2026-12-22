import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { beforeEach, describe, test } from 'node:test';

import { Timestamp } from 'firebase-admin/firestore';

import { calendarWrite, type CalDeps, type OAuthConfig } from '../src/calendar.js';
import { memoryGoogle } from '../src/memoryGoogle.js';
import { seal } from '../src/sealing.js';
import { webhookSave } from '../src/webhook.js';
import { sendWeeklyNow, sendWeeklyRosters } from '../src/weeklyRoster.js';
import { caller, clearFirestore, db, deps, fakeFetch, rejectsWith, seedChurch, setNow, type FakeResponse, type SeenRequest } from './support.js';

const HOOK = 'https://n8n.example/webhook/abc';
const key = randomBytes(32).toString('base64');
const config: OAuthConfig = { clientId: '', clientSecret: '', redirectUri: '', appUrl: '', tokenKey: key };

/** Monday 23 November 2026, 19:00 in Taipei. */
const MONDAY_7PM = new Date('2026-11-23T19:00:00+08:00');

function weeklyDeps(events = memoryGoogle().google, answer: FakeResponse = { status: 200 }) {
  const f = fakeFetch({ [HOOK]: answer });
  const d: CalDeps = { ...deps, fetch: f.fetch, secretKey: key, google: events, config };
  const bodies = () => f.requests.filter((r: SeenRequest) => r.headers['x-martha-event'] === 'roster.weekly').map((r) => JSON.parse(r.body));
  return { d, requests: f.requests, bodies };
}

async function church(cid = 'C1', extra: Record<string, unknown> = {}) {
  await seedChurch(cid, { pastor: 'admin', wu: 'staff', chou: 'staff', mei: 'staff' }, { name: '恩典之家', ...extra });
  await db.doc(`churches/${cid}/members/wu`).update({ name: '吳志誠' });
  await db.doc(`churches/${cid}/pendingMembers/hung`).set({ name: '洪志傑' });
  await db.doc(`churches/${cid}/settings/services`).set({
    services: [
      { id: 'sunday', name: '主日崇拜', weekday: 7, duties: ['司會', '司琴', '招待'], events: [], enabled: true },
      { id: 'prayer', name: '禱告會', weekday: 3, duties: ['司琴'], events: [], enabled: true },
      // Every other Saturday, from the 21st: not this week.
      { id: 'youth', name: '青年崇拜', weekday: 6, every: 2, startsOn: '2026-11-21', duties: ['司琴'], events: [], enabled: true },
    ],
    ids: ['sunday', 'prayer', 'youth'],
  });
}

async function rosters(cid = 'C1') {
  await db.doc(`churches/${cid}/rosters/2026-11-29_sunday`).set({
    type: 'sunday',
    dateKey: '2026-11-29',
    duties: [
      { role: '司會', people: ['吳志誠'], uids: { 吳志誠: 'wu' } },
      { role: '司琴', people: [], uids: {} },
      { role: '招待', people: ['洪志傑', '周志玲'], uids: { 洪志傑: 'hung', 周志玲: 'chou' } },
    ],
    events: [{ name: '感恩主日' }, { name: '聖餐', color: 1 }],
  });
  await db.doc(`churches/${cid}/rosters/2026-11-25_prayer`).set({
    type: 'prayer',
    dateKey: '2026-11-25',
    duties: [{ role: '司琴', people: [], uids: {} }],
    events: [],
    noService: true,
    noServiceReason: '聯合禱告',
  });
  // Last week's and next week's are not in it.
  for (const day of ['2026-11-22', '2026-12-06']) {
    await db.doc(`churches/${cid}/rosters/${day}_sunday`).set({
      type: 'sunday',
      dateKey: day,
      duties: [{ role: '司會', people: ['吳志誠'], uids: { 吳志誠: 'wu' } }],
      events: [],
    });
  }
}

async function weekly(d: CalDeps, cid = 'C1', weekly: Record<string, unknown> = {}) {
  await webhookSave(d, caller('pastor'), {
    churchId: cid,
    url: HOOK,
    events: { calendar: false, roster: false, weekly: true },
    weekly: { weekday: 1, hour: 19, skip: [], ...weekly },
  });
}

const settings = async (cid = 'C1') => (await db.doc(`churches/${cid}/settings/webhook`).get()).data();

beforeEach(async () => {
  await clearFirestore();
  setNow(MONDAY_7PM);
});

describe('每週服事表 settings', () => {
  test('saved with the URL, admins only; left out, what was set stays', async () => {
    await church();
    const { d } = weeklyDeps();
    await weekly(d, 'C1', { weekday: 5, hour: 8, skip: ['youth'] });
    let s = await settings();
    assert.deepEqual(s!.events, { calendar: false, roster: false, weekly: true });
    assert.deepEqual(s!.weekly, { weekday: 5, hour: 8, skip: ['youth'] });

    // An app from before 每週服事表 sends only the two switches.
    await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK, events: { calendar: true, roster: true } });
    s = await settings();
    assert.deepEqual(s!.events, { calendar: true, roster: true, weekly: true });
    assert.deepEqual(s!.weekly, { weekday: 5, hour: 8, skip: ['youth'] });

    await rejectsWith(
      webhookSave(d, caller('mei'), { churchId: 'C1', url: HOOK, events: { weekly: true }, weekly: { weekday: 1, hour: 19, skip: [] } }),
      'permissionDenied',
    );
  });

  test('a day, an hour or services that are not one are refused', async () => {
    await church();
    const { d } = weeklyDeps();
    for (const bad of [
      { weekday: 0, hour: 19, skip: [] },
      { weekday: 8, hour: 19, skip: [] },
      { weekday: 1, hour: 5, skip: [] },
      { weekday: 1, hour: 23, skip: [] },
      { weekday: 1, hour: 7.5, skip: [] },
      { weekday: 1, hour: 19, skip: [3] },
      { weekday: 1, hour: 19, skip: Array.from({ length: 21 }, (_, i) => `s${i}`) },
    ]) {
      await rejectsWith(
        webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK, events: { weekly: true }, weekly: bad }),
        'unknown',
      );
    }
  });
});

describe('每週服事表', () => {
  test('the next 7 days, each service day in date order, at the set day and hour on the church clock', async () => {
    await church();
    await rosters();
    await db.doc('churches/C1/shareSnapshots/sunday_2026-11').set({
      type: 'sunday',
      month: '2026-11',
      duties: ['司會', '招待'],
      days: [
        {
          date: '2026-11-29',
          duties: [
            { role: '司會', people: [{ name: '吳志誠', id: 'wu' }] },
            { role: '招待', people: [{ name: '林小美', id: 'lin' }, { name: '周志玲', id: 'chou' }] },
          ],
        },
      ],
      sharedAt: Timestamp.now(),
      by: 'pastor',
    });
    const google = memoryGoogle([
      { id: 'ev1', title: '聖誕詩歌練唱', allDay: false, start: '2026-11-28T07:00:00Z', end: '2026-11-28T09:00:00Z', link: 'https://calendar.google.com/event?eid=ev1' },
      { id: 'ev2', title: '感恩節聚餐', allDay: true, start: '2026-11-26', end: '2026-11-27' },
      { id: 'ev3', title: '下週的', allDay: true, start: '2026-11-30', end: '2026-12-01' },
    ]).google;
    await db.doc('calendarTokens/C1').set({ token: seal('refresh-good', key), calendarId: 'cal-1', connectedBy: 'pastor' });
    const { d, requests, bodies } = weeklyDeps(google);
    await weekly(d);

    assert.equal(await sendWeeklyRosters(d), 1);
    assert.equal(requests.length, 1);
    assert.equal(requests[0].headers['x-martha-event'], 'roster.weekly');
    assert.deepEqual(bodies()[0], {
      action: 'weekly',
      source: 'martha',
      churchId: 'C1',
      churchName: '恩典之家',
      timeZone: 'Asia/Taipei',
      from: '2026-11-23',
      to: '2026-11-29',
      services: [
        {
          date: '2026-11-25',
          serviceId: 'prayer',
          serviceName: '禱告會',
          noService: true,
          noServiceReason: '聯合禱告',
          events: [],
          theme: null,
          specialEvents: [],
          duties: [{ duty: '司琴', people: [] }],
        },
        {
          date: '2026-11-29',
          serviceId: 'sunday',
          serviceName: '主日崇拜',
          noService: false,
          events: ['感恩主日', '聖餐'],
          theme: '感恩主日',
          specialEvents: ['聖餐'],
          duties: [
            { duty: '司會', people: [{ name: '吳志誠', uid: 'wu' }] },
            { duty: '司琴', people: [] },
            // 林小美 taken off since the picture was shared; 洪志傑 has no account.
            { duty: '招待', people: [{ name: '洪志傑', uid: null }, { name: '周志玲', uid: 'chou' }], changed: true },
          ],
        },
      ],
      calendar: [
        {
          id: 'ev2',
          title: '感恩節聚餐',
          allDay: true,
          start: '2026-11-26',
          end: '2026-11-26',
          location: '',
          description: '',
          link: null,
        },
        {
          id: 'ev1',
          title: '聖誕詩歌練唱',
          allDay: false,
          start: '2026-11-28T15:00:00+08:00',
          end: '2026-11-28T17:00:00+08:00',
          location: '',
          description: '',
          link: 'https://calendar.google.com/event?eid=ev1',
        },
      ],
    });
    const last = (await settings())!.lastDelivery;
    assert.equal(last.event, 'roster.weekly');
    assert.equal(last.ok, true);
  });

  test('a church with no Google Calendar: its own events that week', async () => {
    await church();
    const { d, bodies } = weeklyDeps();
    await weekly(d);
    const event = { title: '感恩節聚餐', start: '2026-11-28T18:00:00', end: '2026-11-28T20:00:00', allDay: false, location: '副堂' };
    const { event: made } = await calendarWrite(d, caller('pastor'), { churchId: 'C1', op: 'upsert', event, appEvents: true });
    await calendarWrite(d, caller('pastor'), {
      churchId: 'C1', op: 'upsert', event: { title: '下週的', start: '2026-11-30', end: '2026-12-01', allDay: true }, appEvents: true,
    });
    assert.equal(await sendWeeklyRosters(d), 1);
    assert.deepEqual(bodies()[0].calendar, [
      {
        id: made!.id, title: '感恩節聚餐', allDay: false, start: '2026-11-28T18:00:00+08:00', end: '2026-11-28T20:00:00+08:00',
        location: '副堂', description: '', link: null,
      },
    ]);
  });

  test('the church’s own events out of reach: Google’s are still sent', async () => {
    await church();
    const { d, bodies } = weeklyDeps(
      memoryGoogle([{ id: 'ev1', title: '同工會', start: '2026-11-28', end: '2026-11-29', allDay: true }]).google,
    );
    await weekly(d);
    await db.doc('calendarTokens/C1').set({ token: seal('refresh-good', key), calendarId: 'cal-1', connectedBy: 'pastor' });
    const real = d.db;
    const partly = new Proxy(real, {
      get(_, key) {
        if (key === 'collection') {
          return (path: string) =>
            path.endsWith('/calendarEvents')
              ? { where: () => ({ get: () => Promise.reject(new Error('Firestore is out of reach')) }) }
              : real.collection(path);
        }
        const v = Reflect.get(real, key, real) as unknown;
        return typeof v === 'function' ? v.bind(real) : v;
      },
    });
    assert.equal(await sendWeeklyRosters({ ...d, db: partly }), 1);
    assert.deepEqual(bodies()[0].calendar.map((e: { title: string }) => e.title), ['同工會']);
  });

  test('once a week: not again that day, not at another hour or on another day', async () => {
    await church();
    const { d, requests } = weeklyDeps();
    await weekly(d);
    setNow(new Date('2026-11-23T18:00:00+08:00'));
    assert.equal(await sendWeeklyRosters(d), 0, 'an hour early');
    setNow(MONDAY_7PM);
    assert.equal(await sendWeeklyRosters(d), 1);
    assert.equal(await sendWeeklyRosters(d), 0, 'the same hour run again');
    setNow(new Date('2026-11-23T19:40:00+08:00'));
    assert.equal(await sendWeeklyRosters(d), 0);
    setNow(new Date('2026-11-24T19:00:00+08:00'));
    assert.equal(await sendWeeklyRosters(d), 0, 'Tuesday');
    // Saving again keeps what was sent: the hour moved later is not a second one.
    await weekly(d, 'C1', { hour: 21 });
    setNow(new Date('2026-11-23T21:00:00+08:00'));
    assert.equal(await sendWeeklyRosters(d), 0);
    setNow(new Date('2026-11-30T21:00:00+08:00'));
    assert.equal(await sendWeeklyRosters(d), 1, 'the next Monday');
    assert.equal(requests.length, 2);
  });

  test("on the church's own clock", async () => {
    await church('C1', { timeZone: 'America/Chicago' });
    const { d, bodies } = weeklyDeps();
    await weekly(d, 'C1', { weekday: 7, hour: 8 });
    // Sunday 29 November, 8:00 in Chicago, is 22:00 that day in Taipei.
    setNow(new Date('2026-11-29T08:00:00-06:00'));
    assert.equal(await sendWeeklyRosters(d), 1);
    assert.equal(bodies()[0].from, '2026-11-29');
    assert.equal(bodies()[0].to, '2026-12-05');
  });

  test('services not ticked are left out; with no calendar connected the calendar is empty', async () => {
    await church();
    await rosters();
    const { d, bodies } = weeklyDeps();
    await weekly(d, 'C1', { skip: ['prayer'] });
    await sendWeeklyRosters(d);
    const body = bodies()[0];
    assert.deepEqual(body.services.map((s: { serviceId: string }) => s.serviceId), ['sunday']);
    assert.equal(body.services[0].duties.some((x: { changed?: boolean }) => 'changed' in x), false, 'never shared: nothing marked');
    assert.deepEqual(body.calendar, []);
  });

  test('a service day without a roster yet is in it, every duty 待定', async () => {
    await church();
    const { d, bodies } = weeklyDeps();
    await weekly(d);
    await sendWeeklyRosters(d);
    assert.deepEqual(bodies()[0].services, [
      { date: '2026-11-25', serviceId: 'prayer', serviceName: '禱告會', noService: false, events: [], theme: null, specialEvents: [], duties: [{ duty: '司琴', people: [] }] },
      {
        date: '2026-11-29',
        serviceId: 'sunday',
        serviceName: '主日崇拜',
        noService: false,
        events: [],
        theme: null,
        specialEvents: [],
        duties: [
          { duty: '司會', people: [] },
          { duty: '司琴', people: [] },
          { duty: '招待', people: [] },
        ],
      },
    ]);
  });

  test('switched off, without a URL, or the church closed: nothing is sent', async () => {
    await church();
    await church('C2');
    await church('C3');
    const { d, requests } = weeklyDeps();
    await weekly(d, 'C1');
    await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK, events: { calendar: true, roster: true, weekly: false } });
    await weekly(d, 'C2');
    await db.doc('churches/C2').update({ status: 'suspended' });
    await weekly(d, 'C3');
    await webhookSave(d, caller('pastor'), { churchId: 'C3', url: null });
    assert.equal(await sendWeeklyRosters(d), 0);
    assert.equal(requests.length, 0);
  });
});

describe('立即發送', () => {
  const now = (d: CalDeps, who = 'pastor', cid = 'C1') => sendWeeklyNow(d, caller(who), { churchId: cid });
  const hook = async (cid = 'C1') => (await db.doc(`churches/${cid}/settings/webhook`).get()).data()!;

  test('the same 7 days from today on the church clock, whatever the day and hour; the delivery comes back', async () => {
    await church();
    await rosters();
    const { d, bodies } = weeklyDeps();
    await weekly(d, 'C1', { weekday: 5, hour: 8, skip: ['prayer'] });
    // Tuesday 24 November, 10:00 in Taipei: not the set day or hour.
    setNow(new Date('2026-11-24T10:00:00+08:00'));
    assert.deepEqual(await now(d), { ok: true, status: 200, error: null });
    const body = bodies()[0];
    assert.equal(body.action, 'weekly');
    assert.equal(body.from, '2026-11-24');
    assert.equal(body.to, '2026-11-30');
    assert.deepEqual(body.services.map((s: { serviceId: string }) => s.serviceId), ['sunday'], 'skip as set');
    const last = (await hook()).lastDelivery;
    assert.equal(last.event, 'roster.weekly');
    assert.equal(last.ok, true);
  });

  test('a failure comes back as it went: an HTTP status or a timeout', async () => {
    await church();
    const moved = weeklyDeps(undefined, { redirect: 'https://elsewhere.example/' });
    await weekly(moved.d);
    assert.deepEqual(await now(moved.d), { ok: false, status: 302, error: 'http' });
    const slow = weeklyDeps(undefined, { delayMs: 6000 });
    assert.deepEqual(await now(slow.d), { ok: false, status: null, error: 'timeout' });
  });

  test("leaves the weekly one alone: that day's still goes at its hour", async () => {
    await church();
    const { d, requests } = weeklyDeps();
    await weekly(d);
    setNow(new Date('2026-11-23T09:00:00+08:00'));
    await now(d);
    assert.equal((await hook()).weeklySentOn, undefined);
    setNow(MONDAY_7PM);
    assert.equal(await sendWeeklyRosters(d), 1);
    assert.equal(requests.length, 2);
  });

  test('admins of that church only', async () => {
    await church();
    await church('C2');
    const { d, requests } = weeklyDeps();
    await weekly(d);
    await weekly(d, 'C2');
    await rejectsWith(now(d, 'mei'), 'permissionDenied');
    await rejectsWith(sendWeeklyNow(d, null, { churchId: 'C1' }), 'permissionDenied');
    await db.doc('churches/C2/members/pastor').delete();
    await rejectsWith(now(d, 'pastor', 'C2'), 'permissionDenied');
    assert.equal(requests.length, 0);
  });

  test('switched off or without a URL: refused, nothing sent', async () => {
    await church();
    await church('C2');
    const { d, requests } = weeklyDeps();
    await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK, events: { calendar: true, roster: true, weekly: false } });
    await rejectsWith(now(d), 'unknown');
    await rejectsWith(now(d, 'pastor', 'C2'), 'unknown');
    assert.equal(requests.length, 0);
  });

  test('pressed again while one is on its way: refused, one sent; once it is back, again', async () => {
    await church();
    const { d, requests } = weeklyDeps(undefined, { status: 200, delayMs: 300 });
    await weekly(d);
    const first = now(d);
    while (requests.length === 0) await new Promise((r) => setTimeout(r, 10));
    await rejectsWith(now(d), 'conflict');
    assert.equal((await first).ok, true);
    assert.equal(requests.length, 1);
    assert.equal((await now(d)).ok, true);
    assert.equal(requests.length, 2);
  });

  test('one that never came back does not hold it for good', async () => {
    await church();
    const { d, requests } = weeklyDeps();
    await weekly(d);
    await db.doc('churches/C1/settings/webhook').update({ weeklyNowAt: Timestamp.fromMillis(Date.parse('2026-11-23T18:59:00+08:00')) });
    assert.equal((await now(d)).ok, true);
    assert.equal(requests.length, 1);
  });
});
