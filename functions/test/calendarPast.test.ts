import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { calendarPast, googleApi } from '../src/calendar.js';
import { connect, NOW, read, save, settings, world, type World } from './calendarWorld.js';
import { caller, clearFirestore, db, seedChurch, setNow } from './support.js';

const at = (title: string, day: string, extra: object = {}) => ({
  id: `${title}-${day}`,
  title,
  start: `${day}T19:00:00+08:00`,
  end: `${day}T21:00:00+08:00`,
  allDay: false,
  ...extra,
});
const allDay = (title: string, start: string, end: string) => ({ id: `${title}-${start}`, title, start, end, allDay: true });

const past = async (d: World, who = 'editor') => (await calendarPast(d, caller(who), { churchId: 'C1' })).events;
const titles = async (d: World) => (await past(d)).map((e) => `${e.title} ${e.start.slice(0, 10)}`);

beforeEach(async () => {
  await clearFirestore();
  setNow(NOW); // 2026-10-02 10:00 in Taipei
  await seedChurch('C1', { pastor: 'admin', editor: 'staff', staff: 'staff' });
  await db.doc('churches/C1/members/editor').update({ groups: ['calendar-editors'] });
});

describe('past events to start a new one from', () => {
  test('those over, back to the same month last year, latest first, only the fields applied', async () => {
    const d = world([
      at('聖誕晚會', '2025-12-24', { location: '大堂', description: '備茶點', link: 'https://x', groups: ['service:sunday'], group: 'service:sunday' }),
      allDay('去年十月初', '2025-10-01', '2025-10-02'),
      allDay('太久以前', '2025-09-29', '2025-09-30'),
      at('今天早上', '2026-10-02', { start: '2026-10-02T08:00:00+08:00', end: '2026-10-02T09:00:00+08:00' }),
      at('還沒結束', '2026-10-02', { start: '2026-10-02T09:00:00+08:00', end: '2026-10-02T11:00:00+08:00' }),
      allDay('今天整天', '2026-10-02', '2026-10-03'),
      allDay('昨天整天', '2026-10-01', '2026-10-02'),
      at('下週', '2026-10-09'),
      at('生日', '2026-09-01', { googleOnly: true }),
    ]);
    await connect(d);

    assert.deepEqual(await titles(d), ['今天早上 2026-10-02', '昨天整天 2026-10-01', '聖誕晚會 2025-12-24', '去年十月初 2025-10-01']);
    assert.deepEqual((await past(d)).find((e) => e.title === '聖誕晚會'), {
      title: '聖誕晚會',
      start: '2025-12-24T19:00:00+08:00',
      end: '2025-12-24T21:00:00+08:00',
      allDay: false,
      location: '大堂',
      description: '備茶點',
      group: 'service:sunday',
      groups: ['service:sunday'],
    });
  });

  test('one of each name, the latest, however spaced or cased, in one read of Google', async () => {
    const d = world([at('Youth Camp', '2026-03-01'), at('youthcamp', '2026-08-01'), at('YOUTH CAMP', '2026-05-01')]);
    await connect(d);
    d.calls.events = 0;

    assert.deepEqual(await titles(d), ['youthcamp 2026-08-01']);
    assert.equal(d.calls.events, 1);
  });

  test('with no Google calendar, the church’s own', async () => {
    const d = world();
    await save(d, { title: '同工會', start: '2026-09-04T19:00:00', end: '2026-09-04T21:00:00', allDay: false, location: '副堂' });
    await save(d, { title: '下次同工會', start: '2026-11-04T19:00:00', end: '2026-11-04T21:00:00', allDay: false });

    assert.deepEqual(await titles(d), ['同工會 2026-09-04']);
    assert.equal(d.calls.events, 0);
  });

  test('Google’s and the church’s own together', async () => {
    const d = world([at('Google 上的', '2026-09-01')]);
    await save(d, { title: '我們的', start: '2026-08-04T19:00:00', end: '2026-08-04T21:00:00', allDay: false });
    await connect(d);

    assert.deepEqual(await titles(d), ['Google 上的 2026-09-01', '我們的 2026-08-04']);
  });

  test('only for who may make an event; Google is not asked for anyone else', async () => {
    const d = world([at('同工會', '2026-09-01')]);
    await connect(d);
    d.calls.events = 0;
    await assert.rejects(past(d, 'staff'), { code: 'permission-denied' });
    await assert.rejects(past(d, 'stranger'), { code: 'permission-denied' });
    await assert.rejects(calendarPast(d, null, { churchId: 'C1' }), { code: 'unauthenticated' });
    assert.equal(d.calls.events, 0);

    // A 負責人 makes their group's events.
    await db.doc('churches/C1/members/staff').update({ leadTypes: ['sunday'] });
    assert.equal((await past(d, 'staff')).length, 1);
  });
});

