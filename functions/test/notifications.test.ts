import assert from 'node:assert/strict';
import { beforeEach, describe, test, type TestContext } from 'node:test';

import { Query } from 'firebase-admin/firestore';

import { sendReminders, type ReminderTiming } from '../src/notifications.js';
import { clearFirestore, db, fakePush, seedChurch } from './support.js';

const appUrl = 'https://app.example';

const now = () => new Date('2026-10-03T19:00:00+08:00'); // Saturday evening

async function church() {
  await seedChurch('C1', { pastor: 'admin', mei: 'staff', hao: 'staff' });
  await db.doc('churches/C1/settings/services').set({
    services: [{ id: 'sunday', name: '主日崇拜' }],
    ids: ['sunday'],
  });
  await db.doc('users/mei').set({ fcm: { phone: 'tok-mei', tablet: 'tok-mei-2' } });
  await db.doc('users/hao').set({ fcm: { phone: 'tok-hao' } });
}

const remindAt = (uid: string, reminderTiming: ReminderTiming) =>
  db.doc(`churches/C1/members/${uid}`).update({ 'notificationPrefs.reminderTiming': reminderTiming });

/** The day-before reminder, which these tests are about, for both staff. */
async function dayBeforeChurch() {
  await church();
  await remindAt('mei', 'dayBefore');
  await remindAt('hao', 'dayBefore');
}

const duties = (piano: string[], usher: string[]) => [
  { role: '司琴', people: piano, uids: Object.fromEntries(piano.map((n) => [n, n === '美玉' ? 'mei' : 'hao'])) },
  { role: '招待', people: usher, uids: Object.fromEntries(usher.map((n) => [n, n === '美玉' ? 'mei' : 'hao'])) },
];

beforeEach(clearFirestore);

