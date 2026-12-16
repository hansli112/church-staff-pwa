import assert from 'node:assert/strict';
import { createHmac, randomBytes } from 'node:crypto';
import { beforeEach, describe, test } from 'node:test';

import { Timestamp } from 'firebase-admin/firestore';

import { purgeDeletedChurches } from '../src/church.js';
import { seal, unseal } from '../src/sealing.js';
import { calendarGroupsOf, notify, notifyCalendar, sendDigests, sendQueued, webhookRotateSecret, webhookSave, webhookSecret, webhookTest, type WebhookDeps } from '../src/webhook.js';
import { caller, clearFirestore, db, deps, fakeFetch, purgeDeps, rejectsWith, seedChurch, setNow, type FakeResponse } from './support.js';

const HOOK = 'https://n8n.example/webhook/abc';
const key = randomBytes(32).toString('base64');

function hookDeps(answer: FakeResponse = { status: 200 }) {
  const f = fakeFetch({ [HOOK]: answer });
  const d: WebhookDeps = { ...deps, fetch: f.fetch, secretKey: key };
  return { d, requests: f.requests };
}

async function church(cid = 'C1', extra: Record<string, unknown> = {}) {
  await seedChurch(cid, { pastor: 'admin', mei: 'staff' }, { name: '恩典堂', ...extra });
}

const settings = async (cid = 'C1') => (await db.doc(`churches/${cid}/settings/webhook`).get()).data();
const sealed = async (cid = 'C1') => (await db.doc(`webhookSecrets/${cid}`).get()).data();

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-10-04T10:00:00+08:00'));
});

