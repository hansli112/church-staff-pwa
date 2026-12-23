import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { describe, test } from 'node:test';

import { eventWriteOf, recurScope } from '../src/calendar.js';
import { powersOf } from '../src/powers.js';

/** The rows app/test/domain/event_writes_test.dart runs too: both sides must agree. */
const rules = JSON.parse(readFileSync(new URL('../../testdata/event_writes.json', import.meta.url), 'utf8'));

type Row = Record<string, any>;

describe('eventWrite', () => {
  for (const r of rules.eventWrite as Row[]) {
    // Undefined keys are not in the JSON the rows are.
    test(r.why, () => assert.deepEqual(JSON.parse(JSON.stringify(eventWriteOf(r.event))), r.out));
  }
});

describe('recurScope', () => {
  for (const r of rules.recurScope as Row[]) {
    test(r.why, () => assert.equal(recurScope(powersOf(r.member, []), r.requested, r.seriesGroups, r.after), r.scope));
  }
});

describe('eventWrite: start and end', () => {
  const written = (start: string, end: string, allDay: boolean) => eventWriteOf({ title: 'x', start, end, allDay });

  for (const [why, time, allDay] of [
    ['an all-day date', '2026-10-17', true],
    ['the 29th of a leap February', '2028-02-29', true],
    ['an all-day event with a time', '2026-10-17T19:00:00', true],
    ['on the church’s clock, as the app sends it', '2026-10-17T19:00:00', false],
    ['on the church’s clock without seconds', '2026-10-17T08:00', false],
    ['an instant, as the first app sent it', '2026-10-17T11:00:00.000Z', false],
    ['one with microseconds', '2026-10-17T11:00:00.000000Z', false],
    ['one without a fraction', '2026-10-17T23:59:59Z', false],
    ['one with its offset', '2026-10-17T19:00:00+08:00', false],
    ['one with an offset behind', '2026-10-17T19:00:00-07:00', false],
  ] as const) {
    test(`taken: ${why}`, () => assert.ok(written(time, time, allDay)));
  }

  for (const [why, time, allDay] of [
    ['an hour of one digit', '2026-10-17T8:00', false],
    ['a minute of one digit', '2026-10-17T08:0', false],
    ['the hour 24', '2026-10-17T24:00', false],
    ['the minute 60', '2026-10-17T08:60', false],
    ['a day there is not', '2026-02-30T08:00', false],
    ['a day there is not, with an offset', '2026-02-30T08:00:00+08:00', false],
    ['an all-day day there is not', '2027-02-29', true],
    ['a month of one digit', '2026-1-17', true],
    ['a date for a timed event', '2026-10-17', false],
    ['an hour of one digit on an all-day event', '2026-10-17T8:00', true],
    ['a fraction on the church’s clock', '2026-10-17T08:00:00.000', false],
    ['words', 'tomorrow', false],
  ] as const) {
    test(`not taken: ${why}`, () => {
      const fine = allDay ? '2026-10-17' : '2026-10-17T19:00';
      assert.equal(written(time, fine, allDay), null);
      assert.equal(written(fine, time, allDay), null);
    });
  }
});
