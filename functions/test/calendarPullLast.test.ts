import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';
import { inspect } from 'node:util';

import { calendarDisconnect, GoogleRefused } from '../src/calendar.js';
import { NoAnswer } from '../src/calendarKeep.js';
import { runDueMoves } from '../src/calendarMove.js';
import { at, connect, freshChurch, kept, pick, practice, save, secondCalendar, settings, triggered, world, type World } from './calendarWorld.js';
import { caller, db } from './support.js';

/** What was changed in Google since the hourly look is read as the calendar is left, and no later look will. */

beforeEach(freshChurch);

const disconnect = (d: World) => calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
const titleKept = async (id: string) => (await kept(id).get()).get('title') as string;

/** A church with [count] events the hourly look has seen, each changed in Google since; [ids] in order. */
async function changedSinceSeen(count = 1) {
  const d = world();
  await connect(d);
  const ids: string[] = [];
  for (let i = 0; i < count; i++) ids.push((await save(d, practice)).id!);
  at(60);
  await runDueMoves(d);
  for (const e of d.events) e.title = 'changed in Google';
  const { changes } = d.google;
  d.google.changes = async (token, calendarId, since) => (since ? { ids, marked: [] } : changes(token, calendarId, since));
  return { d, ids };
}

/** [answer] stands in front of Google's look: it throws, or lets it through. Says which were asked for, and how many at most at once. */
function looking(d: World, answer: (id: string, nth: number) => unknown = () => {}) {
  const { look } = d.google;
  const seen = { asked: [] as string[], most: 0 };
  let now = 0;
  d.google.look = async (token, calendarId, id) => {
    seen.asked.push(id);
    seen.most = Math.max(seen.most, ++now);
    try {
      await new Promise((resolve) => setTimeout(resolve, 20));
      await answer(id, seen.asked.filter((a) => a === id).length);
      return await look(token, calendarId, id);
    } finally {
      now--;
    }
  };
  return seen;
}

const late = () => new NoAnswer('google: no answer to look');
/** The lines at error level, one string each; freshChurch has console mocked. */
const errors = () =>
  (console.error as unknown as { mock: { calls: { arguments: unknown[] }[] } }).mock.calls.map((c) =>
    c.arguments.map((a) => (typeof a === 'string' ? a : inspect(a))).join(' '));
const unread = (n: number) => `leaving a calendar: copies of C1: ${n} events not read`;

describe('a look Google does not answer in time is asked once more', () => {
  test('disconnected', async () => {
    const { d, ids: [id] } = await changedSinceSeen();
    looking(d, (_, nth) => {
      if (nth === 1) throw late();
    });
    await disconnect(d);
    assert.equal(await titleKept(id), 'changed in Google');
    assert.deepEqual(errors(), []);
  });

  test('another calendar picked: the new title goes there', async () => {
    const { d, ids: [id] } = await changedSinceSeen();
    const second = secondCalendar(d);
    looking(d, (_, nth) => {
      if (nth === 1) throw late();
    });
    await pick(d, 'cal-2');
    await triggered(d);
    assert.equal(await titleKept(id), 'changed in Google');
    assert.deepEqual(second.events.map((e) => e.title), ['changed in Google']);
  });
});

test('several are looked at at once, ten at the most', async () => {
  const { d, ids } = await changedSinceSeen(25);
  const seen = looking(d);
  await disconnect(d);
  assert.equal(seen.most, 10);
  assert.deepEqual(await Promise.all(ids.map(titleKept)), ids.map(() => 'changed in Google'));
});

test('one never answered for: the others are read, and one line says how many were not', async () => {
  const { d, ids } = await changedSinceSeen(3);
  const seen = looking(d, (id) => {
    if (id === ids[0]) throw late();
  });
  await disconnect(d);
  assert.equal(seen.asked.filter((id) => id === ids[0]).length, 2);
  assert.deepEqual(await Promise.all(ids.map(titleKept)), ['練唱', 'changed in Google', 'changed in Google']);
  assert.deepEqual(errors(), [unread(1)]);
  assert.notEqual((await settings.get()).get('connected'), true);
  assert.equal((await db.doc('calendarTokens/C1').get()).get('calendarId') ?? null, null);
});

test('the time is up: no more are asked, and one line says how many were not', async () => {
  const { d } = await changedSinceSeen(25);
  const seen = looking(d, () => at(62));
  await disconnect(d);
  assert.equal(seen.asked.length, 10);
  assert.deepEqual(errors(), [unread(15)]);
  assert.notEqual((await settings.get()).get('connected'), true);
  assert.equal((await db.doc('calendarTokens/C1').get()).get('calendarId') ?? null, null);
});

test('over the quota: nothing is asked again or further', async () => {
  const { d } = await changedSinceSeen(25);
  const seen = looking(d, () => {
    throw new GoogleRefused(403, 'google 403: {"error":{"errors":[{"reason": "rateLimitExceeded"}]}}');
  });
  await disconnect(d);
  assert.equal(seen.asked.length, 10);
  assert.equal(new Set(seen.asked).size, 10);
  assert.equal(errors()[0], unread(25));
  assert.match(errors()[1], /copies of C1 .*rateLimitExceeded/s);
  assert.notEqual((await settings.get()).get('connected'), true);
  assert.equal((await db.doc('calendarTokens/C1').get()).get('calendarId') ?? null, null);
});
