import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { Timestamp } from 'firebase-admin/firestore';

import { calendarAuthUrl, calendarCallback, calendarDisconnect, calendarEvents, calendarWrite, releaseCalendarIfConnector, type CalendarEvent } from '../src/calendar.js';
import { onEventRosterMade } from '../src/calendarKeep.js';
import { runDueMoves } from '../src/calendarMove.js';
import { syncEventRosters } from '../src/eventSync.js';
import { onMemberDeleted, onMemberUpdated } from '../src/triggers.js';
import {
  at, camp, connect, consent, during, failing, freshChurch, googleSays, inGoogle, job, kept, pick, practice, read, remove, rosterAt, rosterFor, save, secondCalendar, settings, titles,
  triggered, world, type World,
} from './calendarWorld.js';
import { caller, db, fakePush, rejectsWith } from './support.js';

beforeEach(freshChurch);

/** Events made in Google Calendar itself. */
const meeting: CalendarEvent = { id: 'meeting1', title: '同工會', start: '2026-10-10T11:00:00Z', end: '2026-10-10T12:00:00Z', allDay: false, location: '會議室' };
const dentist: CalendarEvent = { id: 'dentist1', title: '看牙醫', start: '2026-10-12T02:00:00Z', end: '2026-10-12T03:00:00Z', allDay: false };
/** A day of a series, by the id Google gives it. */
const dayAt = (hour: number, extra: Partial<CalendarEvent> = {}): CalendarEvent => {
  const [start, end] = [`2026-10-17T${hour}:00:00Z`, `2026-10-17T${hour + 1}:00:00Z`];
  return { id: `ser_20261017T${hour}0000Z`, title: '晨禱', start, end, allDay: false, recurringEventId: 'ser', originalStart: start, ...extra };
};
const DAY = 'ser_20261017T110000Z';

const disconnect = (d: World) => calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
const own = async () => (await db.collection('churches/C1/calendarEvents').get()).docs.filter((e) => !e.get('deletedAt'));
const people = async (id: string) => (await rosterAt(id).get()).get('duties')?.[0].people as string[] | undefined;
/** The roster sync of [minutes] after the start (a sync hour: 150 is 12:30). */
const synced = async (d: World, minutes = 150) => {
  at(minutes);
  await syncEventRosters(d);
};
/** The trigger on event [id]'s roster made. */
const rosterMade = async (d: World, id: string) => onEventRosterMade(d, 'C1', await rosterAt(id).get());

describe('the calendar disconnected', () => {
  test('what was added in the App and what has a roster stay, as Google had them; the rest is not shown, and Google keeps all', async () => {
    const d = world([{ ...meeting }, { ...dentist }]);
    await connect(d);
    const added = await save(d, practice);
    await rosterFor(meeting);
    const before = await read(d);
    const says = () => ['title', 'dateKey', 'endDateKey', 'duties'].map((k) => [k, roster.get(k)]);
    let roster = await rosterAt('meeting1').get();
    const said = says();
    await disconnect(d);
    const after = await read(d);
    assert.deepEqual(titles(after), ['同工會', '練唱']);
    const plain = (e: CalendarEvent) => ({ ...e, link: undefined });
    assert.deepEqual(after.map(plain), before.filter((e) => e.id !== 'dentist1').map(plain));
    assert.deepEqual((await own()).map((e) => e.id).sort(), ['meeting1', added.id!].sort(), 'nothing is kept of the other');
    roster = await rosterAt('meeting1').get();
    assert.deepEqual(says(), said);
    assert.equal(inGoogle(d).length, 3);
    assert.deepEqual(d.calls.removed, []);
    // The syncs after find nothing to do.
    await synced(d);
    assert.deepEqual([await people('meeting1'), (await rosterAt('meeting1').get()).get('cancelledAt')], [['staff'], undefined]);
  });

  test('one added and deleted in the App while connected does not come back', async () => {
    const d = world();
    await connect(d);
    await remove(d, await save(d, practice));
    await disconnect(d);
    assert.deepEqual(await read(d), []);
  });

  test('a roster of an event over already keeps its event', async () => {
    const d = world([{ ...meeting, start: '2026-09-10T11:00:00Z', end: '2026-09-10T12:00:00Z' }]);
    await connect(d);
    await rosterFor({ ...meeting, start: '2026-09-10' });
    await disconnect(d);
    assert.deepEqual(titles(await read(d, '2026-09')), ['同工會']);
  });

  test('a day of a series with a roster becomes an event of its own', async () => {
    const d = world([dayAt(11)]);
    await connect(d);
    await rosterFor(dayAt(11));
    await disconnect(d);
    const [e] = await read(d);
    assert.deepEqual([e.id, e.title, e.recurringEventId], [DAY, '晨禱', undefined]);
    // It is changed and deleted here now.
    await save(d, { ...practice, id: DAY, title: '晨禱（改）' });
    assert.deepEqual(titles(await read(d)), ['晨禱（改）']);
    await remove(d, e);
    assert.deepEqual(await read(d), []);
  });

  test('a roster taken off again: its event is only Google’s, and does not stay', async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting);
    await rosterMade(d, 'meeting1');
    assert.equal((await kept('meeting1').get()).get('title'), '同工會');
    // An edit in the App does not make it the App's.
    await save(d, { ...practice, id: 'meeting1' });
    await rosterAt('meeting1').delete();
    await disconnect(d);
    assert.deepEqual(await read(d), []);
    assert.equal((await kept('meeting1').get()).exists, false);
  });

  test('changed in Google just before: it stays as changed; deleted there, its roster is cancelled', async () => {
    const d = world([{ ...meeting }, { ...dentist }]);
    await connect(d);
    await rosterFor(meeting);
    await rosterFor(dentist);
    await synced(d);
    d.edit('meeting1', { title: '同工會（改）', start: '2026-10-11T11:00:00Z', end: '2026-10-11T12:00:00Z' });
    d.edit('dentist1', { cancelled: true });
    at(151);
    await disconnect(d);
    assert.deepEqual(titles(await read(d)), ['同工會（改）']);
    const roster = await rosterAt('meeting1').get();
    assert.deepEqual([roster.get('title'), roster.get('dateKey')], ['同工會（改）', '2026-10-11']);
    assert.ok((await rosterAt('dentist1').get()).get('cancelledAt'));
  });

  for (const [how, cut] of Object.entries({
    'Google is out of reach': (d: World) => d.goDown(),
    'the grant is gone': (d: World) => d.revokeAll('revoked'),
    'the calendar is no longer shared': (d: World) => d.unshare(),
  })) {
    test(`${how}: disconnected all the same, with the copies there are`, async () => {
      const d = world([{ ...meeting }, { ...dentist }]);
      await connect(d);
      await save(d, practice);
      await rosterFor(meeting);
      await synced(d);
      cut(d);
      at(200);
      // Made since: all that is known of its event is what the roster says.
      await rosterFor({ ...dentist, title: '看牙醫' }, { group: 'ministry:worship' });
      await disconnect(d);
      const [known, guessed, added] = await read(d);
      assert.deepEqual([known.title, known.start, known.location], ['同工會', '2026-10-10T19:00:00+08:00', '會議室']);
      assert.deepEqual([guessed.title, guessed.start, guessed.end, guessed.allDay, guessed.groups], ['看牙醫', '2026-10-12', '2026-10-13', true, ['ministry:worship']]);
      assert.equal(added.title, '練唱');
      assert.equal((await db.doc('calendarTokens/C1').get()).exists, false);
      assert.equal(await people('dentist1').then((p) => p?.[0]), 'staff');
    });
  }

  test('what is only known from its roster does not go over Google’s when connected again', async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting);
    d.goDown();
    await disconnect(d);
    d.comeBack();
    at(10);
    await connect(d);
    assert.deepEqual([d.events[0].start, d.events[0].allDay, d.events[0].location], ['2026-10-10T11:00:00Z', false, '會議室']);
    assert.equal((await kept('meeting1').get()).get('location'), '會議室');
  });

  test('Google slow to answer: it goes once the time is up, and the rest is asked for once more after', async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting);
    const { events, get, changes } = d.google;
    const late: string[] = [];
    let slow = false;
    d.google.events = async (...args) => {
      at(0.35);
      slow = true;
      return events(...args);
    };
    const connected = async () => (await db.doc('calendarTokens/C1').get()).exists;
    d.google.get = async (...args) => {
      if (slow) late.push(`get, connected: ${await connected()}`);
      return get(...args);
    };
    d.google.changes = async (...args) => {
      if (slow) late.push('changes');
      return changes(...args);
    };
    await disconnect(d);
    assert.deepEqual(late, ['get, connected: false']);
    assert.deepEqual((await read(d)).map((e) => [e.title, e.allDay]), [['同工會', false]]);
  });

  test('one read that fails is tried again', async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting);
    const { get } = d.google;
    let failed = false;
    d.google.get = async (...args) => {
      if (failed) return get(...args);
      failed = true;
      throw googleSays('google 503: try later');
    };
    await disconnect(d);
    assert.deepEqual((await read(d)).map((e) => [e.title, e.allDay]), [['同工會', false]]);
  });

  test('stopped halfway, it is still connected, and the next time does the rest', async () => {
    const d = world([{ ...meeting }, { ...dentist }]);
    await connect(d);
    await rosterFor(meeting);
    await rosterFor(dentist);
    const { get } = d.google;
    let [stuck, goOn] = [() => {}, () => {}];
    const reached = new Promise<void>((resolve) => (stuck = resolve));
    const waits = new Promise<void>((resolve) => (goOn = resolve));
    d.google.get = async (...args) => {
      if (args[2] === 'dentist1') {
        stuck();
        await waits;
      }
      return get(...args);
    };
    const first = disconnect(d);
    await reached;
    assert.equal((await db.doc('calendarTokens/C1').get()).exists, true);
    assert.deepEqual(d.calls.revoked, []);
    d.google.get = get;
    await disconnect(d);
    const stays = [['同工會', false], ['看牙醫', false]];
    assert.deepEqual((await read(d)).map((e) => [e.title, e.allDay]), stays);
    assert.equal(d.calls.revoked.length, 1);
    // And the first, had it only been slow.
    goOn();
    await first;
    assert.deepEqual((await read(d)).map((e) => [e.title, e.allDay]), stays);
    assert.equal(d.calls.revoked.length, 1);
  });

  test('a roster made just as it is disconnected keeps its event', async () => {
    const d = world([{ ...meeting }, { ...dentist }]);
    await connect(d);
    await rosterFor(meeting);
    const { get } = d.google;
    d.google.get = async (...args) => {
      // The rosters there were are known by now.
      if (args[2] === 'meeting1') await rosterFor(dentist);
      return get(...args);
    };
    await disconnect(d);
    assert.deepEqual((await read(d)).map((e) => [e.title, e.allDay]), [['同工會', false], ['看牙醫', false]]);
  });

  test('an event added just as it is disconnected stays', async () => {
    const d = world();
    await connect(d);
    const { upsert } = d.google;
    d.google.upsert = async (...args) => {
      const saved = await upsert(...args);
      await disconnect(d);
      return saved;
    };
    await save(d, practice);
    assert.deepEqual(titles(await read(d)), ['練唱']);
  });
});

