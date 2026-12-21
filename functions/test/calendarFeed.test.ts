import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { beforeEach, describe, test } from 'node:test';

import { deleteAccount } from '../src/account.js';
import { calendarAuthUrl, calendarCallback, calendarSelect, type GoogleApi, type OAuthConfig } from '../src/calendar.js';
import { calendarFeed, calendarFeedReset, calendarFeedUrl } from '../src/calendarFeed.js';
import { purgeDeletedChurches } from '../src/church.js';
import { memoryGoogle } from '../src/memoryGoogle.js';
import { onMemberDeleted } from '../src/triggers.js';
import { auth, caller, clearFirestore, db, deps as plain, fakePush, purgeDeps, rejectsWith, seedChurch, setNow } from './support.js';

const config: OAuthConfig = {
  clientId: 'client',
  clientSecret: 'secret',
  redirectUri: 'https://fn/calendarCallback',
  appUrl: 'https://app.example',
  tokenKey: randomBytes(32).toString('base64'),
};
const wired = (google: GoogleApi = memoryGoogle().google) => ({
  ...plain,
  secretKey: config.tokenKey,
  google,
  config,
  appUrl: 'https://app.example',
});

/** A person's link, as the app gets it. */
const linkOf = async (uid: string, cid = 'C1') =>
  (await calendarFeedUrl(wired(), caller(uid), { churchId: cid })).url;
const open = (url: string, opts: { method?: string; ifNoneMatch?: string; google?: GoogleApi; googleWaitMs?: number } = {}) =>
  calendarFeed({ ...wired(opts.google), googleWaitMs: opts.googleWaitMs }, { method: opts.method ?? 'GET', path: new URL(url).pathname, ifNoneMatch: opts.ifNoneMatch });

/** The feed's events, each a map of property (with its parameters) to value, its lines unfolded (RFC 5545 3.1). */
function eventsIn(body: string) {
  const lines = body.replace(/\r\n[ \t]/g, '').split('\r\n');
  const events: Record<string, string>[] = [];
  for (const line of lines) {
    if (line === 'BEGIN:VEVENT') events.push({});
    else if (events.length > 0 && !line.startsWith('END:')) {
      const at = line.indexOf(':');
      events.at(-1)![line.slice(0, at)] = line.slice(at + 1);
    }
  }
  return events;
}
const feedOf = async (url: string, google?: GoogleApi) => eventsIn((await open(url, { google })).body);
const later = (minutes: number) => setNow(new Date(Date.parse('2026-10-01T10:00:00+08:00') + minutes * 60e3));

const duty = (role: string, people: Record<string, string>) => ({ role, people: Object.keys(people), uids: people });
const day = (dateKey: string, duties: unknown[], extra: Record<string, unknown> = {}, type = 'sunday', cid = 'C1') =>
  db.doc(`churches/${cid}/rosters/${dateKey}_${type}`).set({ type, dateKey, duties, events: [], ...extra });
const eventDay = (id: string, dateKey: string, duties: unknown[], extra: Record<string, unknown> = {}) =>
  db.doc(`churches/C1/rosters/ev_${id}`).set({
    kind: 'event', eventId: id, title: '聖誕晚會', dateKey, endDateKey: dateKey, calendarId: 'cal-1', duties, events: [], ...extra,
  });
const services = (cid = 'C1') =>
  db.doc(`churches/${cid}/settings/services`).set({ services: [{ id: 'sunday', name: '主日崇拜' }, { id: 'youth', name: '青年崇拜' }] });

async function connect(google: GoogleApi) {
  const { url } = await calendarAuthUrl(wired(google), caller('pastor'), { churchId: 'C1' });
  await calendarCallback(wired(google), { state: new URL(url).searchParams.get('state')!, code: 'good' });
  await calendarSelect(wired(google), caller('pastor'), { churchId: 'C1', calendarId: 'cal-1', calendarName: '教會行事曆' });
}

beforeEach(async () => {
  await clearFirestore();
  later(0);
  await seedChurch('C1', { pastor: 'admin', mei: 'staff', tom: 'staff' }, { name: '恩典教會' });
  await services();
});

