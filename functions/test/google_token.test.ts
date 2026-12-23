import assert from 'node:assert/strict';
import { mock, test } from 'node:test';

import { GoogleAuthRevoked, GoogleTokenRefused, googleApi, SCOPES, type OAuthConfig } from '../src/calendar.js';

const config: OAuthConfig = {
  clientId: 'synthetic-client',
  clientSecret: 'synthetic-secret',
  redirectUri: 'https://unused.example/callback',
  appUrl: 'https://unused.example',
  tokenKey: '',
};
const grant = { churchId: 'C1', revision: 'first-grant' };

test('Google PATCH clears the opposite date field when changing event type, while POST sends only its date type', async () => {
  const requests: { url: string; method?: string; body: Record<string, unknown> }[] = [];
  const google = googleApi({ fetch: async (url, init) => {
    const body = JSON.parse(init!.body as string) as Record<string, unknown>;
    requests.push({ url, method: init!.method, body });
    return Response.json({ id: 'event', summary: body.summary, start: body.start, end: body.end });
  } });
  const allDay = { id: 'event', title: '退修會', start: '2026-10-10', end: '2026-10-12', allDay: true, description: '保留說明' };
  await google.upsert('access', 'church@example.com', allDay);
  assert.equal(requests[0].method, 'PATCH');
  assert.match(requests[0].url, /church%40example\.com\/events\/event$/);
  assert.deepEqual(requests[0].body, {
    summary: '退修會', description: '保留說明',
    // No group given (#84): whose it is stays as Google has it.
    start: { date: '2026-10-10', dateTime: null },
    end: { date: '2026-10-12', dateTime: null },
  });

  await google.upsert('access', 'church@example.com', { ...allDay, start: '2026-10-10T10:00:00+08:00', end: '2026-10-10T12:00:00+08:00', allDay: false });
  assert.equal(requests[1].method, 'PATCH');
  assert.deepEqual(requests[1].body.start, { dateTime: '2026-10-10T10:00:00+08:00', date: null });
  assert.deepEqual(requests[1].body.end, { dateTime: '2026-10-10T12:00:00+08:00', date: null });
  assert.equal('recurrence' in requests[1].body, false, 'unrelated Google fields are not patched');

  await google.upsert('access', 'church@example.com', { ...allDay, id: undefined });
  assert.equal(requests[2].method, 'POST');
  assert.deepEqual(requests[2].body.start, { date: '2026-10-10' });
  assert.deepEqual(requests[2].body.end, { date: '2026-10-12' });

  // Both properties go together, so a marthaGroups left behind never wins over the new marthaGroup (#87).
  await google.upsert('access', 'church@example.com', { ...allDay, groups: [] });
  assert.deepEqual(requests[3].body.extendedProperties, { private: { marthaGroup: '', marthaGroups: '[]' } }, "given back to the church");
  await google.patchSeries('access', 'church@example.com', 'series', { groups: ['ministry:worship', 'ministry:media'] });
  assert.equal(requests[4].method, 'PATCH');
  assert.match(requests[4].url, /events\/series$/);
  assert.deepEqual(
    requests[4].body,
    { extendedProperties: { private: { marthaGroup: 'ministry:worship', marthaGroups: '["ministry:worship","ministry:media"]' } } },
    'only whose it is',
  );
});

