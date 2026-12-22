import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import type { Timestamp } from 'firebase-admin/firestore';

import { calendarDisconnect, calendarEvents, calendarWrite, checkEventRosterGroup, type CalendarEvent } from '../src/calendar.js';
import { addCopy } from '../src/appEvents.js';
import { calendarFeed, calendarFeedUrl } from '../src/calendarFeed.js';
import { onCalendarPicked, runDueMoves } from '../src/calendarMove.js';
import { setChurchTimeZone } from '../src/church.js';
import { syncEventRosters } from '../src/eventSync.js';
import { weeklyDetails } from '../src/weeklyRoster.js';
import {
  at, camp, connect, consent, during, failing, freshChurch, googleSays, inGoogle, job, kept, NOW, past, pick, practice, read, remove, rosterAt, rosterFor, save, settings, titles, triggered, world, type World,
} from './calendarWorld.js';
import { caller, clearFirestore, db, rejectsWith, seedChurch, setNow } from './support.js';

beforeEach(freshChurch);

describe('picking a calendar', () => {
  test('puts every event of the church’s own in it, the ones to come first, under the same ids; rosters are not touched', async () => {
    const d = world();
    const old = await save(d, past);
    const later = await save(d, { ...camp, groups: ['ministry:worship'], location: '山上' });
    const next = await save(d, practice);
    await rosterFor(next);
    const roster = await rosterAt(next.id!).get();
    const before = await read(d);
    await connect(d);
    assert.deepEqual(d.events.map((e) => e.id), [next.id, later.id, old.id]);
    const there = d.events[1];
    assert.deepEqual([there.title, there.start, there.end, there.allDay, there.location, there.groups], ['退修會', '2026-10-30', '2026-11-02', true, '山上', ['ministry:worship']]);
    // As before, but for Google's own link.
    assert.deepEqual((await read(d)).map(({ link: _, ...e }) => e), before);
    const after = await rosterAt(next.id!).get();
    assert.ok(after.updateTime!.isEqual(roster.updateTime!));
    assert.equal((await kept(next.id!).get()).get('calendarId'), 'cal-1');
    assert.equal((await kept(next.id!).get()).get('moving'), undefined);
    assert.equal((await job.get()).get('pending'), false);
  });

  test('shows both sides’ events at once, before anything is moved', async () => {
    const d = world([{ id: 'e1', title: '同工會', start: '2026-10-10', end: '2026-10-11', allDay: true }]);
    await save(d, practice);
    await consent(d);
    await pick(d);
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱']);
  });

  test('a church with no events of its own: nothing is asked of Google, nothing is kept', async () => {
    const d = world([{ id: 'e1', title: '同工會', start: '2026-10-10', end: '2026-10-11', allDay: true }]);
    await connect(d);
    assert.equal((await job.get()).exists, false);
    const calls = { ...d.calls };
    at(120);
    await runDueMoves(d);
    assert.deepEqual({ ...d.calls }, calls);
    assert.equal((await db.collection('churches/C1/calendarEvents').get()).size, 0);
  });

  test('a change of the settings that picks nothing starts nothing', async () => {
    const d = world();
    await save(d, practice);
    await consent(d);
    await triggered(d);
    assert.equal((await job.get()).exists, false);
    await pick(d);
    const s = await settings.get();
    await onCalendarPicked(d, 'C1', s, s);
    await onCalendarPicked(d, 'C1', s, undefined);
    assert.equal((await job.get()).exists, false);
    assert.equal(d.events.length, 0);
  });
});