describe('webhook settings', () => {
  test('the first save makes a secret, stored sealed; admins read it back', async () => {
    await church();
    const { d } = hookDeps();
    await rejectsWith(webhookSecret(d, caller('pastor'), { churchId: 'C1' }), 'unknown');
    const r = await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK, events: { calendar: true, roster: false } });
    assert.match(r.secret!, /^whsec_[A-Za-z0-9_-]{32}$/);
    const s = await settings();
    assert.equal(s!.url, HOOK);
    assert.deepEqual(s!.events, { calendar: true, roster: false, weekly: false });
    assert.equal(JSON.stringify(s).includes(r.secret!), false, 'not in what admins read');
    const stored = (await sealed())!.secret as string;
    assert.notEqual(stored, r.secret);
    assert.equal(unseal(stored, key), r.secret);
    assert.deepEqual(await webhookSecret(d, caller('pastor'), { churchId: 'C1' }), { secret: r.secret });

    const again = await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK, events: { calendar: true, roster: true } });
    assert.equal(again.secret, null, 'the same secret');
    assert.deepEqual(await webhookSecret(d, caller('pastor'), { churchId: 'C1' }), { secret: r.secret });
  });

  test('a secret given is not taken: the backend makes them all', async () => {
    await church();
    const { d } = hookDeps();
    const r = await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK, secret: 'my-own-secret-123456' });
    assert.match(r.secret!, /^whsec_/);
    const rotated = await webhookRotateSecret(d, caller('pastor'), { churchId: 'C1', secret: 'my-own-secret-123456' });
    assert.match(rotated.secret, /^whsec_/);
    assert.deepEqual(await webhookSecret(d, caller('pastor'), { churchId: 'C1' }), rotated);
  });

  test('a secret a church typed before is kept, read back and signs', async () => {
    await church();
    const { d, requests } = hookDeps();
    const typed = 'our-shared-secret-2026';
    await db.doc('churches/C1/settings/webhook').set({ url: HOOK, events: { calendar: true, roster: true }, lastDelivery: null });
    await db.doc('webhookSecrets/C1').set({ secret: seal(typed, key), updatedAt: Timestamp.now() });
    assert.equal((await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK, events: { calendar: false, roster: true } })).secret, null);
    assert.deepEqual(await webhookSecret(d, caller('pastor'), { churchId: 'C1' }), { secret: typed });
    await webhookTest(d, caller('pastor'), { churchId: 'C1' });
    const req = requests[0];
    const expected = createHmac('sha256', typed).update(`${req.headers['x-martha-timestamp']}.${req.body}`).digest('hex');
    assert.equal(req.headers['x-martha-signature'], `sha256=${expected}`);
  });

  test('a new secret replaces the old at once', async () => {
    await church();
    const { d, requests } = hookDeps();
    await rejectsWith(webhookRotateSecret(d, caller('pastor'), { churchId: 'C1' }), 'unknown');
    const { secret: old } = await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK });
    const { secret: next } = await webhookRotateSecret(d, caller('pastor'), { churchId: 'C1' });
    assert.match(next, /^whsec_/);
    assert.notEqual(next, old);
    assert.deepEqual(await webhookSecret(d, caller('pastor'), { churchId: 'C1' }), { secret: next });
    await webhookTest(d, caller('pastor'), { churchId: 'C1' });
    const req = requests[0];
    const signed = (secret: string) =>
      `sha256=${createHmac('sha256', secret).update(`${req.headers['x-martha-timestamp']}.${req.body}`).digest('hex')}`;
    assert.equal(req.headers['x-martha-signature'], signed(next));
    assert.notEqual(req.headers['x-martha-signature'], signed(old!), 'the old one no longer signs');
  });

  test('only admins of that church read the secret', async () => {
    await church();
    await church('C2');
    const { d } = hookDeps();
    await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK });
    await webhookSave(d, caller('pastor'), { churchId: 'C2', url: HOOK });
    await rejectsWith(webhookSecret(d, caller('mei'), { churchId: 'C1' }), 'permissionDenied');
    await rejectsWith(webhookSecret(d, null, { churchId: 'C1' }), 'permissionDenied');
    await rejectsWith(webhookRotateSecret(d, caller('mei'), { churchId: 'C1' }), 'permissionDenied');
    await db.doc('churches/C2/members/pastor').delete();
    await rejectsWith(webhookSecret(d, caller('pastor'), { churchId: 'C2' }), 'permissionDenied');
  });

  test('https only, admins of that church only', async () => {
    await church();
    await church('C2');
    const { d } = hookDeps();
    await rejectsWith(webhookSave(d, caller('pastor'), { churchId: 'C1', url: 'http://n8n.example/x' }), 'unknown');
    await rejectsWith(webhookSave(d, caller('mei'), { churchId: 'C1', url: HOOK }), 'permissionDenied');
    await db.doc('churches/C2/members/pastor').delete();
    await rejectsWith(webhookSave(d, caller('pastor'), { churchId: 'C2', url: HOOK }), 'permissionDenied');
    await rejectsWith(webhookTest(d, caller('mei'), { churchId: 'C1' }), 'permissionDenied');
  });

  test('turning it off forgets the URL and the secret', async () => {
    await church();
    const { d } = hookDeps();
    await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK });
    await webhookSave(d, caller('pastor'), { churchId: 'C1', url: null });
    assert.equal(await settings(), undefined);
    assert.equal(await sealed(), undefined);
  });
});