test("an event's groups are Google's marthaGroups, else the one marthaGroup an event from before #87 has (#87)", async () => {
  const read = async (priv: Record<string, string> | undefined) => {
    const google = googleApi({ fetch: async () => Response.json({
      items: [{ id: 'e', summary: '活動', start: { date: '2026-10-10' }, end: { date: '2026-10-11' }, ...(priv ? { extendedProperties: { private: priv } } : {}) }],
    }) });
    const [e] = await google.events('access', 'cal', new Date('2026-10-01'), new Date('2026-11-01'));
    return { group: e.group, groups: e.groups };
  };
  assert.deepEqual(await read({ marthaGroup: 'ministry:a', marthaGroups: '["ministry:a","small:b"]' }), { group: 'ministry:a', groups: ['ministry:a', 'small:b'] });
  assert.deepEqual(await read({ marthaGroup: 'ministry:a' }), { group: 'ministry:a', groups: ['ministry:a'] }, 'from before #87');
  assert.deepEqual(await read({ marthaGroup: '', marthaGroups: '[]' }), { group: undefined, groups: undefined }, "the church's");
  assert.deepEqual(await read(undefined), { group: undefined, groups: undefined }, 'made in Google: the church');
  assert.deepEqual(await read({ marthaGroup: 'ministry:a', marthaGroups: 'not json' }), { group: 'ministry:a', groups: ['ministry:a'] }, 'unreadable: the first');
  assert.deepEqual(await read({ marthaGroup: 'ministry:a', marthaGroups: '["ministry:a","nope"]' }), { group: 'ministry:a', groups: ['ministry:a'] }, 'a key that is no group: the first');
});

test("an event's color goes to Google as its colorId: null clears it, none given leaves it; Google's comes back", async () => {
  const requests: { method?: string; body: Record<string, unknown> }[] = [];
  const google = googleApi({ fetch: async (_url, init) => {
    const body = JSON.parse(init!.body as string) as Record<string, unknown>;
    requests.push({ method: init!.method, body });
    return Response.json({ id: 'event', summary: body.summary, start: body.start, end: body.end, colorId: '2' });
  } });
  const e = { id: 'event', title: '同工會', start: '2026-10-10', end: '2026-10-11', allDay: true };
  const saved = await google.upsert('access', 'cal', { ...e, colorId: '7' });
  assert.equal(requests[0].body.colorId, '7');
  assert.equal(saved.colorId, '2', "as Google has it");
  await google.upsert('access', 'cal', { ...e, colorId: null });
  assert.equal(requests[1].body.colorId, null, 'grey: no color of its own');
  assert.ok(Object.hasOwn(requests[1].body, 'colorId'));
  await google.upsert('access', 'cal', e);
  assert.equal(Object.hasOwn(requests[2].body, 'colorId'), false, 'an older app: kept as it is');
  await google.upsert('access', 'cal', { ...e, id: undefined, colorId: null });
  assert.equal(requests[3].method, 'POST');
  assert.equal(Object.hasOwn(requests[3].body, 'colorId'), false, 'a new one with none: nothing to clear');
});

test('one church reuses its unexpired Google access token', async (t) => {
  let refreshes = 0;
  const fetch = async () => {
    refreshes++;
    return Response.json({ access_token: `access-${refreshes}`, expires_in: 3600 });
  };
  t.mock.method(globalThis, 'fetch', fetch);
  const google = googleApi({ fetch, now: () => new Date('2026-10-10T00:00:00Z') });
  assert.equal(await google.accessToken('synthetic-refresh', config, grant), 'access-1');
  assert.equal(await google.accessToken('synthetic-refresh', config, grant), 'access-1');
  assert.equal(refreshes, 1);
});

test('Google tokens refresh a minute before expiry, using the request start time', async () => {
  let time = Date.parse('2026-10-10T00:00:00Z');
  let refreshes = 0;
  const fetch = async () => {
    refreshes++;
    time += 10_000;
    return Response.json({ access_token: `access-${refreshes}`, expires_in: 120 });
  };
  const google = googleApi({ fetch, now: () => new Date(time) });
  assert.equal(await google.accessToken('synthetic-refresh', config, grant), 'access-1');
  time = Date.parse('2026-10-10T00:00:59Z');
  assert.equal(await google.accessToken('synthetic-refresh', config, grant), 'access-1');
  time += 1000;
  assert.equal(await google.accessToken('synthetic-refresh', config, grant), 'access-2');
  assert.equal(refreshes, 2);
});