describe('what goes wrong on the way', () => {
  test('retries wait 1, 2, 4… hours, a day at most, and go on until it is done', async () => {
    const d = world();
    const e = await save(d, practice);
    await consent(d);
    await pick(d);
    d.goDown();
    await triggered(d);
    const waits: number[] = [];
    for (let i = 0, minutes = 0; i < 7; i++) {
      const nextAt = ((await job.get()).get('nextAt') as Timestamp).toMillis();
      const wait = (nextAt - NOW.getTime()) / 60e3 - minutes;
      waits.push(Math.round((wait + 5) / 60));
      const tokens = d.calls.tokens;
      at(minutes + wait - 1);
      await runDueMoves(d);
      assert.equal(d.calls.tokens, tokens, 'not before it is due');
      at((minutes += wait));
      await runDueMoves(d);
    }
    assert.deepEqual(waits, [1, 2, 4, 8, 16, 24, 24]);
    d.comeBack();
    at(60 * 24 * 10);
    await runDueMoves(d);
    assert.deepEqual(d.events.map((x) => x.id), [e.id]);
    assert.equal((await job.get()).get('pending'), false);
  });

  test('one Google will not take does not hold up the others, and is still shown', async () => {
    const d = world();
    const bad = await save(d, practice);
    const good = await save(d, camp);
    failing(d, 'insert', { id: bad.id, times: 2 });
    await connect(d);
    assert.deepEqual(d.events.map((e) => e.id), [good.id]);
    assert.deepEqual(titles(await read(d)), ['練唱', '退修會']);
    at(60);
    await runDueMoves(d);
    assert.equal((await job.get()).get('pending'), true);
    at(300);
    await runDueMoves(d);
    assert.deepEqual(d.events.map((e) => e.id), [good.id, bad.id]);
    assert.equal((await job.get()).get('pending'), false);
  });

  /** Three that Google always answers so, and one after them it takes. */
  const threeAndOne = async (says: string) => {
    const d = world();
    const bad: string[] = [];
    for (const day of [10, 11, 12]) bad.push((await save(d, { ...practice, title: `壞${day}`, start: `2026-10-${day}T19:00:00`, end: `2026-10-${day}T20:00:00` })).id!);
    const good = await save(d, practice);
    failing(d, 'insert', { ids: bad, times: Infinity, says });
    await connect(d);
    return { d, bad, good };
  };

  test('several in a row Google will never take do not hold up those after them', async () => {
    for (const says of ['google 400: invalid', 'google 404: Not Found', 'google 403: {"reason":"forbiddenForNonOrganizer"}']) {
      const { d, good } = await threeAndOne(says);
      assert.deepEqual(d.events.map((e) => e.id), [good.id], says);
      assert.deepEqual(titles(await read(d)), ['壞10', '壞11', '壞12', '練唱']);
      await clearFirestore();
      await seedChurch('C1', { pastor: 'admin', editor: 'staff', staff: 'staff' });
      await db.doc('churches/C1/members/editor').update({ groups: ['calendar-editors'] });
    }
  });

  test('three in a row that say it is Google: no more are tried now, and next time the others go first', async () => {
    for (const says of ['google 503: try later', 'google 429: slow down', 'google 403: {"reason":"rateLimitExceeded"}', 'fetch failed']) {
      setNow(NOW);
      const { d, good } = await threeAndOne(says);
      assert.deepEqual(d.events, [], says);
      at(60);
      await runDueMoves(d);
      assert.deepEqual(d.events.map((e) => e.id), [good.id], says);
      assert.equal((await job.get()).get('pending'), true);
      await clearFirestore();
      await seedChurch('C1', { pastor: 'admin', editor: 'staff', staff: 'staff' });
      await db.doc('churches/C1/members/editor').update({ groups: ['calendar-editors'] });
    }
  });

  test('made in Google and then cut off: found there by its id, not made again', async () => {
    const d = world();
    const e = await save(d, practice);
    failing(d, 'insert', { after: true });
    await connect(d);
    assert.equal((await kept(e.id!).get()).get('moving').to, 'cal-1', 'where it was going is known');
    assert.deepEqual(titles(await read(d)), ['練唱'], 'shown once');
    at(60);
    await runDueMoves(d);
    assert.equal(d.events.length, 1);
    assert.equal((await kept(e.id!).get()).get('calendarId'), 'cal-1');
  });

  test('an instance that stops midway: its lease runs out and the next one goes on', async () => {
    const d = world();
    await save(d, practice);
    await save(d, camp);
    await consent(d);
    await pick(d);
    let stuck!: () => void;
    const reached = new Promise<void>((resolve) => (stuck = resolve));
    const { insert } = d.google;
    d.google.insert = async (...args) => {
      await insert(...args);
      stuck();
      return new Promise(() => {});
    };
    await Promise.race([triggered(d), reached]);
    d.google.insert = insert;
    at(5);
    await runDueMoves(d);
    assert.equal(d.events.length, 1, 'still the first one’s');
    at(11);
    await runDueMoves(d);
    assert.deepEqual(titles(d.events), ['練唱', '退修會']);
    assert.equal((await job.get()).get('pending'), false);
  });

  test('two at once: one works, nothing is doubled', async () => {
    const d = world();
    for (let i = 10; i < 18; i++) await save(d, { ...practice, title: `練唱${i}`, start: `2026-10-${i}T19:00:00`, end: `2026-10-${i}T20:00:00` });
    await consent(d);
    await pick(d);
    await Promise.all([triggered(d), triggered(d), runDueMoves(d), runDueMoves(d)]);
    at(60);
    await runDueMoves(d);
    assert.equal(d.events.length, 8);
    assert.equal(new Set(d.events.map((e) => e.id)).size, 8);
  });

  test('out of time: stops between events and goes on at the next run', async () => {
    const d = world();
    await save(d, practice);
    await save(d, camp);
    during(d, 'insert', async () => at(8));
    await connect(d);
    assert.equal(d.events.length, 1);
    at(30);
    await runDueMoves(d);
    assert.equal(d.events.length, 2);
    assert.equal((await job.get()).get('pending'), false);
  });

  test('an id Google has cancelled is put on again', async () => {
    const d = world();
    const e = await save(d, practice);
    d.events.push({ id: e.id, title: '', start: '', end: '', allDay: false, cancelled: true });
    await connect(d);
    assert.deepEqual(inGoogle(d).map((x) => [x.id, x.title]), [[e.id, '練唱']]);
    assert.equal((await kept(e.id!).get()).get('calendarId'), 'cal-1');
  });

  /** Google says [e]'s id is taken, and that it has none by it. */
  const takenNotFound = (d: World) => {
    d.google.look = async () => null;
    d.google.insert = async () => null;
  };

  test('an id Google says is taken but does not find: put on by that id', async () => {
    const d = world();
    const e = await save(d, practice);
    takenNotFound(d);
    await connect(d);
    assert.deepEqual(inGoogle(d).map((x) => [x.id, x.title]), [[e.id, '練唱']]);
    const doc = await kept(e.id!).get();
    assert.deepEqual([doc.get('calendarId'), doc.get('moving')], ['cal-1', undefined]);
    assert.equal((await job.get()).get('pending'), false);
  });

  test('and not put on by it either: it stays ours, and is tried again', async () => {
    const d = world();
    const e = await save(d, practice);
    const { look, insert } = d.google;
    takenNotFound(d);
    failing(d, 'upsert', { says: 'google 404: Not Found' });
    await connect(d);
    assert.deepEqual(d.events, []);
    assert.equal((await kept(e.id!).get()).get('calendarId'), undefined);
    assert.deepEqual(titles(await read(d)), ['練唱']);
    assert.equal((await job.get()).get('pending'), true);
    Object.assign(d.google, { look, insert });
    at(60);
    await runDueMoves(d);
    assert.deepEqual(d.events.map((x) => x.id), [e.id]);
    assert.equal((await job.get()).get('pending'), false);
  });

  test('disconnected while it is being moved: it stops, and the event is still the church’s', async () => {
    const d = world();
    const first = await save(d, practice);
    await save(d, camp);
    during(d, 'insert', () => calendarDisconnect(d, caller('pastor'), { churchId: 'C1' }));
    await connect(d);
    assert.equal(d.events.length, 1);
    assert.equal((await job.get()).exists, false);
    assert.equal((await kept(first.id!).get()).get('calendarId'), 'cal-1');
    assert.deepEqual(titles(await read(d)), ['練唱', '退修會']);
    // The same calendar again: the first is known, the second goes too.
    await connect(d);
    assert.equal(d.events.length, 2);
  });

  test('another calendar picked while it is being moved: it goes on into that one', async () => {
    const d = world();
    await save(d, practice);
    await save(d, camp);
    const into: string[] = [];
    const { insert } = d.google;
    d.google.insert = async (token, calendarId, e) => {
      into.push(calendarId);
      if (into.length === 1) {
        await pick(d, 'cal-2');
        await triggered(d);
      }
      return insert(token, calendarId, e);
    };
    await connect(d);
    assert.equal(into[0], 'cal-1');
    assert.ok(into.slice(1).length > 0 && into.slice(1).every((c) => c === 'cal-2'));
    for (const doc of (await db.collection('churches/C1/calendarEvents').get()).docs) assert.equal(doc.get('calendarId'), 'cal-2');
  });
});