describe('delivering', () => {
  test('a test ping is signed over the timestamp and body, and recorded', async () => {
    await church();
    const { d, requests } = hookDeps();
    const { secret } = await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK });
    const r = await webhookTest(d, caller('pastor'), { churchId: 'C1' });
    assert.deepEqual(r, { ok: true, status: 200, error: null });

    const req = requests[0];
    assert.equal(req.method, 'POST');
    assert.equal(req.headers['content-type'], 'application/json');
    assert.equal(req.headers['x-martha-event'], 'ping');
    assert.match(req.headers['x-martha-delivery'], /^[0-9a-f-]{36}$/);
    const ts = req.headers['x-martha-timestamp'];
    assert.equal(ts, String(Date.parse('2026-10-04T10:00:00+08:00') / 1000));
    const expected = createHmac('sha256', secret!).update(`${ts}.${req.body}`).digest('hex');
    assert.equal(req.headers['x-martha-signature'], `sha256=${expected}`);
    const other = createHmac('sha256', secret!).update(`${Number(ts) + 1}.${req.body}`).digest('hex');
    assert.notEqual(req.headers['x-martha-signature'], `sha256=${other}`, 'the timestamp is signed');
    assert.deepEqual(JSON.parse(req.body), { source: 'martha', churchId: 'C1', churchName: '恩典堂', timeZone: 'Asia/Taipei' });
    await db.doc('churches/C1').update({ timeZone: 'America/Chicago' });
    await webhookTest(d, caller('pastor'), { churchId: 'C1' });
    assert.equal(JSON.parse(requests[1].body).timeZone, 'America/Chicago', "the church's own");

    const last = (await settings())!.lastDelivery;
    assert.equal(last.ok, true);
    assert.equal(last.status, 200);
    assert.equal(last.event, 'ping');
    assert.ok(last.at instanceof Timestamp);
  });

  test('failures are recorded as an HTTP status or a timeout, never thrown', async () => {
    await church();
    for (const [answer, expected] of [
      [{ status: 500 }, { ok: false, status: 500, error: 'http' }],
      [{ redirect: 'https://elsewhere.example/' }, { ok: false, status: 302, error: 'http' }],
      [{ delayMs: 6000 }, { ok: false, status: null, error: 'timeout' }],
    ] as const) {
      const { d } = hookDeps(answer);
      await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK });
      assert.deepEqual(await notify(d, 'C1', 'ping', {}), expected);
      assert.deepEqual({ ...(await settings())!.lastDelivery, at: undefined, event: undefined }, { ...expected, at: undefined, event: undefined });
    }
    const dead = { ...deps, fetch: fakeFetch().fetch, secretKey: key };
    assert.deepEqual(await notify(dead, 'C1', 'ping', {}), { ok: false, status: null, error: 'network' });
  });

  test('only switched-on events are sent', async () => {
    await church();
    const { d, requests } = hookDeps();
    await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK, events: { calendar: true, roster: false } });
    assert.equal(await notify(d, 'C1', 'roster.changed', {}), null);
    assert.ok(await notify(d, 'C1', 'calendar.created', {}));
    assert.deepEqual(requests.map((r) => r.headers['x-martha-event']), ['calendar.created']);
  });

  test('a suspended or deleted church sends nothing', async () => {
    await church();
    const { d, requests } = hookDeps();
    await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK, events: { calendar: true, roster: true } });
    for (const status of ['suspended', 'deleted']) {
      await db.doc('churches/C1').update({ status });
      assert.equal(await notify(d, 'C1', 'calendar.created', {}), null);
    }
    assert.equal(requests.length, 0);
  });

  test('a notice is the shared envelope, then what the caller said', async () => {
    await church();
    const { d, requests } = hookDeps();
    await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK, events: { calendar: true, roster: true } });
    await notify(d, 'C1', 'calendar.deleted', { id: 'e1', title: '同工會' });
    assert.equal(requests[0].body, JSON.stringify({
      action: 'deleted',
      source: 'martha',
      churchId: 'C1',
      churchName: '恩典堂',
      timeZone: 'Asia/Taipei',
      id: 'e1',
      title: '同工會',
    }));
  });

  test('a secret that no longer unseals is logged, not thrown', async () => {
    await church();
    const { d, requests } = hookDeps();
    await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK });
    assert.equal(await notify({ ...d, secretKey: randomBytes(32).toString('base64') }, 'C1', 'ping', {}), null);
    assert.equal(requests.length, 0);
  });

  test('purging a church removes its webhook settings and secret', async () => {
    await church('Old');
    const { d } = hookDeps();
    await webhookSave(d, caller('pastor'), { churchId: 'Old', url: HOOK });
    await db.doc('churches/Old').update({ status: 'deleted', deletedAt: Timestamp.fromDate(new Date('2026-08-01T00:00:00Z')) });
    await purgeDeletedChurches(purgeDeps);
    assert.equal(await settings('Old'), undefined);
    assert.equal(await sealed('Old'), undefined);
  });
});