test('concurrent callers in one church share an in-progress Google token refresh', async () => {
  let refreshes = 0;
  let release!: () => void;
  const gate = new Promise<void>((resolve) => { release = resolve; });
  const fetch = async () => {
    refreshes++;
    await gate;
    return Response.json({ access_token: 'shared-access', expires_in: 3600 });
  };
  const google = googleApi({ fetch });
  const requests = Array.from({ length: 8 }, () => google.accessToken('synthetic-refresh', config, grant));
  release();
  assert.deepEqual(await Promise.all(requests), Array(8).fill('shared-access'));
  assert.equal(refreshes, 1);
});

test('a failed revoke still forgets the cached Google access token', async () => {
  let revoked = false;
  const fetch = async (url: string) => {
    if (url.includes('/revoke?')) { revoked = true; throw new Error('revoke unavailable'); }
    return revoked
      ? Response.json({ error: 'invalid_grant' }, { status: 400 })
      : Response.json({ access_token: 'old-access', expires_in: 3600 });
  };
  const google = googleApi({ fetch });
  await google.accessToken('synthetic-refresh', config, grant);
  await assert.rejects(google.revoke('synthetic-refresh'), /revoke unavailable/);
  await assert.rejects(google.accessToken('synthetic-refresh', config, grant), GoogleAuthRevoked);
});

test('a token refresh finishing after revoke cannot repopulate the grant cache', async () => {
  let refreshes = 0;
  let release!: () => void;
  const gate = new Promise<void>((resolve) => { release = resolve; });
  const fetch = async (url: string) => {
    if (url.includes('/revoke?')) return new Response(null, { status: 200 });
    const attempt = ++refreshes;
    if (attempt === 1) await gate;
    return Response.json({ access_token: `access-${attempt}`, expires_in: 3600 });
  };
  const google = googleApi({ fetch });
  const old = google.accessToken('synthetic-refresh', config, grant);
  await google.revoke('synthetic-refresh');
  release();
  await old;
  assert.equal(await google.accessToken('synthetic-refresh', config, grant), 'access-2');
  assert.equal(refreshes, 2);
});

test('a rejected Google access token is refreshed on the next request, without retrying a write', async () => {
  let refreshes = 0;
  let writes = 0;
  const fetch = async (url: string) => {
    if (url === 'https://oauth2.googleapis.com/token') {
      return Response.json({ access_token: `access-${++refreshes}`, expires_in: 3600 });
    }
    writes++;
    return new Response('Unauthorized', { status: 401 });
  };
  const google = googleApi({ fetch });
  const token = await google.accessToken('synthetic-refresh', config, grant);
  await assert.rejects(google.upsert(token, 'calendar', { title: '活動', start: '2026-10-10', end: '2026-10-11', allDay: true }),
    (e) => e instanceof GoogleTokenRefused && /^google 401:/.test(e.message));
  assert.equal(writes, 1);
  assert.equal(await google.accessToken('synthetic-refresh', config, grant), 'access-2');
});

test('malformed token responses fail rather than authorizing a Google request', async () => {
  let attempts = 0;
  const google = googleApi({ fetch: async () => {
    attempts++;
    return Response.json(attempts === 1 ? { expires_in: 3600 } : { access_token: 'valid-access', expires_in: 3600 });
  } });
  await assert.rejects(google.accessToken('synthetic-refresh', config, grant), /access token/);
  assert.equal(await google.accessToken('synthetic-refresh', config, grant), 'valid-access');
  assert.equal(attempts, 2);
});