describe('changed while it is being moved', () => {
  test('an edit in the App goes to Google too', async () => {
    const d = world();
    const e = await save(d, practice);
    during(d, 'insert', () => save(d, { ...practice, id: e.id, title: '練唱（改）', start: '2026-10-18T19:00:00', end: '2026-10-18T20:00:00' }));
    await connect(d);
    assert.deepEqual(d.events.map((x) => [x.id, x.title]), [[e.id, '練唱（改）']]);
    assert.equal(Date.parse(d.events[0].start), Date.parse('2026-10-18T19:00:00+08:00'));
    assert.equal((await kept(e.id!).get()).get('title'), '練唱（改）');
  });

  test('between a failure and the retry, read and written in the same place', async () => {
    const d = world();
    const e = await save(d, practice);
    failing(d, 'insert', { after: true });
    await connect(d);
    await save(d, { ...practice, id: e.id, title: '練唱（改）' });
    assert.deepEqual(titles(await read(d)), ['練唱（改）']);
    at(60);
    await runDueMoves(d);
    assert.deepEqual(titles(d.events), ['練唱（改）']);
    assert.deepEqual(titles(await read(d)), ['練唱（改）']);
  });

  test('deleted in the App: deleted in Google, and not shown meanwhile', async () => {
    const d = world();
    const e = await save(d, practice);
    failing(d, 'insert', { after: true });
    await connect(d);
    await remove(d, e);
    assert.deepEqual(await read(d), []);
    await rejectsWith(save(d, { ...practice, id: e.id }), 'notFound');
    at(60);
    await runDueMoves(d);
    assert.deepEqual(inGoogle(d), []);
    at(75);
    assert.deepEqual(await read(d), []);
    assert.equal((await kept(e.id!).get()).get('title'), undefined);
  });

  test('changed in Google since it got there: Google’s is kept, unless the App’s was saved after', async () => {
    for (const later of ['google', 'app']) {
      const d = world();
      const e = await save(d, practice);
      failing(d, 'insert', { after: true });
      await connect(d);
      const app = () => save(d, { ...practice, id: e.id, title: '練唱（App）' });
      at(5);
      if (later === 'google') await app();
      at(10);
      d.edit(e.id!, { title: '練唱（Google）', location: '副堂' });
      at(15);
      if (later === 'app') await app();
      at(75);
      await runDueMoves(d);
      const doc = await kept(e.id!).get();
      // Only the title was changed on both sides.
      const expected = [later === 'app' ? '練唱（App）' : '練唱（Google）', '副堂'];
      assert.deepEqual([d.events[0].title, d.events[0].location], expected);
      assert.deepEqual([doc.get('title'), doc.get('location')], expected);
      await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
      await kept(e.id!).delete();
      setNow(NOW);
    }
  });

  test('deleted in Google since it got there: it stays deleted, its roster cancelled', async () => {
    const d = world();
    const e = await save(d, practice);
    await rosterFor(e);
    failing(d, 'insert', { after: true });
    await connect(d);
    at(10);
    await d.google.remove('access', 'cal-1', e.id!);
    at(60);
    await runDueMoves(d);
    assert.deepEqual(inGoogle(d), []);
    assert.ok((await kept(e.id!).get()).get('deletedAt'));
    assert.ok((await rosterAt(e.id!).get()).get('cancelledAt'));
  });

  test('saved by someone whose app still thought no calendar was connected: it is in Google', async () => {
    const d = world();
    const e = await save(d, practice);
    // Picked, and moved, between that save's look at the connection and its write.
    const real = d.db;
    let done = false;
    const slow = new Proxy(real, {
      get(target, key) {
        if (key === 'runTransaction') {
          return async (...args: unknown[]) => {
            if (!done) {
              done = true;
              await connect(d);
            }
            return (target.runTransaction as (...a: unknown[]) => Promise<unknown>)(...args);
          };
        }
        const v = Reflect.get(target, key, target) as unknown;
        return typeof v === 'function' ? v.bind(target) : v;
      },
    });
    await save({ ...d, db: slow }, { ...practice, id: e.id, title: '練唱（改）' });
    assert.deepEqual(titles(d.events), ['練唱（改）']);
    assert.equal((await kept(e.id!).get()).get('title'), '練唱（改）');
    done = false;
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    const made = await save({ ...d, db: slow }, camp);
    assert.ok(d.events.some((x) => x.id === made.id), 'a new one goes to Google');
    assert.equal((await kept(made.id!).get()).get('calendarId'), 'cal-1');
  });
});

