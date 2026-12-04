import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { describe, test } from 'node:test';

import { meetsOn } from '../src/attendance.js';
import { weeklyDay } from '../src/weeklyDay.js';

/** The rows app/test/domain/weekly_roster_test.dart runs too: both sides must agree, or say where they mean not to. */
const table = JSON.parse(readFileSync(new URL('../../testdata/weekly_roster.json', import.meta.url), 'utf8'));

describe('weeklyDay (testdata/weekly_roster.json)', () => {
  for (const r of table.days) {
    test(r.why, () => {
      assert.equal(meetsOn(r.service, r.day), r.meets, 'meets');
      const sent = weeklyDay({ service: r.service, day: r.day, roster: r.roster ?? undefined, shared: r.shared ?? undefined, members: new Set() });
      assert.deepEqual(
        {
          noService: sent.noService,
          reason: sent.noServiceReason ?? null,
          duties: sent.duties.map((d) => d.duty),
          changed: sent.duties.filter((d) => d.changed).map((d) => d.duty),
          events: sent.events,
          theme: sent.theme,
          specialEvents: sent.specialEvents,
        },
        { noService: r.noService, reason: r.reason, ...r.webhook },
      );
    });
  }
});

describe('weeklyDay', () => {
  test('a name bound to a member is sent with its uid; one bound to no member, a 小組 or a name typed, without', () => {
    const sent = weeklyDay({
      service: { id: 'sunday', name: '主日崇拜', duties: ['招待'] },
      day: '2026-11-29',
      roster: {
        duties: [{
          role: '招待',
          people: ['吳志誠', '洪志傑', '喜樂小組', '路人'],
          uids: { 吳志誠: 'wu', 洪志傑: 'hung', 喜樂小組: 'wu' },
          groups: { 喜樂小組: 'g1' },
        }],
      },
      shared: undefined,
      members: new Set(['wu']),
    });
    assert.deepEqual(sent, {
      date: '2026-11-29',
      serviceId: 'sunday',
      serviceName: '主日崇拜',
      noService: false,
      events: [],
      theme: null,
      specialEvents: [],
      duties: [{
        duty: '招待',
        people: [
          { name: '吳志誠', uid: 'wu' },
          { name: '洪志傑', uid: null },
          { name: '喜樂小組', uid: null },
          { name: '路人', uid: null },
        ],
      }],
    });
  });

  test('待定 (先空著) is sent as nobody, marked undecided; a duty with people, or empty and not marked, is not', () => {
    const sent = weeklyDay({
      service: { id: 'sunday', name: '主日崇拜', duties: ['司琴', '司會', '招待'] },
      day: '2026-11-29',
      roster: {
        duties: [
          { role: '司琴', people: [], uids: {}, undecided: true },
          { role: '司會', people: ['路人'], uids: {}, undecided: true },
          { role: '招待', people: [], uids: {} },
        ],
      },
      shared: undefined,
      members: new Set(),
    });
    assert.deepEqual(sent.duties, [
      { duty: '司琴', people: [], undecided: true },
      { duty: '司會', people: [{ name: '路人', uid: null }] },
      { duty: '招待', people: [] },
    ]);
  });
});