describe('reminders', () => {
  test('an explicit same-name guest or missing UID binding never notifies the member with that name', async () => {
    await dayBeforeChurch();
    await db.doc('churches/C1/members/mei').update({ name: '美玉' });
    await db.doc('churches/C1/rosters/2026-10-04_sunday').set({
      type: 'sunday', dateKey: '2026-10-04', duties: [
        { role: '司琴', people: ['美玉'], uids: {} },
        { role: '敬拜', people: ['美玉'] },
        { role: '招待', people: ['志豪'], uids: { 志豪: 'hao' } },
      ],
    });
    const { sent, messaging } = fakePush();
    assert.equal(await sendReminders({ db, messaging, now, appUrl }), 1);
    assert.deepEqual(sent.map(({ tokens, body }) => ({ tokens, body })), [{ tokens: ['tok-hao'], body: '主日崇拜 招待' }]);
  });
  test('non-map UID fields cannot authorize a reminder recipient', async () => {
    await dayBeforeChurch();
    await db.doc('churches/C1/members/mei').update({ name: '0' });
    await db.doc('churches/C1/members/m').set({ uid: 'm', name: '0', role: 'staff' });
    await db.doc('users/m').set({ fcm: { phone: 'tok-m' } });
    await db.doc('churches/C1/rosters/2026-10-04_sunday').set({
      type: 'sunday', dateKey: '2026-10-04', duties: [
        { role: '司琴', people: ['0'], uids: ['mei'] },
        { role: '招待', people: ['0'], uids: 'm' },
      ],
    });
    const { sent, messaging } = fakePush();
    assert.equal(await sendReminders({ db, messaging, now, appUrl }), 0);
    assert.deepEqual(sent, []);
  });

  test('empty or path-shaped UID values are not identities and do not stop valid recipients', async () => {
    await dayBeforeChurch();
    await db.doc('churches/C1/rosters/2026-10-04_sunday').set({
      type: 'sunday', dateKey: '2026-10-04', duties: [
        { role: '司琴', people: ['美玉'], uids: { 美玉: '' } },
        { role: '敬拜', people: ['美玉'], uids: { 美玉: '/' } },
        { role: '招待', people: ['志豪'], uids: { 志豪: 'hao' } },
      ],
    });
    const { sent, messaging } = fakePush();
    assert.equal(await sendReminders({ db, messaging, now, appUrl }), 1);
    assert.deepEqual(sent.map(({ tokens, body }) => ({ tokens, body })), [{ tokens: ['tok-hao'], body: '主日崇拜 招待' }]);
  });

  test('each at the hour they picked, on the church\'s clock: not at 19:00 then', async () => {
    await dayBeforeChurch();
    await db.doc('churches/C1/members/mei').update({ 'notificationPrefs.reminderHour': 8 });
    await db.doc('churches/C1/rosters/2026-10-04_sunday').set({
      type: 'sunday', dateKey: '2026-10-04', duties: duties(['美玉'], ['志豪']),
    });
    const { sent, messaging } = fakePush();
    await sendReminders({ db, messaging, now: () => new Date('2026-10-03T08:00:00+08:00'), appUrl });
    assert.deepEqual(sent.map(({ tokens }) => tokens), [['tok-mei', 'tok-mei-2']], 'hers at 8');
    await sendReminders({ db, messaging, now, appUrl });
    assert.deepEqual(sent.map(({ tokens }) => tokens), [['tok-mei', 'tok-mei-2'], ['tok-hao']], 'his at 19, not hers again');
  });

  test('one message per person for tomorrow, listing their duties', async () => {
    await dayBeforeChurch();
    await db.doc('churches/C1/rosters/2026-10-04_sunday').set({
      type: 'sunday',
      dateKey: '2026-10-04',
      duties: duties(['美玉'], ['美玉', '志豪']),
    });
    await db.doc('churches/C1/rosters/2026-10-11_sunday').set({
      type: 'sunday',
      dateKey: '2026-10-11',
      duties: duties(['志豪'], []),
    });
    const { sent, messaging } = fakePush();

    await sendReminders({ db, messaging, now, appUrl });

    assert.equal(sent.length, 2);
    const mei = sent.find((s) => s.tokens.includes('tok-mei'))!;
    assert.equal(mei.body, '主日崇拜 司琴、招待');
  });

  test('an event’s roster is reminded of the day before it starts, by its title; a cancelled one is not', async () => {
    await dayBeforeChurch();
    await db.doc('churches/C1/rosters/ev_x1').set({
      kind: 'event',
      eventId: 'x1',
      title: '秋季退修會',
      dateKey: '2026-10-04',
      endDateKey: '2026-10-05',
      duties: duties(['美玉'], []),
    });
    await db.doc('churches/C1/rosters/ev_x2').set({
      kind: 'event',
      eventId: 'x2',
      title: '取消的活動',
      dateKey: '2026-10-04',
      endDateKey: '2026-10-04',
      duties: duties([], ['志豪']),
      cancelledAt: new Date(),
    });
    const { sent, messaging } = fakePush();
    await sendReminders({ db, messaging, now, appUrl });
    assert.deepEqual(sent.map((s) => [s.body, s.link]), [['秋季退修會 司琴', '/c/C1?to=%2Frosters%2Fevent%2Fx1']]);
  });

  test('one roster opens it; two, even on one day, open 首頁', async () => {
    await dayBeforeChurch();
    await db.doc('churches/C1/rosters/2026-10-04_sunday').set({ type: 'sunday', dateKey: '2026-10-04', duties: duties(['美玉'], ['志豪']) });
    await db.doc('churches/C1/rosters/ev_x1').set({
      kind: 'event', eventId: 'x1', title: '午餐會', dateKey: '2026-10-04', endDateKey: '2026-10-04', duties: duties(['美玉'], []),
    });
    const { sent, messaging } = fakePush();
    await sendReminders({ db, messaging, now, appUrl });
    assert.deepEqual(sent.map((s) => [s.tokens, s.link]).sort(), [
      [['tok-hao'], '/c/C1?to=%2Frosters%2Fsunday%2F2026-10-04'],
      [['tok-mei', 'tok-mei-2'], '/c/C1?to=%2Fhome'],
    ]);
  });

  test("a deleted service's days are not reminded, nor one turned off (停用) before it could be deleted", async () => {
    await dayBeforeChurch();
    await db.doc('churches/C1/settings/services').set({
      services: [{ id: 'youth', name: '青年崇拜', enabled: false }],
      ids: ['sunday', 'youth'],
    });
    for (const type of ['sunday', 'youth']) {
      await db.doc(`churches/C1/rosters/2026-10-04_${type}`).set({ type, dateKey: '2026-10-04', duties: duties(['美玉'], []) });
    }
    const { sent, messaging } = fakePush();
    await sendReminders({ db, messaging, now, appUrl });
    assert.equal(sent.length, 0);
  });

  test('suspended churches send no reminders', async () => {
    await dayBeforeChurch();
    await db.doc('churches/C1').update({ status: 'suspended' });
    await db.doc('churches/C1/rosters/2026-10-04_sunday').set({
      type: 'sunday',
      dateKey: '2026-10-04',
      duties: duties(['美玉'], []),
    });
    const { sent, messaging } = fakePush();
    await sendReminders({ db, messaging, now, appUrl });
    assert.equal(sent.length, 0);
  });

  test("at 7 in the evening on each church's clock, summer time or not", async () => {
    await dayBeforeChurch();
    await db.doc('churches/C1').update({ timeZone: 'America/Los_Angeles' });
    await seedChurch('C2', { pastor: 'admin', mei: 'staff' });
    await db.doc('churches/C2/settings/services').set({ services: [{ id: 'sunday', name: '主日' }], ids: ['sunday'] });
    await db.doc('churches/C2/members/mei').update({ 'notificationPrefs.reminderTiming': 'dayBefore' });
    for (const day of ['2026-10-04', '2026-11-08']) {
      for (const cid of ['C1', 'C2']) {
        await db.doc(`churches/${cid}/rosters/${day}_sunday`).set({ type: 'sunday', dateKey: day, duties: duties(['美玉'], []) });
      }
    }
    const at = async (time: string) => {
      const { sent, messaging } = fakePush();
      await sendReminders({ db, messaging, now: () => new Date(time), appUrl });
      return sent.map((s) => `${s.title} ${s.body}`);
    };
    // Taipei's evening is Los Angeles' early morning: only C2, the church
    // in Taipei (the one without a time zone).
    assert.deepEqual(await at('2026-10-03T19:00:00+08:00'), ['平安 mei，明天的服事 主日 司琴']);
    assert.deepEqual(await at('2026-10-03T19:00:00-07:00'), ['平安 mei，明天的服事 主日崇拜 司琴']);
    assert.deepEqual(await at('2026-10-03T20:00:00-07:00'), []);
    // The clocks went back on 1 November: 7 is an hour later in UTC.
    assert.deepEqual(await at('2026-11-07T19:00:00-07:00'), []);
    assert.deepEqual(await at('2026-11-07T19:00:00-08:00'), ['平安 mei，明天的服事 主日崇拜 司琴']);
  });
});