describe('at the same time as', () => {
  /** An event of the App's on its way, three with rosters: one unchanged, one renamed and one deleted in Google since. */
  const busy = async () => {
    const d = world([{ ...meeting }, { ...dentist }, dayAt(11)]);
    await connect(d);
    await save(d, practice);
    for (const e of [meeting, dentist, dayAt(11)]) await rosterFor(e);
    await synced(d);
    d.edit('meeting1', { title: '同工會（改）' });
    d.edit('dentist1', { cancelled: true });
    d.edit(DAY, { cancelled: true });
    d.events.push(dayAt(12));
    at(8 * 60 + 30);
    return d;
  };
  const running: Record<string, (d: World) => Promise<unknown>> = {
    'the roster sync': (d) => syncEventRosters(d),
    'the hourly look': (d) => runDueMoves(d),
    'another disconnecting it': (d) => disconnect(d),
  };
  for (const [what, run] of Object.entries(running)) {
    for (const first of [0, 1]) {
      test(`${what}${first ? ', which began first' : ''}: the same stays`, async () => {
        const d = await busy();
        await Promise.all(first ? [run(d), disconnect(d)] : [disconnect(d), run(d)]);
        const now = await read(d);
        assert.deepEqual(now.map((e) => [e.id, e.title]), [['meeting1', '同工會（改）'], [dayAt(12).id, '晨禱'], ['made1', '練唱']].sort((a, b) => now.findIndex((e) => e.id === a[0]) - now.findIndex((e) => e.id === b[0])));
        const rosters = (await db.collection('churches/C1/rosters').get()).docs;
        assert.deepEqual(
          rosters.map((r) => [r.get('eventId') as string, r.get('title') as string, r.get('cancelledAt') !== undefined]).sort(),
          [['dentist1', '看牙醫', true], ['meeting1', '同工會（改）', false], [dayAt(12).id, '晨禱', false]].sort(),
        );
        assert.equal((await db.doc('calendarTokens/C1').get()).exists, false);
        assert.equal((await job.get()).exists, false);
      });
    }
  }
});

describe('while connected, what is to stay is kept', () => {
  const connected = async (...events: CalendarEvent[]) => {
    const d = world(events.map((e) => ({ ...e })));
    await connect(d);
    return d;
  };

  test('an event with a roster, once the roster is made; the App reads as before', async () => {
    const d = await connected(meeting, dentist);
    const before = await read(d);
    await rosterFor(meeting);
    await rosterMade(d, 'meeting1');
    assert.deepEqual((await own()).map((e) => e.id), ['meeting1']);
    at(20);
    assert.deepEqual(await read(d), before);
    // Google out of reach: nothing is kept yet, and nobody hears of it.
    await rosterFor(dentist);
    d.goDown();
    await rosterMade(d, 'dentist1');
    assert.equal((await kept('dentist1').get()).exists, false);
    d.comeBack();
    await synced(d);
    assert.equal((await kept('dentist1').get()).get('title'), '看牙醫');
  });

  test('those of a church connected since before, at the roster sync, without asking Google more', async () => {
    const d = await connected(meeting);
    await rosterFor(meeting);
    await synced(d);
    assert.equal((await kept('meeting1').get()).get('title'), '同工會');
    const { get } = d.calls;
    await synced(d, 151);
    assert.equal(d.calls.get, get + 1);
    assert.equal((await own()).length, 1);
  });

  test('one added in the App follows Google within the hour, though the church had none of its own', async () => {
    const d = await connected();
    const e = await save(d, practice);
    d.edit(e.id!, { title: '練唱（Google）' });
    at(60);
    await runDueMoves(d);
    assert.equal((await kept(e.id!).get()).get('title'), '練唱（Google）');
  });

  test('a day of a series that changes its id: the copy goes with the roster', async () => {
    const d = await connected(dayAt(11));
    await rosterFor(dayAt(11));
    await synced(d);
    d.edit(DAY, { cancelled: true });
    d.events.push(dayAt(12));
    at(60 * 8 + 30);
    await syncEventRosters(d);
    d.goDown();
    await disconnect(d);
    const now = await read(d);
    assert.deepEqual(now.map((e) => [e.id, e.start]), [[dayAt(12).id, '2026-10-17T20:00:00+08:00']]);
    assert.deepEqual(await people(dayAt(12).id!), ['staff']);
    // A screen opened before still finds it.
    await save(d, { ...practice, id: DAY, title: '晨禱（改）' });
    assert.deepEqual(titles(await read(d)), ['晨禱（改）']);
  });
});

