import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';
import { inspect } from 'node:util';

import { Timestamp } from 'firebase-admin/firestore';

import { calendarEvents, checkEventRosterGroup, GoogleRefused, GoogleTokenRefused, type CalendarEvent, type GoogleApi } from '../src/calendar.js';
import { seeToCancelled } from '../src/eventSync.js';
import { connect, freshChurch, practice, read, rosterAt, rosterFor, save, world, type World } from './calendarWorld.js';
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
    ['not theirs', notTheirs, 'GoogleRefused 403'],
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
    plainly('calendarWrite C1 (GoogleRefused 404)');
  });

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
    plainly('cancelled rosters of C1 (GoogleRefused 403)');
  });

  const made = async (error: () => Error) => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting, { groups: ['ministry:worship'], group: 'ministry:worship' });
    throws(d, 'get', error);
    return { d, check: async () => checkEventRosterGroup(d, 'C1', await rosterAt('meeting1').get(), 'staff') };
  };

  for (const [why, error, says] of [
    ['not theirs', notTheirs, 'GoogleRefused 403'],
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
