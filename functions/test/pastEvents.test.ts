import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

import { pastEventsOf, type CalendarEvent } from '../src/calendar.js';
import { instantOf } from '../src/timeZones.js';

/** The rows app/test/domain/past_events_test.dart runs too: both sides must agree. */
const rules = JSON.parse(readFileSync(new URL('../../testdata/past_events.json', import.meta.url), 'utf8'));

for (const r of rules.rows as { why: string; now: string; events: CalendarEvent[]; out: string[] }[]) {
  test(r.why, () => {
    // Timed ones as Google gives them, instants.
    const events = r.events.map((e) => (e.allDay ? e : { ...e, start: `${e.start}+08:00`, end: `${e.end}+08:00` }));
    const past = pastEventsOf(events, 'Asia/Taipei', new Date(instantOf('Asia/Taipei', r.now)));
    assert.deepEqual(past.map((e) => e.title), r.out);
  });
}
