import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { beforeEach, describe, test } from 'node:test';

import { calendarAuthUrl, calendarCallback, calendarSelect, calendarWrite, type GoogleApi, type OAuthConfig } from '../src/calendar.js';
import { memoryGoogle } from '../src/memoryGoogle.js';
import { caller, clearFirestore, db, deps as plain, fakePush, seedChurch, setNow } from './support.js';

const config: OAuthConfig = {
  clientId: 'client',
  clientSecret: 'secret',
  redirectUri: 'https://fn/calendarCallback',
  appUrl: 'https://app.example',
  tokenKey: randomBytes(32).toString('base64'),
};

/**
 * 活動推播 (2026-12-04): a new ministry event tells that ministry's 同工
 * and 負責人 but not who made it; cancelling it also tells the people with
 * an account on its roster, each once. Only ministries' events. A 事工's
 * 同工 are those with it in `ministryStaff` (2026-12-06).
 */
async function setup() {
  await clearFirestore();
  setNow(new Date('2026-12-05T10:00:00+08:00'));
  await seedChurch('C1', { pastor: 'admin', editor: 'staff', mina: 'staff', joe: 'staff', lead: 'staff', server: 'staff', other: 'staff' });
  await db.doc('churches/C1/members/editor').update({ groups: ['calendar-editors'], ministryStaff: ['m1'] });
  await db.doc('churches/C1/members/mina').update({ ministryStaff: ['m1'] });
  await db.doc('churches/C1/members/joe').update({ ministryStaff: ['m2'] });
  // The 事工 field from before 2026-11-26, no longer read (#22).
  await db.doc('churches/C1/members/other').update({ ministries: ['m1'] });
  await db.doc('churches/C1/members/lead').update({ leadMinistries: ['m1'] });
  for (const uid of ['editor', 'mina', 'joe', 'lead', 'server', 'other']) await db.doc(`users/${uid}`).set({ fcm: { phone: `tok-${uid}` } });
  const google = memoryGoogle([]).google;
  const push = fakePush();
  const d = { ...plain, secretKey: config.tokenKey, google, config, messaging: push.messaging, appUrl: config.appUrl };
  await connect(google, d);
  return { d, sent: push.sent };
}

async function connect(google: GoogleApi, d: Parameters<typeof calendarAuthUrl>[0]) {
  const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
  const state = new URL(url).searchParams.get('state')!;
  await calendarCallback(d, { state, code: 'good' });
  await calendarSelect(d, caller('pastor'), { churchId: 'C1', calendarId: 'cal-1', calendarName: '教會行事曆' });
}

const event = (extra: Record<string, unknown> = {}) => ({
  title: '敬拜團練習', start: '2026-12-20', end: '2026-12-21', allDay: true, ...extra,
});
const tokens = (sent: { tokens: string[] }[]) => sent.flatMap((s) => s.tokens).sort();

describe('活動推播', () => {
  let s: Awaited<ReturnType<typeof setup>>;
  beforeEach(async () => {
    s = await setup();
  });

  test("a new ministry event tells the ministry's 同工 and 負責人, not who made it, and says 新增了", async () => {
    await calendarWrite(s.d, caller('editor'), { churchId: 'C1', op: 'upsert', event: event({ group: 'ministry:m1' }) });
    assert.deepEqual(tokens(s.sent), ['tok-lead', 'tok-mina']);
    assert.equal(s.sent[0].body, '新增了 12/20「敬拜團練習」');
    assert.equal(s.sent[0].link, '/c/C1?to=%2Fcalendar%3Fday%3D2026-12-20', "opening the event's day");
    const list = await db.collection('users/mina/notifications').get();
    assert.equal(list.docs[0].get('kind'), 'event');
  });

  test("the church's own events, a small group's, a service's, and edits tell nobody", async () => {
    const made = await calendarWrite(s.d, caller('editor'), { churchId: 'C1', op: 'upsert', event: event() });
    await calendarWrite(s.d, caller('editor'), { churchId: 'C1', op: 'upsert', event: event({ group: 'service:main' }) });
    const m = await calendarWrite(s.d, caller('editor'), { churchId: 'C1', op: 'upsert', event: event({ group: 'ministry:m1' }) });
    s.sent.length = 0;
    await calendarWrite(s.d, caller('editor'), { churchId: 'C1', op: 'upsert', event: { ...event({ group: 'ministry:m1' }), id: m.event!.id, title: '改名' } });
    await calendarWrite(s.d, caller('editor'), { churchId: 'C1', op: 'delete', eventId: made.event!.id });
    assert.equal(s.sent.length, 0);
  });

  test('a cancelled ministry event tells the 同工, 負責人 and the roster\'s people with an account, each once, not who cancelled', async () => {
    const m = await calendarWrite(s.d, caller('editor'), { churchId: 'C1', op: 'upsert', event: event({ group: 'ministry:m1' }) });
    const id = m.event!.id!;
    await db.doc(`churches/C1/rosters/ev_${id}`).set({
      kind: 'event', eventId: id, title: '敬拜團練習', dateKey: '2026-12-20', endDateKey: '2026-12-20', events: [],
      duties: [{ role: '司琴', people: ['mina', 'server', '沒帳號'], uids: { mina: 'mina', server: 'server' } }],
    });
    s.sent.length = 0;
    await calendarWrite(s.d, caller('editor'), { churchId: 'C1', op: 'delete', eventId: id });
    assert.deepEqual(tokens(s.sent), ['tok-lead', 'tok-mina', 'tok-server']);
    assert.equal(s.sent[0].body, '12/20「敬拜團練習」取消了');
    assert.equal(s.sent[0].link, '/c/C1?to=%2Fcalendar%3Fday%3D2026-12-20', 'the day it was to be on');
  });

  test("an event of several 事工 (#87) tells each one's people, someone in two hears it once; 聚會 and 小組 among them tell nobody", async () => {
    await db.doc('churches/C1/members/mina').update({ ministryStaff: ['m1', 'm2'] });
    const m = await calendarWrite(s.d, caller('editor'), {
      churchId: 'C1', op: 'upsert', event: event({ groups: ['ministry:m1', 'service:main', 'ministry:m2', 'small:g1'] }),
    });
    assert.deepEqual(tokens(s.sent), ['tok-joe', 'tok-lead', 'tok-mina']);
    s.sent.length = 0;
    await calendarWrite(s.d, caller('editor'), { churchId: 'C1', op: 'delete', eventId: m.event!.id });
    assert.deepEqual(tokens(s.sent), ['tok-joe', 'tok-lead', 'tok-mina']);
    s.sent.length = 0;
    await calendarWrite(s.d, caller('editor'), { churchId: 'C1', op: 'upsert', event: event({ groups: ['service:main', 'small:g1'] }) });
    assert.equal(s.sent.length, 0);
  });

  test('at night it waits for 7:00', async () => {
    setNow(new Date('2026-12-05T23:00:00+08:00'));
    await calendarWrite(s.d, caller('editor'), { churchId: 'C1', op: 'upsert', event: event({ group: 'ministry:m1' }) });
    assert.equal(s.sent.length, 0);
    assert.equal((await db.collection('heldNotifications').get()).size, 1);
  });
});
