import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';
import { inspect } from 'node:util';

import {
  calendarAuthUrl, calendarCallback, calendarDisconnect, calendarList, calendarSelect, googleApi, releaseCalendarIfConnector, type CalendarEvent,
} from '../src/calendar.js';
import { unseal } from '../src/sealing.js';
import { onMemberDeleted, onMemberUpdated } from '../src/triggers.js';
import { at, config, connect, during, kept, NOW, pick, read, save, settings, titles, triggered, world, type World } from './calendarWorld.js';
import { caller, clearFirestore, db, deps, fakePush, rejectsWith, seedChurch, setNow } from './support.js';

const meeting: CalendarEvent = { id: 'meeting', title: '同工會', start: '2026-10-10', end: '2026-10-11', allDay: true };
const token = db.doc('calendarTokens/C1');
const member = (uid: string) => db.doc(`churches/C1/members/${uid}`);
const CHURCH = 'church@example.com';

beforeEach(async () => {
  await clearFirestore();
  setNow(NOW);
  await seedChurch('C1', { pastor: 'admin', other: 'admin', third: 'admin', editor: 'staff', staff: 'staff' });
  await member('editor').update({ groups: ['calendar-editors'] });
  for (const uid of ['pastor', 'other', 'staff']) await db.doc(`users/${uid}`).set({ name: uid, fcm: { phone: `tok-${uid}` } });
});

/** The church's calendar connected by pastor (code `good`, of the church's Google account); `mine` is of other's own. */
async function connected() {
  const d = world([{ ...meeting }]);
  d.signIn('good', CHURCH, { role: 'owner' });
  d.signIn('mine', 'other@example.com');
  await connect(d);
  const { messaging, sent } = fakePush();
  return { ...d, messaging, sent };
}

/** [uid] asks to take the calendar over: Google's consent state. */
async function begin(d: World, uid = 'other', extra: object = {}) {
  const { url } = await calendarAuthUrl(d, caller(uid), { churchId: 'C1', takeOver: true, ...extra });
  return new URL(url).searchParams.get('state')!;
}
const takeOver = async (d: World, code: string, uid = 'other', extra: object = {}) =>
  new URL(await calendarCallback(d, { state: await begin(d, uid, extra), code })).search;

const holder = async () => {
  const doc = await token.get();
  return doc.exists ? [doc.get('connectedBy'), unseal(doc.get('token'), config.tokenKey), doc.get('calendarId')] : null;
};
/** What members see of the connection. */
const shown = async () => {
  const s = (await settings.get()).data() ?? {};
  return [s.connected, s.connectedBy, s.calendarId, s.calendarName];
};
const syncs = async (d: World) => assert.deepEqual(titles(await read(d)), ['同工會']);
const pastors = ['pastor', 'refresh-good', 'cal-1'];

async function demote(uid: string) {
  const before = await member(uid).get();
  await member(uid).update({ role: 'staff' });
  return [before, await member(uid).get()] as const;
}
/** What the triggers on a member doc deleted do. */
async function remove(d: World & { messaging: ReturnType<typeof fakePush>['messaging'] }, uid: string, by?: string) {
  const was = await left(uid);
  await onMemberDeleted(d, 'C1', was, by);
  await releaseCalendarIfConnector(d, 'C1', uid);
}
/** [uid] is out of the church, no trigger of it run yet. */
async function left(uid: string) {
  const was = await member(uid).get();
  await was.ref.delete();
  return was;
}
/** [d], with [run] first the next time its cached months are asked for: right after the grant is unlinked, before it is revoked. */
function onceUnlinked<D extends World>(d: D, run: () => Promise<unknown>): D {
  let done = false;
  const collection = (name: string) => {
    if (name !== 'calendarCache' || done) return db.collection(name);
    done = true;
    return { where: (...w: [string, '==', string]) => ({ get: async () => (await run(), db.collection(name).where(...w).get()) }) };
  };
  return { ...d, db: withDb({ collection }) };
}
/** The database, [instead] in the place of what it has of that name. */
const withDb = (instead: object) => new Proxy(db, {
  get(real, key) {
    if (key in instead) return (instead as Record<PropertyKey, unknown>)[key];
    const own = Reflect.get(real, key) as unknown;
    return typeof own === 'function' ? own.bind(real) : own;
  },
});