test('token reuse never crosses church, grant revision, account, or OAuth configuration', async () => {
  let refreshes = 0;
  const google = googleApi({ fetch: async () => Response.json({ access_token: `access-${++refreshes}`, expires_in: 3600 }) });
  assert.equal(await google.accessToken('synthetic-refresh', config, grant), 'access-1');
  assert.equal(await google.accessToken('synthetic-refresh', config, { ...grant, churchId: 'C2' }), 'access-2');
  assert.equal(await google.accessToken('synthetic-refresh', config, { ...grant, revision: 'reconnected' }), 'access-3');
  assert.equal(await google.accessToken('different-account', config, grant), 'access-4');
  assert.equal(await google.accessToken('synthetic-refresh', { ...config, clientSecret: 'rotated-secret' }, grant), 'access-5');
  assert.equal(await google.accessToken('synthetic-refresh', config, grant), 'access-1');
  assert.equal(await google.accessToken('synthetic-refresh', config), 'access-6');
  assert.equal(await google.accessToken('synthetic-refresh', config), 'access-7');
  assert.equal(refreshes, 7);
});

test('unknown or already-expiring token lifetimes are not reused', async () => {
  for (const expires_in of [undefined, null, '3600', 0, -1, 60, Number.MAX_VALUE]) {
    let refreshes = 0;
    const google = googleApi({ fetch: async () => Response.json({ access_token: `access-${++refreshes}`, expires_in }) });
    assert.equal(await google.accessToken('synthetic-refresh', config, grant), 'access-1');
    assert.equal(await google.accessToken('synthetic-refresh', config, grant), 'access-2');
    assert.equal(refreshes, 2);
  }
});

test('failed concurrent token refreshes are shared but never poison the next request', async () => {
  let refreshes = 0;
  let release!: () => void;
  const gate = new Promise<void>((resolve) => { release = resolve; });
  const google = googleApi({ fetch: async () => {
    if (++refreshes === 1) { await gate; throw new Error('Google unavailable'); }
    return Response.json({ access_token: 'recovered', expires_in: 3600 });
  } });
  const requests = Array.from({ length: 8 }, () => google.accessToken('synthetic-refresh', config, grant));
  release();
  const failed = await Promise.allSettled(requests);
  assert.equal(failed.filter((r) => r.status === 'rejected').length, 8);
  assert.equal(refreshes, 1);
  assert.equal(await google.accessToken('synthetic-refresh', config, grant), 'recovered');
  assert.equal(refreshes, 2);
});

test('a warm instance bounds retained tokens when many churches connect', async () => {
  let refreshes = 0;
  const google = googleApi({ fetch: async () => Response.json({ access_token: `access-${++refreshes}`, expires_in: 3600 }) });
  for (let i = 0; i < 1000; i++) await google.accessToken('synthetic-refresh', config, { ...grant, churchId: `C${i}` });
  assert.equal(await google.accessToken('synthetic-refresh', config, { ...grant, churchId: 'C0' }), 'access-1001');
});

test('a stalled refresh cannot keep later callers attached indefinitely or overwrite their token', async () => {
  let time = 0;
  let refreshes = 0;
  let release!: () => void;
  const gate = new Promise<void>((resolve) => { release = resolve; });
  const google = googleApi({ now: () => new Date(time), fetch: async () => {
    const attempt = ++refreshes;
    if (attempt === 1) await gate;
    return Response.json({ access_token: `access-${attempt}`, expires_in: 3600 });
  } });
  const old = google.accessToken('synthetic-refresh', config, grant);
  time += 61_000;
  const later = google.accessToken('synthetic-refresh', config, grant);
  release();
  assert.equal(await later, 'access-2');
  await old;
  assert.equal(await google.accessToken('synthetic-refresh', config, grant), 'access-2');
  assert.equal(refreshes, 2);
});