describe('when things are not as usual', () => {
  test('with the grant refused, the church’s own', async () => {
    const d = world([at('Google 上的', '2026-09-01')]);
    await save(d, { title: '我們的', start: '2026-08-04T19:00:00', end: '2026-08-04T21:00:00', allDay: false });
    await connect(d);
    d.revokeAll();

    const found = await titles(d);
    assert.ok(found.includes('我們的 2026-08-04'), found.join());
    assert.ok(!found.includes('Google 上的 2026-09-01'), found.join());
    assert.equal((await settings.get()).get('needsReconnect'), true);
  });

  test('on the clock of a church with summer time, at both ends', async () => {
    await db.doc('churches/C1').update({ timeZone: 'America/Los_Angeles' });
    // 2026-11-01 01:30 PST, the hour the clocks go through twice; the window starts 2025-11-01 00:00 PDT.
    setNow(new Date('2026-11-01T09:30:00Z'));
    const on = (title: string, start: string, end: string) => ({ id: title, title, start, end, allDay: false });
    const d = world([
      on('窗口前', '2025-10-31T22:00:00-07:00', '2025-10-31T23:59:00-07:00'),
      on('跨進窗口', '2025-10-31T23:30:00-07:00', '2025-11-01T00:30:00-07:00'),
      on('第一個一點剛結束', '2026-11-01T00:00:00-07:00', '2026-11-01T01:15:00-07:00'),
      on('第二個一點還沒完', '2026-11-01T01:00:00-08:00', '2026-11-01T01:45:00-08:00'),
    ]);
    await connect(d);

    assert.deepEqual((await past(d)).map((e) => [e.title, e.start]), [
      ['第一個一點剛結束', '2026-11-01T00:00:00-07:00'],
      ['跨進窗口', '2025-10-31T23:30:00-07:00'],
    ]);
  });

  test('a month too big to keep is still read', async () => {
    const d = world(Array.from({ length: 300 }, (_, i) => at(`大活動 ${i}`, '2026-10-10', { description: '說'.repeat(2000) })));
    await connect(d);

    assert.equal((await read(d)).length, 300);
    assert.equal((await db.doc('calendarCache/C1_2026-10').get()).exists, false);
  });
});

test('Google’s events are read a page at a time until there are no more', async () => {
  const urls: URL[] = [];
  const item = (id: string) => ({ id, summary: id, start: { date: '2026-09-01' }, end: { date: '2026-09-02' } });
  const google = googleApi({ now: () => NOW, fetch: async (url) => {
    const u = new URL(String(url));
    urls.push(u);
    return Response.json(u.searchParams.get('pageToken') ? { items: [item('b')] } : { items: [item('a')], nextPageToken: 'p2' });
  } });

  const events = await google.events('access', 'cal-1', new Date('2025-10-01T00:00:00Z'), NOW);

  assert.deepEqual(events.map((e) => e.title), ['a', 'b']);
  assert.deepEqual(urls.map((u) => u.searchParams.get('pageToken')), [null, 'p2']);
  assert.equal(urls[1].searchParams.get('timeMin'), '2025-10-01T00:00:00.000Z');
});

