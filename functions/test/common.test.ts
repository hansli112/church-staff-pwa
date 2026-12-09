import assert from 'node:assert/strict';
import { test } from 'node:test';

import { isDateKey } from '../src/common.js';

test('isDateKey takes a day there is, written YYYY-MM-DD', () => {
  for (const day of ['2026-01-01', '2026-12-31', '2028-02-29']) assert.equal(isDateKey(day), true, day);
  for (const day of [
    '2026-02-30', '2026-02-29', '2026-04-31', '2026-13-01', '2026-00-10', '2026-1-01',
    '2026-01-01T00:00', ' 2026-01-01', '', 20260101, null, undefined,
  ]) {
    assert.equal(isDateKey(day), false, String(day));
  }
});