describe('whoever connected it is no longer an admin', () => {
  const withPhones = async () => {
    const d = world([{ ...meeting }, { ...dentist }]);
    await db.doc('churches/C1/members/other').set({ uid: 'other', name: 'other', role: 'admin', groups: [] });
    for (const uid of ['pastor', 'other', 'staff']) await db.doc(`users/${uid}`).set({ name: uid, fcm: { phone: `tok-${uid}` } });
    await connect(d);
    await rosterFor(meeting);
    const { messaging, sent } = fakePush();
    return { d: { ...d, messaging }, sent };
  };
  const demoted = async () => {
    const ref = db.doc('churches/C1/members/pastor');
    const before = await ref.get();
    await ref.update({ role: 'staff' });
    return [before, await ref.get()] as const;
  };

  test('disconnected, the same events stay, and the other admins are told once', async () => {
    const { d, sent } = await withPhones();
    const change = await demoted();
    assert.deepEqual((await Promise.all([onMemberUpdated(d, 'C1', ...change), onMemberUpdated(d, 'C1', ...change)])).sort(), [false, true]);
    assert.equal(await onMemberUpdated(d, 'C1', ...change), false);
    assert.deepEqual(titles(await read(d)), ['同工會']);
    assert.deepEqual(sent.map((s) => [s.tokens, s.title, s.body, s.link]), [
      [['tok-other'], 'Google 日曆已中斷連接', '當初連接的人已不是管理員，點一下重新連接', '/c/C1?to=%2Fme%2Fcalendar'],
    ]);
    assert.equal(d.calls.revoked.length, 1);
  });

  test('leaving the church, too', async () => {
    const { d, sent } = await withPhones();
    const ref = db.doc('churches/C1/members/pastor');
    const was = await ref.get();
    await ref.delete();
    await onMemberDeleted(d, 'C1', was, undefined);
    assert.deepEqual(titles(await read(d)), ['同工會']);
    assert.deepEqual(sent.map((s) => [s.tokens, s.title]), [[['tok-other'], 'Google 日曆已中斷連接']]);
  });

  test('nobody is told when an admin disconnects it, when it was another’s, or when no calendar was picked', async () => {
    const { d, sent } = await withPhones();
    assert.equal(await releaseCalendarIfConnector(d, 'C1', 'other'), false);
    await disconnect(d);
    await consent(d);
    assert.equal(await releaseCalendarIfConnector(d, 'C1', 'pastor'), true);
    assert.deepEqual(sent, []);
  });

  test('a church being deleted: nothing is kept, nobody is told', async () => {
    const { d, sent } = await withPhones();
    const change = await demoted();
    await db.doc('churches/C1').update({ status: 'deleted' });
    assert.equal(await onMemberUpdated(d, 'C1', ...change), true);
    assert.deepEqual([(await own()).map((e) => e.id), sent], [[], []]);
    assert.equal((await settings.get()).exists, false, 'nothing is written in it');
  });

  test('its settings say so, which an older app takes for not connected', async () => {
    const { d } = await withPhones();
    assert.equal(await releaseCalendarIfConnector(d, 'C1', 'pastor'), true);
    const { updatedAt, ...said } = (await settings.get()).data()!;
    assert.deepEqual([said, updatedAt instanceof Timestamp], [{ connected: false, connectorLeft: true }, true]);
    const e = await rejectsWith(calendarEvents(d, caller('staff'), { churchId: 'C1', month: '2026-10' }), 'unknown');
    assert.equal((e as { details: { detail?: string } }).details.detail, 'notConnected');
    await save(d, practice);
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱']);
  });

  test('connected again, or disconnected by an admin, they no longer do', async () => {
    const { d } = await withPhones();
    await releaseCalendarIfConnector(d, 'C1', 'pastor');
    await consent(d);
    assert.deepEqual([(await settings.get()).get('connected'), (await settings.get()).get('connectorLeft')], [true, undefined]);
    await disconnect(d);
    assert.equal((await settings.get()).exists, false);
    await consent(d);
    await releaseCalendarIfConnector(d, 'C1', 'pastor');
    assert.equal((await settings.get()).get('connectorLeft'), true);
    await disconnect(d);
    assert.equal((await settings.get()).exists, false);
  });

  test('a push that fails holds nothing up', async () => {
    const { d } = await withPhones();
    const push = fakePush();
    push.goDown();
    assert.equal(await onMemberUpdated({ ...d, messaging: push.messaging }, 'C1', ...(await demoted())), true);
    assert.equal((await settings.get()).get('connected'), false);
  });
});

/** What the hourly run does [minutes] after the start. */
const hourly = async (d: World, minutes: number) => {
  at(minutes);
  await runDueMoves(d);
};
/** Another calendar picked, or the same one again after a disconnection. */
const pickAgain = async (d: World, calendarId?: string) => {
  await pick(d, calendarId);
  await triggered(d);
};

describe('another calendar', () => {
  /** An event made in the App and two in Google, one with a roster, then calendar 2 picked. */
  const switched = async () => {
    const d = world([{ ...meeting }, { ...dentist }]);
    const second = secondCalendar(d);
    await connect(d);
    const added = await save(d, practice);
    await rosterFor(meeting);
    at(10);
    await pickAgain(d, 'cal-2');
    return { d, second, added };
  };
  const live = (events: CalendarEvent[]) => titles(events.filter((e) => !e.cancelled)).sort();

  test('what stays goes into it; the rest is not shown, and the first keeps all', async () => {
    const { d, second, added } = await switched();
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱']);
    assert.equal(inGoogle(d).length, 3);
    assert.deepEqual(live(second.events), ['同工會', '練唱']);
    const roster = await rosterAt('meeting1').get();
    assert.deepEqual([roster.get('calendarId'), roster.get('cancelledAt'), await people('meeting1')], ['cal-2', undefined, ['staff']]);
    // It is the church's event in the second now, roster or not.
    await rosterAt('meeting1').delete();
    await disconnect(d);
    assert.deepEqual((await own()).map((e) => e.id).sort(), ['meeting1', added.id!].sort());
  });

  test('back to the first: each is there once, changed as it was in the meantime', async () => {
    const { d, second, added } = await switched();
    at(20);
    await save(d, { ...practice, id: added.id, title: '練唱（改）' });
    at(30);
    await pickAgain(d, 'cal-1');
    assert.deepEqual(titles(await read(d)), ['同工會', '看牙醫', '練唱（改）']);
    assert.deepEqual(live(d.events), ['同工會', '看牙醫', '練唱（改）'].sort());
    assert.equal(second.events.length, 2);
    assert.equal((await rosterAt('meeting1').get()).get('calendarId'), 'cal-1');
  });

  test('connected anew without disconnecting, to another account: the same', async () => {
    const d = world([{ ...meeting }, { ...dentist }]);
    const second = secondCalendar(d);
    await connect(d);
    const added = await save(d, practice);
    await rosterFor(meeting);
    await consent(d);
    // Nothing picked yet.
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱']);
    await pickAgain(d, 'cal-2');
    assert.deepEqual(live(second.events), ['同工會', '練唱']);
    assert.deepEqual((await own()).map((e) => e.id).sort(), ['meeting1', added.id!].sort());
  });

  test('right after disconnecting, and with the first one slow to answer an earlier save', async () => {
    const d = world([{ ...meeting }]);
    const second = secondCalendar(d);
    await connect(d);
    await rosterFor(meeting);
    const { upsert } = d.google;
    d.google.upsert = async (...args) => {
      const saved = await upsert(...args);
      d.google.upsert = upsert;
      await disconnect(d);
      await consent(d);
      await pickAgain(d, 'cal-2');
      return saved;
    };
    await save(d, practice);
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱']);
    await hourly(d, 60);
    assert.deepEqual(live(second.events), ['同工會', '練唱']);
    at(80);
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱']);
  });

  test('picked while events are still going into the first', async () => {
    const d = world([{ ...meeting }]);
    const second = secondCalendar(d);
    const [one, two] = [await save(d, practice), await save(d, camp)];
    await consent(d);
    await pick(d);
    let done = false;
    const { insert } = d.google;
    d.google.insert = async (...args) => {
      const made = await insert(...args);
      if (!done) {
        done = true;
        await rosterFor(meeting);
        await pick(d, 'cal-2');
      }
      return made;
    };
    await triggered(d);
    await triggered(d);
    await hourly(d, 60);
    assert.deepEqual(live(second.events), ['同工會', '練唱', '退修會'].sort());
    assert.deepEqual(titles(await read(d)), ['同工會', '練唱', '退修會']);
    assert.deepEqual((await own()).map((e) => e.id).sort(), ['meeting1', one.id!, two.id!].sort());
  });

  describe('a day of a series', () => {
    const withDay = async () => {
      const d = world([dayAt(11)]);
      const second = secondCalendar(d);
      await connect(d);
      await rosterFor(dayAt(11));
      await rosterMade(d, DAY);
      return { d, second };
    };

    test('is an event of its own there, under an id it takes; its roster goes along, and the old id is still good', async () => {
      const { d, second } = await withDay();
      await pickAgain(d, 'cal-2');
      assert.deepEqual(live(second.events), ['晨禱']);
      const id = second.events[0].id!;
      assert.notEqual(id, DAY);
      assert.equal(second.events[0].recurringEventId, undefined);
      assert.equal((await rosterAt(DAY).get()).exists, false);
      const roster = await rosterAt(id).get();
      assert.deepEqual(
        ['duties', 'via', 'eventId', 'recurringEventId', 'originalStart'].map((k) => roster.get(k)),
        [[{ role: '司琴', people: ['staff'], uids: { staff: 'staff' } }], 'relink', id, undefined, undefined],
      );
      await save(d, { ...practice, id: DAY, title: '晨禱（改）' });
      assert.deepEqual(titles(await read(d)), ['晨禱（改）']);
      assert.deepEqual(inGoogle(d).map((e) => e.title), ['晨禱'], 'the first is as it was');
      await synced(d);
      assert.deepEqual([await people(id), (await rosterAt(id).get()).get('cancelledAt')], [['staff'], undefined]);
    });

    test('back to the first: the same day of the series again', async () => {
      const { d } = await withDay();
      await pickAgain(d, 'cal-2');
      at(20);
      await save(d, { ...practice, id: DAY, title: '晨禱（改）', start: '2026-10-17T19:00:00', end: '2026-10-17T20:00:00' });
      at(30);
      await pickAgain(d, 'cal-1');
      assert.deepEqual(inGoogle(d).map((e) => [e.id, e.title, e.recurringEventId]), [[DAY, '晨禱（改）', 'ser']]);
      assert.deepEqual((await read(d)).map((e) => [e.id, e.title]), [[DAY, '晨禱（改）']]);
      assert.deepEqual(await people(DAY), ['staff']);
      assert.equal((await rosterAt(DAY).get()).get('recurringEventId'), 'ser');
      assert.equal((await db.collection('churches/C1/rosters').get()).size, 1);
    });

    test('with files on its roster: it stays under its id, still shown, until they are gone', async () => {
      const { d, second } = await withDay();
      const note = db.doc(`churches/C1/rosterNotes/ev_${DAY}`);
      await note.set({ text: '譜' });
      await pickAgain(d, 'cal-2');
      assert.deepEqual(second.events, []);
      assert.deepEqual((await read(d)).map((e) => e.id), [DAY]);
      assert.deepEqual(await people(DAY), ['staff']);
      await note.delete();
      await hourly(d, 60);
      assert.deepEqual(live(second.events), ['晨禱']);
    });

    test('its move stopped anywhere, it is there once in the end', async () => {
      const { d, second } = await withDay();
      const { insert } = d.google;
      d.google.insert = async (...args) => {
        await insert(...args);
        d.google.insert = insert;
        throw googleSays('google 503');
      };
      await pickAgain(d, 'cal-2');
      await hourly(d, 60);
      assert.deepEqual(live(second.events), ['晨禱']);
      assert.equal((await own()).length, 1);
      assert.deepEqual(await people(second.events[0].id!), ['staff']);
      assert.equal((await db.collection('churches/C1/rosters').get()).size, 1);
    });
  });
});