test('refreshes started during revoke cannot refill its cache after revoke succeeds or fails', async () => {
  for (const fails of [false, true]) {
    let finishRevoke!: () => void;
    let finishRefresh!: () => void;
    const revokeGate = new Promise<void>((resolve) => { finishRevoke = resolve; });
    const refreshGate = new Promise<void>((resolve) => { finishRefresh = resolve; });
    let refreshes = 0;
    const google = googleApi({ fetch: async (url) => {
      if (url.includes('/revoke?')) {
        await revokeGate;
        if (fails) throw new Error('revoke unavailable');
        return new Response(null, { status: 200 });
      }
      const attempt = ++refreshes;
      await refreshGate;
      return Response.json({ access_token: `access-${attempt}`, expires_in: 3600 });
    } });
    const revoking = google.revoke('synthetic-refresh').then(() => null, (error: Error) => error);
    const duringRevoke = google.accessToken('synthetic-refresh', config, grant);
    finishRevoke();
    const outcome = await revoking;
    if (fails) assert.match(outcome!.message, /revoke unavailable/);
    else assert.equal(outcome, null);
    finishRefresh();
    await duringRevoke;
    assert.equal(await google.accessToken('synthetic-refresh', config, grant), 'access-2');
    assert.equal(refreshes, 2);
  }
});

test('a consent says which permissions it granted; a grant missing one works as a revoked grant', async () => {
  const events = 'https://www.googleapis.com/auth/calendar.events';
  const list = 'https://www.googleapis.com/auth/calendar.calendarlist.readonly';
  let scope = `${list} ${events}`;
  const fetch = async (_url: string, init?: RequestInit) =>
    String(init?.body).includes('grant_type=authorization_code')
      ? Response.json({ refresh_token: 'synthetic-refresh', scope })
      : Response.json({ access_token: 'access', expires_in: 3600, scope });
  const google = googleApi({ fetch });
  assert.deepEqual(await google.exchangeCode('code', config), { refreshToken: 'synthetic-refresh', scopes: [list, events] });
  assert.deepEqual(SCOPES.toSorted(), [events, list].toSorted());
  assert.equal(await google.accessToken('synthetic-refresh', config, grant), 'access');

  // Ticked off on Google's consent screen: reading events is refused.
  scope = list;
  assert.deepEqual(await google.exchangeCode('code', config), { refreshToken: 'synthetic-refresh', scopes: [list] });
  await assert.rejects(google.accessToken('synthetic-refresh', config, { ...grant, revision: 'partial' }), GoogleAuthRevoked);
});

