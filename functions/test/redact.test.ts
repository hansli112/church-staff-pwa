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

  // The masks of app/web/index.html (#301), for what is logged here.
  test('an invite code or a calendar token in an address is masked, the rest stays', () => {
    assert.equal(
      scrub('at https://marthasit.com/c/grace/join/SECRET1?utm_source=line (main.dart.js:1:2)'),
      'at https://marthasit.com/c/grace/join/_code_?utm_source=line (main.dart.js:1:2)',
    );
    assert.equal(scrub('/welcome/join/SECRET1:370:12'), '/welcome/join/_code_:370:12');
    assert.equal(scrub(`/ical/${'Ab_c-123'.repeat(5)}xyz.ics`), '/ical/_code_.ics');
  });

  test('however often percent-encoded, as in `from` of /login', () => {
    const page = '/c/grace/join/SECRET1';
    const once = encodeURIComponent(page);
    assert.equal(scrub(`/login?from=${once}`), '/login?from=%2Fc%2Fgrace%2Fjoin%2F_code_');
    assert.equal(scrub(`/get-app?from=${encodeURIComponent(once)}`), '/get-app?from=%252Fc%252Fgrace%252Fjoin%252F_code_');
    assert.equal(scrub('%2fical%2fAb_c-123.ics'), '%2fical%2f_code_.ics');
  });

  test('a code of digits is masked whole, not taken for a phone number', () => {
    assert.equal(scrub('/welcome/join/AB12345678CD'), '/welcome/join/_code_');
    assert.equal(scrub('/welcome/join/123456789X'), '/welcome/join/_code_');
  });

  test("an invite's document path has the code too", () => {
    assert.equal(
      scrub('No document to update: projects/p/databases/(default)/documents/invites/SECRET1'),
      'No document to update: projects/p/databases/(default)/documents/invites/_code_',
    );
    // As the SDK names it, relative to the database.
    assert.equal(scrub('Did not receive document for "invites/SECRET1".'), 'Did not receive document for "invites/_code_".');
    assert.equal(scrub('invites/12345678'), 'invites/_code_');
  });

  test('words, route patterns, file names and the invite pages are left as they are', () => {
    for (const text of [
      'failed to join the church, try to join/leave again',
      '/c/:churchId/join/:code',
      'package:martha/features/church/join_screen.dart 12:3',
      'https://marthasit.com/me/invites?start=invite',
      'package:martha/old_invites/list.dart 12:3',
    ]) {
      assert.equal(scrub(text), text);
    }
  });

  test('a long run of encodings that never ends in a code takes no time', () => {
    const text = `/join%${'25'.repeat(8000)} /join/`; // about the longest stack kept
    const before = performance.now();
    assert.doesNotMatch(scrub(text), /_code_/);
    assert.ok(performance.now() - before < 2000);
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