describe('the same calendar again', () => {
  /** Two events of Google's with rosters, disconnected; then [then], and connected again. */
  const again = async (then: (d: World) => Promise<unknown>, events = [meeting, dentist]) => {
    const d = world(events.map((e) => ({ ...e })));
    await connect(d);
    for (const e of events) await rosterFor(e);
    at(10);
    await disconnect(d);
    at(20);
    await then(d);
    at(30);
    await connect(d);
    return d;
  };
  const cancelledAt = async (id: string) => (await rosterAt(id).get()).get('cancelledAt') as unknown;

  test('what was changed in the App goes to Google; the rest is as Google has it', async () => {
    const d = await again(async (d) => {
      await save(d, { ...practice, id: 'meeting1', title: '同工會（改）' });
      d.edit('dentist1', { title: '看牙醫（改）' });
    });
    assert.deepEqual(titles(d.events), ['同工會（改）', '看牙醫（改）']);
    assert.deepEqual(titles(await read(d)).sort(), ['同工會（改）', '看牙醫（改）'].sort());
    assert.equal((await kept('dentist1').get()).get('title'), '看牙醫（改）');
  });

  test('deleted in the App: deleted in Google, unless it was changed there since', async () => {
    const d = await again(async (d) => {
      const [m, t] = await read(d);
      await remove(d, m);
      await remove(d, t);
      d.edit('dentist1', { title: '看牙醫（改）' });
    });
    assert.deepEqual(titles(inGoogle(d)), ['看牙醫（改）']);
    assert.deepEqual(titles(await read(d)), ['看牙醫（改）']);
    assert.ok(await cancelledAt('meeting1'));
    assert.deepEqual([await cancelledAt('dentist1'), await people('dentist1')], [undefined, ['staff']]);
    at(150);
    await syncEventRosters(d);
    assert.ok(await cancelledAt('meeting1'));
    assert.equal(await cancelledAt('dentist1'), undefined);
  });

  test('deleted in the App, Google failing or cut off then: it is not shown, and is deleted there later', async () => {
    const d = await again(async (d) => {
      await remove(d, (await read(d))[0]);
      const { google } = d;
      const take = google.remove;
      google.remove = async (...args) => {
        google.remove = take;
        await take(...args);
        throw googleSays('google 503');
      };
    }, [meeting]);
    assert.deepEqual(await read(d), []);
    await hourly(d, 90);
    assert.deepEqual(inGoogle(d), []);
    assert.deepEqual(await read(d), []);
    assert.ok(await cancelledAt('meeting1'));
  });

  test('one deleted here is not brought back by what was deleted while still going there', async () => {
    const d = world([]);
    const e = await save(d, practice);
    await consent(d);
    await pick(d);
    const { insert } = d.google;
    d.google.insert = async (...args) => {
      const made = await insert(...args);
      await save(d, { ...practice, id: e.id, title: '練唱（改）' });
      await remove(d, e);
      return made;
    };
    await triggered(d);
    assert.deepEqual(inGoogle(d), []);
    assert.deepEqual(await read(d), []);
  });

  test('a day of a series changed in the App, while its time was changed in Google: the day under its new id has the change', async () => {
    const d = await again(async (d) => {
      await save(d, { ...practice, id: DAY, title: '晨禱（改）', start: '2026-10-17T19:00:00', end: '2026-10-17T20:00:00' });
      d.edit(DAY, { cancelled: true });
      d.events.push(dayAt(12));
    }, [dayAt(11)]);
    assert.deepEqual(inGoogle(d).map((e) => [e.id, e.title]), [[dayAt(12).id, '晨禱（改）']]);
    assert.deepEqual((await read(d)).map((e) => [e.id, e.title]), [[dayAt(12).id, '晨禱（改）']]);
    assert.deepEqual(await people(dayAt(12).id!), ['staff']);
    assert.equal((await db.collection('churches/C1/rosters').get()).size, 1);
  });

  test('a day of a series changed in the App, its series gone from Google: it is put there as an event of its own', async () => {
    const d = await again(async (d) => {
      d.events.length = 0;
      await save(d, { ...practice, id: DAY, title: '晨禱（改）' });
    }, [dayAt(11)]);
    assert.deepEqual(titles(inGoogle(d)), ['晨禱（改）']);
    assert.deepEqual(titles(await read(d)), ['晨禱（改）']);
    assert.deepEqual(await people(inGoogle(d)[0].id!), ['staff']);
  });

  test('a birthday, which only Google changes, is as Google has it', async () => {
    const d = await again(
      (d) => save(d, { ...practice, id: 'meeting1', title: '改過' }), [{ ...meeting, googleOnly: true }],
    );
    assert.deepEqual(titles(await read(d)), ['同工會']);
    assert.equal((await job.get()).get('pending'), false);
  });

  test('disconnected and connected again and again: nothing is lost or doubled', async () => {
    const d = world([{ ...meeting }, { ...dentist }, dayAt(11)]);
    const second = secondCalendar(d);
    await connect(d);
    const added = await save(d, practice);
    await rosterFor(meeting);
    await rosterFor(dayAt(11));
    let minutes = 0;
    for (const calendarId of ['cal-1', 'cal-2', 'cal-1', 'cal-2', 'cal-1']) {
      at((minutes += 10));
      await disconnect(d);
      assert.deepEqual(titles(await read(d)).sort(), ['同工會', '晨禱', '練唱'].sort());
      await consent(d);
      await pickAgain(d, calendarId);
      await hourly(d, (minutes += 60));
    }
    assert.deepEqual(titles(inGoogle(d)).sort(), ['同工會', '看牙醫', '晨禱', '練唱'].sort());
    assert.deepEqual(titles(second.events).sort(), ['同工會', '晨禱', '練唱'].sort());
    assert.deepEqual((await db.collection('churches/C1/rosters').get()).docs.map((r) => [r.id, r.get('cancelledAt')]).sort(), [[`ev_meeting1`, undefined], [`ev_${DAY}`, undefined]].sort());
    assert.ok(inGoogle(d).some((e) => e.id === added.id));
  });
});