describe('deleted in the App with a change Google has not got yet', () => {
  /** Moved, then changed with no calendar connected. */
  const changed = async () => {
    const d = world();
    const e = await save(d, practice);
    await rosterFor(e);
    await connect(d);
    at(60);
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    await save(d, { ...practice, id: e.id, title: '改過' });
    at(120);
    await consent(d);
    return { d, e };
  };
  const stays = async (d: World, id: string) => {
    at(24 * 60 + 150);
    await runDueMoves(d);
    await syncEventRosters(d);
    assert.deepEqual(inGoogle(d), []);
    assert.deepEqual(await read(d), []);
    const doc = await kept(id).get();
    assert.ok(doc.get('deletedAt'));
    assert.equal(doc.get('moving'), undefined);
    assert.ok((await rosterAt(id).get()).get('cancelledAt'));
  };

  test('the same calendar picked again, before its turn: it stays deleted, its roster cancelled', async () => {
    const { d, e } = await changed();
    await pick(d);
    await remove(d, e);
    at(121);
    await triggered(d);
    await stays(d, e.id!);
  });

  test('while it is being moved', async () => {
    for (const method of ['look', 'upsert'] as const) {
      setNow(NOW);
      const { d, e } = await changed();
      await pick(d);
      during(d, method, () => remove(d, e));
      at(121);
      await triggered(d);
      await stays(d, e.id!);
      await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
      await kept(e.id!).delete();
    }
  });

  test('with its whole series', async () => {
    const day = { start: '2026-10-17T11:00:00Z', end: '2026-10-17T13:00:00Z', allDay: false };
    const id = 'ser_20261017T110000Z';
    const d = world([{ id: 'ser', title: '練唱', start: '2026-10-10T11:00:00Z', end: '2026-10-10T13:00:00Z', allDay: false }, { id, title: '練唱', ...day, recurringEventId: 'ser', originalStart: day.start }]);
    const e = await save(d, practice);
    await rosterFor(e);
    await connect(d);
    assert.equal((await kept(e.id!).get()).get('mergedInto'), id);
    at(60);
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    await save(d, { ...practice, id, title: '改過' });
    at(120);
    await consent(d);
    await pick(d);
    await calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'delete', eventId: id, event: day, scope: 'all', appEvents: true });
    at(121);
    await triggered(d);
    await stays(d, id);
  });
});

