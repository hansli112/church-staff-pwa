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