describe('back in the first calendar, before its events are moved there', () => {
  /** An event with a roster in calendar 1, taken to 2, and 1 picked again: the move is still to run. [then]: while 2 is connected. */
  const between = async (then: (d: World) => Promise<unknown> = async () => {}) => {
    const d = world([{ ...meeting }, { ...dentist }]);
    const second = secondCalendar(d);
    await connect(d);
    await rosterFor(meeting, { calendarId: 'cal-1' });
    at(10);
    await pickAgain(d, 'cal-2');
    at(15);
    await then(d);
    at(20);
    await pick(d, 'cal-1');
    return { d, second };
  };
  const theMeeting = async (d: World) => (await read(d)).find((e) => e.id === 'meeting1')!;
  const live = (events: CalendarEvent[]) => titles(events.filter((e) => !e.cancelled)).sort();
  const cancelled = async () => (await rosterAt('meeting1').get()).get('cancelledAt') !== undefined;

  test('deleted: it is gone at once and stays gone, from this calendar only, and its roster is cancelled', async () => {
    const { d, second } = await between();
    await remove(d, await theMeeting(d));
    assert.deepEqual(titles(await read(d)), ['看牙醫']);
    await triggered(d);
    await hourly(d, 80);
    await synced(d);
    assert.deepEqual(titles(await read(d)), ['看牙醫']);
    assert.deepEqual(live(d.events), ['看牙醫']);
    assert.deepEqual(live(second.events), ['同工會']);
    assert.equal(await cancelled(), true);
  });

  test('changed while the second was connected, then deleted: gone all the same', async () => {
    const { d } = await between(async (d) => save(d, { ...practice, id: 'meeting1', title: '同工會（改）' }));
    await remove(d, await theMeeting(d));
    await triggered(d);
    await hourly(d, 80);
    assert.deepEqual(titles(await read(d)), ['看牙醫']);
    assert.deepEqual(live(d.events), ['看牙醫']);
  });

  test('changed in Google Calendar since the church left it: it stays, with its roster', async () => {
    const { d } = await between(async (d) => d.edit('meeting1', { title: '在 Google 改過' }));
    await remove(d, await theMeeting(d));
    await triggered(d);
    assert.deepEqual(titles(await read(d)), ['在 Google 改過', '看牙醫']);
    assert.equal(await cancelled(), false);
  });

  test('deleted, Google failing: it is not shown meanwhile, and goes at the retry', async () => {
    const { d } = await between();
    await remove(d, await theMeeting(d));
    failing(d, 'remove', { id: 'meeting1' });
    await triggered(d);
    assert.deepEqual(live(d.events), ['同工會', '看牙醫'].sort());
    assert.deepEqual(titles(await read(d)), ['看牙醫']);
    await hourly(d, 100);
    assert.deepEqual(live(d.events), ['看牙醫']);
    assert.deepEqual(titles(await read(d)), ['看牙醫']);
  });

  test('changed: the change goes to Google; changed and then deleted, it is gone', async () => {
    const { d } = await between();
    await save(d, { ...practice, id: 'meeting1', title: '同工會（改）' });
    await triggered(d);
    assert.deepEqual(live(d.events), ['同工會（改）', '看牙醫'].sort());

    at(30);
    await pickAgain(d, 'cal-2');
    at(40);
    await pick(d, 'cal-1');
    await save(d, { ...practice, id: 'meeting1', title: '再改' });
    await remove(d, await theMeeting(d));
    await triggered(d);
    assert.deepEqual(live(d.events), ['看牙醫']);
    assert.deepEqual(titles(await read(d)), ['看牙醫']);
  });

  test('deleted and undone: it is there once, with its roster', async () => {
    const { d } = await between();
    const e = await theMeeting(d);
    await remove(d, e);
    const again = (await calendarWrite(d, caller('editor'), {
      churchId: 'C1', op: 'upsert', event: { ...e, id: undefined }, restoreRosterOf: 'meeting1', appEvents: true,
    })).event!;
    await triggered(d);
    await hourly(d, 80);
    assert.deepEqual((await read(d)).map((x) => x.id).sort(), ['dentist1', again.id]);
    assert.deepEqual(live(d.events), ['同工會', '看牙醫'].sort());
    assert.deepEqual(await people(again.id!), ['staff']);
  });

  test('deleted in Google Calendar before the move could be tried again, and out of its trash: its roster is on again', async () => {
    const { d } = await between((d) => save(d, { ...practice, id: 'meeting1', title: '同工會（改）' }));
    failing(d, 'upsert', { id: 'meeting1' });
    await triggered(d);
    at(30);
    d.edit('meeting1', { cancelled: true });
    await hourly(d, 100);
    assert.deepEqual(titles(await read(d)), ['看牙醫']);
    assert.equal(await cancelled(), true);
    at(120);
    d.edit('meeting1', { cancelled: false });
    await db.recursiveDelete(db.collection('calendarCache'));
    assert.deepEqual(titles(await read(d)).sort(), ['同工會', '看牙醫'].sort());
    assert.deepEqual([await people('meeting1'), await cancelled()], [['staff'], false]);
  });

  test('one not yet in the second, changed there: deleted in the first, it is gone', async () => {
    const { d } = await between(async (d) => {
      // It had not got to the second: as after a move that failed.
      await kept('meeting1').update({ calendarId: 'cal-1', moving: { to: 'cal-2', at: Timestamp.fromDate(d.now()) } });
      await save(d, { ...practice, id: 'meeting1', title: '同工會（改）' });
    });
    await remove(d, await theMeeting(d));
    assert.deepEqual(titles(await read(d)), ['看牙醫']);
    await triggered(d);
    assert.deepEqual(live(d.events), ['看牙醫']);
  });

  test('deleted, and the second picked right after: that one, which has it, shows it, and it is the church’s again from there', async () => {
    const { d, second } = await between();
    await remove(d, await theMeeting(d));
    await pickAgain(d, 'cal-2');
    assert.deepEqual(titles(await read(d)), ['同工會']);
    at(60);
    await pickAgain(d, 'cal-1');
    assert.deepEqual(titles(await read(d)), ['同工會', '看牙醫']);
    assert.deepEqual([live(d.events), live(second.events)], [['同工會', '看牙醫'].sort(), ['同工會']]);
  });
});