describe('the same event in Google already', () => {
  const theirs = (extra: Partial<CalendarEvent> = {}): CalendarEvent => ({
    id: 'google1', title: '練唱 ', start: '2026-10-17T11:00:00Z', end: '2026-10-17T12:30:00Z', allDay: false, ...extra,
  });

  test('is that one from then on: what it lacks filled in, the roster on it, the old id still good', async () => {
    const d = world([theirs()]);
    const e = await save(d, { ...practice, location: '副堂', groups: ['ministry:worship'] });
    await rosterFor(e);
    await connect(d);
    assert.equal(d.events.length, 1);
    assert.deepEqual([d.events[0].location, d.events[0].groups, d.events[0].end], ['副堂', ['ministry:worship'], '2026-10-17T12:30:00Z']);
    assert.equal((await rosterAt(e.id!).get()).exists, false);
    const roster = await rosterAt('google1').get();
    assert.deepEqual([roster.get('eventId'), roster.get('duties')[0].people, roster.get('calendarId')], ['google1', ['staff'], 'cal-1']);
    assert.equal((await read(d)).length, 1);
    assert.equal((await kept('google1').get()).get('calendarId'), 'cal-1');
    // From a screen opened before.
    const edited = await save(d, { ...practice, id: e.id, title: '練唱（改）' });
    assert.equal(edited.id, 'google1');
    assert.deepEqual(titles(d.events), ['練唱（改）']);
    await remove(d, e);
    assert.deepEqual(inGoogle(d), []);
    assert.ok((await rosterAt('google1').get()).get('cancelledAt'));
  });

  test('deleted from a screen opened before, and undone: the roster is back on it', async () => {
    const d = world([theirs()]);
    const e = await save(d, { ...practice, groups: ['ministry:worship'] });
    await rosterFor(e, { group: 'ministry:worship' });
    await connect(d);
    const undo = (who: string) =>
      calendarWrite(d, caller(who), { churchId: 'C1', op: 'upsert', event: { ...practice, group: 'ministry:media' }, restoreRosterOf: e.id, appEvents: true });
    await remove(d, e);
    // Whose the roster is, is asked of the one it is now.
    await db.doc('churches/C1/members/staff').update({ leadMinistries: ['media'] });
    await rejectsWith(undo('staff'), 'permissionDenied');
    const { event } = await undo('editor');
    const roster = await rosterAt(event!.id!).get();
    assert.deepEqual([roster.get('duties')?.[0].people, roster.get('cancelledAt')], [['staff'], undefined]);
    assert.equal((await rosterAt('google1').get()).exists, false);
  });

  /** On 'google1' and, saved from a screen opened before, on the old id too: their duties. */
  const twoRosters = async (there: object[], old: object[]) => {
    const d = world([theirs()]);
    const e = await save(d, practice);
    await connect(d);
    await rosterFor(theirs(), { duties: there, calendarId: 'cal-1' });
    await rosterFor(e, { duties: old, via: 'app' });
    return { d, e };
  };
  const synced = async (d: World) => {
    at(150);
    await syncEventRosters(d);
  };

  test('a roster saved on the old id while the new one has its own: nobody on either is lost', async () => {
    const { d, e } = await twoRosters(
      [{ role: '司琴', people: ['staff'], uids: { staff: 'staff' } }, { role: '主領', people: ['阿明'], uids: {} }, { role: '音控', people: [], uids: { 阿華: 'gone' }, undecided: true }],
      [{ role: '司琴', people: ['staff', '阿美'], uids: { 阿美: 'mei' } }, { role: '鼓手', people: ['一組'], groups: { 一組: 'g1' } }, { role: '音控', people: ['阿華'], uids: {} }],
    );
    await synced(d);
    assert.equal((await rosterAt(e.id!).get()).exists, false);
    const roster = await rosterAt('google1').get();
    assert.equal(roster.get('cancelledAt'), undefined);
    assert.deepEqual(roster.get('duties'), [
      { role: '司琴', people: ['staff', '阿美'], uids: { staff: 'staff', 阿美: 'mei' } },
      { role: '主領', people: ['阿明'], uids: {} },
      { role: '音控', people: ['阿華'], uids: {} },
      { role: '鼓手', people: ['一組'], groups: { 一組: 'g1' } },
    ]);
  });

  const apart: Record<string, { duties?: object[]; seed?: (id: string) => Promise<unknown> }> = {
    'one name for two people': { duties: [{ role: '司琴', people: ['staff'], uids: { staff: 'other' } }] },
    'a duty twice': { duties: [{ role: '司琴', people: ['阿美'], uids: {} }, { role: '司琴', people: ['阿華'], uids: {} }] },
    'files on it': { seed: (id) => db.doc(`churches/C1/rosterNotes/ev_${id}`).set({ text: '譜' }) },
    'someone asked to take over a duty on it': { seed: (id) => db.doc('churches/C1/swapRequests/s1').set({ rosterId: `ev_${id}`, status: 'open' }) },
  };
  for (const [what, { duties = [{ role: '鼓手', people: ['阿美'], uids: {} }], seed }] of Object.entries(apart)) {
    test(`not sure how to make them one (${what}): both stay on`, async () => {
      const there = [{ role: '司琴', people: ['staff'], uids: { staff: 'staff' } }];
      const { d, e } = await twoRosters(there, duties);
      await seed?.(e.id!);
      await synced(d);
      const [old, now] = [await rosterAt(e.id!).get(), await rosterAt('google1').get()];
      assert.deepEqual([old.get('duties'), old.get('cancelledAt')], [duties, undefined]);
      assert.deepEqual([now.get('duties'), now.get('cancelledAt')], [there, undefined]);
    });
  }

  test('not sure how to make them one: the old one goes by the event’s title and days all the same', async () => {
    const [there, old] = [[{ role: '司琴', people: ['staff'], uids: { staff: 'staff' } }], [{ role: '司琴', people: ['staff'], uids: { staff: 'other' } }]];
    const { d, e } = await twoRosters(there, old);
    await synced(d);
    d.edit('google1', { title: '練唱（改期）', start: '2026-10-24T11:00:00Z', end: '2026-10-24T13:00:00Z' });
    at(24 * 60 + 150);
    await syncEventRosters(d);
    for (const [id, duties] of [[e.id!, old], ['google1', there]] as const) {
      const r = await rosterAt(id).get();
      assert.deepEqual([r.get('title'), r.get('dateKey'), r.get('endDateKey'), r.get('duties'), r.get('cancelledAt')], ['練唱（改期）', '2026-10-24', '2026-10-24', duties, undefined], id);
    }
    // And when no calendar is connected.
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    await save(d, { ...practice, id: 'google1', title: '練唱（又改）' });
    at(48 * 60 + 150);
    await syncEventRosters(d);
    const r = await rosterAt(e.id!).get();
    assert.deepEqual([r.get('title'), r.get('dateKey'), r.get('duties'), r.get('cancelledAt')], ['練唱（又改）', '2026-10-17', old, undefined]);
  });

  for (const looked of [true, false]) {
    test(`a roster saved on the old id after its day of a series took a new one in Google (${looked ? 'after' : 'before'} the hourly look): it goes there`, async () => {
      const day = { title: '練唱', start: '2026-10-17T11:00:00Z', end: '2026-10-17T13:00:00Z', allDay: false, recurringEventId: 'ser', originalStart: '2026-10-17T11:00:00Z' };
      const [was, now] = ['ser_20261017T110000Z', 'ser_20261017T120000Z'];
      const d = world([{ id: was, ...day }]);
      const e = await save(d, practice);
      await connect(d);
      assert.equal((await kept(e.id!).get()).get('mergedInto'), was);
      at(30);
      d.edit(was, { cancelled: true });
      d.events.push({ ...day, id: now, start: '2026-10-17T12:00:00Z', end: '2026-10-17T14:00:00Z', originalStart: '2026-10-17T12:00:00Z' });
      at(60);
      if (looked) await runDueMoves(d);
      // An old screen knows neither the series nor the calendar.
      await rosterFor(e);
      await synced(d);
      assert.equal((await rosterAt(e.id!).get()).exists, false);
      const r = await rosterAt(now).get();
      assert.deepEqual([r.get('duties')?.[0].people, r.get('cancelledAt')], [['staff'], undefined]);
    });
  }

  test('a roster saved on the old id after the new one was deleted in Google: cancelled, but not when it cannot be read', async () => {
    const d = world([theirs()]);
    const e = await save(d, practice);
    await connect(d);
    await rosterFor(e);
    d.edit('google1', { cancelled: true });
    d.goDown();
    await synced(d);
    assert.equal((await rosterAt(e.id!).get()).get('cancelledAt'), undefined);
    d.comeBack();
    at(24 * 60 + 150);
    await syncEventRosters(d);
    assert.ok((await rosterAt(e.id!).get()).get('cancelledAt'));
  });

  test('a day of a series, whose time is then changed in Google: the roster goes to the day’s new id', async () => {
    const day = { title: '練唱', start: '2026-10-17T11:00:00Z', end: '2026-10-17T13:00:00Z', allDay: false, recurringEventId: 'ser', originalStart: '2026-10-17T11:00:00Z' };
    const [old, now] = ['ser_20261017T110000Z', 'ser_20261017T120000Z'];
    const d = world([{ id: old, ...day }]);
    const e = await save(d, practice);
    await rosterFor(e);
    await connect(d);
    at(8 * 60 + 35);
    d.edit(old, { cancelled: true });
    d.events.push({ ...day, id: now, start: '2026-10-17T12:00:00Z', end: '2026-10-17T14:00:00Z', originalStart: '2026-10-17T12:00:00Z' });
    at(9 * 60 + 40);
    await runDueMoves(d);
    assert.ok((await kept(old).get()).get('deletedAt'));
    at(24 * 60 + 150);
    await syncEventRosters(d);
    assert.equal((await rosterAt(old).get()).exists, false);
    const roster = await rosterAt(now).get();
    assert.deepEqual([roster.get('duties')?.[0].people, roster.get('cancelledAt')], [['staff'], undefined]);
  });

  test('a day of a series deleted in Google, and in the App: the roster is cancelled', async () => {
    const id = 'ser_20261017T110000Z';
    for (const where of ['Google', 'App']) {
      setNow(NOW);
      const d = world([theirs({ id, title: '練唱', recurringEventId: 'ser', originalStart: '2026-10-17T11:00:00Z' })]);
      // The next day's, which is not that one.
      if (where === 'App') d.events.push(theirs({ id: 'ser_20261018T110000Z', start: '2026-10-18T11:00:00Z', end: '2026-10-18T13:00:00Z', recurringEventId: 'ser', originalStart: '2026-10-18T11:00:00Z' }));
      const e = await save(d, practice);
      await rosterFor(e);
      await connect(d);
      at(20);
      if (where === 'Google') await d.google.remove('access', 'cal-1', id);
      else await remove(d, { ...e, id });
      at(60);
      await runDueMoves(d);
      // Saved again from an old screen.
      if (where === 'App') await rosterFor(theirs({ id }), { recurringEventId: 'ser', originalStart: '2026-10-17T11:00:00Z', calendarId: 'cal-1' });
      at(150);
      await syncEventRosters(d);
      assert.ok((await rosterAt(id).get()).get('cancelledAt'), where);
      await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
      for (const c of ['calendarEvents', 'rosters']) for (const doc of (await db.collection(`churches/C1/${c}`).get()).docs) await doc.ref.delete();
    }
  });

  test('cut off halfway, it is the same the next time', async () => {
    const d = world([theirs()]);
    const e = await save(d, { ...practice, location: '副堂' });
    const { patchSeries } = d.google;
    let first = true;
    d.google.patchSeries = async (...args) => {
      await patchSeries(...args);
      if (first) {
        first = false;
        throw googleSays('google 503');
      }
    };
    await connect(d);
    at(60);
    await runDueMoves(d);
    assert.deepEqual(d.events.map((x) => [x.id, x.location]), [['google1', '副堂']]);
    assert.equal((await kept(e.id!).get()).get('mergedInto'), 'google1');
  });

  test('a roster saved on the old one from an old screen goes over at the sync', async () => {
    const d = world([theirs()]);
    const e = await save(d, practice);
    await connect(d);
    await rosterFor(e);
    setNow(new Date('2026-10-02T12:30:00+08:00'));
    await syncEventRosters(d);
    assert.equal((await rosterAt(e.id!).get()).exists, false);
    assert.equal((await rosterAt('google1').get()).get('eventId'), 'google1');
  });

  const unsure: Record<string, (d: World) => Promise<CalendarEvent>> = {
    'two of them in Google': async (d) => {
      d.events.push(theirs(), theirs({ id: 'google2' }));
      return save(d, practice);
    },
    'two of the church’s own': async (d) => {
      d.events.push(theirs());
      await save(d, practice);
      return save(d, practice);
    },
    'another time': async (d) => {
      d.events.push(theirs({ start: '2026-10-17T11:15:00Z' }));
      return save(d, practice);
    },
    'another name': async (d) => {
      d.events.push(theirs({ title: '練唱（二）' }));
      return save(d, practice);
    },
    'an all-day one': async (d) => {
      d.events.push(theirs({ start: '2026-10-17', end: '2026-10-18', allDay: true }));
      return save(d, practice);
    },
    'one only Google can change': async (d) => {
      d.events.push(theirs({ googleOnly: true }));
      return save(d, practice);
    },
    'both with a roster': async (d) => {
      d.events.push(theirs());
      const e = await save(d, practice);
      await rosterFor(e);
      await rosterFor(theirs());
      return e;
    },
    'files on its roster': async (d) => {
      d.events.push(theirs());
      const e = await save(d, practice);
      await rosterFor(e);
      await db.doc(`churches/C1/rosterNotes/ev_${e.id}`).set({ text: '譜' });
      return e;
    },
    'someone asked to take over a duty on it': async (d) => {
      d.events.push(theirs());
      const e = await save(d, practice);
      await rosterFor(e);
      await db.doc('churches/C1/swapRequests/s1').set({ rosterId: `ev_${e.id}`, status: 'open' });
      return e;
    },
  };
  for (const [what, seed] of Object.entries(unsure)) {
    test(`not sure (${what}): both are kept`, async () => {
      const d = world();
      const e = await seed(d);
      const both = d.events.length;
      const roster = (await rosterAt(e.id!).get()).data();
      await connect(d);
      assert.ok(d.events.length > both);
      assert.ok(inGoogle(d).some((x) => x.id === e.id));
      assert.deepEqual((await rosterAt(e.id!).get()).data(), roster);
    });
  }
});