describe('服事加到手機日曆: what is in it', () => {
  test('my duties as an all-day event, in a calendar named after the app and the church', async () => {
    await day('2026-10-04', [duty('司琴', { 美玉: 'mei' }), duty('招待', { 美玉: 'mei', 湯姆: 'tom' }), duty('講員', { 湯姆: 'tom' })]);
    const url = await linkOf('mei');
    assert.match(url, /^https:\/\/app\.example\/ical\/[A-Za-z0-9_-]{43}\.ics$/, '32 random bytes');
    const r = await open(url);
    assert.equal(r.status, 200);
    assert.equal(r.headers['Content-Type'], 'text/calendar; charset=utf-8');
    assert.ok(r.body.startsWith('BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//marthasit.com//Martha sit//EN\r\n'));
    assert.ok(r.body.endsWith('END:VCALENDAR\r\n'));
    assert.ok(r.body.includes('\r\nX-WR-CALNAME:馬大別忙 · 恩典教會\r\n'));
    const [e, ...more] = eventsIn(r.body);
    assert.equal(more.length, 0);
    assert.equal(e.SUMMARY, '司琴、招待 · 主日崇拜');
    assert.equal(e['DTSTART;VALUE=DATE'], '20261004');
    assert.equal(e['DTEND;VALUE=DATE'], '20261005', 'exclusive');
    assert.match(e.DTSTAMP, /^\d{8}T\d{6}Z$/);
    assert.ok(!r.body.includes('湯姆') && !r.body.includes('tom') && !r.body.includes('@example.com'), 'nobody else');
  });

  test('the same days as 首頁’s 我接下來的服事: a 小組’s duty too, not a deleted service’s, a cancelled event’s, nor a day with no meeting', async () => {
    await db.doc('churches/C1/smallGroups/g1').set({ name: '喜樂小組' });
    await db.doc('churches/C1/members/mei').update({ smallGroups: ['g1'] });
    await day('2026-10-04', [{ role: '場復', people: ['喜樂小組'], uids: {}, groups: { 喜樂小組: 'g1' } }]);
    await day('2026-10-03', [duty('音控', { 美玉: 'mei' })], {}, 'deleted');
    await day('2026-10-11', [duty('司琴', { 美玉: 'mei' })], { noService: true });
    // Her name taken off, its binding left behind.
    await day('2026-10-18', [{ role: '司琴', people: ['湯姆'], uids: { 美玉: 'mei', 湯姆: 'tom' } }]);
    await eventDay('x1', '2026-12-24', [duty('主持', { 美玉: 'mei' })], { cancelledAt: new Date() });
    await eventDay('x2', '2026-12-25', [duty('主持', { 美玉: 'mei' })], { title: '退修會', endDateKey: '2026-12-27' });
    const events = await feedOf(await linkOf('mei'));
    assert.deepEqual(
      events.map((e) => [e.SUMMARY, e['DTSTART;VALUE=DATE'], e['DTEND;VALUE=DATE']]),
      [
        ['場復（喜樂小組） · 主日崇拜', '20261004', '20261005'],
        ['主持 · 退修會', '20261225', '20261228'],
      ],
    );
  });

  test('from 30 days ago, by the church’s clock, to the last day arranged', async () => {
    for (const d of ['2026-08-31', '2026-09-01', '2027-06-06']) await day(d, [duty('司琴', { 美玉: 'mei' })]);
    const starts = async () => (await feedOf(await linkOf('mei'))).map((e) => e['DTSTART;VALUE=DATE']);
    assert.deepEqual(await starts(), ['20260901', '20270606']);
    // 23:30 on 30 September in Los Angeles is past midnight in Taipei.
    await db.doc('churches/C1').update({ timeZone: 'America/Los_Angeles' });
    setNow(new Date('2026-10-01T14:30:00+08:00'));
    assert.deepEqual(await starts(), ['20260831', '20260901', '20270606']);
  });

  test('in the words of the language the app shows them', async () => {
    await db.doc('users/mei').set({ appLocale: 'en' });
    await day('2026-10-04', [duty('Piano', { 美玉: 'mei' }), duty('Usher', { 美玉: 'mei' })]);
    const { body } = await open(await linkOf('mei'));
    assert.ok(body.includes('\r\nX-WR-CALNAME:Martha\\, sit · 恩典教會\r\n'));
    assert.equal(eventsIn(body)[0].SUMMARY, 'Piano\\, Usher · 主日崇拜');
  });

  test('marks in a name are escaped, and long lines folded at 75 octets with no character cut', async () => {
    const title = '聖誕；晚會, 第一場; 在 A\\B 堂\n'.repeat(1) + '長'.repeat(60);
    await eventDay('x1', '2026-12-24', [duty('主持', { 美玉: 'mei' })], { title });
    const { body } = await open(await linkOf('mei'));
    for (const line of body.split('\r\n')) {
      assert.ok(Buffer.byteLength(line) <= 75, line);
      assert.ok(!line.includes('\ufffd') && !line.includes('\n'), line);
    }
    assert.equal(eventsIn(body)[0].SUMMARY, `主持 · 聖誕；晚會\\, 第一場\\; 在 A\\\\B 堂\\n${'長'.repeat(60)}`);
  });

  test('an event’s own time, as the church’s calendar has it; all day without one', async () => {
    const g = memoryGoogle([
      { id: 'x1', title: '聖誕晚會', start: '2026-12-24T19:00:00+08:00', end: '2026-12-24T21:00:00+08:00', allDay: false },
      { id: 'x2', title: '退修會', start: '2026-12-25', end: '2026-12-26', allDay: true },
    ]);
    await connect(g.google);
    await eventDay('x1', '2026-12-24', [duty('主持', { 美玉: 'mei' })]);
    await eventDay('x2', '2026-12-25', [duty('主持', { 美玉: 'mei' })]);
    const url = await linkOf('mei');
    const times = async () =>
      (await feedOf(url, g.google)).map((e) => [e.DTSTART ?? e['DTSTART;VALUE=DATE'], e.DTEND ?? e['DTEND;VALUE=DATE']]);
    const timed = [['20261224T110000Z', '20261224T130000Z'], ['20261225', '20261226']];
    assert.deepEqual(await times(), timed);

    // Google out of reach: the time it had, not a jump to all day.
    g.goDown();
    later(61);
    assert.deepEqual(await times(), timed);
    // Its day is another now: that time is no longer its.
    await db.doc('churches/C1/rosters/ev_x1').update({ dateKey: '2026-12-23', endDateKey: '2026-12-23' });
    later(122);
    assert.deepEqual(await times(), [['20261223', '20261224'], ['20261225', '20261226']]);
  });

  test('an event that began before the 30 days and has not ended yet: there once', async () => {
    const mine = [duty('主持', { 美玉: 'mei' })];
    await eventDay('x1', '2026-08-20', mine, { title: '長期課程', endDateKey: '2026-09-05' });
    await eventDay('x2', '2026-08-20', mine, { title: '已結束', endDateKey: '2026-08-25' });
    await eventDay('x3', '2026-09-10', mine, { title: '退修會', endDateKey: '2026-09-12' });
    const events = await feedOf(await linkOf('mei'));
    assert.deepEqual(
      events.map((e) => [e.SUMMARY, e['DTSTART;VALUE=DATE'], e['DTEND;VALUE=DATE']]),
      [
        ['主持 · 長期課程', '20260820', '20260906'],
        ['主持 · 退修會', '20260910', '20260913'],
      ],
    );
  });

  test('only its time changed in Google: marked changed then, and not again after', async () => {
    // After the roster's own updateTime, which is the emulator's real clock.
    const at = (minutes: number) => setNow(new Date(Date.parse('2030-12-01T10:00:00+08:00') + minutes * 60e3));
    at(0);
    const g = memoryGoogle([{ id: 'x1', title: '聖誕晚會', start: '2030-12-24T19:00:00+08:00', end: '2030-12-24T21:00:00+08:00', allDay: false }]);
    await connect(g.google);
    await eventDay('x1', '2030-12-24', [duty('主持', { 美玉: 'mei' })]);
    const url = await linkOf('mei');
    const [first] = await feedOf(url, g.google);
    at(61);
    assert.equal((await feedOf(url, g.google))[0]['LAST-MODIFIED'], first['LAST-MODIFIED'], 'nothing changed');
    Object.assign(g.events[0], { start: '2030-12-24T18:00:00+08:00', end: '2030-12-24T20:00:00+08:00' });
    at(122);
    const [moved] = await feedOf(url, g.google);
    assert.equal(moved.DTSTART, '20301224T100000Z');
    assert.equal(moved['LAST-MODIFIED'], '20301201T040200Z', 'when it was seen changed');
    assert.equal(moved.DTSTAMP, moved['LAST-MODIFIED']);
    Object.assign(g.events[0], { start: '2030-12-24', end: '2030-12-25', allDay: true });
    at(183);
    const [allDay] = await feedOf(url, g.google);
    assert.equal(allDay['DTSTART;VALUE=DATE'], '20301224');
    assert.equal(allDay['LAST-MODIFIED'], '20301201T050300Z', 'all day now');
    at(244);
    assert.equal((await feedOf(url, g.google))[0]['LAST-MODIFIED'], allDay['LAST-MODIFIED'], 'still all day');
  });

  test('Google not answering: the times it had, once it has waited long enough', async () => {
    const g = memoryGoogle([{ id: 'x1', title: '聖誕晚會', start: '2026-12-24T19:00:00+08:00', end: '2026-12-24T21:00:00+08:00', allDay: false }]);
    await connect(g.google);
    await eventDay('x1', '2026-12-24', [duty('主持', { 美玉: 'mei' })]);
    const url = await linkOf('mei');
    assert.equal((await feedOf(url, g.google))[0].DTSTART, '20261224T110000Z');
    const stuck: GoogleApi = { ...g.google, get: () => new Promise(() => {}) };
    later(61);
    const started = Date.now();
    const r = await open(url, { google: stuck, googleWaitMs: 200 });
    assert.ok(Date.now() - started < 5000, 'not until the function times out');
    assert.equal(eventsIn(r.body)[0].DTSTART, '20261224T110000Z');
  });

  test('moved to another day: the same event; taken off or the roster gone: gone', async () => {
    const mine = [duty('司琴', { 美玉: 'mei' })];
    await day('2026-10-04', mine);
    await day('2026-10-11', mine);
    await eventDay('x1', '2026-12-24', mine);
    const url = await linkOf('mei');
    const before = await feedOf(url);
    assert.equal(new Set(before.map((e) => e.UID)).size, 3);

    // 改到別天 as the app saves it, twice over; and the event moved.
    const gone = (movedTo: string) => ({ noService: true, movedTo });
    await day('2026-10-04', [duty('司琴', {})], gone('2026-10-05'));
    await day('2026-10-05', [duty('司琴', {})], { ...gone('2026-10-06'), movedFrom: '2026-10-04' });
    await day('2026-10-06', mine, { movedFrom: '2026-10-05' });
    await db.doc('churches/C1/rosters/ev_x1').update({ dateKey: '2026-12-25', endDateKey: '2026-12-25' });
    later(61);
    const byStart = (events: Record<string, string>[]) => Object.fromEntries(events.map((e) => [e['DTSTART;VALUE=DATE'], e.UID]));
    const [was, is] = [byStart(before), byStart(await feedOf(url))];
    assert.deepEqual(is, { 20261006: was['20261004'], 20261011: was['20261011'], 20261225: was['20261224'] });

    await day('2026-10-06', [duty('司琴', { 湯姆: 'tom' })], { movedFrom: '2026-10-05' });
    await db.doc('churches/C1/rosters/2026-10-11_sunday').delete();
    later(122);
    assert.deepEqual(byStart(await feedOf(url)), { 20261225: was['20261224'] });
  });

  test('only of the link’s church', async () => {
    await seedChurch('C2', { mei: 'staff' }, { name: '平安教會' });
    await services('C2');
    await day('2026-10-04', [duty('司琴', { 美玉: 'mei' })]);
    await day('2026-10-11', [duty('招待', { 美玉: 'mei' })], {}, 'sunday', 'C2');
    const [one, two] = [await linkOf('mei'), await linkOf('mei', 'C2')];
    assert.notEqual(one, two);
    assert.deepEqual((await feedOf(one)).map((e) => e.SUMMARY), ['司琴 · 主日崇拜']);
    assert.deepEqual((await feedOf(two)).map((e) => e.SUMMARY), ['招待 · 主日崇拜']);
  });
});