describe('deleted while another calendar was connected', () => {
  /** An event with a roster taken from calendar 1 to 2, deleted there, and 1 again. */
  const back = async () => {
    const d = world([{ ...meeting }]);
    const second = secondCalendar(d);
    await connect(d);
    await rosterFor(meeting);
    at(10);
    await pickAgain(d, 'cal-2');
    at(20);
    await remove(d, (await read(d))[0]);
    at(30);
    await pickAgain(d, 'cal-1');
    return { d, second };
  };
  const cancelled = async () => (await rosterAt('meeting1').get()).get('cancelledAt') !== undefined;

  test('the first, which has it still, shows it again; its roster stays cancelled', async () => {
    const { d, second } = await back();
    await synced(d);
    assert.equal(await cancelled(), true);
    assert.deepEqual(titles(await read(d)), ['同工會']);
    assert.deepEqual(inGoogle(d).length, 1);
    assert.deepEqual(second.events.filter((e) => !e.cancelled), []);
  });

  test('it can be arranged at once, from none: the roster there was is out of the way, still cancelled', async () => {
    const { d } = await back();
    await read(d);
    assert.equal((await rosterAt('meeting1').get()).exists, false, 'the App adds one only where there is none');
    await rosterFor(meeting, { calendarId: 'cal-1', duties: [] });
    await rosterMade(d, 'meeting1');
    await synced(d);
    await read(d);
    const [now, ...was] = (await db.collection('churches/C1/rosters').get()).docs.sort((a) => (a.id === 'ev_meeting1' ? -1 : 1));
    assert.deepEqual([now.get('cancelledAt'), now.get('duties')], [undefined, []]);
    assert.equal(was.length, 1);
    assert.equal(was[0].id, `ev_${was[0].get('eventId')}`);
    assert.ok(was[0].get('cancelledAt'));
    assert.deepEqual(was[0].get('duties')[0].people, ['staff']);
  });

  test('so too when it had not got to the second one yet, whatever looks at it first', async () => {
    const d = world([{ ...meeting }]);
    secondCalendar(d);
    await connect(d);
    await rosterFor(meeting, { calendarId: 'cal-1' });
    at(10);
    await pick(d, 'cal-2');
    await remove(d, (await read(d))[0]);
    at(30);
    await pickAgain(d, 'cal-1');
    await synced(d);
    assert.equal(await cancelled(), true, 'not on again by itself');
    assert.deepEqual(titles(await read(d)), ['同工會']);
    assert.equal((await rosterAt('meeting1').get()).exists, false);
  });

  test('deleted there and undone only now: the roster goes onto the event made again', async () => {
    const { d } = await back();
    await read(d);
    const undo = (by: string) => calendarWrite(d, caller(by), {
      churchId: 'C1', op: 'upsert', event: { ...practice, groups: ['ministry:band'] }, restoreRosterOf: 'meeting1', appEvents: true,
    });
    await db.doc('churches/C1/members/staff').update({ identities: [{ kind: 'ministryLead', ministry: 'band' }], leadMinistries: ['band'] });
    await rejectsWith(undo('staff'), 'permissionDenied');
    const { event } = await undo('editor');
    assert.deepEqual(await people(event!.id!), ['staff']);
    assert.equal((await rosterAt(event!.id!).get()).get('cancelledAt'), undefined);
    assert.equal((await db.collection('churches/C1/rosters').get()).size, 1);
  });

  /** The delete of [e] undone by [by]: the id it is made again under. */
  const undone = async (d: World, e: CalendarEvent, by = 'editor') => (await calendarWrite(d, caller(by), {
    churchId: 'C1', op: 'upsert', event: { ...e, id: undefined }, restoreRosterOf: e.id, appEvents: true,
  })).event!.id!;
  const rosters = async () => (await db.collection('churches/C1/rosters').get()).docs;

  test('shown again with no roster, deleted and undone: it has none, as before that delete', async () => {
    const { d } = await back();
    const [e] = await read(d);
    await remove(d, e);
    const id = await undone(d, e);
    assert.equal((await rosterAt(id).get()).exists, false);
    assert.deepEqual((await rosters()).map((r) => [r.get('cancelledAt') !== undefined, r.get('duties')[0].people]), [[true, ['staff']]], 'the one before is kept until it is purged');
  });

  test('so too when the delete had to be tried again, and when the month was read meanwhile', async () => {
    const { d } = await back();
    const [e] = await read(d);
    failing(d, 'remove', { after: true });
    await assert.rejects(remove(d, e));
    await db.recursiveDelete(db.collection('calendarCache'));
    during(d, 'events', () => remove(d, e));
    await read(d);
    assert.equal((await rosterAt(await undone(d, e)).get()).exists, false);
  });

  test('arranged anew, deleted and undone: the new roster is back, not the one before', async () => {
    const { d } = await back();
    const [e] = await read(d);
    await rosterFor(meeting, { calendarId: 'cal-1', duties: [{ role: '招待', people: ['editor'] }] });
    await remove(d, e);
    assert.deepEqual(await people(await undone(d, e)), ['editor']);
  });

  test('another ministry’s by now: its 負責人, who deleted it, can undo that', async () => {
    const { d } = await back();
    await read(d);
    const aside = (await rosters())[0];
    await aside.ref.update({ group: 'ministry:other' });
    d.edit('meeting1', { groups: ['ministry:band'], group: 'ministry:band' });
    await db.recursiveDelete(db.collection('calendarCache'));
    await db.doc('churches/C1/members/staff').update({ identities: [{ kind: 'ministryLead', ministry: 'band' }], leadMinistries: ['band'] });
    const [e] = await read(d);
    await calendarWrite(d, caller('staff'), { churchId: 'C1', op: 'delete', eventId: e.id, event: { start: e.start, end: e.end }, appEvents: true });
    assert.equal((await rosterAt(await undone(d, e, 'staff')).get()).exists, false);
  });

  for (const how of ['the trigger', 'the roster sync', 'disconnecting'] as const) {
    test(`a new roster made for it, seen by ${how}: event and roster stay when it is disconnected`, async () => {
      const { d } = await back();
      at(40);
      await rosterFor(meeting, { calendarId: 'cal-1' });
      if (how === 'the trigger') await rosterMade(d, 'meeting1');
      if (how === 'the roster sync') await synced(d);
      at(160);
      await disconnect(d);
      assert.deepEqual((await read(d)).map((e) => [e.title, e.allDay]), [['同工會', false]]);
      await synced(d, 8 * 60 + 30);
      assert.equal(await cancelled(), false);
    });
  }

  test('a new roster made for it, Google out of reach since: both stay, the event as the roster says', async () => {
    const { d } = await back();
    at(40);
    await rosterFor(meeting, { calendarId: 'cal-1' });
    d.goDown();
    await synced(d);
    assert.equal(await cancelled(), false, 'what was deleted on another calendar says nothing of this one');
    await disconnect(d);
    assert.deepEqual((await read(d)).map((e) => [e.title, e.allDay]), [['同工會', true]]);
    await synced(d, 8 * 60 + 30);
    assert.equal(await cancelled(), false);
  });

  test('a new roster made for it, the calendar no longer shared: the roster stays', async () => {
    const { d } = await back();
    at(40);
    await rosterFor(meeting, { calendarId: 'cal-1' });
    d.unshare();
    await synced(d);
    assert.equal(await cancelled(), false);
  });

  test('deleted there while still going into it: the first shows it again', async () => {
    const d = world([{ ...meeting }]);
    secondCalendar(d);
    await connect(d);
    await rosterFor(meeting);
    await rosterMade(d, 'meeting1');
    const { insert } = d.google;
    d.google.insert = async () => {
      throw googleSays('google 503: later');
    };
    at(10);
    await pickAgain(d, 'cal-2');
    await remove(d, (await read(d))[0]);
    d.google.insert = insert;
    at(30);
    await pickAgain(d, 'cal-1');
    assert.deepEqual(titles(await read(d)), ['同工會']);
  });

  test('back in the first, on its way when deleted, and changed there in the meantime: it stays, as Google has it', async () => {
    const d = world([{ ...meeting }]);
    secondCalendar(d);
    await connect(d);
    await rosterFor(meeting);
    at(10);
    await pickAgain(d, 'cal-2');
    at(20);
    d.edit('meeting1', { title: '在 Google 改過' });
    const { look } = d.google;
    d.google.look = async () => {
      throw googleSays('google 503: later');
    };
    at(30);
    await pickAgain(d, 'cal-1');
    d.google.look = look;
    await remove(d, (await read(d))[0]);
    await hourly(d, 100);
    assert.deepEqual(titles(inGoogle(d)), ['在 Google 改過']);
    assert.deepEqual(titles(await read(d)), ['在 Google 改過']);
  });

  test('a day of a series, which had another id there: it can be changed and deleted again', async () => {
    const d = world([dayAt(11)]);
    secondCalendar(d);
    await connect(d);
    await rosterFor(dayAt(11));
    await rosterMade(d, DAY);
    at(10);
    await pickAgain(d, 'cal-2');
    await remove(d, (await read(d))[0]);
    at(30);
    await pickAgain(d, 'cal-1');
    await save(d, { ...practice, id: DAY, title: '晨禱（改）' });
    const now = await read(d);
    assert.deepEqual(now.map((e) => [e.id, e.title]), [[DAY, '晨禱（改）']]);
    await remove(d, now[0]);
    assert.deepEqual(await read(d), []);
    assert.deepEqual(inGoogle(d), []);
  });
});