describe('taking the calendar over', () => {
  test("by an account that can edit the calendar: it stays the one picked, and the one before's grant goes", async () => {
    const d = await connected();
    const added = await save(d, { title: '練唱', start: '2026-10-17T20:00:00', end: '2026-10-17T22:00:00', allDay: false });
    assert.equal(await takeOver(d, 'mine'), '?result=takenOver');
    assert.deepEqual(await holder(), ['other', 'refresh-mine', 'cal-1']);
    assert.deepEqual(await shown(), [true, 'other', 'cal-1', '教會行事曆']);
    assert.deepEqual(d.calls.revoked, ['refresh-good']);
    assert.deepEqual(titles(await read(d)).sort(), ['同工會', '練唱']);
    assert.equal((await kept(added.id!).get()).exists, true);
    await remove(d, 'pastor');
    assert.deepEqual(await holder(), ['other', 'refresh-mine', 'cal-1'], 'then removing them changes nothing');
    assert.deepEqual(d.sent, []);
  });

  test('a calendar just shared, not among the account’s yet, does', async () => {
    const d = await connected();
    d.signIn('mine', 'other@example.com', { listed: false });
    assert.equal(await takeOver(d, 'mine'), '?result=takenOver');
    assert.deepEqual(await holder(), ['other', 'refresh-mine', 'cal-1']);
  });

  test('by an account that cannot edit it: refused, and all is as it was', async () => {
    const d = await connected();
    d.signIn('mine', 'other@example.com', { role: 'reader' });
    const before = await token.get();
    const { updatedAt } = (await settings.get()).data()!;
    assert.equal(await takeOver(d, 'mine'), '?result=readonly');
    assert.ok((await token.get()).updateTime!.isEqual(before.updateTime!));
    assert.deepEqual(await shown(), [true, 'pastor', 'cal-1', '教會行事曆']);
    const said = (await settings.get()).data()!;
    assert.deepEqual([said.takeOver.uid, said.takeOver.result, said.updatedAt.isEqual(updatedAt)], ['other', 'readonly', true]);
    assert.deepEqual(d.calls.revoked, ['refresh-mine'], 'the new one is thrown away');
    await syncs(d);
    // Shared with them since, it works, and says no more of the failure.
    d.signIn('mine', 'other@example.com');
    assert.equal(await takeOver(d, 'mine'), '?result=takenOver');
    assert.equal((await settings.get()).get('takeOver'), undefined);
  });

  test("with the same Google account nothing is revoked: that would end the new grant too", async () => {
    const d = await connected();
    d.signIn('again', CHURCH, { role: 'owner' });
    assert.equal(await takeOver(d, 'again'), '?result=takenOver');
    assert.deepEqual(await holder(), ['other', 'refresh-again', 'cal-1']);
    assert.deepEqual(d.calls.revoked, []);
    await syncs(d);
  });

  test('failing with the same Google account revokes nothing: that would end the one in use', async () => {
    const d = await connected();
    d.signIn('again', CHURCH, { role: 'reader' });
    d.signIn('partial', CHURCH);
    assert.equal(await takeOver(d, 'again'), '?result=readonly');
    assert.equal(await takeOver(d, 'partial'), '?result=scopes');
    assert.deepEqual(d.calls.revoked, []);
    assert.deepEqual(await holder(), pastors);
    await syncs(d);
  });

  test('Google not answering: refused, nothing touched, and as nobody can say whose the new one is it is not revoked', async () => {
    const d = await connected();
    d.google.canWrite = d.google.calendars = async () => { throw new Error('fetch failed'); };
    assert.equal(await takeOver(d, 'mine'), '?result=failed');
    assert.deepEqual([await holder(), d.calls.revoked], [pastors, []]);
  });

  test('whose Google account it was not known: taken over, the one before forgotten here and not revoked', async () => {
    const d = await connected();
    d.google.calendars = async () => { throw new Error('fetch failed'); };
    assert.equal(await takeOver(d, 'mine'), '?result=takenOver');
    assert.deepEqual([(await holder())![0], d.calls.revoked], ['other', []]);
  });

  test("the one before's grant stays while it is their other church's", async () => {
    const d = await connected();
    await db.doc('calendarTokens/C2').set({ token: 'x', connectedBy: 'pastor', calendarId: 'cal-2' });
    assert.equal(await takeOver(d, 'mine'), '?result=takenOver');
    assert.deepEqual(d.calls.revoked, []);
  });

  test('a code or consent used twice, and one cancelled, leave the connection there is', async () => {
    const d = await connected();
    assert.equal(await takeOver(d, 'used'), '?result=failed');
    assert.equal(await takeOver(d, ''), '?result=denied');
    assert.deepEqual([await holder(), d.calls.revoked], [pastors, []]);
    const state = await begin(d);
    await calendarCallback(d, { state, code: 'mine' });
    assert.match(await calendarCallback(d, { state, code: 'mine' }), /result=expired/);
    assert.deepEqual(await holder(), ['other', 'refresh-mine', 'cal-1']);
    await syncs(d);
  });

  test('from the app the page says connected, or not', async () => {
    const d = await connected();
    assert.equal(await takeOver(d, 'mine', 'other', { from: 'app' }), '?result=connected');
    d.signIn('no', 'third@example.com', { role: 'reader' });
    assert.equal(await takeOver(d, 'no', 'third', { from: 'app' }), '?result=readonly');
  });

  test('the web goes back to where it began: whose page, or 設定; not taken over, to try again', async () => {
    const d = await connected();
    d.signIn('no', 'other@example.com', { role: 'reader' });
    d.signIn('mine', 'third@example.com');
    const back = async (removing: unknown, code = 'no') => calendarCallback(d, { state: await begin(d, 'other', { removing }), code });
    assert.equal(await back('pastor'), 'https://app.example/me/calendar/take-over?result=readonly&removing=pastor');
    for (const wrong of ['../../evil?x=', 7, '']) assert.equal(await back(wrong), 'https://app.example/me/calendar/take-over?result=readonly');
    assert.equal(await back('pastor', 'mine'), 'https://app.example/me/members/pastor?result=takenOver');
    assert.equal(await back(undefined, 'mine'), 'https://app.example/me/calendar?result=takenOver');
  });

  test('admins only', async () => {
    const d = await connected();
    await demote('pastor');
    for (const uid of ['pastor', 'editor', 'staff']) await rejectsWith(begin(d, uid), 'permissionDenied');
  });

  test('with none connected any more it is connecting, as ever', async () => {
    const d = await connected();
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    assert.equal(await takeOver(d, 'mine'), '?result=connected');
    assert.deepEqual(await holder(), ['other', 'refresh-mine', null]);
  });
});