describe('服事加到手機日曆: the link', () => {
  test('the same one each time, even asked for twice at once; only a member of an open church has one', async () => {
    const [a, b] = await Promise.all([linkOf('mei'), linkOf('mei')]);
    assert.equal(a, b);
    assert.equal(await linkOf('mei'), a);
    assert.notEqual(await linkOf('tom'), a);
    for (const call of [calendarFeedUrl, calendarFeedReset]) {
      await rejectsWith(call(wired(), null, { churchId: 'C1' }), 'permissionDenied');
      await rejectsWith(call(wired(), caller('eve'), { churchId: 'C1' }), 'permissionDenied');
    }
    await db.doc('churches/C1').update({ status: 'suspended' });
    for (const call of [calendarFeedUrl, calendarFeedReset]) await rejectsWith(call(wired(), caller('mei'), { churchId: 'C1' }), 'churchClosed');
  });

  test('the token is kept only sealed and hashed, and never logged', async () => {
    const logged: unknown[] = [];
    const undo = (['log', 'info', 'warn', 'error'] as const).map((k) => {
      const was = console[k];
      console[k] = (...args: unknown[]) => void logged.push(...args);
      return () => void (console[k] = was);
    });
    let token: string;
    try {
      const url = await linkOf('mei');
      token = url.split('/ical/')[1].replace('.ics', '');
      await open(url);
      await calendarFeedReset(wired(), caller('mei'), { churchId: 'C1' });
      await open(url);
    } finally {
      undo.forEach((u) => u());
    }
    const url = await linkOf('mei');
    const kept = (await db.collection('calendarFeeds').get()).docs;
    assert.equal(kept.length, 1);
    const now = url.split('/ical/')[1].replace('.ics', '');
    assert.ok(!JSON.stringify([kept[0].id, kept[0].data()]).includes(now));
    assert.ok(!logged.map(String).join('\n').includes(token));
  });

  test('whatever is wrong with a link, the same 404', async () => {
    const wrong = await open('https://app.example/ical/' + 'A'.repeat(43) + '.ics');
    assert.equal(wrong.status, 404);
    assert.equal(wrong.headers['X-Robots-Tag'], 'noindex, nofollow');
    const is404 = async (url: string, why: string, opts = {}) => assert.deepEqual(await open(url, opts), wrong, why);
    for (const path of ['/ical/', '/ical/short.ics', '/ical/../x.ics', '/ical/' + 'A'.repeat(43)]) {
      assert.deepEqual(await calendarFeed(wired(), { method: 'GET', path }), wrong, path);
    }

    const old = await linkOf('mei');
    assert.equal((await open(old)).status, 200, 'and its calendar kept');
    const { url } = await calendarFeedReset(wired(), caller('mei'), { churchId: 'C1' });
    await is404(old, 'reset');
    assert.equal((await open(url)).status, 200);
    assert.equal(await linkOf('mei'), url);
    await is404(url, 'not a read', { method: 'POST' });

    for (const status of ['suspended', 'deleted']) {
      await db.doc('churches/C1').update({ status });
      await is404(url, status);
    }
    await db.doc('churches/C1').update({ status: 'active' });
    assert.equal((await open(url)).status, 200);
    await db.doc('churches/C1/members/mei').delete();
    await is404(url, 'left, before anything was cleared');
  });

  test('left and joined again before the clearing ran: the old link stays dead', async () => {
    const old = await linkOf('mei');
    const was = await db.doc('churches/C1/members/mei').get();
    await was.ref.delete();
    await db.doc('churches/C1/members/mei').set(was.data()!);
    assert.equal((await open(old)).status, 404);
    const now = await linkOf('mei');
    assert.notEqual(now, old);
    assert.equal((await open(now)).status, 200);
    assert.equal((await open(old)).status, 404);
    assert.equal((await db.collection('calendarFeeds').get()).size, 1, 'the old one gone');
  });

  test('asked again and again within an hour it is not made again, and unchanged says so', async () => {
    await day('2026-10-04', [duty('司琴', { 美玉: 'mei' })]);
    const url = await linkOf('mei');
    const first = await open(url);
    assert.equal(first.headers['Cache-Control'], 'private, max-age=3600');
    assert.equal(first.headers['X-Robots-Tag'], 'noindex, nofollow');
    await day('2026-10-11', [duty('司琴', { 美玉: 'mei' })]);
    later(59);
    assert.equal((await open(url)).body, first.body);
    const same = await open(url, { ifNoneMatch: `W/${first.headers.ETag}` });
    assert.deepEqual([same.status, same.body], [304, '']);
    later(61);
    const next = await open(url, { ifNoneMatch: first.headers.ETag });
    assert.equal(next.status, 200);
    assert.equal(eventsIn(next.body).length, 2);
    later(122);
    assert.equal((await open(url)).headers.ETag, next.headers.ETag, 'made again, nothing changed');
  });
});

