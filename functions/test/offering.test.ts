import { FieldValue } from 'firebase-admin/firestore';
import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { fillOffering, readOffering, remindOffering, sendOfferingReminders } from '../src/offering.js';
import { caller, clearFirestore, db, deps, fakePush, rejectsWith, seedChurch, setNow } from './support.js';

// Sunday 2026-10-18, evening.
const today = '2026-10-18';
const key = 'service:sunday';

async function church(extra: Record<string, unknown> = { offeringSince: '2026-10-01' }) {
  await seedChurch('C1', { pastor: 'admin', office: 'staff', filler: 'staff', plain: 'staff', money: 'staff' }, extra);
  await db.doc('churches/C1/settings/offering').set({
    categories: [{ id: 'a', name: '十一奉獻', order: 0 }, { id: 'b', name: '感恩', order: 1 }],
    currency: 'TWD',
    finance: ['money'],
    officeSees: false,
  });
  await db.doc(`churches/C1/offerings/${key}`).set({ fillers: ['filler'] });
}

const fill = (uid: string, extra: Record<string, unknown> = {}) =>
  fillOffering(deps, caller(uid), { churchId: 'C1', key, day: today, amounts: { a: 1000, b: 250 }, ...extra });

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-10-18T21:00:00+08:00'));
});

describe('fillOffering', () => {
  test('a filler writes the amounts and an amount-free marker', async () => {
    await church();
    await fill('filler', { confirmedBy: '王弟兄' });
    const day = (await db.doc(`churches/C1/offerings/${key}/days/${today}`).get()).data()!;
    assert.deepEqual(day.amounts, { a: 1000, b: 250 });
    assert.equal(day.confirmedBy, '王弟兄');
    assert.equal(day.by, 'filler');
    const marker = (await db.doc(`churches/C1/offerings/${key}/filled/${today}`).get()).data()!;
    assert.equal(marker.by, 'filler');
    assert.equal(marker.amounts, undefined);
  });

  test('一次沒收奉獻 is recorded as none', async () => {
    await church();
    await fillOffering(deps, caller('filler'), { churchId: 'C1', key, day: today, none: true });
    const marker = (await db.doc(`churches/C1/offerings/${key}/filled/${today}`).get()).data()!;
    assert.equal(marker.none, true);
  });

  test('a viewer (財務) may fill any past day, a filler only this week', async () => {
    await church();
    await fill('money', { day: '2026-09-01' });
    await rejectsWith(fill('filler', { day: '2026-09-01' }), 'permissionDenied');
    await rejectsWith(fill('filler', { day: '2026-10-25' }), 'permissionDenied');
  });

  test('admin, 牧者, 財務 and 行政 may fill, whether 行政 sees or not; others never', async () => {
    await church();
    await fill('pastor');
    await fill('money');
    await rejectsWith(fill('plain'), 'permissionDenied');
    await rejectsWith(fill('office'), 'permissionDenied');
    await db.doc('churches/C1/members/office').update({ groups: ['roster-editors'] });
    await fill('office', { day: '2026-10-16' });
    await db.doc('churches/C1/settings/offering').update({ officeSees: true });
    await fill('office', { day: '2026-09-01' });
  });

  test('行政 not seeing the amounts fills like a filler: this week, and her own only', async () => {
    await church();
    await db.doc('churches/C1/members/office').update({ groups: ['roster-editors'] });
    await rejectsWith(fill('office', { day: '2026-09-01' }), 'permissionDenied');
    await fill('money');
    await rejectsWith(fill('office'), 'permissionDenied');
  });

  test('a filler never touches the day another filled: not its amounts, not none, not clear', async () => {
    await church();
    await fill('money', { amounts: { a: 9000 } });
    await rejectsWith(fill('filler'), 'permissionDenied');
    await rejectsWith(fill('filler', { amounts: undefined, none: true }), 'permissionDenied');
    await rejectsWith(fill('filler', { amounts: undefined, clear: true }), 'permissionDenied');
    const day = (await db.doc(`churches/C1/offerings/${key}/days/${today}`).get()).data()!;
    assert.deepEqual(day.amounts, { a: 9000 });
    assert.equal((await db.doc(`churches/C1/offerings/${key}/filled/${today}`).get()).exists, true);
    // Her own she changes, and a day nobody filled.
    await fill('filler', { day: '2026-10-17' });
    await fill('filler', { day: '2026-10-17', amounts: { a: 1 } });
  });

  test('a viewer changes what a filler filled', async () => {
    await church();
    await fill('filler');
    await fill('money', { amounts: { a: 5 } });
    assert.deepEqual((await db.doc(`churches/C1/offerings/${key}/days/${today}`).get()).get('amounts'), { a: 5 });
  });

  test('saving at the same time: a filler never overwrites what 財務 filled in the same moment', async () => {
    await church();
    const days = ['2026-10-12', '2026-10-13', '2026-10-14', '2026-10-15', '2026-10-16', '2026-10-17', today];
    for (let round = 0; round < 3; round++) {
      await Promise.allSettled(days.flatMap((day) => [
        fill('filler', { day, amounts: { a: 1 } }),
        fill('money', { day, amounts: { a: 5 } }),
      ]));
      for (const day of days) {
        const d = (await db.doc(`churches/C1/offerings/${key}/days/${day}`).get()).data()!;
        assert.equal(d.by, 'money', day);
        assert.deepEqual(d.amounts, { a: 5 }, day);
        await fillOffering(deps, caller('money'), { churchId: 'C1', key, day, clear: true });
      }
    }
  });

  test('fails when the church has not turned 奉獻統計 on', async () => {
    await church({});
    await rejectsWith(fill('filler'), 'unknown');
  });

  test('rejects an unknown category, a negative or too large amount, a long 確認的人', async () => {
    await church();
    await rejectsWith(fill('filler', { amounts: { zzz: 1 } }), 'unknown');
    await rejectsWith(fill('filler', { amounts: { a: -1 } }), 'unknown');
    await rejectsWith(fill('filler', { amounts: { a: 1e12 + 1 } }), 'unknown');
    await rejectsWith(fill('filler', { amounts: { a: 1.5 } }), 'unknown');
    await rejectsWith(fill('filler', { confirmedBy: 'x'.repeat(41) }), 'unknown');
  });

  test('clear removes both the amounts and the marker', async () => {
    await church();
    await fill('filler');
    await fillOffering(deps, caller('filler'), { churchId: 'C1', key, day: today, clear: true });
    assert.equal((await db.doc(`churches/C1/offerings/${key}/days/${today}`).get()).exists, false);
    assert.equal((await db.doc(`churches/C1/offerings/${key}/filled/${today}`).get()).exists, false);
  });
});

