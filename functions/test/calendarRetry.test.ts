import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { calendarDisconnect, calendarWrite, type CalendarEvent } from '../src/calendar.js';
import { runDueMoves } from '../src/calendarMove.js';
import { webhookSave } from '../src/webhook.js';
import {
  at, connect, consent, during, failing, freshChurch, inGoogle, kept, pick, practice, read, remove, rosterAt, rosterFor, save, settings, titles, triggered, world,
  type World,
} from './calendarWorld.js';
import { caller, db, fakeFetch, rejectsWith } from './support.js';

/** An event added whose answer was lost, and added again as the same request (#228): there is one. */

beforeEach(freshChurch);

const REQUEST = '3f0c2f6e-8f0e-4f43-9a55-0a4f7a0f9d11';
const add = (d: World, event: Partial<CalendarEvent> = practice, extra: Record<string, unknown> = {}, uid = 'editor') =>
  calendarWrite(d, caller(uid), { churchId: 'C1', op: 'upsert', event, appEvents: true, requestId: REQUEST, ...extra }) as Promise<{
    event: CalendarEvent;
    existed?: true;
  }>;
/** [d] with a webhook, and how many events it was told were added. */
async function listened(d: World) {
  const f = fakeFetch({ 'https://hooks.example/martha': { status: 200 } });
  await webhookSave({ ...d, fetch: f.fetch }, caller('pastor'), { churchId: 'C1', url: 'https://hooks.example/martha', events: { calendar: true } });
  return { d: { ...d, fetch: f.fetch }, told: () => f.requests.filter((r) => r.headers['x-martha-event'] === 'calendar.created').length };
}
const all = async () => (await db.collection('churches/C1/calendarEvents').get()).docs.map((d) => d.id);

for (const [where, begin] of [
  ['no calendar connected', async () => world()],
  ['a calendar connected', async () => {
    const d = world();
    await connect(d);
    return d;
  }],
] as const) {
  describe(`added again as the same request, ${where}`, () => {
    test('there is one, the second time says so, and it is told once', async () => {
      const { d, told } = await listened(await begin());
      const first = await add(d);
      const second = await add(d);
      assert.deepEqual([first.existed, second.existed], [undefined, true]);
      assert.deepEqual([second.event.id, second.event.title, second.event.start], [first.event.id, '練唱', '2026-10-17T19:00:00+08:00']);
      assert.deepEqual([titles(await read(d)), await all()], [['練唱'], [first.event.id]]);
      assert.equal(told(), 1);
    });

    test('both at once: one', async () => {
      const d = await begin();
      const both = await Promise.all([add(d), add(d)]);
      assert.equal(both[0].event.id, both[1].event.id);
      assert.deepEqual([titles(await read(d)), (await all()).length], [['練唱'], 1]);
    });

    test('changed by somebody since: it is answered as it is now, and is not put back', async () => {
      const d = await begin();
      const { event } = await add(d);
      await save(d, { ...practice, id: event.id, title: '練唱（改）' });
      assert.equal((await add(d)).event.title, '練唱（改）');
      assert.deepEqual(titles(await read(d)), ['練唱（改）']);
    });

    test('deleted since: it is not made again', async () => {
      const d = await begin();
      await remove(d, (await add(d)).event);
      await rejectsWith(add(d), 'notFound');
      assert.deepEqual([titles(await read(d)), inGoogle(d)], [[], []]);
    });

    test('an undone delete, too: the roster is on the one there is', async () => {
      const d = await begin();
      const was = await save(d, practice);
      await rosterFor(was);
      await remove(d, was);
      const first = await add(d, practice, { restoreRosterOf: was.id });
      const second = await add(d, practice, { restoreRosterOf: was.id });
      assert.equal(second.event.id, first.event.id);
      const roster = await rosterAt(first.event.id!).get();
      assert.deepEqual([roster.get('duties')[0].people, roster.get('cancelledAt')], [['staff'], undefined]);
      assert.deepEqual(titles(await read(d)), ['練唱']);
    });

    test('another request, somebody else’s with the same id, or none: another event', async () => {
      const d = await begin();
      await add(d);
      await add(d, practice, { requestId: `${REQUEST}2` });
      await add(d, practice, {}, 'pastor');
      for (let i = 0; i < 2; i++) await add(d, practice, { requestId: undefined });
      assert.equal((await read(d)).length, 5);
    });

    test('with an event to change it means nothing; one that is no id is refused', async () => {
      const d = await begin();
      const { event } = await add(d);
      const changed = await add(d, { ...practice, id: event.id, title: '練唱（改）' });
      assert.deepEqual([changed.event.title, changed.existed], ['練唱（改）', undefined]);
      for (const requestId of ['', 'short', 'a/b'.repeat(10), 'x'.repeat(200), 7, null]) await rejectsWith(add(d, practice, { requestId }), 'unknown');
      assert.equal((await read(d)).length, 1);
    });
  });
}