describe('connected again, Google having changed an event deleted or changed in the App meanwhile', () => {
  test('put there but not noted, then changed there and deleted here: it stays, as Google has it', async () => {
    const d = world();
    const e = await save(d, practice);
    await rosterFor({ ...e, id: e.id! });
    await consent(d);
    await pick(d);
    const { insert } = d.google;
    d.google.insert = async (...args) => {
      await insert(...args);
      d.google.insert = insert;
      throw googleSays('google 503: later');
    };
    await triggered(d);
    at(5);
    await disconnect(d);
    at(10);
    d.edit(e.id!, { title: '在 Google 改過', description: '重要' });
    at(20);
    await remove(d, (await read(d))[0]);
    at(30);
    await connect(d);
    assert.deepEqual(titles(inGoogle(d)), ['在 Google 改過']);
    assert.deepEqual(titles(await read(d)), ['在 Google 改過']);
    assert.equal((await rosterAt(e.id!).get()).get('cancelledAt'), undefined);
  });

  test('changed there, connected again without reaching it, and deleted here once disconnected: it stays, as Google has it', async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting);
    await rosterMade(d, 'meeting1');
    at(5);
    await disconnect(d);
    await save(d, { ...(await read(d))[0], title: '在 App 改過' });
    at(10);
    d.edit('meeting1', { title: '在 Google 改過' });
    const { look } = d.google;
    d.google.look = async () => {
      throw googleSays('google 503: later');
    };
    at(20);
    await connect(d);
    d.google.look = look;
    at(25);
    await disconnect(d);
    await remove(d, (await read(d))[0]);
    at(30);
    await connect(d);
    assert.deepEqual(titles(inGoogle(d)), ['在 Google 改過']);
  });

  test('not changed there: it is deleted there, what the App itself had just given it too', async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting);
    at(5);
    await disconnect(d);
    at(10);
    await save(d, { ...practice, id: 'meeting1', title: '同工會（改）' });
    const { upsert } = d.google;
    d.google.upsert = async (...args) => {
      await upsert(...args);
      d.google.upsert = upsert;
      throw googleSays('google 503: later');
    };
    at(20);
    await connect(d);
    assert.deepEqual(titles(inGoogle(d)), ['同工會（改）']);
    at(25);
    await disconnect(d);
    await remove(d, (await read(d))[0]);
    at(30);
    await connect(d);
    assert.deepEqual(inGoogle(d), []);
    assert.deepEqual(await read(d), []);
  });

  describe('an event of the App’s made weekly in Google', () => {
    /** Added in the App, made weekly in Google, disconnected. */
    const weekly = async () => {
      const d = world();
      await connect(d);
      const e = await save(d, practice);
      await rosterFor({ ...e, id: e.id! });
      at(5);
      for (const n of ['17', '24', '31']) {
        d.events.push({
          ...d.events[0], id: `${e.id}_202610${n}T110000Z`, start: `2026-10-${n}T11:00:00Z`, end: `2026-10-${n}T13:00:00Z`,
          recurringEventId: e.id, originalStart: `2026-10-${n}T11:00:00Z`,
        });
      }
      d.edit(e.id!, { repeats: true });
      at(60);
      await runDueMoves(d);
      at(70);
      await disconnect(d);
      return { d, id: e.id! };
    };

    test('deleted here: every day of it stays there, and the event and its roster here', async () => {
      const { d, id } = await weekly();
      await remove(d, (await read(d))[0]);
      at(80);
      await connect(d);
      await hourly(d, 140);
      assert.deepEqual(d.calls.removed, []);
      assert.deepEqual(titles(inGoogle(d)), ['練唱', '練唱', '練唱', '練唱']);
      assert.equal((await rosterAt(id).get()).get('cancelledAt'), undefined);
      assert.deepEqual(titles(await read(d)), ['練唱', '練唱', '練唱']);
    });

    test('changed here: Google keeps what it has', async () => {
      const { d, id } = await weekly();
      const was = structuredClone(d.events);
      await save(d, { ...practice, id, title: '只改這次', start: '2026-10-18T19:00:00', end: '2026-10-18T21:00:00' });
      at(80);
      await connect(d);
      await hourly(d, 140);
      assert.deepEqual(d.events, was);
      assert.equal((await job.get()).get('pending'), false);
    });

    test('changed here, deleted there: it is there as an event of its own, the series stays deleted', async () => {
      const { d, id } = await weekly();
      for (const e of d.events) d.edit(e.id!, { cancelled: true });
      at(75);
      await save(d, { ...practice, id, title: '只剩這次' });
      at(80);
      await connect(d);
      assert.deepEqual(inGoogle(d).map((e) => [e.title, e.repeats]), [['只剩這次', undefined]]);
      assert.deepEqual(titles(await read(d)), ['只剩這次']);
      assert.deepEqual(await people(inGoogle(d)[0].id!), ['staff']);
    });

    test('while connected, from a screen opened before: refused, and nothing is changed', async () => {
      const { d, id } = await weekly();
      at(80);
      await connect(d);
      const was = structuredClone(d.events);
      const stale = { ...practice, id, groups: [] };
      await assert.rejects(save(d, { ...stale, title: '改名' }), /unknown/);
      await assert.rejects(remove(d, stale), /unknown/);
      assert.deepEqual(d.events, was);
      assert.deepEqual(d.calls.removed, []);
    });
  });
});

describe('an event back in the calendar it was deleted from', () => {
  /** Deleted in the App with its roster, and out of Google's trash again. */
  const untrashed = async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting, { calendarId: 'cal-1' });
    await rosterMade(d, 'meeting1');
    at(5);
    await remove(d, (await read(d))[0]);
    at(30);
    d.edit('meeting1', { cancelled: false });
    return d;
  };

  test('its roster is on again once the App shows it, not only at the next sync', async () => {
    const d = await untrashed();
    assert.deepEqual(titles(await read(d)), ['同工會']);
    const roster = await rosterAt('meeting1').get();
    assert.deepEqual([roster.get('cancelledAt'), await people('meeting1')], [undefined, ['staff']]);
  });

  test('a month read from before it was deleted does not put its roster back', async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting, { calendarId: 'cal-1' });
    const e = (await read(d))[0];
    during(d, 'events', () => remove(d, e));
    await db.recursiveDelete(db.collection('calendarCache'));
    await read(d);
    assert.ok((await rosterAt('meeting1').get()).get('cancelledAt'));
    assert.equal((await rosterAt('meeting1').get()).get('duties').length, 1);
  });

  test('its roster cannot be read: the month is still answered, and the next read sees to it', async () => {
    const d = await untrashed();
    const { get } = d.google;
    d.google.get = async () => {
      throw googleSays('google 503: later');
    };
    assert.deepEqual(titles(await read(d)), ['同工會']);
    d.google.get = get;
    await read(d);
    assert.equal((await rosterAt('meeting1').get()).get('cancelledAt'), undefined);
  });
});

describe('a day of a series back in the calendar it is of, its id not to be changed yet', () => {
  /** The day taken to calendar 2, a file put on its roster there, and calendar 1 again. */
  const waiting = async () => {
    const d = world([dayAt(11), { ...meeting }]);
    secondCalendar(d);
    await connect(d);
    await rosterFor(dayAt(11));
    await rosterMade(d, DAY);
    at(10);
    await pickAgain(d, 'cal-2');
    const { id } = (await read(d))[0];
    const note = db.doc(`churches/C1/rosterNotes/ev_${id}`);
    await note.set({ text: '譜' });
    return { d, id: id!, note };
  };

  test('it is shown once, in whatever month it is now, and still once when it can be', async () => {
    const { d, id, note } = await waiting();
    await save(d, { ...practice, id, title: '晨禱（改）', start: '2026-09-17T19:00:00', end: '2026-09-17T20:00:00' });
    at(20);
    await pickAgain(d, 'cal-1');
    assert.deepEqual(titles(await read(d)), ['同工會']);
    assert.deepEqual((await read(d, '2026-09')).map((e) => [e.id, e.title]), [[id, '晨禱（改）']]);
    await note.delete();
    await hourly(d, 80);
    await hourly(d, 200);
    assert.deepEqual(titles(await read(d)), ['同工會']);
    assert.deepEqual((await read(d, '2026-09')).map((e) => [e.id, e.title]), [[DAY, '晨禱（改）']]);
  });

  test('deleted: the calendar’s own goes too, at once from what is shown', async () => {
    const { d, id } = await waiting();
    at(20);
    await pickAgain(d, 'cal-1');
    await remove(d, (await read(d)).find((e) => e.id === id)!);
    assert.deepEqual(titles(await read(d)), ['同工會']);
    await hourly(d, 80);
    await hourly(d, 200);
    assert.deepEqual(titles(inGoogle(d)), ['同工會']);
    assert.deepEqual(titles(await read(d)), ['同工會']);
  });

  test('disconnected before it could be: it stays once', async () => {
    const { d, id } = await waiting();
    at(20);
    await pickAgain(d, 'cal-1');
    d.edit(DAY, { groups: ['service:sunday'], group: 'service:sunday' });
    await hourly(d, 200);
    await disconnect(d);
    assert.deepEqual((await read(d)).map((e) => [e.id, e.title]), [[id, '晨禱']]);
  });
});

test('one that was joined to another of the same name in a second calendar is there once back in the first', async () => {
  const d = world();
  const second = secondCalendar(d, [{ id: 'theirs1', title: '練唱', start: '2026-10-17T11:00:00Z', end: '2026-10-17T13:00:00Z', allDay: false }]);
  await connect(d);
  const e = await save(d, practice);
  at(10);
  await pickAgain(d, 'cal-2');
  assert.deepEqual(second.events.map((x) => x.id), ['theirs1']);
  assert.deepEqual((await read(d)).map((x) => x.id), ['theirs1']);
  at(20);
  await pickAgain(d, 'cal-1');
  assert.deepEqual((await read(d)).map((x) => x.id), [e.id]);
  assert.deepEqual(inGoogle(d).map((x) => x.id), [e.id]);
});