describe('服事加到手機日曆: cleared', () => {
  const left = async () => (await db.collection('calendarFeeds').get()).docs.map((d) => `${d.get('cid')}/${d.get('uid')}`).sort();

  beforeEach(async () => {
    await seedChurch('C2', { mei: 'staff', boss: 'admin' });
    for (const [uid, cid] of [['mei', 'C1'], ['mei', 'C2'], ['tom', 'C1']]) await linkOf(uid, cid);
  });

  test('leaving a church: that church’s', async () => {
    const was = await db.doc('churches/C1/members/mei').get();
    await was.ref.delete();
    await onMemberDeleted({ ...wired(), messaging: fakePush().messaging }, 'C1', was, 'mei');
    assert.deepEqual(await left(), ['C1/tom', 'C2/mei']);
  });

  test('deleting the account: all of theirs', async () => {
    await auth.createUser({ uid: 'mei' }).catch(() => {});
    await deleteAccount({ ...plain, auth }, caller('mei'));
    assert.deepEqual(await left(), ['C1/tom']);
  });

  test('a deleted church purged: everyone’s there', async () => {
    await db.doc('churches/C1').update({ status: 'deleted', deletedAt: new Date('2026-01-01') });
    assert.deepEqual(await purgeDeletedChurches(purgeDeps), ['C1']);
    assert.deepEqual(await left(), ['C2/mei']);
  });
});