describe('added again as the same request, and the calendar is not as it was', () => {
  test('Google made it and failed to say so: it is found there, and kept here from then on', async () => {
    const { d, told } = await listened(world());
    await connect(d);
    failing(d, 'insert', { after: true });
    await assert.rejects(add(d), /503/);
    assert.equal(told(), 0);
    const { event, existed } = await add(d);
    assert.deepEqual([existed, inGoogle(d).map((e) => e.id), await all()], [true, [event.id], [event.id]]);
    assert.equal(told(), 1, 'nobody was told of it yet');
    await add(d);
    assert.equal(told(), 1);
  });

  test('only its copy failed, and it was told of: the second time tells nobody, and keeps it', async () => {
    const { d, told } = await listened(world());
    await connect(d);
    const { runTransaction } = db;
    during(d, 'insert', async () => {
      let left = 1;
      db.runTransaction = (async (...a: Parameters<typeof runTransaction>) => {
        if (left-- > 0) throw new Error('firestore 14: unavailable');
        return runTransaction.apply(db, a);
      }) as typeof runTransaction;
    });
    try {
      await add(d);
    } finally {
      db.runTransaction = runTransaction;
    }
    assert.deepEqual([told(), await all()], [1, []]);
    const { event, existed } = await add(d);
    assert.deepEqual([told(), existed, await all()], [1, true, [event.id]]);
    // Nothing is left of having noted it.
    assert.deepEqual((await db.collection('calendarStates').get()).docs.map((s) => s.id).filter((id) => !id.startsWith('pick.')), []);
  });

  test('an undone delete, and somebody arranged the new event before the second time: theirs stays', async () => {
    const d = world();
    await connect(d);
    const was = await save(d, practice);
    await rosterFor(was);
    await remove(d, was);
    failing(d, 'insert', { after: true });
    await assert.rejects(add(d, practice, { restoreRosterOf: was.id }), /503/);
    const there = inGoogle(d)[0];
    await rosterFor(there, { duties: [{ role: '音控', people: ['editor'], uids: { editor: 'editor' } }] });
    await add(d, practice, { restoreRosterOf: was.id });
    assert.deepEqual((await rosterAt(there.id!).get()).get('duties')[0].people, ['editor']);
    // Kept as any cancelled one is.
    assert.ok((await rosterAt(was.id!).get()).get('cancelledAt'));
  });

  test('the grant refused in between: the same event, which Google has once when it is connected again', async () => {
    for (const copied of [true, false]) {
      await freshChurch();
      const d = world();
      await connect(d);
      if (!copied) failing(d, 'insert', { after: true });
      await add(d).catch(() => {});
      d.revokeAll();
      at(10);
      const { event } = await add(d);
      assert.deepEqual(titles(await read(d)), ['練唱']);
      d.comeBack();
      at(20);
      await consent(d);
      await pick(d);
      await triggered(d);
      await runDueMoves(d);
      assert.deepEqual([inGoogle(d).map((e) => e.id), titles(await read(d))], [[event.id], ['練唱']]);
    }
  });

  test('connected in between: the same event, gone into Google yet or not', async () => {
    for (const moved of [true, false]) {
      await freshChurch();
      const d = world();
      const first = await add(d);
      await consent(d);
      await pick(d);
      if (moved) await triggered(d);
      const again = await add(d);
      assert.deepEqual([again.event.id, again.existed], [first.event.id, true]);
      await triggered(d);
      assert.deepEqual([titles(inGoogle(d)), titles(await read(d))], [['練唱'], ['練唱']]);
    }
  });

  test('disconnected in between: the same event', async () => {
    const d = world();
    await connect(d);
    const first = await add(d);
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    assert.equal((await add(d)).event.id, first.event.id);
    assert.deepEqual([titles(await read(d)), (await settings.get()).exists], [['練唱'], false]);
  });

  test('one with the same name and time was there, and it became that: that is it', async () => {
    const d = world([{ id: 'theirs1', title: '練唱', start: '2026-10-17T11:00:00Z', end: '2026-10-17T13:00:00Z', allDay: false }]);
    const first = await add(d);
    await consent(d);
    await pick(d);
    await triggered(d);
    assert.equal((await kept(first.event.id!).get()).get('mergedInto'), 'theirs1');
    assert.equal((await add(d)).event.id, 'theirs1');
    assert.equal(inGoogle(d).length, 1);
  });
});