test('this and following events: the series ends before the day (UNTIL), a new one carries on with the later days changed on their own', async () => {
  const requests: { url: string; method?: string; body?: Record<string, unknown> }[] = [];
  const main = {
    id: 'main', summary: '禱告會', start: { dateTime: '2026-10-07T19:00:00+08:00', timeZone: 'Asia/Taipei' }, end: { dateTime: '2026-10-07T20:00:00+08:00' },
    recurrence: ['RRULE:FREQ=WEEKLY;COUNT=6;BYDAY=WE'],
  };
  const google = googleApi({ fetch: async (url, init) => {
    const body = init?.body ? (JSON.parse(init.body as string) as Record<string, unknown>) : undefined;
    requests.push({ url, method: init?.method ?? 'GET', body });
    const u = new URL(url);
    if (u.pathname.endsWith('/events/main') && !init?.method) return Response.json(main);
    if (u.pathname.endsWith('/events/main/instances')) return Response.json({ items: [{}, {}] });
    if (u.pathname.endsWith('/events') && !init?.method) {
      return Response.json({ items: [
        main,
        { id: 'main_20261028', recurringEventId: 'main', summary: '改名的', start: { dateTime: '2026-10-28T15:00:00+08:00' }, end: { dateTime: '2026-10-28T16:00:00+08:00' },
          originalStartTime: { dateTime: '2026-10-28T19:00:00+08:00' } },
      ] });
    }
    if (u.pathname.endsWith('/events') && init?.method === 'POST') return Response.json({ id: 'fresh', summary: body!.summary, start: body!.start, end: body!.end });
    if (u.pathname.endsWith('/events/fresh/instances')) {
      return Response.json({ items: [
        { id: 'fresh_a', recurringEventId: 'fresh', summary: '晨禱', start: { dateTime: '2026-10-21T20:00:00+08:00' }, end: { dateTime: '2026-10-21T21:00:00+08:00' }, originalStartTime: { dateTime: '2026-10-21T20:00:00+08:00' } },
        { id: 'fresh_b', recurringEventId: 'fresh', summary: '晨禱', start: { dateTime: '2026-10-28T20:00:00+08:00' }, end: { dateTime: '2026-10-28T21:00:00+08:00' }, originalStartTime: { dateTime: '2026-10-28T20:00:00+08:00' } },
      ] });
    }
    return Response.json({});
  } });
  const day = {
    id: 'main_20261021', title: '晨禱', start: '2026-10-21T20:00:00+08:00', end: '2026-10-21T21:00:00+08:00', allDay: false,
    originalStart: '2026-10-21T19:00:00+08:00', groups: ['ministry:a'],
  };
  const answer = await google.splitSeries('access', 'cal', 'main', day);
  assert.equal(answer.id, 'fresh_a');
  const patch = requests.find((r) => r.method === 'PATCH' && r.url.endsWith('/events/main'));
  // Ends the second before the day started, in UTC, with its COUNT gone.
  assert.deepEqual(patch?.body, { recurrence: ['RRULE:FREQ=WEEKLY;BYDAY=WE;UNTIL=20261021T105959Z'] });
  const made = requests.find((r) => r.method === 'POST');
  // Two days went before, of its 6.
  assert.deepEqual(made?.body?.recurrence, ['RRULE:FREQ=WEEKLY;COUNT=4;BYDAY=WE']);
  assert.equal((made?.body?.start as { timeZone?: string }).timeZone, 'Asia/Taipei');
  // Its days would each say they were added in the App.
  assert.deepEqual(made?.body?.extendedProperties, { private: { marthaGroup: 'ministry:a', marthaGroups: '["ministry:a"]' } });
  // The later day changed on its own moved to its day in the new series, an hour later as the series moved.
  const moved = requests.find((r) => r.method === 'PATCH' && r.url.endsWith('/events/fresh_b'));
  assert.equal(moved?.body?.summary, '改名的');
  assert.ok(requests.some((r) => r.method === 'DELETE' && r.url.endsWith('/events/main_20261028')));
});

test('this and following events, failing half way: no day is lost, and none is there twice', async () => {
  const answering = (fails: (method: string, path: string) => boolean) => {
    const asked: string[] = [];
    const google = googleApi({ fetch: async (url, init) => {
      const [method, path] = [init?.method ?? 'GET', new URL(url).pathname.split('/events')[1]];
      asked.push(`${method} ${path}`);
      if (fails(method, path)) return new Response('busy', { status: 503 });
      if (method === 'POST') return Response.json({ id: 'fresh', start: { date: '2026-10-21' }, end: { date: '2026-10-22' } });
      return Response.json({ id: 'main', start: { date: '2026-10-07' }, end: { date: '2026-10-08' }, recurrence: ['RRULE:FREQ=WEEKLY'], items: [] });
    } });
    return { asked, google };
  };
  const day = { id: 'main_20261021', title: '晨禱', start: '2026-10-21', end: '2026-10-22', allDay: true };
  // The new series not made: the old one goes on.
  const none = answering((m) => m === 'POST');
  await assert.rejects(none.google.splitSeries('access', 'cal', 'main', day), /google 503/);
  assert.deepEqual(none.asked.filter((r) => !r.startsWith('GET')), ['POST ']);
  // The old one not ended: the new one goes.
  const both = answering((m) => m === 'PATCH');
  await assert.rejects(both.google.splitSeries('access', 'cal', 'main', day), /google 503/);
  assert.deepEqual(both.asked.filter((r) => !r.startsWith('GET')), ['POST ', 'PATCH /main', 'DELETE /fresh']);
});