describe('每天一則', () => {
  const saveDaily = (d: WebhookDeps, extra: Record<string, unknown> = { digestHour: 21 }) =>
    webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK, events: { calendar: true, roster: true }, ...extra });
  const queuedRoster = () =>
    db.doc('webhookOutbox/C1/rosterChanges/r1').set({
      date: '2026-10-04', serviceId: 'sunday', serviceName: '主日崇拜', eventId: null, title: null,
      duties: [{ duty: '司琴', added: ['志豪'], removed: [] }], actorUid: 'mei', actorName: '美玉', via: 'app', at: Timestamp.now(),
    });
  const calendarQueue = async () => (await db.collection('webhookOutbox/C1/calendarChanges').get()).size;

  test('the hour is kept, any hour of the day, 立即 is none, others are refused, an older app keeps it', async () => {
    await church();
    const { d } = hookDeps();
    await saveDaily(d);
    assert.equal((await settings())!.digestHour, 21);
    await webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK, events: { calendar: true, roster: true } });
    assert.equal((await settings())!.digestHour, 21, 'an app without it keeps it');
    await saveDaily(d, { digestHour: null });
    assert.equal('digestHour' in (await settings())!, false);
    for (const digestHour of [0, 3, 23]) {
      await saveDaily(d, { digestHour });
      assert.equal((await settings())!.digestHour, digestHour, 'any hour of the day');
    }
    for (const digestHour of [-1, 24, 21.5, '21']) await rejectsWith(saveDaily(d, { digestHour }), 'unknown');
  });

  test('calendar changes wait for the hour and go with the roster changes as one notice', async () => {
    await church();
    const { d, requests } = hookDeps();
    await saveDaily(d);
    assert.equal(await notifyCalendar(d, 'C1', 'created', { id: 'e1', title: '小組聚會' }), null);
    setNow(new Date('2026-10-04T10:05:00+08:00'));
    assert.equal(await notifyCalendar(d, 'C1', 'deleted', { id: 'e2', title: '同工會' }), null);
    await queuedRoster();
    assert.equal(requests.length, 0);
    assert.equal(await sendQueued(d), 0, 'the 5-minute run leaves them');
    setNow(new Date('2026-10-04T20:00:00+08:00'));
    assert.equal(await sendDigests(d), 0, 'not yet');
    setNow(new Date('2026-10-04T21:00:00+08:00'));
    assert.equal(await sendDigests(d), 1);
    assert.equal(requests.length, 1);
    assert.equal(requests[0].headers['x-martha-event'], 'digest.daily');
    const body = JSON.parse(requests[0].body);
    assert.equal(body.action, 'daily');
    assert.equal(body.calendar.count, 2);
    assert.deepEqual(
      body.calendar.changes.map((c: { action: string; id: string }) => [c.action, c.id]),
      [['created', 'e1'], ['deleted', 'e2']],
    );
    assert.equal(body.roster.count, 1);
    assert.equal(body.roster.changes[0].serviceName, '主日崇拜');
    assert.equal(await calendarQueue(), 0);
    assert.equal((await db.collection('webhookOutbox/C1/rosterChanges').get()).size, 0);
    assert.equal(await sendDigests(d), 0, 'once a day');
  });

  test('nothing changed, nothing sent', async () => {
    await church();
    const { d, requests } = hookDeps();
    await saveDaily(d);
    setNow(new Date('2026-10-04T21:00:00+08:00'));
    assert.equal(await sendDigests(d), 0);
    assert.equal(requests.length, 0);
  });

  test('a change after the hour waits for tomorrow', async () => {
    await church();
    const { d, requests } = hookDeps();
    await saveDaily(d);
    await notifyCalendar(d, 'C1', 'created', { id: 'e1' });
    setNow(new Date('2026-10-04T21:00:00+08:00'));
    await sendDigests(d);
    await notifyCalendar(d, 'C1', 'updated', { id: 'e1' });
    setNow(new Date('2026-10-04T21:30:00+08:00'));
    assert.equal(await sendDigests(d), 0);
    setNow(new Date('2026-10-05T21:00:00+08:00'));
    assert.equal(await sendDigests(d), 1);
    assert.equal(JSON.parse(requests[1].body).calendar.count, 1);
  });

  test('立即 sends each calendar change at once, as before', async () => {
    await church();
    const { d, requests } = hookDeps();
    await saveDaily(d, {});
    assert.ok(await notifyCalendar(d, 'C1', 'created', { id: 'e1' }));
    assert.deepEqual(requests.map((r) => r.headers['x-martha-event']), ['calendar.created']);
  });

  test('a group that is off is not queued, and one turned off after is left out', async () => {
    await church();
    const { d, requests } = hookDeps();
    await saveDaily(d, { digestHour: 21, events: { calendar: false, roster: true } });
    await notifyCalendar(d, 'C1', 'created', { id: 'e1' });
    assert.equal(await calendarQueue(), 0);
    await queuedRoster();
    await saveDaily(d, { digestHour: 21, events: { calendar: true, roster: false } });
    setNow(new Date('2026-10-04T21:00:00+08:00'));
    assert.equal(await sendDigests(d), 0, 'only roster changes queued, and roster is off');
    assert.equal(requests.length, 0);
  });

  test('turning it back to 立即 sends what is left with the next 5-minute run', async () => {
    await church();
    const { d, requests } = hookDeps();
    await saveDaily(d);
    await notifyCalendar(d, 'C1', 'created', { id: 'e1' });
    await saveDaily(d, { digestHour: null });
    assert.equal(await sendQueued(d), 1);
    assert.equal(requests[0].headers['x-martha-event'], 'digest.daily');
    assert.equal(await calendarQueue(), 0);
  });

  test('turning webhooks off forgets what was waiting', async () => {
    await church();
    const { d } = hookDeps();
    await saveDaily(d);
    await notifyCalendar(d, 'C1', 'created', { id: 'e1' });
    await webhookSave(d, caller('pastor'), { churchId: 'C1', url: null });
    assert.equal(await calendarQueue(), 0);
  });
});