describe('weekly reminders', () => {
  const monday = () => new Date('2026-10-12T19:00:00+08:00');
  const saturday = () => new Date('2026-10-17T19:00:00+08:00');

  async function week() {
    await church();
    await db.doc('churches/C1/settings/services').set({
      services: [{ id: 'sunday', name: '主日崇拜' }, { id: 'prayer', name: '禱告會' }],
      ids: ['sunday', 'prayer'],
    });
    await db.doc('churches/C1/members/mei').update({ name: '美玉' });
    await db.doc('churches/C1/rosters/2026-10-12_prayer').set({
      type: 'prayer', dateKey: '2026-10-12', duties: duties(['美玉'], []),
    });
    await db.doc('churches/C1/rosters/2026-10-13_prayer').set({
      type: 'prayer', dateKey: '2026-10-13', duties: duties([], ['志豪']),
    });
    await db.doc('churches/C1/rosters/2026-10-18_sunday').set({
      type: 'sunday', dateKey: '2026-10-18', duties: duties(['美玉'], ['美玉', '志豪']),
    });
    await db.doc('churches/C1/rosters/2026-10-19_prayer').set({
      type: 'prayer', dateKey: '2026-10-19', duties: duties(['美玉'], []),
    });
  }

  test('by default, Monday evening lists each person’s duties from that Monday to Sunday', async () => {
    await week();
    const { sent, messaging } = fakePush();
    await sendReminders({ db, messaging, now: monday, appUrl });
    assert.deepEqual(new Set(sent.map((s) => s.title)), new Set(['平安 美玉，這週的服事', '平安 hao，這週的服事']));
    const mei = sent.find((s) => s.tokens.includes('tok-mei'))!;
    assert.equal(mei.body, '10/12（週一）禱告會 司琴\n10/18（週日）主日崇拜 司琴、招待');
    const hao = sent.find((s) => s.tokens.includes('tok-hao'))!;
    assert.equal(hao.body, '10/13（週二）禱告會 招待\n10/18（週日）主日崇拜 招待');
    assert.equal(sent.length, 2);
    // More than one roster: 首頁 lists them.
    assert.deepEqual(sent.map((s) => s.link), ['/c/C1?to=%2Fhome', '/c/C1?to=%2Fhome']);
  });

  test('in the language each one’s app shows', async () => {
    await week();
    await db.doc('users/hao').update({ appLocale: 'en' });
    await remindAt('mei', 'dayBefore');
    const mon = fakePush();
    await sendReminders({ db, messaging: mon.messaging, now: monday, appUrl });
    assert.deepEqual(mon.sent.map((s) => [s.tokens, s.title, s.body]), [
      [['tok-hao'], 'Hi hao, your serving this week', 'Oct 13 (Tue) 禱告會: 招待\nOct 18 (Sun) 主日崇拜: 招待'],
    ]);
    await remindAt('hao', 'dayBefore');
    const sat = fakePush();
    await sendReminders({ db, messaging: sat.messaging, now: saturday, appUrl });
    assert.deepEqual(sat.sent.map((s) => [s.tokens, s.title, s.body]), [
      [['tok-mei', 'tok-mei-2'], '平安 美玉，明天的服事', '主日崇拜 司琴、招待'],
      [['tok-hao'], 'Hi hao, your serving tomorrow', '主日崇拜: 招待'],
    ]);
  });

  test("Monday is the church's Monday", async () => {
    await week();
    await db.doc('churches/C1').update({ timeZone: 'America/New_York' });
    const { sent, messaging } = fakePush();
    // Monday evening in New York, Tuesday morning in Taipei.
    await sendReminders({ db, messaging, now: () => new Date('2026-10-12T19:00:00-04:00'), appUrl });
    assert.deepEqual(new Set(sent.map((s) => s.title)), new Set(['平安 美玉，這週的服事', '平安 hao，這週的服事']));
  });

  test('by default, no other evening reminds anyone', async () => {
    await week();
    const { sent, messaging } = fakePush();
    assert.equal(await sendReminders({ db, messaging, now: saturday, appUrl }), 0);
    assert.deepEqual(sent, []);
  });

  test('the day before only: no weekly list on Monday, tomorrow’s duties every evening', async () => {
    await week();
    await remindAt('hao', 'dayBefore');
    const monday1 = fakePush();
    await sendReminders({ db, messaging: monday1.messaging, now: monday, appUrl });
    const hao = monday1.sent.filter((s) => s.tokens.includes('tok-hao'));
    assert.deepEqual(hao.map((s) => [s.title, s.body]), [['平安 hao，明天的服事', '禱告會 招待']]);
    const sat = fakePush();
    await sendReminders({ db, messaging: sat.messaging, now: saturday, appUrl });
    assert.deepEqual(sat.sent.map(({ tokens, body }) => ({ tokens, body })), [{ tokens: ['tok-hao'], body: '主日崇拜 招待' }]);
  });

  test('both: on Monday only the weekly list, which has tomorrow; the day before every other evening', async () => {
    await week();
    await remindAt('hao', 'both');
    const mon = fakePush();
    await sendReminders({ db, messaging: mon.messaging, now: monday, appUrl });
    const hao = mon.sent.filter((s) => s.tokens.includes('tok-hao'));
    assert.deepEqual(hao.map((s) => [s.title, s.body]), [
      ['平安 hao，這週的服事', '10/13（週二）禱告會 招待\n10/18（週日）主日崇拜 招待'],
    ]);
    const sat = fakePush();
    await sendReminders({ db, messaging: sat.messaging, now: saturday, appUrl });
    assert.deepEqual(sat.sent.map((s) => [s.tokens, s.title, s.body]), [[['tok-hao'], '平安 hao，明天的服事', '主日崇拜 招待']]);
  });

  test('days before: N days ahead, dated, at their hour; a day before keeps 明天', async () => {
    await week();
    await remindAt('hao', 'dayBefore');
    await db.doc('churches/C1/members/hao').update({ 'notificationPrefs.reminderDays': 3 });
    const thu = fakePush();
    await sendReminders({ db, messaging: thu.messaging, now: () => new Date('2026-10-15T19:00:00+08:00'), appUrl });
    assert.deepEqual(thu.sent.map((s) => [s.tokens, s.title, s.body, s.link]), [
      [['tok-hao'], '平安 hao，3 天後的服事', '10/18（週日）主日崇拜 招待', '/c/C1?to=%2Frosters%2Fsunday%2F2026-10-18'],
    ]);
    const sat = fakePush();
    assert.equal(await sendReminders({ db, messaging: sat.messaging, now: saturday, appUrl }), 0, 'not the day before too');
  });

  test('both, days before past Sunday: Monday sends the week and the day beyond it; within the week, the week only', async () => {
    await week();
    await remindAt('mei', 'both');
    await db.doc('churches/C1/members/mei').update({ 'notificationPrefs.reminderDays': 7 });
    const mon = fakePush();
    await sendReminders({ db, messaging: mon.messaging, now: monday, appUrl });
    assert.deepEqual(mon.sent.filter((s) => s.tokens.includes('tok-mei')).map((s) => [s.title, s.body]), [
      ['平安 美玉，這週的服事', '10/12（週一）禱告會 司琴\n10/18（週日）主日崇拜 司琴、招待'],
      ['平安 美玉，7 天後的服事', '10/19（週一）禱告會 司琴'],
    ]);
    assert.deepEqual(mon.sent.filter((s) => s.tokens.includes('tok-hao')).map((s) => s.body), ['10/13（週二）禱告會 招待\n10/18（週日）主日崇拜 招待'], 'next week is not in the weekly list');
    await db.doc('churches/C1/members/mei').update({ 'notificationPrefs.reminderDays': 6 });
    const again = fakePush();
    await sendReminders({ db, messaging: again.messaging, now: monday, appUrl });
    assert.deepEqual(again.sent.filter((s) => s.tokens.includes('tok-mei')).map((s) => s.title), ['平安 美玉，這週的服事']);
  });

  test('days before out of range count as one', async () => {
    await week();
    await remindAt('hao', 'dayBefore');
    await db.doc('churches/C1/members/hao').update({ 'notificationPrefs.reminderDays': 30 });
    const sat = fakePush();
    await sendReminders({ db, messaging: sat.messaging, now: saturday, appUrl });
    assert.deepEqual(sat.sent.map((s) => s.title), ['平安 hao，明天的服事']);
  });

  test('an event is listed in the week it starts, by its title; a cancelled one is not', async () => {
    await church();
    await db.doc('churches/C1/rosters/ev_x1').set({
      kind: 'event', eventId: 'x1', title: '秋季退修會', dateKey: '2026-10-17', endDateKey: '2026-10-18',
      duties: duties(['美玉'], []),
    });
    await db.doc('churches/C1/rosters/ev_x2').set({
      kind: 'event', eventId: 'x2', title: '取消的活動', dateKey: '2026-10-14', endDateKey: '2026-10-14',
      duties: duties([], ['志豪']), cancelledAt: new Date(),
    });
    const { sent, messaging } = fakePush();
    await sendReminders({ db, messaging, now: monday, appUrl });
    // A week with one roster opens it, as the evening before does.
    assert.deepEqual(sent.map((s) => [s.body, s.link]), [['10/17（週六）秋季退修會 司琴', '/c/C1?to=%2Frosters%2Fevent%2Fx1']]);
  });

  test('those who turned reminders off get no weekly list', async () => {
    await week();
    await db.doc('churches/C1/members/mei').update({ 'notificationPrefs.muted': ['reminder'] });
    const { sent, messaging } = fakePush();
    await sendReminders({ db, messaging, now: monday, appUrl });
    assert.deepEqual(sent.map((s) => s.tokens), [['tok-hao']]);
  });
});

