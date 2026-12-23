import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';
import { inspect } from 'node:util';

import { FieldValue } from 'firebase-admin/firestore';

import { calendarDisconnect, GoogleRefused } from '../src/calendar.js';
import { NoAnswer } from '../src/calendarKeep.js';
import { runDueMoves } from '../src/calendarMove.js';
import { at, connect, freshChurch, job, kept, pick, practice, save, secondCalendar, settings, triggered, world, type World } from './calendarWorld.js';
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
const unread = (n: number, of: number) => `leaving a calendar: copies of C1: ${n} of ${of} events not read`;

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
  assert.deepEqual(errors(), [unread(1, 3)]);
  assert.notEqual((await settings.get()).get('connected'), true);
  assert.equal((await db.doc('calendarTokens/C1').get()).get('calendarId') ?? null, null);
});

test('the time is up: no more are asked, and one line says how many were not', async () => {
  const { d } = await changedSinceSeen(25);
  const seen = looking(d, () => at(62));
  await disconnect(d);
  assert.equal(seen.asked.length, 10);
  assert.deepEqual(errors(), [unread(15, 25)]);
  assert.notEqual((await settings.get()).get('connected'), true);
  assert.equal((await db.doc('calendarTokens/C1').get()).get('calendarId') ?? null, null);
});

test('over the quota: nothing is asked again or further', async () => {
  const { d } = await changedSinceSeen(25);
  const seen = looking(d, () => {
    throw new GoogleRefused(403, 'google 403: rate', 'rateLimitExceeded');
  });
  await disconnect(d);
  assert.equal(seen.asked.length, 10);
  assert.equal(new Set(seen.asked).size, 10);
  assert.equal(errors()[0], unread(25, 25));
  assert.match(errors()[1], /copies of C1 .*google 403: rate/s);
  assert.notEqual((await settings.get()).get('connected'), true);
  assert.equal((await db.doc('calendarTokens/C1').get()).get('calendarId') ?? null, null);
});

/** [method] does not answer the calls [which] says, numbered from 1. */
function unanswering(d: World, method: 'changes' | 'events', which: (nth: number) => boolean) {
  const real = d.google[method] as (...args: unknown[]) => Promise<unknown>;
  let nth = 0;
  Object.assign(d.google, {
    [method]: async (...args: unknown[]) => {
      if (which(++nth)) throw new NoAnswer(`google: no answer to ${method}`);
      return real(...args);
    },
  });
}
const unknown = 'leaving a calendar: copies of C1: not told what changed, so not known how many events were not read';

describe('what is asked before the looks is asked once more too', () => {
  test('what changed', async () => {
    const { d, ids: [id] } = await changedSinceSeen();
    // The first is leaving's own, before any of this.
    unanswering(d, 'changes', (nth) => nth === 2);
    await disconnect(d);
    assert.equal(await titleKept(id), 'changed in Google');
    assert.deepEqual(errors(), []);
  });

  test('whether the calendar can still be read, with no look before', async () => {
    const { d, ids: [id] } = await changedSinceSeen();
    await job.update({ pulledAt: FieldValue.delete() });
    // The first is leaving's own, before any of this.
    unanswering(d, 'events', (nth) => nth === 2);
    await disconnect(d);
    assert.equal(await titleKept(id), 'changed in Google');
    assert.deepEqual(errors(), []);
  });

  test('not answered again: one line says it is not known how many were not read', async () => {
    const { d } = await changedSinceSeen(3);
    unanswering(d, 'changes', (nth) => nth > 1);
    await disconnect(d);
    assert.ok(errors().includes(unknown), errors().join('\n'));
    assert.ok(!errors().some((l) => l.startsWith('leaving a calendar: copies') && /\n\s+at /.test(l)));
    assert.notEqual((await settings.get()).get('connected'), true);
  });
});

test('what was not expected is what is thrown, though a refusal that was came first', async () => {
  const { d, ids } = await changedSinceSeen(2);
  looking(d, async (id) => {
    if (id === ids[0]) throw new GoogleRefused(403, 'google 403: not theirs', 'requiredAccessLevel');
    await new Promise((resolve) => setTimeout(resolve, 100));
    throw new TypeError('x is not a function');
  });
  await disconnect(d);
  assert.ok(errors().some((l) => /copies of C1 .*TypeError/s.test(l)), errors().join('\n'));
});
