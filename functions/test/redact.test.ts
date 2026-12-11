import assert from 'node:assert/strict';
import { describe, test } from 'node:test';
import { inspect } from 'node:util';

import { HttpsError } from 'firebase-functions/v2/https';

import { loggable, scrub } from '../src/redact.js';

describe('what errors log', () => {
  test('scrubs emails and phone numbers', () => {
    assert.equal(scrub('user john@example.com failed'), 'user <email> failed');
    assert.equal(scrub('call 0912 345 678'), 'call <number>');
    assert.equal(scrub('no roster on 2026-10-25'), 'no roster on 2026-10-25');
  });

  test('a Google API error logs its code and message, not the request it carried', () => {
    const e = Object.assign(new Error('The caller does not have permission'), {
      code: 403,
      status: 'PERMISSION_DENIED',
      config: { headers: { Authorization: 'Bearer ya29.secret' }, data: { summary: '李美玉 生日' } },
      response: { data: { attendees: [{ email: 'mei@example.com' }] } },
    });
    const logged = inspect(loggable(e));
    assert.match(logged, /The caller does not have permission/);
    assert.match(logged, /403/);
    assert.match(logged, /PERMISSION_DENIED/);
    assert.match(logged, /redact\.test\.ts/, 'where it was thrown');
    for (const hidden of ['ya29', '李美玉', 'mei@example.com']) assert.doesNotMatch(logged, new RegExp(hidden));
  });

  test('an email in the message is scrubbed from the stack too', () => {
    const logged = inspect(loggable(new TypeError('no member mei@example.com')));
    assert.match(logged, /TypeError/);
    assert.match(logged, /no member <email>/);
    assert.doesNotMatch(logged, /mei@example\.com/);
  });

  test('what is not an error logs as its scrubbed text', () => {
    assert.equal(loggable('mei@example.com refused').message, '<email> refused');
  });

  test('an HttpsError logs its detail code, not the rest of its details', () => {
    const e = new HttpsError('failed-precondition', 'unknown', { reason: 'unknown', detail: 'reconnect', token: 'ya29.secret' });
    const logged = inspect(loggable(e));
    assert.match(logged, /reconnect/);
    assert.doesNotMatch(logged, /ya29/);
  });

  test('a detail that is not a plain code is not logged', () => {
    const e = new HttpsError('internal', 'unknown', { detail: { email: 'mei@example.com' } });
    assert.doesNotMatch(inspect(loggable(e)), /mei@example\.com/);
  });
});