describe('meanwhile', () => {
  /** Exchanging [code], [then] happens before Google answers. */
  function whileExchanging(d: World, then: () => Promise<unknown>) {
    const real = d.google.exchangeCode;
    d.google.exchangeCode = async (code, c) => {
      d.google.exchangeCode = real;
      const answer = await real(code, c);
      await then();
      return answer;
    };
  }

  test('the one before is removed: the calendar is disconnected at once, the consent under way goes, and nothing is left half done', async () => {
    const d = await connected();
    whileExchanging(d, () => remove(d, 'pastor'));
    assert.equal(await takeOver(d, 'mine'), '?result=denied');
    assert.deepEqual([await holder(), await shown()], [null, [false, undefined, undefined, undefined]]);
    assert.deepEqual(d.calls.revoked, ['refresh-good', 'refresh-mine']);
    // They connect as for the first time.
    assert.equal(await takeOver(d, 'mine'), '?result=connected');
  });

  test('the one before is removed as the grant is being replaced: whichever is first, no revoked grant is left connected', async () => {
    for (const same of [true, false]) {
      const d = await connected();
      if (same) d.signIn('mine', CHURCH, { role: 'owner' });
      const state = await begin(d);
      await Promise.all([calendarCallback(d, { state, code: 'mine' }), remove(d, 'pastor')]);
      const now = await holder();
      if (now) {
        assert.deepEqual(now, ['other', 'refresh-mine', 'cal-1']);
        await syncs(d);
      } else assert.equal((await settings.get()).get('connectorLeft'), true);
      await clearFirestore();
      await seedChurch('C1', { pastor: 'admin', other: 'admin', staff: 'staff' });
    }
  });

  test('who takes it over is demoted: refused, the connection stays', async () => {
    const d = await connected();
    whileExchanging(d, () => demote('other'));
    assert.equal(await takeOver(d, 'mine'), '?result=denied');
    assert.deepEqual([await holder(), d.calls.revoked], [pastors, ['refresh-mine']]);
    await syncs(d);
  });

  test('another admin takes it over: the last one has it, with a grant that works', async () => {
    const d = await connected();
    d.signIn('theirs', 'third@example.com');
    whileExchanging(d, async () => assert.equal(await takeOver(d, 'theirs', 'third'), '?result=takenOver'));
    assert.equal(await takeOver(d, 'mine'), '?result=takenOver');
    assert.deepEqual(await holder(), ['other', 'refresh-mine', 'cal-1']);
    assert.equal(d.calls.revoked.includes('refresh-theirs'), true);
    assert.equal(d.calls.revoked.includes('refresh-mine'), false);
    await syncs(d);
  });

  test("another admin takes it over while one with the first one's Google account is on the way: that one is not ended", async () => {
    const d = await connected();
    d.signIn('again', CHURCH, { role: 'owner' });
    d.signIn('theirs', 'third@example.com');
    whileExchanging(d, () => takeOver(d, 'theirs', 'third'));
    assert.equal(await takeOver(d, 'again'), '?result=takenOver');
    assert.deepEqual(await holder(), ['other', 'refresh-again', 'cal-1']);
    await syncs(d);
  });

  test('another calendar is picked: that is the one they must be able to edit', async () => {
    const d = await connected();
    const real = d.google.canWrite;
    const asked: string[] = [];
    d.google.canWrite = async (t, id) => {
      asked.push(id);
      if (asked.length === 1) await calendarSelect(d, caller('pastor'), { churchId: 'C1', calendarId: 'cal-2', calendarName: '青年行事曆' });
      return real(t, id);
    };
    assert.equal(await takeOver(d, 'mine'), '?result=takenOver');
    assert.deepEqual([asked, await shown()], [['cal-1', 'cal-2'], [true, 'other', 'cal-2', '青年行事曆']]);
  });

  test('the grant there was is refused by Google: taken over all the same', async () => {
    const d = await connected();
    const state = await begin(d);
    await settings.update({ needsReconnect: true });
    assert.match(await calendarCallback(d, { state, code: 'mine' }), /result=takenOver/);
    assert.deepEqual([await shown(), (await settings.get()).get('needsReconnect')], [[true, 'other', 'cal-1', '教會行事曆'], false]);
  });

  test('disconnected and connected anew with the same Google account before the old grant is revoked: neither is', async () => {
    const d = await connected();
    d.signIn('again', CHURCH, { role: 'owner' });
    const anew = async () => {
      assert.equal(await holder(), null, 'the old one is unlinked');
      const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
      assert.match(await calendarCallback(d, { state: new URL(url).searchParams.get('state')!, code: 'again' }), /result=connected/);
      await pick(d);
      await triggered(d);
    };
    await calendarDisconnect(onceUnlinked(d, anew), caller('pastor'), { churchId: 'C1' });
    assert.deepEqual([await holder(), d.calls.revoked], [['pastor', 'refresh-again', 'cal-1'], []]);
    await syncs(d);
  });

  test('a consent that took over 15 minutes: back to where it began, the calendar as it was', async () => {
    const d = await connected();
    for (const removing of ['pastor', undefined]) {
      const state = await begin(d, 'other', { removing });
      at(16);
      const to = `https://app.example/me/calendar/take-over?result=expired${removing ? '&removing=pastor' : ''}`;
      assert.equal(await calendarCallback(d, { state, code: 'mine' }), to);
      assert.equal((await db.doc(`calendarStates/${state}`).get()).exists, false);
      setNow(NOW);
    }
    assert.deepEqual([await holder(), d.calls.revoked], [pastors, []]);
    // One that only connects goes to 設定, as ever.
    const { url } = await calendarAuthUrl(d, caller('other'), { churchId: 'C1' });
    at(16);
    assert.equal(await calendarCallback(d, { state: new URL(url).searchParams.get('state')!, code: 'mine' }), 'https://app.example/me/calendar?result=expired');
  });
});

