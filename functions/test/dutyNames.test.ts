import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

import { dutyAsSet, nearlyOneDuty } from '../src/photoBlanks.js';

// The app compares duty names the same way (app/test/domain/duty_names_test.dart).
const table = JSON.parse(readFileSync(new URL('../../testdata/duty_names.json', import.meta.url), 'utf8')) as {
  asSet: [string, string[], string][];
  nearly: [string, string, boolean][];
};

test('a duty as written is the one the service has (testdata/duty_names.json)', () => {
  for (const [role, duties, taken] of table.asSet) assert.equal(dutyAsSet(role, duties), taken, `${role} in ${duties}`);
});

test('duty names near enough to ask about (testdata/duty_names.json)', () => {
  for (const [a, b, near] of table.nearly) {
    assert.equal(nearlyOneDuty(a, b), near, `${a}, ${b}`);
    assert.equal(nearlyOneDuty(b, a), near, `${b}, ${a}`);
  }
});