describe('another calendar picked after the move', () => {
  test('the roster goes by the new one: it follows its event there, on a new clock too', async () => {
    const d = world();
    const e = await save(d, { ...practice, start: '2026-10-17T10:00:00', end: '2026-10-17T11:00:00' });
    await rosterFor(e);
    await connect(d);
    at(150);
    await syncEventRosters(d);
    const before = (await rosterAt(e.id!).get()).data()!;
    assert.equal(before.calendarId, 'cal-1');
    await pick(d, 'cal-2');
    await triggered(d);
    // No more than that is written, which tells nobody.
    assert.deepEqual((await rosterAt(e.id!).get()).data(), { ...before, calendarId: 'cal-2' });
    d.edit(e.id!, { title: '練唱（Google）', start: '2026-10-19T02:00:00Z', end: '2026-10-19T03:00:00Z' });
    at(8 * 60 + 30);
    await syncEventRosters(d);
    const after = await rosterAt(e.id!).get();
    assert.deepEqual([after.get('title'), after.get('dateKey')], ['練唱（Google）', '2026-10-19']);
    await setChurchTimeZone(d, caller('pastor'), { churchId: 'C1', timeZone: 'America/Los_Angeles' });
    assert.equal((await rosterAt(e.id!).get()).get('dateKey'), '2026-10-18');
  });
});