describe('who connected it', () => {
  test('no longer an admin but still in the church: it goes on, and nobody is told', async () => {
    const d = await connected();
    const own = await begin(d, 'pastor');
    const change = await demote('pastor');
    await onMemberUpdated(d, 'C1', ...change);
    assert.deepEqual([await holder(), d.calls.revoked, d.sent], [pastors, [], []]);
    await syncs(d);
    assert.match(await calendarCallback(d, { state: own, code: 'good' }), /result=(expired|denied)/, 'what they had begun does not');
    assert.deepEqual(await holder(), pastors);
  });

  test('then leaving, or removed: disconnected and revoked at once, and the admins hear why', async () => {
    for (const by of [undefined, 'pastor']) {
      const d = await connected();
      await onMemberUpdated(d, 'C1', ...(await demote('pastor')));
      await remove(d, 'pastor', by);
      assert.deepEqual([await holder(), d.calls.revoked], [null, ['refresh-good']]);
      const { updatedAt: _, ...said } = (await settings.get()).data()!;
      assert.deepEqual(said, { connected: false, connectorLeft: true, connectorGone: 'left' });
      assert.ok(d.sent.some((s) => s.title === 'Google 日曆已中斷連接' && s.body === '連接的人已離開教會，點一下重新連接'));
      await clearFirestore();
      await seedChurch('C1', { pastor: 'admin', other: 'admin', staff: 'staff' });
      await db.doc('users/other').set({ name: 'other', fcm: { phone: 'tok-other' } });
    }
  });

  test('left, the first try failing: tried again, it is disconnected and revoked, and the admins hear once', async () => {
    const d = await connected();
    await left('pastor');
    const down = { ...d, db: withDb({ runTransaction: async () => { throw new Error('firestore unavailable'); } }) };
    await assert.rejects(releaseCalendarIfConnector(down, 'C1', 'pastor'), /firestore unavailable/);
    assert.deepEqual([await holder(), d.calls.revoked, d.sent], [pastors, [], []]);
    assert.equal(await releaseCalendarIfConnector(d, 'C1', 'pastor'), true);
    assert.equal(await releaseCalendarIfConnector(d, 'C1', 'pastor'), false);
    assert.deepEqual([await holder(), d.calls.revoked], [null, ['refresh-good']]);
    assert.deepEqual(d.sent.map((s) => [s.tokens, s.title]), [[['tok-other'], 'Google 日曆已中斷連接']]);
  });

  test('left, what comes after unlinking failing: revoked and told all the same, as no other try would', async () => {
    const d = await connected();
    await left('pastor');
    const failing = onceUnlinked(d, async () => { throw new Error('firestore unavailable'); });
    const { result, lines } = await logged(() => releaseCalendarIfConnector(failing, 'C1', 'pastor'));
    assert.equal(result, true);
    assert.deepEqual([await holder(), d.calls.revoked, d.sent.length], [null, ['refresh-good'], 1]);
    assert.ok(lines.some((l) => l.includes('C1') && l.includes('firestore unavailable')), lines.join('\n'));
  });

  test('an admin disconnecting, what comes after unlinking failing: revoked, and said to have failed', async () => {
    const d = await connected();
    const failing = onceUnlinked(d, async () => { throw new Error('firestore unavailable'); });
    await assert.rejects(calendarDisconnect(failing, caller('pastor'), { churchId: 'C1' }), /firestore unavailable/);
    assert.deepEqual([await holder(), d.calls.revoked], [null, ['refresh-good']]);
  });

  test('tried again once another has taken it over: theirs stays', async () => {
    const d = await connected();
    await left('pastor');
    assert.equal(await takeOver(d, 'mine'), '?result=takenOver');
    d.calls.revoked.length = 0;
    assert.equal(await releaseCalendarIfConnector(d, 'C1', 'pastor'), false);
    assert.deepEqual([await holder(), d.calls.revoked, d.sent], [['other', 'refresh-mine', 'cal-1'], [], []]);
    await syncs(d);
  });

  test('tried again once they are back and an admin: a consent begun since stays, and so does what they connected since', async () => {
    const d = await connected();
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    const was = await left('pastor');
    await was.ref.set(was.data()!);
    // The states go by the clock of the tests, the rest by Firestore's.
    setNow(new Date(Date.now() + 60e3));
    d.signIn('anew', 'pastor@example.com', { role: 'owner' });
    const { url } = await calendarAuthUrl(d, caller('pastor'), { churchId: 'C1' });
    const state = new URL(url).searchParams.get('state')!;
    assert.equal(await releaseCalendarIfConnector(d, 'C1', 'pastor'), false);
    assert.equal((await db.doc(`calendarStates/${state}`).get()).exists, true);
    assert.match(await calendarCallback(d, { state, code: 'anew' }), /result=connected/);
    await pick(d);
    d.calls.revoked.length = 0;
    assert.equal(await releaseCalendarIfConnector(d, 'C1', 'pastor'), false);
    assert.deepEqual([await holder(), d.calls.revoked, d.sent], [['pastor', 'refresh-anew', 'cal-1'], [], []]);
  });

  // The old connection still there: their leaving is heard of only now.
  for (const takeOver of [false, true]) {
    test(`back and consenting again when their leaving is heard of: the old grant goes, the consent stays (takeOver ${takeOver})`, async () => {
      const d = await connected();
      const was = await left('pastor');
      await was.ref.set(was.data()!);
      // The states go by the clock of the tests, the rest by Firestore's.
      setNow(new Date(Date.now() + 60e3));
      d.signIn('anew', 'pastor@example.com', { role: 'owner' });
      const state = await begin(d, 'pastor', { takeOver });
      const others = await begin(d, 'other');
      assert.equal(await releaseCalendarIfConnector(d, 'C1', 'pastor'), true);
      assert.equal(await holder(), null);
      assert.equal((await db.doc(`calendarStates/${others}`).get()).exists, false, "another's ends with it");
      assert.match(await calendarCallback(d, { state, code: 'anew' }), /result=connected/);
      assert.deepEqual((await holder())!.slice(0, 2), ['pastor', 'refresh-anew']);
    });
  }

  test('no admin any more, disconnecting it themselves: every consent under way ends with it, theirs too', async () => {
    const d = await connected();
    // The states go by the clock of the tests, the rest by Firestore's.
    setNow(new Date(Date.now() + 60e3));
    const state = await begin(d, 'pastor');
    await demote('pastor');
    await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' });
    assert.equal((await db.doc(`calendarStates/${state}`).get()).exists, false);
  });

  test('back in the church with nothing connected since: what they had goes, as it would have at once', async () => {
    const d = await connected();
    const was = await left('pastor');
    await was.ref.set(was.data()!);
    assert.equal(await releaseCalendarIfConnector(d, 'C1', 'pastor'), true);
    assert.deepEqual([await holder(), d.calls.revoked], [null, ['refresh-good']]);
  });

  test('may disconnect it, no longer an admin: revoked, and the admins hear who did', async () => {
    const d = await connected();
    await demote('pastor');
    assert.deepEqual(await calendarDisconnect(d, caller('pastor'), { churchId: 'C1' }), {});
    assert.deepEqual([await holder(), d.calls.revoked], [null, ['refresh-good']]);
    const { updatedAt: _, ...said } = (await settings.get()).data()!;
    assert.deepEqual(said, { connected: false, connectorLeft: true, connectorGone: 'withdrew' });
    assert.deepEqual(d.sent.map((s) => [s.tokens, s.body]), [[['tok-other'], '連接的人自己中斷了，點一下重新連接']]);
    await rejectsWith(calendarDisconnect(d, caller('pastor'), { churchId: 'C1' }), 'permissionDenied');
  });

  test('nobody else who is no admin may, nor they once another has taken it over or they are out of the church', async () => {
    const d = await connected();
    for (const uid of ['editor', 'staff']) await rejectsWith(calendarDisconnect(d, caller(uid), { churchId: 'C1' }), 'permissionDenied');
    await demote('pastor');
    await takeOver(d, 'mine');
    await rejectsWith(calendarDisconnect(d, caller('pastor'), { churchId: 'C1' }), 'permissionDenied');
    await member('pastor').delete();
    await rejectsWith(calendarDisconnect(d, caller('pastor'), { churchId: 'C1' }), 'permissionDenied');
    assert.equal((await holder())![0], 'other');
  });

  test('no admin any more, sees which Google account it is and no calendar of it; others see nothing', async () => {
    const d = await connected();
    await demote('pastor');
    assert.deepEqual(await calendarList(d, caller('pastor'), { churchId: 'C1' }), { calendars: [{ id: CHURCH, name: CHURCH, primary: true }] });
    for (const uid of ['editor', 'staff']) await rejectsWith(calendarList(d, caller(uid), { churchId: 'C1' }), 'permissionDenied');
    await rejectsWith(calendarSelect(d, caller('pastor'), { churchId: 'C1', calendarId: 'cal-2', calendarName: 'x' }), 'permissionDenied');
    // Taken over as they ask: it is another's account.
    during(d, 'calendars', () => token.update({ connectedBy: 'other' }));
    await rejectsWith(calendarList(d, caller('pastor'), { churchId: 'C1' }), 'permissionDenied');
  });

  test('is said on the settings of a church connected before they were, once its calendar is read', async () => {
    const d = await connected();
    const was = (await settings.get()).get('updatedAt');
    const { connectedBy: _, ...old } = (await settings.get()).data()!;
    await settings.set(old);
    at(20);
    await syncs(d);
    assert.deepEqual([(await settings.get()).get('connectedBy'), (await settings.get()).get('updatedAt').isEqual(was)], ['pastor', true]);
  });

  test('unknown to the settings yet, removing them still disconnects it', async () => {
    const d = await connected();
    await left('pastor');
    const { connectedBy: _, ...old } = (await settings.get()).data()!;
    await settings.set(old);
    assert.equal(await releaseCalendarIfConnector(d, 'C1', 'pastor'), true);
    assert.equal(await holder(), null);
  });
});

