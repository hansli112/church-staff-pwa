import assert from 'node:assert/strict';
import { describe, test } from 'node:test';

import { changedOn, overseerHears, type OverseenChange } from '../src/rosterOversight.js';

// What one who oversees a day hears of its change (rosterOversight.ts), no
// documents read: the lines they see, but those they were told of already.
const UIDS: Record<string, string> = { 蔡美玲: 'mei', 周子洪: 'hao', 李柏嘉: 'lead', 黃鎮台: 'p1' };
const duty = (role: string, people: string[]) => ({
  role,
  people,
  uids: Object.fromEntries(people.filter((p) => UIDS[p]).map((p) => [p, UIDS[p]])),
});
const before = [duty('招待', ['黃鎮台']), duty('音控', ['周子洪'])];
const now = [duty('招待', ['蔡美玲']), duty('音控', ['李柏嘉'])];
const day = (more: Partial<OverseenChange> = {}): OverseenChange => ({ before, now, groups: new Map(), by: ['pastor'], ...more });
const none = new Map<string, { to: string[] }>();
const lines = (h: ReturnType<typeof overseerHears>) => (h && !h.noService ? h.lines.map((l) => l.duty) : h);

describe('what who oversees a day hears of it (overseerHears)', () => {
  test('every line they see, and who made the changes', () => {
    const h = overseerHears(day(), none, 'office', 'all');
    assert.deepEqual(h, {
      lines: [
        { duty: '招待', added: ['蔡美玲'], removed: ['黃鎮台'] },
        { duty: '音控', added: ['李柏嘉'], removed: ['周子洪'] },
      ],
      by: ['pastor'],
    });
    assert.deepEqual(lines(overseerHears(day(), none, 'sound', new Set(['音控']))), ['音控'], 'a duty’s 負責人 their duty');
  });

  test('not the duties they were told of as the one put on or taken off, or as a 家人 of one', () => {
    assert.deepEqual(lines(overseerHears(day(), none, 'lead', 'all')), ['招待'], 'put on 音控 themself');
    assert.deepEqual(lines(overseerHears(day(), new Map([['p1', { to: ['office'] }]]), 'office', 'all')), ['音控'], '黃鎮台’s 家人');
    assert.equal(overseerHears(day(), none, 'lead', new Set(['音控'])), null, 'nothing left');
  });

  test('their own change of themself is no news to them as the one put on: the line stays', () => {
    assert.deepEqual(lines(overseerHears(day({ by: ['lead', 'pastor'] }), none, 'lead', 'all')), ['招待', '音控']);
  });

  test('nothing for who alone made the changes', () => {
    assert.equal(overseerHears(day({ by: ['office'] }), none, 'office', 'all'), null);
    assert.equal(overseerHears(day({ by: { 招待: ['office'], 音控: ['pastor'] } }), none, 'office', new Set(['招待'])), null, 'alone of the lines they see');
    assert.deepEqual(overseerHears(day({ by: { 招待: ['office'], 音控: ['pastor'] } }), none, 'office', 'all')?.by, ['office', 'pastor']);
  });

  test('of the duties 通知 told of, but those they pressed it for', () => {
    assert.deepEqual(lines(overseerHears(day({ by: { 招待: ['x'], 音控: ['x'] }, scope: ['音控'] }), none, 'office', 'all')), ['音控']);
    const pressers = new Map([['office', ['招待']]]);
    assert.deepEqual(lines(overseerHears(day({ by: { 招待: ['x'], 音控: ['x'] }, pressers }), none, 'office', 'all')), ['音控']);
    assert.equal(overseerHears(day({ by: { 招待: ['x'], 音控: ['x'] }, pressers: new Map([['office', null]]) }), none, 'office', 'all'), null, 'pressed for all of it');
  });

  test('沒有聚會: told so, but not again when told of the day as one on it', () => {
    const off = { before, now: [], groups: new Map(), by: ['pastor'], noService: true };
    assert.deepEqual(overseerHears(off, none, 'office', 'all'), { noService: true, by: ['pastor'] });
    assert.equal(overseerHears(off, none, 'hao', 'all'), null);
    assert.deepEqual(overseerHears({ ...off, movedTo: '2026-10-10' }, none, 'office', 'all'), {
      noService: true,
      movedTo: '2026-10-10',
      by: ['pastor'],
    });
  });

  test('who was put on or taken off which duties (changedOn)', () => {
    assert.deepEqual(changedOn(day()), new Map([
      ['p1', new Set(['招待'])],
      ['hao', new Set(['音控'])],
      ['mei', new Set(['招待'])],
      ['lead', new Set(['音控'])],
    ]));
  });
});