describe('while connected, our copy follows', () => {
  const moved = async (event: Partial<CalendarEvent> = practice) => {
    const d = world();
    const e = await save(d, event);
    await connect(d);
    return { d, e };
  };

  test('an edit, a delete and its undoing in the App', async () => {
    const { d, e } = await moved();
    at(20);
    await save(d, { id: e.id, title: '練唱（改）', start: '2026-10-18T19:00:00', end: '2026-10-18T20:00:00', allDay: false });
    const doc = await kept(e.id!).get();
    assert.deepEqual([doc.get('title'), doc.get('start')], ['練唱（改）', '2026-10-18T11:00:00.000Z']);
    assert.equal(titles(d.events)[0], '練唱（改）');
    at(40);
    await remove(d, e);
    assert.ok((await kept(e.id!).get()).get('deletedAt'));
    // With the calendar gone it does not come back.
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    assert.deepEqual(await read(d), []);
  });

  test('a change made in Google, within the hour; put back from Google’s trash too', async () => {
    const { d, e } = await moved();
    at(20);
    d.edit(e.id!, { title: '練唱（Google）', start: '2026-10-19T11:00:00Z', end: '2026-10-19T12:00:00Z' });
    at(60);
    await runDueMoves(d);
    assert.deepEqual([(await kept(e.id!).get()).get('title'), (await kept(e.id!).get()).get('start')], ['練唱（Google）', '2026-10-19T11:00:00.000Z']);
    at(80);
    await d.google.remove('access', 'cal-1', e.id!);
    at(120);
    await runDueMoves(d);
    assert.ok((await kept(e.id!).get()).get('deletedAt'));
    at(140);
    d.edit(e.id!, { cancelled: undefined });
    at(180);
    await runDueMoves(d);
    const back = await kept(e.id!).get();
    assert.deepEqual([back.get('title'), back.get('deletedAt')], ['練唱（Google）', undefined]);
  });

  test('or sooner, when the month is read', async () => {
    const { d, e } = await moved();
    at(20);
    d.edit(e.id!, { title: '練唱（Google）' });
    assert.deepEqual(titles(await read(d)), ['練唱（Google）']);
    assert.equal((await kept(e.id!).get()).get('title'), '練唱（Google）');
  });

  test('too long since the last look: every copy is asked for', async () => {
    const { d, e } = await moved();
    at(20);
    d.edit(e.id!, { title: '練唱（Google）' });
    d.google.changes = async () => null;
    at(60);
    await runDueMoves(d);
    assert.equal((await kept(e.id!).get()).get('title'), '練唱（Google）');
  });

  test('a calendar that cannot be read says nothing about its events', async () => {
    const { d, e } = await moved();
    await rosterFor(e);
    d.google.changes = async () => null;
    d.unshare();
    at(60);
    await runDueMoves(d);
    setNow(new Date('2026-10-02T12:30:00+08:00'));
    await syncEventRosters(d);
    assert.equal((await kept(e.id!).get()).get('title'), '練唱');
    assert.equal((await rosterAt(e.id!).get()).get('cancelledAt'), undefined);
  });

  test('an answer from before a later change does not undo it', async () => {
    const { d, e } = await moved();
    at(20);
    d.edit(e.id!, { title: '舊' });
    at(60);
    during(d, 'look', async () => {
      at(61);
      await save(d, { ...practice, id: e.id, title: '新' });
    });
    await runDueMoves(d);
    assert.equal((await kept(e.id!).get()).get('title'), '新');
  });

  test('deleted in Google, a roster saved after from an old screen is cancelled', async () => {
    const { d, e } = await moved();
    at(20);
    await d.google.remove('access', 'cal-1', e.id!);
    at(60);
    await runDueMoves(d);
    await rosterFor(e);
    setNow(new Date('2026-10-02T12:30:00+08:00'));
    await syncEventRosters(d);
    assert.ok((await rosterAt(e.id!).get()).get('cancelledAt'));
  });

  test('changed here while disconnected, the same calendar again: the change goes to Google', async () => {
    const { d, e } = await moved();
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    at(20);
    await save(d, { ...practice, id: e.id, title: '練唱（改）' });
    at(40);
    await connect(d);
    assert.deepEqual(titles(d.events), ['練唱（改）']);
    assert.deepEqual(titles(await read(d)), ['練唱（改）']);
  });

  test('changed in Google while disconnected: the copy catches up when the calendar is picked again', async () => {
    const { d, e } = await moved();
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    at(20);
    d.edit(e.id!, { title: '練唱（Google）' });
    at(40);
    await connect(d);
    assert.equal((await kept(e.id!).get()).get('title'), '練唱（Google）');
  });

  test('a mark of a deleted event is kept 60 days', async () => {
    const { d, e } = await moved();
    await remove(d, e);
    at(60 * 24 * 59);
    await runDueMoves(d);
    assert.ok((await kept(e.id!).get()).exists);
    at(60 * 24 * 61);
    await runDueMoves(d);
    assert.equal((await kept(e.id!).get()).exists, false);
  });

  test('Google just asked before the move: the event is not missing from the month', async () => {
    const d = world();
    await save(d, practice);
    await consent(d);
    await pick(d);
    const { events } = d.google;
    let first = true;
    d.google.events = async (...args) => {
      const answer = await events(...args);
      if (first) {
        first = false;
        await triggered(d);
      }
      return answer;
    };
    assert.deepEqual(titles(await read(d)), ['練唱']);
  });
});