describe('reminder greetings', () => {
  test('greet each by the name on their member page, and without one, still in peace', async () => {
    await dayBeforeChurch();
    await db.doc('churches/C1/members/mei').update({ name: '  ' });
    await db.doc('churches/C1/rosters/2026-10-04_sunday').set({ type: 'sunday', dateKey: '2026-10-04', duties: duties(['美玉'], ['志豪']) });
    const { sent, messaging } = fakePush();
    await sendReminders({ db, messaging, now, appUrl });
    assert.deepEqual(new Set(sent.map((s) => s.title)), new Set(['平安，明天的服事', '平安 hao，明天的服事']));
  });
});

describe('churches in several time zones due in one run', () => {
  // Monday 19:00 in Auckland, Monday 14:00 in Taipei, Sunday 20:00 in Honolulu.
  const instant = () => new Date('2026-10-12T06:00:00Z');

  async function world() {
    const churches: [string, string | undefined, Record<string, Record<string, unknown>>][] = [
      ['TPE', undefined, { mei: { reminderHour: 14 } }],
      ['AKL', 'Pacific/Auckland', { ann: {} }],
      ['HNL', 'Pacific/Honolulu', {
        sam: { reminderHour: 20, reminderTiming: 'dayBefore' },
        kim: { reminderHour: 20, reminderTiming: 'dayBefore', reminderDays: 3 },
        // Monday's list is not due on Honolulu's Sunday.
        lee: { reminderHour: 20 },
      }],
    ];
    for (const [cid, timeZone, members] of churches) {
      await seedChurch(cid, Object.fromEntries(Object.keys(members).map((uid) => [uid, 'staff'])), timeZone ? { timeZone } : {});
      await db.doc(`churches/${cid}/settings/services`).set({ services: [{ id: 'sunday', name: '主日' }], ids: ['sunday'] });
      for (const [uid, prefs] of Object.entries(members)) {
        await db.doc(`churches/${cid}/members/${uid}`).update({ notificationPrefs: prefs });
        await db.doc(`users/${uid}`).set({ fcm: { phone: `tok-${uid}` } });
      }
      for (const day of ['2026-10-11', '2026-10-12', '2026-10-14', '2026-10-18', '2026-10-19']) {
        await db.doc(`churches/${cid}/rosters/${day}_sunday`).set({
          type: 'sunday', dateKey: day,
          duties: [{ role: '司琴', people: Object.keys(members), uids: Object.fromEntries(Object.keys(members).map((u) => [u, u])) }],
        });
      }
    }
  }

  const week = '10/12（週一）主日 司琴\n10/14（週三）主日 司琴\n10/18（週日）主日 司琴';

  test('each is reminded by their own church’s day and clock', async () => {
    await world();
    const { sent, messaging } = fakePush();
    assert.equal(await sendReminders({ db, messaging, now: instant, appUrl }), 4);
    assert.deepEqual(sent.map((s) => [s.tokens[0], s.title, s.body]).sort(), [
      ['tok-ann', '平安 ann，這週的服事', week],
      ['tok-kim', '平安 kim，3 天後的服事', '10/14（週三）主日 司琴'],
      ['tok-mei', '平安 mei，這週的服事', week],
      ['tok-sam', '平安 sam，明天的服事', '主日 司琴'],
    ]);
  });

  /** The paths of the rosters Firestore returns from here on, each as often as it is read. */
  function rosterReads(t: TestContext) {
    const reads: string[] = [];
    const get = Query.prototype.get;
    t.mock.method(Query.prototype, 'get', async function (this: Query) {
      const found = await get.call(this);
      reads.push(...found.docs.filter((d) => d.ref.parent.id === 'rosters').map((d) => d.ref.path));
      return found;
    });
    return reads;
  }

  test('a run reads each roster once, however many time zones are due', async (t) => {
    await world();
    const reads = rosterReads(t);
    const { messaging } = fakePush();
    await sendReminders({ db, messaging, now: instant, appUrl });
    assert.ok(reads.length > 0);
    assert.deepEqual(reads.sort(), [...new Set(reads)].sort());
  });
});