describe('readOffering', () => {
  const read = (uid: string, k = key) => readOffering(deps, caller(uid), { churchId: 'C1', key: k });

  test('a filler reads back what is filled in for this week, and no other week', async () => {
    await church();
    await fill('filler', { confirmedBy: '王弟兄' });
    await fill('money', { day: '2026-10-11' });
    const { days } = await read('filler');
    assert.deepEqual(days, [{ day: today, amounts: { a: 1000, b: 250 }, none: false, confirmedBy: '王弟兄' }]);
  });

  test('a filler reads her own days only, a viewer every day of the week', async () => {
    await church();
    await fill('money', { amounts: { a: 9000 } });
    await fill('filler', { day: '2026-10-17' });
    assert.deepEqual((await read('filler')).days.map((d) => d.day), ['2026-10-17']);
    assert.deepEqual((await read('money')).days.map((d) => d.day).sort(), ['2026-10-17', today]);
  });

  test('a day marked none comes back as none', async () => {
    await church();
    await fillOffering(deps, caller('filler'), { churchId: 'C1', key, day: today, none: true });
    assert.deepEqual((await read('filler')).days, [{ day: today, amounts: {}, none: true, confirmedBy: '' }]);
  });

  test('refused to one who neither fills nor sees', async () => {
    await church();
    await rejectsWith(read('plain'), 'permissionDenied');
    await rejectsWith(read('filler', 'service:youth'), 'permissionDenied');
  });
});