test('this and following events, gone half way: the whole error is logged only when a half split series is left', async () => {
  for (const [where, gone, busy, logged] of [
    ['before the new one is made', (m: string) => m === 'GET', '', []],
    ['ending the old one, the new one taken back', (m: string) => m === 'PATCH', '', []],
    // [takeBack] has said so itself.
    ['ending the old one, the new one left', (m: string) => m === 'PATCH', 'DELETE', ['warn']],
    ['reading the new days', (m: string, path: string) => path === '/fresh/instances', '', ['error']],
  ] as const) {
    const lines: [string, unknown[]][] = [];
    const mocks = (['warn', 'error'] as const).map((level) => mock.method(console, level, (...a: unknown[]) => void lines.push([level, a])));
    const google = googleApi({ fetch: async (url, init) => {
      const [method, path] = [init?.method ?? 'GET', new URL(url).pathname.split('/events')[1]];
      if (gone(method, path)) return new Response('gone', { status: 404 });
      if (method === busy) return new Response('busy', { status: 503 });
      if (method === 'POST') return Response.json({ id: 'fresh', start: { date: '2026-10-21' }, end: { date: '2026-10-22' } });
      if (method === 'DELETE') return new Response(null, { status: 204 });
      return Response.json({ id: 'main', start: { date: '2026-10-07' }, end: { date: '2026-10-08' }, recurrence: ['RRULE:FREQ=WEEKLY'], items: [] });
    } });
    const day = { id: 'main_20261021', title: '晨禱', start: '2026-10-21', end: '2026-10-22', allDay: true };
    await assert.rejects(google.splitSeries('access', 'cal', 'main', day), { status: 404 }, where);
    for (const m of mocks) m.mock.restore();
    assert.deepEqual(lines.map(([level]) => level), logged, where);
    for (const [, [what, e]] of lines) {
      assert.match(what as string, /^a series half split/, where);
      assert.match((e as Error).stack!, /google (404|503).*\n\s+at /s, where);
    }
  }
});

/** A series split in a calendar that keeps what it is told: [ending] and [deleting] say how Google answers those, [reading] how it answers after them. */
async function splitWhile(o: { ending: 'did it, 503' | 'did it, no answer' | 'refused' | 'busy'; reading?: 'busy' | 'changed by somebody'; deleting?: 'busy' }) {
  const kept = new Map<string, string[]>([['main', ['RRULE:FREQ=WEEKLY']]]);
  const asked: string[] = [];
  const warned: unknown[][] = [];
  const warn = mock.method(console, 'warn', (...a: unknown[]) => void warned.push(a));
  let ended = false;
  const google = googleApi({ fetch: async (url, init) => {
    const method = init?.method ?? 'GET';
    const id = new URL(url).pathname.split('/events')[1].slice(1);
    asked.push(`${method} ${id}`);
    const event = (of: string) => Response.json({ id: of, start: { date: '2026-10-07' }, end: { date: '2026-10-08' }, recurrence: kept.get(of), items: [] });
    if (method === 'POST') {
      kept.set('fresh', ['RRULE:FREQ=WEEKLY']);
      return event('fresh');
    }
    if (method === 'PATCH') {
      ended = true;
      if (o.ending.startsWith('did it')) kept.set(id, (JSON.parse(init!.body as string) as { recurrence: string[] }).recurrence);
      if (o.ending === 'did it, no answer') throw new TypeError('fetch failed');
      return o.ending === 'refused' ? new Response('no', { status: 403 }) : new Response('busy', { status: 503 });
    }
    if (method === 'DELETE') {
      if (o.deleting) return new Response('busy', { status: 503 });
      kept.delete(id);
      return new Response(null, { status: 204 });
    }
    if (ended && id === 'main' && o.reading === 'busy') return new Response('busy', { status: 503 });
    if (ended && id === 'main' && o.reading) kept.set('main', ['RRULE:FREQ=DAILY']);
    return event(id || 'main');
  } });
  const day = { id: 'main_20261021', title: '晨禱', start: '2026-10-21', end: '2026-10-22', allDay: true };
  const answer = await google.splitSeries('access', 'cal', 'main', day).then((e) => e.id, (e: Error) => e.message);
  warn.mock.restore();
  return { answer, asked, warned: warned.length, old: kept.get('main'), fresh: kept.has('fresh') };
}
const ENDED = ['RRULE:FREQ=WEEKLY;UNTIL=20261020'];
const GOES_ON = ['RRULE:FREQ=WEEKLY'];

