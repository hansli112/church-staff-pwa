import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';
import { inspect } from 'node:util';

import { calendarDisconnect, googleApi, GoogleAuthRevoked, GoogleRefused, GoogleTokenRefused, type GoogleApi } from '../src/calendar.js';
import { runDueMoves } from '../src/calendarMove.js';
import { syncEventRosters } from '../src/eventSync.js';
import { weeklyDetails } from '../src/weeklyRoster.js';
import { at, connect, failing, freshChurch, practice, rosterFor, save, world, type World } from './calendarWorld.js';
import { caller, db } from './support.js';

/** A failure Google is expected to give is one line of text: with a stack, Error Reporting takes it for a new error and mails about it. */

beforeEach(freshChurch);

const meeting = { id: 'meeting1', title: '同工會', start: '2026-10-10T11:00:00Z', end: '2026-10-10T12:00:00Z', allDay: false };
const disconnect = (d: World) => calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });

/** From now on Google's [method] throws [error]. */
const throws = (d: World, method: keyof GoogleApi, error: Error) =>
  Object.assign(d.google, {
    [method]: async () => {
      throw error;
    },
  });
const refused = (status: number, reason = status === 403 ? 'requiredAccessLevel' : 'notFound') =>
  new GoogleRefused(status, `google ${status}: {"summary":"同工會","email":"a@example.com"}`, reason);

/** What was logged, one string for each call; freshChurch has console mocked. */
const logged = () =>
  (['info', 'warn', 'error'] as const).flatMap((level) =>
    (console[level] as unknown as { mock: { calls: { arguments: unknown[] }[] } }).mock.calls.map((c) =>
      c.arguments.map((a) => (typeof a === 'string' ? a : inspect(a))).join(' ')));

/** [line] is logged, and nothing with a stack or what Google answered. */
function plainly(line: RegExp) {
  const all = logged();
  assert.ok(all.some((l) => line.test(l)), `${line} in ${all.join('\n')}`);
  for (const l of all) assert.doesNotMatch(l, /\n\s+at |同工會|example\.com/);
}

describe('leaving a calendar that cannot be read', () => {
  for (const [name, method, error, says] of [
    ['gone (404)', 'events', refused(404), 'GoogleRefused 404'],
    ['not allowed (403)', 'events', refused(403), 'GoogleRefused 403 requiredAccessLevel'],
    ['deleted (410)', 'events', refused(410), 'GoogleRefused 410'],
    ['the access token refused (401)', 'events', new GoogleTokenRefused('google 401: no'), 'GoogleTokenRefused 401'],
    ['the grant revoked', 'accessToken', new GoogleAuthRevoked('Token has been revoked.'), 'GoogleAuthRevoked'],
  ] as const) {
    test(`${name}: one line`, async () => {
      const d = world();
      await connect(d);
      throws(d, method, error);
      await disconnect(d);
      plainly(new RegExp(`^leaving a calendar: C1's cannot be read \\(${says}\\)$`));
    });
  }

  test('something unexpected keeps its stack', async () => {
    const d = world();
    await connect(d);
    throws(d, 'events', new TypeError('x is not a function'));
    await disconnect(d);
    assert.ok(logged().some((l) => /cannot be read/.test(l) && /TypeError\]?: x is not a function\n\s+at /.test(l)));
  });

  for (const reason of ['forbidden', 'forbiddenForNonOrganizer']) {
    test(`not theirs (403 ${reason}): one line`, async () => {
      const d = world();
      await connect(d);
      throws(d, 'events', refused(403, reason));
      await disconnect(d);
      plainly(new RegExp(`^leaving a calendar: C1's cannot be read \\(GoogleRefused 403 ${reason}\\)$`));
    });
  }

  // Ours to know of.
  for (const reason of ['rateLimitExceeded', 'userRateLimitExceeded', 'quotaExceeded', 'dailyLimitExceeded', 'accessNotConfigured', 'SERVICE_DISABLED', undefined]) {
    test(`403 ${reason ?? 'with no reason'}: keeps its stack`, async () => {
      const d = world();
      await connect(d);
      throws(d, 'events', new GoogleRefused(403, 'google 403: no', reason));
      await disconnect(d);
      assert.ok(logged().some((l) => /cannot be read/.test(l) && /\n\s+at /.test(l)), logged().join('\n'));
    });
  }

  test('the reason is read off the whole answer, however long what comes before it', async () => {
    const body = JSON.stringify({ error: { code: 403, message: 'x'.repeat(600), errors: [{ reason: 'accessNotConfigured' }] } }, null, 2);
    const google = googleApi({ fetch: async () => new Response(body, { status: 403 }) });
    await assert.rejects(google.events('token', 'cal-1', new Date(), new Date()), { status: 403, reason: 'accessNotConfigured' });
  });

  test('an event with a roster that Google refuses: one line', async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting);
    throws(d, 'get', refused(403));
    await disconnect(d);
    plainly(/^leaving a calendar: churches\/C1\/rosters\/ev_meeting1 \(GoogleRefused 403 requiredAccessLevel\)$/);
  });
});

describe('a calendar Google no longer has, or will not give', () => {
  test('the hourly look: one line', async () => {
    const d = world();
    await connect(d);
    await save(d, practice);
    for (const method of ['events', 'changes', 'look'] as const) throws(d, method, refused(404));
    at(60);
    await runDueMoves(d);
    plainly(/^calendar move C1 \(GoogleRefused 404\)$/);
  });

  test('an event moved in: one line', async () => {
    const d = world();
    const e = await save(d, practice);
    failing(d, 'insert', { says: 'google 404: Not Found' });
    await connect(d);
    plainly(new RegExp(`^calendar move C1/${e.id} \\(GoogleRefused 404\\)$`));
  });

  test('the roster sync: one line', async () => {
    const d = world([{ ...meeting }]);
    await connect(d);
    await rosterFor(meeting);
    throws(d, 'get', refused(403));
    at(150);
    await syncEventRosters(d);
    plainly(/^event roster sync C1\/ev_meeting1 \(GoogleRefused 403 requiredAccessLevel\)$/);
  });

  test('the weekly roster: one line', async () => {
    const d = world();
    await connect(d);
    throws(d, 'events', refused(404));
    await weeklyDetails(d, await db.doc('churches/C1').get(), '2026-10-10', []);
    plainly(/^weekly roster calendar for C1 \(GoogleRefused 404\)$/);
  });
});
