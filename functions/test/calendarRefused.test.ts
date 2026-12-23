import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';
import { inspect } from 'node:util';

import { Timestamp } from 'firebase-admin/firestore';

import { calendarEvents, calendarList, calendarWrite, checkEventRosterGroup, GoogleRefused, GoogleTokenRefused, type CalendarEvent, type GoogleApi } from '../src/calendar.js';
import { seeToCancelled } from '../src/eventSync.js';
import { connect, freshChurch, pick, practice, read, remove, rosterAt, rosterFor, save, settings, world, type World } from './calendarWorld.js';
import { caller, db } from './support.js';

/** What a calendar gone or not theirs does to what the App asks, and to the work on rosters. */

beforeEach(freshChurch);

const meeting: CalendarEvent = { id: 'meeting1', title: '同工會', start: '2026-10-10T11:00:00Z', end: '2026-10-10T12:00:00Z', allDay: false };
const gone = () => new GoogleRefused(404, 'google 404: {"summary":"同工會"}');
const notTheirs = () => new GoogleRefused(403, 'google 403: no', 'requiredAccessLevel');
const throws = (d: World, method: keyof GoogleApi, error: () => Error) =>
  Object.assign(d.google, {
    [method]: async () => {
      throw error();
    },
  });
const logged = () =>
  (['info', 'warn', 'error'] as const).flatMap((level) =>
    (console[level] as unknown as { mock: { calls: { arguments: unknown[] }[] } }).mock.calls.map((c) =>
      c.arguments.map((a) => (typeof a === 'string' ? a : inspect(a))).join(' ')));
const plainly = (line: string) => {
  assert.ok(logged().includes(line), logged().join('\n'));
  for (const l of logged()) assert.doesNotMatch(l, /\n\s+at |同工會/);
};
/** As the App has always had a failure it has no word for: 「發生錯誤」, the call answered. */
const refusedToApp = { code: 'failed-precondition', details: { reason: 'unknown', detail: null } };