describe('calendars picked one right after another', () => {
  /** Google holds its first answer from now on back until told to go on. */
  const held = (d: World) => {
    const { events } = d.google;
    let [stuck, goOn] = [() => {}, () => {}];
    const reached = new Promise<void>((resolve) => (stuck = resolve));
    const waits = new Promise<void>((resolve) => (goOn = resolve));
    d.google.events = async (...args) => {
      d.google.events = events;
      stuck();
      await waits;
      return events(...args);
    };
    return { reached, goOn };
  };
  const picked = async () => [(await db.doc('calendarTokens/C1').get()).get('calendarId'), (await settings.get()).get('calendarId')];

  for (const [last, id] of [['a third', 'cal-3'], ['the one there was', 'cal-1']]) {
    test(`the last one tapped is it, though the first took longer: ${last}`, async () => {
      const d = world([{ ...meeting }]);
      secondCalendar(d);
      await connect(d);
      const { reached, goOn } = held(d);
      const first = pick(d, 'cal-2');
      await reached;
      await pick(d, id);
      goOn();
      await first;
      assert.deepEqual(await picked(), [id, id]);
    });
  }

  test('connected anew meanwhile: what was picked in the old connection is not picked in the new', async () => {
    const d = world([{ ...meeting }]);
    secondCalendar(d);
    await connect(d);
    const { reached, goOn } = held(d);
    const first = pick(d, 'cal-2');
    await reached;
    await consent(d);
    goOn();
    await assert.rejects(first, /unknown/);
    assert.deepEqual(await picked(), [null, null]);
  });

  test('disconnected meanwhile: nothing is connected', async () => {
    const d = world([{ ...meeting }]);
    secondCalendar(d);
    await connect(d);
    const { reached, goOn } = held(d);
    const first = pick(d, 'cal-2');
    await reached;
    await disconnect(d);
    goOn();
    await assert.rejects(first, /unknown/);
    assert.deepEqual([(await db.doc('calendarTokens/C1').get()).exists, (await settings.get()).exists], [false, false]);
  });

  test('another picked while connecting anew: what is in that stays too', async () => {
    const d = world([{ ...meeting }]);
    const second = secondCalendar(d);
    await connect(d);
    const { reached, goOn } = held(d);
    const anew = consent(d);
    await reached;
    await pickAgain(d, 'cal-2');
    second.events.push({ ...dentist });
    await rosterFor(dentist, { calendarId: 'cal-2' });
    goOn();
    await anew;
    assert.deepEqual((await read(d)).map((e) => [e.title, e.allDay]), [['看牙醫', false]]);
  });
});

describe('added in the App before our copies were, or its copy failed', () => {
  const sunday = { groups: ['service:sunday'], group: 'service:sunday' };

  test('one the App marked with a team stays when it is disconnected; one with no mark does not', async () => {
    const d = world([{ ...meeting, ...sunday }, { ...dentist }, { ...dayAt(11), ...sunday }, { ...dayAt(11), id: 'ser', recurringEventId: undefined, originalStart: undefined, ...sunday, repeats: true }]);
    await connect(d);
    await disconnect(d);
    const now = await read(d);
    assert.deepEqual(now.map((e) => [e.title, e.groups]), [['同工會', ['service:sunday']]]);
    assert.deepEqual((await own()).map((e) => e.id), ['meeting1'], 'nothing is kept of the others');
    // It is the App's, roster or not, and goes on into the next calendar.
    const second = secondCalendar(d);
    await consent(d);
    await pickAgain(d, 'cal-2');
    assert.deepEqual(titles(second.events), ['同工會']);
  });

  test('it is kept within the hour once the church has any, so also when Google is out of reach by then', async () => {
    const d = world([{ ...meeting, ...sunday }, { ...dentist }]);
    await connect(d);
    await save(d, practice);
    await hourly(d, 60);
    assert.deepEqual((await own()).map((e) => e.get('title')).sort(), ['同工會', '練唱'].sort());
    // Marked later: the next hour.
    d.edit('dentist1', sunday);
    await hourly(d, 120);
    d.goDown();
    await disconnect(d);
    assert.deepEqual(titles(await read(d)), ['同工會', '看牙醫', '練唱'].sort((a, b) => ['同工會', '看牙醫', '練唱'].indexOf(a) - ['同工會', '看牙醫', '練唱'].indexOf(b)));
  });

  test('kept for its roster at first, then given a team: it stays without the roster', async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting);
    await rosterMade(d, 'meeting1');
    await save(d, { ...meeting, ...sunday });
    await rosterAt('meeting1').delete();
    d.goDown();
    await disconnect(d);
    assert.deepEqual(titles(await read(d)), ['同工會']);
  });

  /** An event saved in the App, whose copy the database refuses. */
  const uncopied = async (d: World) => {
    const { upsert } = d.google;
    const { runTransaction } = db;
    d.google.upsert = async (...args) => {
      const saved = await upsert(...args);
      d.google.upsert = upsert;
      let left = 1;
      db.runTransaction = (async (...a: Parameters<typeof runTransaction>) => {
        if (left-- > 0) throw new Error('firestore 14: unavailable');
        return runTransaction.apply(db, a);
      }) as typeof runTransaction;
      return saved;
    };
    try {
      return await save(d, practice);
    } finally {
      db.runTransaction = runTransaction;
    }
  };

  test('its copy failed, the church’s first: within the hour it is kept', async () => {
    const d = world();
    await connect(d);
    const e = await uncopied(d);
    assert.equal((await kept(e.id!).get()).exists, false);
    await hourly(d, 60);
    d.goDown();
    await disconnect(d);
    assert.deepEqual(titles(await read(d)), ['練唱']);
  });

  test('its copy failed and it got a roster first: it is the App’s, and stays without the roster', async () => {
    const d = world([{ ...meeting, ...sunday }]);
    await connect(d);
    const e = await uncopied(d);
    for (const x of [e, meeting]) {
      await rosterFor(x);
      await rosterMade(d, x.id!);
    }
    assert.deepEqual(await Promise.all([e.id!, 'meeting1'].map(async (id) => (await kept(id).get()).get('forRoster'))), [true, true]);
    await hourly(d, 60);
    // One only given a team there is still not the App's.
    assert.deepEqual(await Promise.all([e.id!, 'meeting1'].map(async (id) => (await kept(id).get()).get('forRoster'))), [undefined, true]);
    await rosterAt(e.id!).delete();
    d.goDown();
    await disconnect(d);
    assert.ok(titles(await read(d)).includes('練唱'));
  });

  test('more of them than there is time for: the next looks go on, and none is left out', async () => {
    const many = Array.from({ length: 35 }, (_, i) => ({ ...meeting, id: `team${String(i).padStart(2, '0')}`, title: `聚會${i}`, ...sunday }));
    const d = world(many);
    await connect(d);
    await save(d, practice);
    const counts: number[] = [];
    const { changes } = d.google;
    // Slow enough that the time is up when the copies are begun.
    d.google.changes = async (...args) => {
      const all = await changes(...args);
      at(counts.length * 60 + 60 + 8);
      return all;
    };
    for (let hour = 1; hour <= 4; hour++) {
      await hourly(d, hour * 60);
      counts.push((await own()).length - 1);
    }
    assert.deepEqual(counts, [10, 20, 30, 35]);
    assert.ok((await job.get()).get('pulledAt'));
    d.goDown();
    await disconnect(d);
    assert.equal((await read(d)).length, 36);
  });

  test('disconnected with more of them than there is time for: all are kept first', async () => {
    const d = world(Array.from({ length: 25 }, (_, i) => ({ ...meeting, id: `team${String(i).padStart(2, '0')}`, ...sunday })));
    await connect(d);
    const { changes } = d.google;
    let asked = 0;
    d.google.changes = async (...args) => {
      const all = await changes(...args);
      at(++asked);
      return all;
    };
    await disconnect(d);
    assert.equal((await read(d)).length, 25);
  });

  test('cut off before anything of it was noted: kept when it is disconnected', async () => {
    const d = world();
    await connect(d);
    const e = await save(d, practice);
    await kept(e.id!).delete();
    await job.delete();
    await disconnect(d);
    assert.deepEqual(titles(await read(d)), ['練唱']);
  });
});