describe('fillOffering and a deleted type', () => {
  test('a type taken away (removed) takes no new amount, but the day that had it keeps it', async () => {
    await church();
    await db.doc('churches/C1/settings/offering').update({
      categories: [{ id: 'a', name: '十一奉獻', order: 0 }, { id: 'b', name: '感恩', order: 1, removed: true }],
    });
    await rejectsWith(fill('filler'), 'unknown');
    await fill('filler', { amounts: { a: 5 } });
    await db.doc(`churches/C1/offerings/${key}/days/${today}`).update({ amounts: { a: 5, b: 7 } });
    await fill('filler', { amounts: { a: 6, b: 7 } });
    assert.deepEqual((await db.doc(`churches/C1/offerings/${key}/days/${today}`).get()).get('amounts'), { a: 6, b: 7 });
  });
});

describe('奉獻提醒', () => {
  const appUrl = 'https://app.example';
  const sundayEvening = () => new Date('2026-10-18T21:00:00+08:00');

  async function remindable() {
    await church();
    await db.doc('churches/C1/settings/services').set({
      services: [{ id: 'sunday', name: '主日崇拜', weekday: 7, duties: [] }],
      ids: ['sunday'],
    });
    for (const uid of ['filler', 'money', 'pastor']) await db.doc(`users/${uid}`).set({ fcm: { phone: `tok-${uid}` } });
    // A service met on a day it has a roster.
    await db.doc('churches/C1/rosters/2026-10-18_sunday').set({ type: 'sunday', dateKey: '2026-10-18', duties: [] });
  }

  // 奉獻統計 at that meeting's 填寫; an older app lands on the page itself.
  const opens = `/c/C1?to=${encodeURIComponent('/me/offering?fill=service:sunday&day=2026-10-18')}`;

  test('at 21:00 those who fill a service that met today are asked, once, and the link opens 奉獻統計', async () => {
    await remindable();
    const { sent, messaging } = fakePush();
    assert.equal(await sendOfferingReminders({ db, messaging, now: sundayEvening, appUrl }), 1);
    assert.deepEqual(sent.map((s) => [s.tokens, s.title, s.body, s.link]), [
      [['tok-filler'], '填寫奉獻', '「主日崇拜」10/18（週日）的奉獻記了多少？', opens],
    ]);
    assert.equal(await sendOfferingReminders({ db, messaging, now: () => new Date('2026-10-18T22:00:00+08:00'), appUrl }), 0);
  });

  test('not when it is filled in, or the church has it off, or no filler is named', async () => {
    await remindable();
    const { messaging } = fakePush();
    await fill('filler');
    assert.equal(await sendOfferingReminders({ db, messaging, now: sundayEvening, appUrl }), 0);
    await db.doc(`churches/C1/offerings/${key}/filled/${today}`).delete();
    await db.doc(`churches/C1/offerings/${key}`).set({ fillers: [] });
    assert.equal(await sendOfferingReminders({ db, messaging, now: sundayEvening, appUrl }), 0);
    await db.doc(`churches/C1/offerings/${key}`).set({ fillers: ['filler'] });
    await db.doc('churches/C1').update({ offeringSince: FieldValue.delete() });
    assert.equal(await sendOfferingReminders({ db, messaging, now: sundayEvening, appUrl }), 0);
  });

  test('not while the service has its own 奉獻統計 off, on the day or the day after; its 人數統計 is its own', async () => {
    await remindable();
    const { sent, messaging } = fakePush();
    const nextDay = () => new Date('2026-10-19T21:00:00+08:00');
    await db.doc(`churches/C1/attendance/${key}`).set({ pauses: [{ from: '2026-10-01', until: '9999-12-31' }] });
    await db.doc(`churches/C1/offerings/${key}`).set({ pauses: [{ from: today, until: '9999-12-31' }] }, { merge: true });
    assert.equal(await sendOfferingReminders({ db, messaging, now: sundayEvening, appUrl }), 0);
    assert.equal(await sendOfferingReminders({ db, messaging, now: nextDay, appUrl }), 0);
    // On again the day after: the Sunday it was off stays unasked.
    await db.doc(`churches/C1/offerings/${key}`).set({ pauses: [{ from: today, until: '2026-10-19' }] }, { merge: true });
    assert.equal(await sendOfferingReminders({ db, messaging, now: nextDay, appUrl }), 0);
    await db.doc(`churches/C1/offerings/${key}`).set({ pauses: [] }, { merge: true });
    assert.equal(await sendOfferingReminders({ db, messaging, now: nextDay, appUrl }), 1);
    assert.equal(sent.length, 1);
  });

  test('the day after, still unfilled, once more; and not on a day it did not meet', async () => {
    await remindable();
    const { sent, messaging } = fakePush();
    assert.equal(await sendOfferingReminders({ db, messaging, now: () => new Date('2026-10-19T21:00:00+08:00'), appUrl }), 1);
    assert.deepEqual(sent.map((s) => s.body), ['「主日崇拜」10/18（週日）的奉獻還沒填']);
    assert.equal(await sendOfferingReminders({ db, messaging, now: () => new Date('2026-10-20T21:00:00+08:00'), appUrl }), 0);
  });

  test('one who muted 奉獻提醒 gets it in the list only', async () => {
    await remindable();
    await db.doc('churches/C1/members/filler').update({ 'notificationPrefs.muted': ['offering'] });
    const { sent, messaging } = fakePush();
    await sendOfferingReminders({ db, messaging, now: sundayEvening, appUrl });
    assert.equal(sent.length, 0);
  });

  // Tuesday: 主日崇拜 of 10/18 is not filled in yet.
  const tuesday = '2026-10-20T09:00:00+08:00';
  const remind = (messaging: never, who: string, { iso = tuesday, ...data }: Record<string, unknown> = {}) =>
    remindOffering({ ...deps, now: () => new Date(iso as string), messaging, appUrl }, caller(who), {
      churchId: 'C1', key, day: today, ...data,
    });

  test('提醒: who fills it in is told once a day, whoever presses it', async () => {
    await remindable();
    await db.doc('churches/C1/members/office').update({ groups: ['roster-editors'] });
    const { sent, messaging } = fakePush();
    assert.deepEqual(await remind(messaging as never, 'pastor'), { people: 1 });
    assert.deepEqual(sent.map((s) => [s.tokens, s.title, s.body, s.link]), [
      [['tok-filler'], '填寫奉獻', '「主日崇拜」10/18（週日）的奉獻還沒填', opens],
    ]);
    const again = await rejectsWith(remind(messaging as never, 'office', { iso: '2026-10-20T18:00:00+08:00' }), 'unknown');
    assert.equal((again as { details: { detail: string } }).details.detail, 'remindedToday');
    assert.equal(sent.length, 1);
    assert.deepEqual(await remind(messaging as never, 'office', { iso: '2026-10-21T09:00:00+08:00' }), { people: 1 });
    assert.equal((await db.doc(`churches/C1/offeringAsks/${key}`).get()).get('by'), 'office');
  });

  test('提醒: admins, 行政 and who see the amounts press it; a filler and any other 同工 do not', async () => {
    await remindable();
    const { sent, messaging } = fakePush();
    await rejectsWith(remind(messaging as never, 'filler'), 'permissionDenied');
    await rejectsWith(remind(messaging as never, 'plain'), 'permissionDenied');
    await rejectsWith(remind(messaging as never, 'office'), 'permissionDenied');
    assert.equal(sent.length, 0);
    assert.deepEqual(await remind(messaging as never, 'money'), { people: 1 });
  });

  test('提醒 pressed twice at once goes out once', async () => {
    await remindable();
    const { sent, messaging } = fakePush();
    const got = await Promise.allSettled([remind(messaging as never, 'pastor'), remind(messaging as never, 'money')]);
    assert.deepEqual(got.map((r) => r.status).sort(), ['fulfilled', 'rejected']);
    assert.equal(sent.length, 1);
  });

  test("提醒: not who presses it; with nobody else to tell, the day's is not used up", async () => {
    await remindable();
    await db.doc(`churches/C1/offerings/${key}`).set({ fillers: ['money', 'gone'] });
    const { sent, messaging } = fakePush();
    assert.deepEqual(await remind(messaging as never, 'money'), { people: 0 });
    assert.equal((await db.doc(`churches/C1/offeringAsks/${key}`).get()).exists, false);
    assert.deepEqual(await remind(messaging as never, 'pastor'), { people: 1 });
    assert.deepEqual(sent.map((s) => s.tokens), [['tok-money']]);
  });

  test('提醒: the sixth day back who fills in is still told; the seventh, when she no longer may, nobody is, and it says so', async () => {
    await remindable();
    const { sent, messaging } = fakePush();
    assert.deepEqual(await remind(messaging as never, 'pastor', { iso: '2026-10-24T09:00:00+08:00' }), { people: 1 });
    assert.deepEqual(await remind(messaging as never, 'pastor', { iso: '2026-10-25T09:00:00+08:00' }), { people: 0, late: true });
    assert.equal(sent.length, 1);
    assert.equal((await db.doc(`churches/C1/offeringAsks/${key}`).get()).get('on'), '2026-10-24', 'the day\'s 提醒 is not used up');
    await db.doc(`churches/C1/offerings/${key}`).set({ fillers: [] });
    assert.deepEqual(await remind(messaging as never, 'pastor', { iso: '2026-10-25T09:00:00+08:00' }), { people: 0 }, 'nobody named is another matter');
  });

  test('提醒: later than that, only who fills in and sees the amounts is told, 財務 or 牧者', async () => {
    await remindable();
    await db.doc('churches/C1/members/plain').update({ groups: ['pastors'], identities: [{ kind: 'pastor' }] });
    await db.doc('users/plain').set({ fcm: { phone: 'tok-plain' } });
    await db.doc(`churches/C1/offerings/${key}`).set({ fillers: ['filler', 'money', 'plain'] });
    const { sent, messaging } = fakePush();
    assert.deepEqual(await remind(messaging as never, 'pastor', { iso: '2026-10-25T09:00:00+08:00' }), { people: 2 });
    assert.deepEqual(sent.flatMap((s) => s.tokens).sort(), ['tok-money', 'tok-plain']);
  });

  test('提醒: not for a day the service had its own 奉獻統計 off; what was missed may still be filled in', async () => {
    await remindable();
    const { sent, messaging } = fakePush();
    await db.doc(`churches/C1/offerings/${key}`).set({ pauses: [{ from: today, until: '9999-12-31' }] }, { merge: true });
    await rejectsWith(remind(messaging as never, 'pastor'), 'conflict');
    assert.equal(sent.length, 0);
    await fill('filler');
    assert.equal((await db.doc(`churches/C1/offerings/${key}/filled/${today}`).get()).exists, true);
  });

  test('提醒: not once filled in, nor a day it did not meet or yet to come, nor with 奉獻統計 off', async () => {
    await remindable();
    const { sent, messaging } = fakePush();
    await rejectsWith(remind(messaging as never, 'pastor', { day: '2026-10-11' }), 'conflict');
    await rejectsWith(remind(messaging as never, 'pastor', { day: '2026-10-25' }), 'unknown');
    await rejectsWith(remind(messaging as never, 'pastor', { key: 'small:joy' }), 'unknown');
    await rejectsWith(remind(messaging as never, 'pastor', { amounts: { a: 1 } }), 'unknown');
    await fill('filler');
    await rejectsWith(remind(messaging as never, 'pastor'), 'conflict');
    await db.doc(`churches/C1/offerings/${key}/filled/${today}`).delete();
    await db.doc('churches/C1').update({ offeringSince: FieldValue.delete() });
    await rejectsWith(remind(messaging as never, 'pastor'), 'unknown');
    assert.equal(sent.length, 0);
  });
});