describe('what the App asks of a calendar that refuses as expected', () => {
  for (const [why, error, says] of [
    ['gone', gone, 'GoogleRefused 404'],
    ['not theirs', notTheirs, 'GoogleRefused 403 requiredAccessLevel'],
    ['its token refused, twice', () => new GoogleTokenRefused('google 401: no'), 'GoogleTokenRefused 401'],
  ] as const) {
    test(`reading, ${why}`, async () => {
      const d = world();
      await connect(d);
      throws(d, 'events', error);
      await assert.rejects(read(d), refusedToApp);
      plainly(`calendarEvents C1 (${says})`);
    });
  }

  test('writing', async () => {
    const d = world();
    await connect(d);
    throws(d, 'insert', gone);
    throws(d, 'upsert', gone);
    await assert.rejects(save(d, practice), refusedToApp);
    plainly('calendarWrite C1 upsert (GoogleRefused 404)');
  });

  test('deleting, not theirs: the line says what was being done, and why Google said no', async () => {
    const d = world();
    await connect(d);
    const e = await save(d, practice);
    throws(d, 'remove', notTheirs);
    await assert.rejects(remove(d, e), refusedToApp);
    plainly('calendarWrite C1 delete (GoogleRefused 403 requiredAccessLevel)');
  });

  test('what the app calls the write is not put in the log unless it is one of ours', async () => {
    const d = world();
    await connect(d);
    throws(d, 'upsert', gone);
    await assert.rejects(
      calendarWrite(d, caller('editor'), { churchId: 'C1', op: 'a@example.com', event: { id: 'x' }, appEvents: true }),
    );
    for (const l of logged()) assert.doesNotMatch(l, /example\.com/);
  });

  // It asks for the account's calendars, none in particular: not found is the address or the API wrong.
  test('listing the calendars, not found is thrown as it is', async () => {
    const d = world();
    await connect(d);
    throws(d, 'calendars', gone);
    await assert.rejects(calendarList(d, caller('pastor'), { churchId: 'C1' }), { status: 404 });
  });

  for (const [why, error, says] of [
    ['not theirs', notTheirs, 'GoogleRefused 403 requiredAccessLevel'],
    ['its token refused, twice', () => new GoogleTokenRefused('google 401: no'), 'GoogleTokenRefused 401'],
  ] as const) {
    test(`listing the calendars, ${why}`, async () => {
      const d = world();
      await connect(d);
      throws(d, 'calendars', error);
      await assert.rejects(calendarList(d, caller('pastor'), { churchId: 'C1' }), refusedToApp);
      plainly(`calendarList C1 (${says})`);
    });
  }

  test('listing the calendars, the grant revoked since its token was given: to be connected again', async () => {
    const d = world();
    await connect(d);
    Object.assign(d.google, { calendars: async () => {
      d.revokeAll();
      throw new GoogleTokenRefused('google 401: revoked');
    } });
    await assert.rejects(calendarList(d, caller('pastor'), { churchId: 'C1' }), { details: { reason: 'unknown', detail: 'reconnect' } });
    for (const l of logged()) assert.doesNotMatch(l, /\n\s+at /);
  });

  test('listing the calendars, a mistake of ours is thrown as it is', async () => {
    const d = world();
    await connect(d);
    throws(d, 'calendars', () => new TypeError('x is not a function'));
    await assert.rejects(calendarList(d, caller('pastor'), { churchId: 'C1' }), { message: 'x is not a function' });
  });

  // Picking asks Google only about the calendar being left, which is kept what can be (calendarKeep.ts).
  for (const [why, error] of [['gone', gone], ['not theirs', notTheirs]] as const) {
    test(`picking another calendar, the one left ${why}: picked, with no stack`, async () => {
      const d = world([{ ...meeting }]);
      await connect(d);
      await rosterFor(meeting);
      for (const method of ['events', 'get', 'look', 'changes'] as const) throws(d, method, error);
      await pick(d, 'cal-2');
      assert.equal((await settings.get()).get('calendarId'), 'cal-2');
      for (const l of logged()) assert.doesNotMatch(l, /\n\s+at |同工會/);
    });
  }

  for (const [why, error] of [
    ['Google failing', () => new GoogleRefused(503, 'google 503: later')],
    ['a quota', () => new GoogleRefused(403, 'google 403: slow down', 'rateLimitExceeded')],
    ['a mistake of ours', () => new TypeError('x is not a function')],
  ] as const) {
    test(`${why} is thrown as it is`, async () => {
      const d = world();
      await connect(d);
      throws(d, 'events', error);
      await assert.rejects(calendarEvents(d, caller('staff'), { churchId: 'C1', month: '2026-10', appEvents: true }), { message: error().message });
    });
  }
});

describe('the work on rosters', () => {
  test('a cancelled roster whose event is shown again, the calendar refusing: one line', async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting, { calendarId: 'cal-1', cancelledAt: Timestamp.fromDate(d.now()) });
    throws(d, 'get', notTheirs);
    assert.equal(await seeToCancelled(d, 'C1', 'Asia/Taipei', { token: 't', calendarId: 'cal-1' }, [meeting]), false);
    plainly('cancelled rosters of C1 (GoogleRefused 403 requiredAccessLevel)');
  });

  const made = async (error: () => Error) => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting, { groups: ['ministry:worship'], group: 'ministry:worship' });
    throws(d, 'get', error);
    return { d, check: async () => checkEventRosterGroup(d, 'C1', await rosterAt('meeting1').get(), 'staff') };
  };

  for (const [why, error, says] of [
    ['not theirs', notTheirs, 'GoogleRefused 403 requiredAccessLevel'],
    ['its token refused, twice', () => new GoogleTokenRefused('google 401: no'), 'GoogleTokenRefused 401'],
  ] as const) {
    test(`a new roster's group cannot be checked, ${why}: left, not tried for days`, async () => {
      const { check } = await made(error);
      await check();
      assert.ok((await rosterAt('meeting1').get()).exists);
      plainly(`event roster C1/ev_meeting1: group not checked (${says})`);
    });
  }

  for (const [why, error] of [
    ['Google failing', () => new GoogleRefused(503, 'google 503: later')],
    ['a quota', () => new GoogleRefused(403, 'google 403: slow down', 'userRateLimitExceeded')],
  ] as const) {
    test(`${why}: the check is tried again`, async () => {
      const { check } = await made(error);
      await assert.rejects(check(), { message: error().message });
    });
  }
});