describe('whether Google lets an account edit a calendar', () => {
  const asks = (answer: () => Response) => {
    const urls: URL[] = [];
    return { urls, can: googleApi({ now: deps.now, fetch: async (url) => (urls.push(new URL(String(url))), answer()) }).canWrite('access', 'a@b c') };
  };
  test('by the role it has there', async () => {
    for (const [accessRole, can] of [['owner', true], ['writer', true], ['writerWithoutPrivateAccess', false], ['reader', false], ['freeBusyReader', false]] as const) {
      const asked = asks(() => Response.json({ accessRole }));
      assert.equal(await asked.can, can, accessRole);
      assert.equal(asked.urls[0].pathname, '/calendar/v3/calendars/a%40b%20c/events');
    }
  });
  test('not one it does not see; any other failure is no answer', async () => {
    assert.equal(await asks(() => Response.json({ error: { errors: [{ reason: 'notFound' }] } }, { status: 404 })).can, false);
    assert.equal(await asks(() => Response.json({ error: { errors: [{ reason: 'forbidden' }] } }, { status: 403 })).can, false);
    for (const [status, reason] of [[403, 'rateLimitExceeded'], [429, 'rateLimitExceeded'], [500, 'backendError']] as const) {
      await assert.rejects(asks(() => Response.json({ error: { errors: [{ reason }] } }, { status })).can, /google/, reason);
    }
  });
});