describe('哪些活動', () => {
  const save = (d: WebhookDeps, extra: Record<string, unknown> = {}) =>
    webhookSave(d, caller('pastor'), { churchId: 'C1', url: HOOK, events: { calendar: true, roster: true }, ...extra });
  const g = (key: string, name = key) => [{ key, name }];

  test('calendarGroups is kept, an older app keeps it, null is all, bad values are refused', async () => {
    await church();
    const { d } = hookDeps();
    await save(d, { calendarGroups: ['church', 'service:sun', 'ministry:m1'] });
    assert.deepEqual((await settings())!.calendarGroups, ['church', 'service:sun', 'ministry:m1']);
    await save(d);
    assert.deepEqual((await settings())!.calendarGroups, ['church', 'service:sun', 'ministry:m1'], 'kept');
    await save(d, { calendarGroups: ['church', 'church'] });
    assert.deepEqual((await settings())!.calendarGroups, ['church'], 'deduped');
    await save(d, { calendarGroups: [] });
    assert.deepEqual((await settings())!.calendarGroups, [], 'none checked');
    await save(d, { calendarGroups: null });
    assert.equal((await settings())!.calendarGroups ?? null, null, 'all');
    for (const calendarGroups of ['church', [1], ['small:x'], ['service:'], ['']]) {
      await rejectsWith(save(d, { calendarGroups }), 'unknown');
    }
  });

  test('immediate: only checked groups go; a church event counts as church; any checked group is enough', async () => {
    await church();
    const { d, requests } = hookDeps();
    await save(d, { calendarGroups: ['service:sun'] });
    await notifyCalendar(d, 'C1', 'created', { id: 'e1', groups: g('ministry:m1') });
    await notifyCalendar(d, 'C1', 'created', { id: 'e2' });
    assert.equal(requests.length, 0);
    await notifyCalendar(d, 'C1', 'created', { id: 'e3', groups: [...g('ministry:m1'), ...g('service:sun')] });
    assert.equal(requests.length, 1);
    await save(d, { calendarGroups: ['church'] });
    await notifyCalendar(d, 'C1', 'created', { id: 'e4' });
    assert.equal(requests.length, 2);
    await save(d, { calendarGroups: null });
    await notifyCalendar(d, 'C1', 'created', { id: 'e5', groups: g('ministry:m1') });
    assert.equal(requests.length, 3, 'all');
  });

  test('digest: unchecked events are not queued, and not listed if unchecked since', async () => {
    await church();
    const { d, requests } = hookDeps();
    await save(d, { digestHour: 21, calendarGroups: ['service:sun', 'ministry:m1'] });
    await notifyCalendar(d, 'C1', 'created', { id: 'e1', groups: g('service:sun') });
    await notifyCalendar(d, 'C1', 'created', { id: 'e2', groups: g('ministry:m2') });
    assert.equal((await db.collection('webhookOutbox/C1/calendarChanges').get()).size, 1);
    await notifyCalendar(d, 'C1', 'created', { id: 'e3', groups: g('ministry:m1') });
    await save(d, { calendarGroups: ['service:sun'] });
    setNow(new Date('2026-10-04T21:00:00+08:00'));
    await sendDigests(d);
    const body = JSON.parse(requests[0].body);
    assert.deepEqual(body.calendar.changes.map((c: { id: string }) => c.id), ['e1']);
  });

  test('an event whose 聚會 or 事工 is deleted is not the church\'s', async () => {
    await church();
    const { d, requests } = hookDeps();
    await save(d, { calendarGroups: ['church'] });
    await notifyCalendar(d, 'C1', 'created', { id: 'e1' }, { groups: ['ministry:gone'] });
    assert.equal(requests.length, 0);
    await notifyCalendar(d, 'C1', 'created', { id: 'e2' }, {});
    assert.equal(requests.length, 1, 'a real church event');
    await save(d, { calendarGroups: null });
    await notifyCalendar(d, 'C1', 'created', { id: 'e3' }, { groups: ['ministry:gone'] });
    assert.equal(requests.length, 2, 'all still takes it');
  });

  describe('moved between groups', () => {
    const seed = async () => {
      await church();
      await db.doc('churches/C1/settings/services').set({ services: [{ id: 'sun', name: '青年崇拜' }] });
      await db.doc('churches/C1/settings/ministries').set({ ministries: [{ id: 'm1', name: '敬拜' }] });
    };
    const after = { groups: ['ministry:m1'] };
    const before = { groups: ['service:sun'] };

    test('immediate: sent if the group it was in or is in is checked', async () => {
      await seed();
      const { d, requests } = hookDeps();
      await save(d, { calendarGroups: ['service:sun'] });
      await notifyCalendar(d, 'C1', 'updated', { id: 'e1' }, after, before);
      assert.equal(requests.length, 1, 'from a checked group');
      await save(d, { calendarGroups: ['ministry:m1'] });
      await notifyCalendar(d, 'C1', 'updated', { id: 'e1' }, after, before);
      assert.equal(requests.length, 2, 'to a checked group');
      await save(d, { calendarGroups: ['church'] });
      await notifyCalendar(d, 'C1', 'updated', { id: 'e1' }, after, before);
      assert.equal(requests.length, 2, 'neither');
    });

    test('digest: kept and listed by either side, the notice says where it is now', async () => {
      await seed();
      const { d, requests } = hookDeps();
      await save(d, { digestHour: 21, calendarGroups: ['service:sun'] });
      await notifyCalendar(d, 'C1', 'updated', { id: 'e1' }, after, before);
      await notifyCalendar(d, 'C1', 'updated', { id: 'e2' }, { groups: ['ministry:m1'] }, { groups: ['church'] });
      assert.equal((await db.collection('webhookOutbox/C1/calendarChanges').get()).size, 1);
      setNow(new Date('2026-10-04T21:00:00+08:00'));
      await sendDigests(d);
      const changes = JSON.parse(requests[0].body).calendar.changes;
      assert.deepEqual(changes.map((c: { id: string }) => c.id), ['e1']);
      assert.deepEqual(changes[0].groups, [{ key: 'ministry:m1', name: '敬拜' }]);
      assert.equal(changes[0].groupsBefore, undefined);
    });
  });

  test('roster notices are not filtered', async () => {
    await church();
    const { d } = hookDeps();
    await save(d, { calendarGroups: [] });
    assert.equal((await settings())!.events.roster, true);
  });

  test('calendarGroupsOf names the church, meetings and ministries; a small group is its meeting', async () => {
    await church();
    await db.doc('churches/C1/settings/services').set({ services: [{ id: 'sun', name: '青年崇拜' }] });
    await db.doc('churches/C1/settings/ministries').set({ ministries: [{ id: 'm1', name: '敬拜' }] });
    await db.doc('churches/C1/smallGroups/s1').set({ name: '恩典小組', service: 'sun' });
    const of = (e: Record<string, unknown>) => calendarGroupsOf(deps, 'C1', e);
    assert.deepEqual(await of({}), [{ key: 'church', name: '恩典堂' }]);
    assert.deepEqual(await of({ groups: ['service:sun', 'ministry:m1'] }), [
      { key: 'service:sun', name: '青年崇拜' }, { key: 'ministry:m1', name: '敬拜' },
    ]);
    assert.deepEqual(await of({ group: 'small:s1' }), [{ key: 'service:sun', name: '青年崇拜' }]);
    assert.deepEqual(await of({ groups: ['small:s1', 'service:sun'] }), [{ key: 'service:sun', name: '青年崇拜' }]);
  });
});