test('this and following events, the old series ended though Google did not say so: it is split, no day lost', async () => {
  for (const ending of ['did it, 503', 'did it, no answer'] as const) {
    const { answer, old, fresh } = await splitWhile({ ending });
    assert.deepEqual([answer, old, fresh], ['fresh', ENDED, true], ending);
  }
});

test('this and following events, the old series not ended: the new one goes, asked about first unless Google refused', async () => {
  const busy = await splitWhile({ ending: 'busy' });
  assert.match(busy.answer!, /^google 503/);
  assert.deepEqual([busy.old, busy.fresh, busy.asked.slice(-3)], [GOES_ON, false, ['PATCH main', 'GET main', 'DELETE fresh']]);
  const refused = await splitWhile({ ending: 'refused' });
  assert.match(refused.answer!, /^google 403/);
  assert.deepEqual([refused.old, refused.fresh, refused.asked.slice(-2)], [GOES_ON, false, ['PATCH main', 'DELETE fresh']]);
});

test('this and following events, not known whether the old series ended: both stay, and it is logged', async () => {
  for (const reading of ['busy', 'changed by somebody'] as const) {
    const { answer, fresh, asked, warned } = await splitWhile({ ending: 'did it, 503', reading });
    assert.match(answer!, /^google 503/);
    assert.deepEqual([fresh, asked.some((a) => a.startsWith('DELETE')), warned], [true, false, 1], reading);
  }
});

test('this and following events, the new series not taken back either: it is logged', async () => {
  for (const ending of ['refused', 'busy'] as const) {
    const { fresh, warned } = await splitWhile({ ending, deleting: 'busy' });
    assert.deepEqual([fresh, warned], [true, 1], ending);
  }
});

test('ending a series: an all-day one ends the day before, its other rules kept', async () => {
  const requests: { method?: string; body?: Record<string, unknown> }[] = [];
  const google = googleApi({ fetch: async (_url, init) => {
    requests.push({ method: init?.method, body: init?.body ? JSON.parse(init.body as string) : undefined });
    return Response.json({ id: 'main', start: { date: '2026-10-07' }, end: { date: '2026-10-08' }, recurrence: ['RRULE:FREQ=WEEKLY;UNTIL=20261231', 'EXDATE;VALUE=DATE:20261014'] });
  } });
  await google.endSeries('access', 'cal', 'main', '2026-10-21', true);
  assert.deepEqual(requests[1].body, { recurrence: ['RRULE:FREQ=WEEKLY;UNTIL=20261020', 'EXDATE;VALUE=DATE:20261014'] });
});

test("a refused refresh token carries Google's reason (cut to 200 characters, never the token)", async () => {
  const answer = (error_description: string) => googleApi({ fetch: async () => Response.json(
    { error: 'invalid_grant', error_description }, { status: 400 },
  ) });
  const refused = (e: unknown) => e instanceof GoogleAuthRevoked ? e.reason : assert.fail(`not revoked: ${e}`);
  const reason = await answer('Token has been expired or revoked.').accessToken('synthetic-refresh', config, grant).catch(refused);
  assert.equal(reason, 'Token has been expired or revoked.');
  const long = await answer('x'.repeat(500)).accessToken('synthetic-refresh', config, grant).catch(refused);
  assert.equal(long, 'x'.repeat(200));
  // An answer that is not JSON still means revoked, with no reason to give.
  const plain = googleApi({ fetch: async () => new Response('invalid_grant', { status: 400 }) });
  assert.equal(await plain.accessToken('synthetic-refresh', config, grant).catch(refused), undefined);
});