describe('connected but Google cannot be read: our copy of what it has is nobody’s answer', () => {
  /** An event moved to Google and changed there, which our copy has not heard of; then Google is out of reach. */
  const stale = async () => {
    const d = world();
    const e = await save(d, { ...practice, start: '2026-10-17T10:00:00', end: '2026-10-17T11:00:00', groups: ['ministry:worship'] });
    await connect(d);
    const now = { ...e, title: '練唱（Google）', start: '2026-10-20T10:00:00+08:00' };
    d.edit(e.id!, { title: now.title, start: '2026-10-20T02:00:00Z', end: '2026-10-20T03:00:00Z' });
    await rosterFor(now, { calendarId: 'cal-1' });
    const roster = async () => (await rosterAt(e.id!).get()).data();
    const before = await roster();
    return { d, e, roster, before };
  };

  test('the roster sync leaves its roster', async () => {
    const { d, roster, before } = await stale();
    d.goDown();
    setNow(new Date('2026-10-02T12:30:00+08:00'));
    await syncEventRosters(d);
    assert.deepEqual(await roster(), before);
  });

  test('so does a new time zone', async () => {
    const { d, roster, before } = await stale();
    d.goDown();
    await setChurchTimeZone(d, caller('pastor'), { churchId: 'C1', timeZone: 'America/Los_Angeles' });
    assert.deepEqual(await roster(), before);
  });

  test('a roster just made is not removed for a group our copy does not say', async () => {
    const { d, e, roster, before } = await stale();
    await db.doc('churches/C1/members/staff').update({ leadMinistries: ['media'] });
    await rosterAt(e.id!).update({ group: 'ministry:media' });
    d.goDown();
    await checkEventRosterGroup(d, 'C1', await rosterAt(e.id!).get(), 'staff').catch(() => {});
    assert.deepEqual(await roster(), { ...before, group: 'ministry:media' });
  });

  test('服事加到手機日曆 keeps the time it knew', async () => {
    const { d } = await stale();
    const { url } = await calendarFeedUrl(d, caller('staff'), { churchId: 'C1' });
    const open = async () => (await calendarFeed(d, { method: 'GET', path: new URL(url).pathname })).body;
    assert.match(await open(), /DTSTART[^\r]*:20261020T(020000Z|100000)\r/);
    d.goDown();
    at(120);
    assert.match(await open(), /DTSTART[^\r]*:20261020T(020000Z|100000)\r/);
  });

  test('the weekly notice has the church’s own only', async () => {
    const { d } = await stale();
    d.goDown();
    assert.deepEqual((await weeklyDetails(d, await db.doc('churches/C1').get(), '2026-10-17', [])).calendar, []);
  });
});

describe('the job is changed while a run is at it', () => {
  /** 練唱 in Google as G1; at the hourly look [then] is done, before Google's answer is back. */
  const lookingWhile = async (then: (d: World, e: CalendarEvent) => Promise<unknown>) => {
    const d = world();
    await connect(d);
    const e = await save(d, practice);
    d.edit(e.id!, { title: 'G1' });
    during(d, 'changes', () => then(d, e));
    at(60);
    await runDueMoves(d);
    return { d, e };
  };

  test('connected again and the same calendar picked, an event changed in between: Google has it at once, and is followed from then on', async () => {
    const { d, e } = await lookingWhile(async (d, e) => {
      await consent(d);
      at(61);
      await save(d, { ...practice, id: e.id, title: '我們改' });
      await pick(d);
      await triggered(d);
    });
    assert.deepEqual([titles(inGoogle(d)), (await job.get()).get('pending')], [['我們改'], false]);
    assert.deepEqual([(await job.get()).get('run'), (await job.get()).get('leaseUntil')], [undefined, undefined]);
    d.edit(e.id!, { title: 'G2' });
    at(150);
    await runDueMoves(d);
    assert.equal((await kept(e.id!).get()).get('title'), 'G2');
  });

  test('Google cannot be reached right then: it is still to go, and goes once it can', async () => {
    const { d } = await lookingWhile(async (d, e) => {
      await consent(d);
      at(61);
      await save(d, { ...practice, id: e.id, title: '我們改' });
      await pick(d);
      await triggered(d);
      d.goDown();
    });
    assert.equal((await job.get()).get('pending'), true);
    d.comeBack();
    at(24 * 60);
    await runDueMoves(d);
    assert.deepEqual(titles(inGoogle(d)), ['我們改']);
  });

  test('no time is left when that run ends: the next one takes over, and nothing more is asked now', async () => {
    let looks = 0;
    const { d } = await lookingWhile(async (d, e) => {
      const { changes } = d.google;
      d.google.changes = async (...args) => (looks++, changes(...args));
      await consent(d);
      at(61);
      await save(d, { ...practice, id: e.id, title: '我們改' });
      await pick(d);
      await triggered(d);
      looks = 0;
      at(68);
    });
    const left = await job.get();
    assert.deepEqual([looks, left.get('pending'), left.get('run'), titles(inGoogle(d))], [0, true, undefined, ['G1']]);
    at(69);
    await runDueMoves(d);
    assert.deepEqual([titles(inGoogle(d)), (await job.get()).get('pending')], [['我們改'], false]);
  });

  test('an event kept as no more than its roster says: all are looked at again, and it is as Google has it', async () => {
    const meeting = { id: 'meeting1', title: '同工會', start: '2026-10-10T11:00:00Z', end: '2026-10-10T12:00:00Z', allDay: false };
    const { d } = await lookingWhile(async (d) => {
      d.events.push({ ...meeting });
      await addCopy(d, 'C1', 'cal-1', { id: 'meeting1', title: '同工會', start: '2026-10-10', end: '2026-10-11', allDay: true }, d.now(), { forRoster: true, guessed: true });
      at(61);
    });
    at(120);
    await runDueMoves(d);
    assert.equal((await kept('meeting1').get()).get('allDay'), false);
  });
});
