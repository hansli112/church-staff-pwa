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

  test('改到別天 (#93): the day moved from has no meeting and says where it went; the day moved to says where from', () => {
    const service = { id: 'sunday', name: '主日崇拜', duties: ['司琴'] };
    const from = weeklyDay({
      service, day: '2026-12-06', roster: { noService: true, movedTo: '2026-12-05', duties: [] }, shared: undefined, members: new Set(),
    });
    assert.equal(from.noService, true);
    assert.equal(from.movedTo, '2026-12-05');
    assert.equal(from.movedFrom, undefined);
    const to = weeklyDay({
      service,
      day: '2026-12-05',
      roster: { movedFrom: '2026-12-06', duties: [{ role: '司琴', people: ['路人'], uids: {} }] },
      shared: undefined,
      members: new Set(),
    });
    assert.equal(to.noService, false);
    assert.equal(to.movedFrom, '2026-12-06');
    assert.equal(to.movedTo, undefined);
    assert.deepEqual(to.duties, [{ duty: '司琴', people: [{ name: '路人', uid: null }] }]);
  });
});

describe('weeklyDay: 這天自己的服事項目順序 (dutyOrder, #114c)', () => {
  const service = { id: 'sunday', name: '主日崇拜', duties: ['司會', '司琴', '招待'] };
  const duty = (role: string, people: string[] = []) => ({ role, people });
  const order = (roster: Record<string, unknown>) =>
    weeklyDay({ service, day: '2026-12-13', roster, shared: undefined, members: new Set() }).duties.map((d) => d.duty);

  test("follows the day's own order; with none, the service's", () => {
    const duties = [duty('司會'), duty('司琴'), duty('招待')];
    assert.deepEqual(order({ duties, dutyOrder: ['招待', '司會', '司琴'] }), ['招待', '司會', '司琴']);
    assert.deepEqual(order({ duties }), ['司會', '司琴', '招待']);
    assert.deepEqual(order({ duties, dutyOrder: [] }), ['司會', '司琴', '招待']);
  });

  test('a duty the order does not list follows the listed ones, in the service order; a name no longer there is ignored', () => {
    const duties = [duty('司會'), duty('司琴'), duty('招待')];
    assert.deepEqual(order({ duties, dutyOrder: ['招待', '已刪掉'] }), ['招待', '司會', '司琴']);
  });

  test('a duty only this day has, with people, goes where the order puts it', () => {
    const duties = [duty('司會'), duty('司琴'), duty('招待'), duty('翻譯', ['小明'])];
    assert.deepEqual(order({ duties, dutyOrder: ['翻譯', '招待'] }), ['翻譯', '招待', '司會', '司琴']);
    assert.deepEqual(order({ duties }), ['司會', '司琴', '招待', '翻譯']);
  });
});