describe('Google refusing to revoke a grant', () => {
  for (const [status, answer, says] of [
    [400, { error: 'invalid_token', error_description: 'refresh-good is expired or revoked' }, 'google 400: invalid_token'],
    [503, 'refresh-good: backend error', 'google 503'],
  ] as const) {
    test(`${status}: logged without the token, and disconnected all the same`, async () => {
      const d = await connected();
      const { revoke } = googleApi({ now: deps.now, fetch: async () => (typeof answer === 'string' ? new Response(answer, { status }) : Response.json(answer, { status })) });
      d.google.revoke = revoke;
      const { result, lines } = await logged(() => calendarDisconnect(d, caller('pastor'), { churchId: 'C1' }));
      assert.deepEqual([result, await holder()], [{}, null]);
      assert.ok(lines.some((l) => l.includes('C1') && l.includes(says)), lines.join('\n'));
      assert.ok(!lines.some((l) => l.includes('refresh-good')), lines.join('\n'));
    });
  }
});

/** What [run] gives, and the lines it logs. */
async function logged<T>(run: () => Promise<T>) {
  const lines: string[] = [];
  const saved = { warn: console.warn, error: console.error, info: console.info };
  for (const level of ['warn', 'error', 'info'] as const) console[level] = (...args: unknown[]) => void lines.push(args.map((a) => inspect(a)).join(' '));
  try {
    return { result: await run(), lines };
  } finally {
    Object.assign(console, saved);
  }
}
