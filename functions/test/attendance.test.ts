import { FieldValue } from 'firebase-admin/firestore';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { beforeEach, describe, test } from 'node:test';

import {
  attendanceDayOf, fillAttendanceByDuty, fillAttendanceTogether, remindAttendance, sendAttendanceReminders,
} from '../src/attendance.js';
import { setGroupMember } from '../src/groupMembers.js';
import { editSmallGroup } from '../src/smallGroups.js';
import { actsOf, caller, clearFirestore, db, deps, fakePush, rejectsWith, seedChurch } from './support.js';

const appUrl = 'https://app.example';

// Sunday 2026-10-18; 主日崇拜 meets on Sundays, 喜樂小組 on Fridays every
// other week from 10/2.
const sundayEvening = () => new Date('2026-10-18T21:00:00+08:00');

async function church(extra: Record<string, unknown> = { attendanceSince: '2026-10-01' }) {
  await seedChurch('C1', { pastor: 'admin', sundayLead: 'staff', joyLead: 'staff', mei: 'staff', hao: 'staff', youthLead: 'staff' }, extra);
  await db.doc('churches/C1/settings/services').set({
    services: [
      { id: 'sunday', name: '主日崇拜', weekday: 7, duties: ['司琴'] },
      { id: 'youth', name: '青年崇拜', weekday: 6, duties: [] },
    ],
    ids: ['sunday', 'youth'],
  });
  await db.doc('churches/C1/members/sundayLead').update({ leadTypes: ['sunday'], identities: [{ kind: 'lead', service: 'sunday' }] });
  await db.doc('churches/C1/members/youthLead').update({ leadTypes: ['youth'], identities: [{ kind: 'lead', service: 'youth' }] });
  for (const uid of ['sundayLead', 'joyLead', 'mei', 'pastor']) await db.doc(`users/${uid}`).set({ fcm: { phone: `tok-${uid}` } });
}

/** 喜樂小組, opened by 主日崇拜's 負責人, led by joyLead. */
async function joy() {
  const { id } = await editSmallGroup(deps, caller('sundayLead'), {
    churchId: 'C1', op: 'save', group: { name: '喜樂小組', service: 'sunday', weekday: 5, every: 2, startsOn: '2026-10-02' }, leads: ['joyLead'],
  });
  return id;
}

const roster = (day: string) => db.doc(`churches/C1/rosters/${day}_sunday`).set({ type: 'sunday', dateKey: day, duties: [] });

beforeEach(clearFirestore);

/** The rows app/test/domain/attendance_extras_test.dart and firestore-tests/rules.test.js run too. */
const days = JSON.parse(readFileSync(new URL('../../testdata/attendance_day.json', import.meta.url), 'utf8')).days as {
  why: string; day: Record<string, unknown>; valid: boolean;
}[];

/** A row's day, its note spelled out. */
const dayOf = (d: Record<string, unknown>) => {
  const note = d.note as { repeat: string; times: number } | string | undefined;
  return typeof note === 'object' ? { ...d, note: note.repeat.repeat(note.times) } : d;
};

describe('attendanceDayOf (testdata/attendance_day.json)', () => {
  for (const r of days) {
    test(r.why, () => {
      const parse = () => attendanceDayOf(dayOf(r.day));
      if (r.valid) parse();
      else assert.throws(parse, (e: { code?: string; details?: { reason?: string } }) =>
        e.code === 'invalid-argument' && e.details?.reason === 'unknown');
    });
  }

  test('what is kept: the note trimmed, left out when blank, and 新朋友 and 決志 only when told', () => {
    assert.deepEqual(attendanceDayOf({ count: 30, note: ' 多一些 ', newcomers: 3, decisions: 0 }),
      { count: 30, note: '多一些', newcomers: 3, decisions: 0 });
    assert.deepEqual(attendanceDayOf({ count: 30, note: '  ' }), { count: 30 });
    assert.deepEqual(attendanceDayOf({ none: true, note: '' }), { none: true });
  });

  test('這次沒聚會 has no note, not even a blank one; and none is true or left out', () => {
    assert.throws(() => attendanceDayOf({ none: true, note: ' ' }));
    assert.throws(() => attendanceDayOf({ none: false, count: 3 }));
    assert.throws(() => attendanceDayOf({ count: 3, newcomers: null }));
  });
});

describe('小組 (#85)', () => {
  test("a service's 負責人 opens one in it and names its 小組長, who gets the 身分", async () => {
    await church();
    const id = await joy();
    const g = await db.doc(`churches/C1/smallGroups/${id}`).get();
    assert.deepEqual(g.data(), { name: '喜樂小組', service: 'sunday', weekday: 5, every: 2, startsOn: '2026-10-02' });
    assert.deepEqual((await db.doc('churches/C1/settings/smallGroups').get()).get('ids'), [id]);
    const lead = await db.doc('churches/C1/members/joyLead').get();
    assert.deepEqual(lead.get('identities'), [{ kind: 'lead', smallGroup: id }]);
    assert.deepEqual(lead.get('leadSmallGroups'), [id]);
    assert.deepEqual(lead.get('smallGroups'), [id], '小組長 is one of its 組員 (2026-12-08)');
  });

  test('another 小組長 named takes the place; an admin keeps 管理員 when named', async () => {
    await church();
    const id = await joy();
    await editSmallGroup(deps, caller('pastor'), {
      churchId: 'C1', op: 'save', group: { id, name: '喜樂', service: 'sunday' }, leads: ['pastor'],
    });
    assert.deepEqual((await db.doc('churches/C1/members/joyLead').get()).get('identities'), []);
    assert.deepEqual((await db.doc('churches/C1/members/joyLead').get()).get('leadSmallGroups'), []);
    assert.deepEqual((await db.doc('churches/C1/members/pastor').get()).get('identities'), [{ kind: 'admin' }, { kind: 'lead', smallGroup: id }]);
    assert.deepEqual((await db.doc(`churches/C1/smallGroups/${id}`).get()).data(), { name: '喜樂', service: 'sunday' });
  });

  test('named 小組長, someone whose doc is from before 身分 keeps leading what it says', async () => {
    await church();
    await db.doc('churches/C1/members/mei').update({ leadTypes: ['youth'], identities: FieldValue.delete() });
    const { id } = await editSmallGroup(deps, caller('sundayLead'), {
      churchId: 'C1', op: 'save', group: { name: '喜樂小組', service: 'sunday' }, leads: ['mei'],
    });
    const mei = await db.doc('churches/C1/members/mei').get();
    assert.deepEqual(mei.get('leadTypes'), ['youth']);
    assert.deepEqual(mei.get('identities'), [{ kind: 'lead', service: 'youth' }, { kind: 'lead', smallGroup: id }]);
  });

  test('a change saying what it was made over is refused once that changed: an undo overwrites no one', async () => {
    await church();
    const id = await joy();
    const shown = { id, name: '喜樂小組', service: 'sunday', weekday: 5, every: 2, startsOn: '2026-10-02' };
    const save = (group: object, more: object = {}) =>
      editSmallGroup(deps, caller('sundayLead'), { churchId: 'C1', op: 'save', group, ...more });
    await save({ ...shown, name: '喜樂' }, { before: shown });
    await rejectsWith(save({ ...shown, weekday: 6, startsOn: '2026-10-03' }, { before: shown }), 'conflict');
    await rejectsWith(save({ ...shown, name: '喜樂' }, { leads: [], leadsBefore: ['someoneElse'] }), 'conflict');
    await save({ ...shown, name: '喜樂' }, { leads: [], leadsBefore: ['joyLead'] });
    assert.deepEqual((await db.doc('churches/C1/members/joyLead').get()).get('leadSmallGroups'), []);
  });

  test("not in another service, nor by its 小組長 or anyone leading nothing", async () => {
    await church();
    const id = await joy();
    const save = (who: string, service = 'sunday') =>
      editSmallGroup(deps, caller(who), { churchId: 'C1', op: 'save', group: { id, name: '喜樂', service } });
    await rejectsWith(save('youthLead'), 'permissionDenied');
    await rejectsWith(save('sundayLead', 'youth'), 'permissionDenied');
    await rejectsWith(save('joyLead'), 'permissionDenied');
    await rejectsWith(
      editSmallGroup(deps, caller('mei'), { churchId: 'C1', op: 'save', group: { name: '平安', service: 'sunday' } }),
      'permissionDenied',
    );
    await rejectsWith(
      editSmallGroup(deps, caller('pastor'), { churchId: 'C1', op: 'save', group: { name: '平安', service: 'gone' } }),
      'unknown',
    );
    // It starts on a day it meets.
    await rejectsWith(
      editSmallGroup(deps, caller('pastor'), {
        churchId: 'C1', op: 'save', group: { name: '平安', service: 'sunday', weekday: 5, startsOn: '2026-10-04' },
      }),
      'unknown',
    );
    // On a day there is: 2/30 is not taken for 3/2, a Monday.
    await rejectsWith(
      editSmallGroup(deps, caller('pastor'), {
        churchId: 'C1', op: 'save', group: { name: '平安', service: 'sunday', weekday: 1, startsOn: '2026-02-30' },
      }),
      'unknown',
    );
  });

  test("a service's 負責人 puts its 小組 in order; saving one keeps its place, and an older app's undo still works", async () => {
    await church();
    const id = await joy();
    const { id: peace } = await editSmallGroup(deps, caller('sundayLead'), {
      churchId: 'C1', op: 'save', group: { name: '平安小組', service: 'sunday' },
    });
    const order = (who: string, ids: string[], service = 'sunday') =>
      editSmallGroup(deps, caller(who), { churchId: 'C1', op: 'order', service, ids });
    await order('sundayLead', [peace, id]);
    const at = async (g: string) => (await db.doc(`churches/C1/smallGroups/${g}`).get()).get('order');
    assert.deepEqual([await at(peace), await at(id)], [0, 1]);

    const shown = { id, name: '喜樂小組', service: 'sunday', weekday: 5, every: 2, startsOn: '2026-10-02' };
    await editSmallGroup(deps, caller('sundayLead'), { churchId: 'C1', op: 'save', group: { ...shown, name: '喜樂' }, before: shown });
    assert.equal(await at(id), 1, 'kept; and `before`, without it, is no conflict');
    await editSmallGroup(deps, caller('joyLead'), { churchId: 'C1', op: 'save', group: { ...shown, name: '喜樂', weekday: 3, startsOn: null } });
    assert.equal(await at(id), 1, 'its 小組長 setting when it meets keeps it too');

    await rejectsWith(order('joyLead', [id, peace]), 'permissionDenied');
    await rejectsWith(order('youthLead', [id, peace]), 'permissionDenied');
    await rejectsWith(order('sundayLead', [id]), 'conflict');
    await rejectsWith(order('sundayLead', [id, peace, 'gone']), 'conflict');
    await rejectsWith(order('sundayLead', [id, id]), 'conflict');
    await rejectsWith(order('sundayLead', 'nope' as unknown as string[]), 'unknown');
    await editSmallGroup(deps, caller('pastor'), { churchId: 'C1', op: 'save', group: { id: peace, name: '平安小組', service: 'youth' } });
    assert.equal(await at(peace), undefined, 'moved to another service: last there');
  });

  test('its 小組長 sets when it meets, and nothing else', async () => {
    await church();
    const id = await joy();
    await editSmallGroup(deps, caller('joyLead'), {
      churchId: 'C1', op: 'save', group: { id, name: '喜樂小組', service: 'sunday', weekday: 3, every: 1 },
    });
    assert.equal((await db.doc(`churches/C1/smallGroups/${id}`).get()).get('weekday'), 3);
    await rejectsWith(
      editSmallGroup(deps, caller('joyLead'), { churchId: 'C1', op: 'save', group: { id, name: '大喜樂', service: 'sunday' } }),
      'permissionDenied',
    );
    await rejectsWith(
      editSmallGroup(deps, caller('joyLead'), { churchId: 'C1', op: 'save', group: { id, name: '喜樂小組', service: 'sunday' }, leads: ['mei'] }),
      'permissionDenied',
    );
  });

  test('its 小組長 adds and takes out a 同工; closing it takes it off everyone, its 人數 kept', async () => {
    await church();
    const id = await joy();
    await setGroupMember(deps, caller('joyLead'), { churchId: 'C1', uid: 'mei', smallGroup: id, member: true });
    assert.deepEqual((await db.doc('churches/C1/members/mei').get()).get('smallGroups'), [id]);
    await rejectsWith(
      setGroupMember(deps, caller('youthLead'), { churchId: 'C1', uid: 'mei', smallGroup: id, member: false }),
      'permissionDenied',
    );
    await db.doc(`churches/C1/attendance/small:${id}/days/2026-10-16`).set({ count: 8 });
    await editSmallGroup(deps, caller('sundayLead'), { churchId: 'C1', op: 'delete', id });
    assert.equal((await db.doc(`churches/C1/smallGroups/${id}`).get()).exists, false);
    assert.deepEqual((await db.doc('churches/C1/members/mei').get()).get('smallGroups'), []);
    assert.deepEqual((await db.doc('churches/C1/members/joyLead').get()).get('leadSmallGroups'), []);
    assert.equal((await db.doc(`churches/C1/attendance/small:${id}/days/2026-10-16`).get()).get('count'), 8);
    await rejectsWith(
      setGroupMember(deps, caller('joyLead'), { churchId: 'C1', uid: 'mei', smallGroup: id, member: true }),
      'permissionDenied',
    );
  });
});

describe('加入小組的紀錄', () => {
  test('a 小組長 adding several 同工 is one person who did it, not the ones added', async () => {
    await church();
    const id = await joy();
    await setGroupMember(deps, caller('joyLead'), { churchId: 'C1', uid: 'mei', smallGroup: id, member: true });
    await setGroupMember(deps, caller('joyLead'), { churchId: 'C1', uid: 'hao', smallGroup: id, member: true });
    assert.deepEqual(await actsOf('joyLead'), { joinGroup: ['C1'] });
    assert.deepEqual(await actsOf('mei'), {});
    assert.deepEqual(await actsOf('hao'), {});
  });

  test('taking one out, or a refused add, is not recorded', async () => {
    await church();
    const id = await joy();
    await setGroupMember(deps, caller('joyLead'), { churchId: 'C1', uid: 'mei', smallGroup: id, member: true });
    await db.collectionGroup('people').get().then((all) => Promise.all(all.docs.map((d) => d.ref.delete())));
    await setGroupMember(deps, caller('joyLead'), { churchId: 'C1', uid: 'mei', smallGroup: id, member: false });
    await rejectsWith(setGroupMember(deps, caller('youthLead'), { churchId: 'C1', uid: 'mei', smallGroup: id, member: true }), 'permissionDenied');
    assert.deepEqual(await actsOf('joyLead'), {});
    assert.deepEqual(await actsOf('youthLead'), {});
  });
});

describe('人數統計 reminders (#85)', () => {
  test("at 21:00 the 負責人 of a service that met today are asked, once", async () => {
    await church();
    await roster('2026-10-18');
    const { sent, messaging } = fakePush();
    assert.equal(await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl }), 1);
    assert.deepEqual(sent.map((s) => [s.tokens, s.title, s.body]), [
      [['tok-sundayLead'], '填寫人數', '「主日崇拜」10/18（週日）的聚會有幾個人？'],
    ]);
    // An hour later, nobody again.
    assert.equal(await sendAttendanceReminders({ db, messaging, now: () => new Date('2026-10-18T22:00:00+08:00'), appUrl }), 0);
  });

  test('a service on several weekdays asks on each of them with a roster', async () => {
    await church();
    await db.doc('churches/C1/settings/services').update({
      services: [{ id: 'sunday', name: '主日崇拜', weekday: 3, weekdays: [3, 7], duties: ['司琴'] }],
    });
    await roster('2026-10-14');
    await roster('2026-10-18');
    const { sent, messaging } = fakePush();
    assert.equal(await sendAttendanceReminders({ db, messaging, now: () => new Date('2026-10-14T21:00:00+08:00'), appUrl }), 1);
    assert.equal(await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl }), 1);
    assert.deepEqual(sent.map((s) => s.tokens), [['tok-sundayLead'], ['tok-sundayLead']]);
  });

  test("not its 牧者, who only sees them", async () => {
    await church();
    await db.doc('churches/C1/members/mei').update({ leadTypes: ['sunday'], identities: [{ kind: 'pastor', services: ['sunday'] }] });
    await roster('2026-10-18');
    const { sent, messaging } = fakePush();
    await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
    assert.deepEqual(sent.map((s) => s.tokens), [['tok-sundayLead']]);
  });

  test('a 小組 on its week is asked of its 小組長; not on the weeks between', async () => {
    await church();
    await joy();
    const { sent, messaging } = fakePush();
    await sendAttendanceReminders({ db, messaging, now: () => new Date('2026-10-16T21:00:00+08:00'), appUrl });
    assert.deepEqual(sent.map((s) => s.tokens), [['tok-joyLead']]);
    await sendAttendanceReminders({ db, messaging, now: () => new Date('2026-10-09T21:00:00+08:00'), appUrl });
    assert.equal(sent.length, 1);
  });

  test("a deleted service's 小組 are asked nothing: they went with it", async () => {
    await church();
    await joy();
    await db.doc('churches/C1/settings/services').update({ services: [] });
    const { sent, messaging } = fakePush();
    await sendAttendanceReminders({ db, messaging, now: () => new Date('2026-10-16T21:00:00+08:00'), appUrl });
    assert.equal(sent.length, 0);
  });

  test('nobody is asked once someone filled it in, marked 這次沒聚會, or paused it', async () => {
    await church();
    await roster('2026-10-18');
    const { sent, messaging } = fakePush();
    await db.doc('churches/C1/attendance/service:sunday/days/2026-10-18').set({ count: 120 });
    await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
    await db.doc('churches/C1/attendance/service:sunday/days/2026-10-18').set({ none: true });
    await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
    await db.doc('churches/C1/attendance/service:sunday/days/2026-10-18').delete();
    await db.doc('churches/C1/attendance/service:sunday').set({ pauses: [{ from: '2026-10-10', until: '2026-11-01' }] });
    await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
    assert.equal(sent.length, 0);
  });

  test('not with 人數統計 off, without a roster that day, nor to someone who muted it', async () => {
    await church({});
    await roster('2026-10-18');
    const { sent, messaging } = fakePush();
    await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
    assert.equal(sent.length, 0, 'off');

    await db.doc('churches/C1').update({ attendanceSince: '2026-10-01' });
    await db.doc('churches/C1/rosters/2026-10-18_sunday').delete();
    await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
    assert.equal(sent.length, 0, 'no roster');

    await roster('2026-10-18');
    await db.doc('churches/C1/members/sundayLead').update({ 'notificationPrefs.muted': ['attendance'] });
    await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
    assert.equal(sent.length, 0, 'muted');
  });
});

describe('人數總覽: asked again, 提醒, 每週都填人數 (#93)', () => {
  const at = (iso: string) => () => new Date(iso);

  test('the next evening, once more, saying it is still not filled in; then never', async () => {
    await church();
    await roster('2026-10-18');
    const { sent, messaging } = fakePush();
    await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
    assert.equal(await sendAttendanceReminders({ db, messaging, now: at('2026-10-19T21:00:00+08:00'), appUrl }), 1);
    assert.equal(await sendAttendanceReminders({ db, messaging, now: at('2026-10-20T21:00:00+08:00'), appUrl }), 0);
    assert.deepEqual(sent.map((s) => [s.tokens, s.body]), [
      [['tok-sundayLead'], '「主日崇拜」10/18（週日）的聚會有幾個人？'],
      [['tok-sundayLead'], '「主日崇拜」10/18（週日）的聚會人數還沒填'],
    ]);
  });

  test('a reminder opens that meeting\'s 填寫人數', async () => {
    await church();
    await roster('2026-10-18');
    const { sent, messaging } = fakePush();
    await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
    assert.equal(decodeURIComponent(sent[0].link), '/c/C1?to=/home?fill=service:sunday&day=2026-10-18');
  });

  test('a service filled in every week is asked without a roster that day', async () => {
    await church();
    await db.doc('churches/C1/attendance/service:sunday').set({ pauses: [], everyWeek: true });
    const { sent, messaging } = fakePush();
    await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
    assert.deepEqual(sent.map((s) => s.tokens), [['tok-sundayLead']]);
  });

  test('a service every other week, filled in every time, is not asked the week it is off', async () => {
    await church();
    await db.doc('churches/C1/settings/services').update({
      services: [{ id: 'sunday', name: '主日崇拜', weekday: 7, every: 2, startsOn: '2026-10-11', duties: ['司琴'] }],
    });
    await db.doc('churches/C1/attendance/service:sunday').set({ pauses: [], everyWeek: true });
    const { sent, messaging } = fakePush();
    assert.equal(await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl }), 0, '10/18: off');
    assert.equal(await sendAttendanceReminders({ db, messaging, now: () => new Date('2026-10-25T21:00:00+08:00'), appUrl }), 1);
    assert.deepEqual(sent.map((s) => s.tokens), [['tok-sundayLead']]);
  });

  /** mei, 行政. */
  const office = () =>
    db.doc('churches/C1/members/mei').update({ groups: ['roster-editors', 'calendar-editors'], identities: [{ kind: 'office' }] });

  test('行政 reminds the 負責人 of a meeting still 未填, once a day', async () => {
    await church();
    await office();
    await roster('2026-10-18');
    const { sent, messaging } = fakePush();
    const remind = (iso: string) =>
      remindAttendance({ ...deps, now: at(iso), messaging, appUrl }, caller('mei'), { churchId: 'C1', key: 'service:sunday', day: '2026-10-18' });
    assert.deepEqual(await remind('2026-10-20T09:00:00+08:00'), { people: 1 });
    assert.deepEqual(sent.map((s) => [s.tokens, s.body]), [[['tok-sundayLead'], '「主日崇拜」10/18（週日）的聚會人數還沒填']]);
    const again = await rejectsWith(remind('2026-10-20T18:00:00+08:00'), 'unknown');
    assert.equal((again as { details: { detail: string } }).details.detail, 'remindedToday');
    assert.deepEqual(await remind('2026-10-21T09:00:00+08:00'), { people: 1 });
  });

  test("a service's 負責人 reminds its 小組長; nobody the 負責人 of a service not theirs (#95)", async () => {
    await church();
    const id = await joy();
    const { sent, messaging } = fakePush();
    const remind = (who: string, key: string, day: string) =>
      remindAttendance({ ...deps, now: at('2026-10-20T09:00:00+08:00'), messaging, appUrl }, caller(who), { churchId: 'C1', key, day });
    assert.deepEqual(await remind('sundayLead', `small:${id}`, '2026-10-16'), { people: 1 });
    assert.deepEqual(sent.map((s) => s.tokens), [['tok-joyLead']]);
    await roster('2026-10-18');
    await rejectsWith(remind('youthLead', 'service:sunday', '2026-10-18'), 'permissionDenied');
    await rejectsWith(remind('youthLead', `small:${id}`, '2026-10-16'), 'permissionDenied');
    await rejectsWith(remind('mei', 'service:sunday', '2026-10-18'), 'permissionDenied');
  });

  test('who presses 提醒 is not reminded themself', async () => {
    await church();
    await roster('2026-10-18');
    await db.doc('churches/C1/attendance/service:sunday').set({ pauses: [], fillers: ['mei'] });
    const { sent, messaging } = fakePush();
    const r = await remindAttendance({ ...deps, now: at('2026-10-20T09:00:00+08:00'), messaging, appUrl }, caller('sundayLead'), {
      churchId: 'C1', key: 'service:sunday', day: '2026-10-18',
    });
    assert.deepEqual(r, { people: 1 });
    assert.deepEqual(sent.map((s) => s.tokens), [['tok-mei']]);
  });

  test('who alone is asked presses 提醒: nobody is told, and the day\'s 提醒 is not used up', async () => {
    await church();
    await roster('2026-10-18');
    const { sent, messaging } = fakePush();
    const remind = (who: string) => remindAttendance({ ...deps, now: at('2026-10-20T09:00:00+08:00'), messaging, appUrl }, caller(who), {
      churchId: 'C1', key: 'service:sunday', day: '2026-10-18',
    });
    assert.deepEqual(await remind('sundayLead'), { people: 0 });
    assert.deepEqual(sent, []);
    await db.doc('churches/C1/members/mei').update({ groups: ['roster-editors', 'calendar-editors'], identities: [{ kind: 'office' }] });
    assert.deepEqual(await remind('mei'), { people: 1 });
    assert.deepEqual(sent.map((s) => s.tokens), [['tok-sundayLead']]);
  });

  test('not once filled in, nor a day it did not meet', async () => {
    await church();
    await office();
    await roster('2026-10-18');
    const { messaging } = fakePush();
    const remind = (who: string, day = '2026-10-18') =>
      remindAttendance({ ...deps, now: at('2026-10-20T09:00:00+08:00'), messaging, appUrl }, caller(who), { churchId: 'C1', key: 'service:sunday', day });
    await rejectsWith(remind('mei', '2026-10-11'), 'conflict');
    await db.doc('churches/C1/attendance/service:sunday/days/2026-10-18').set({ count: 120 });
    await rejectsWith(remind('mei'), 'conflict');
  });

  test('聯合小組: one fills in, and those it met with are kept as met with it, asked nothing', async () => {
    await church();
    const id = await joy();
    const { id: peace } = await editSmallGroup(deps, caller('sundayLead'), {
      churchId: 'C1', op: 'save', group: { name: '平安小組', service: 'sunday', weekday: 5, every: 1 }, leads: ['mei'],
    });
    await fillAttendanceTogether(deps, caller('joyLead'), {
      churchId: 'C1', key: `small:${id}`, day: '2026-10-16', count: 30, note: '一起烤肉', together: [`small:${peace}`],
    });
    const day = (k: string) => db.doc(`churches/C1/attendance/${k}/days/2026-10-16`).get();
    const host = (await day(`small:${id}`)).data()!;
    assert.deepEqual([host.count, host.note, host.together, host.by], [30, '一起烤肉', [`small:${peace}`], 'joyLead']);
    assert.equal((await day(`small:${peace}`)).get('with'), `small:${id}`);
    const { sent, messaging } = fakePush();
    await sendAttendanceReminders({ db, messaging, now: () => new Date('2026-10-16T21:00:00+08:00'), appUrl });
    assert.equal(sent.length, 0);

    // Left out again: cleared.
    await fillAttendanceTogether(deps, caller('joyLead'), { churchId: 'C1', key: `small:${id}`, day: '2026-10-16', count: 18, together: [] });
    assert.equal((await day(`small:${peace}`)).exists, false);
    assert.equal((await day(`small:${id}`)).get('together'), undefined);
  });

  test('聯合小組: a note of up to 500 characters, its lines kept', async () => {
    await church();
    const id = await joy();
    const { id: peace } = await editSmallGroup(deps, caller('sundayLead'), {
      churchId: 'C1', op: 'save', group: { name: '平安小組', service: 'sunday', weekday: 5, every: 1 }, leads: ['mei'],
    });
    const fill = (note: string) => fillAttendanceTogether(deps, caller('joyLead'), {
      churchId: 'C1', key: `small:${id}`, day: '2026-10-16', count: 30, note, together: [`small:${peace}`],
    });
    await rejectsWith(fill('禱'.repeat(501)), 'unknown');
    const note = `${'禱'.repeat(250)}\n${'告'.repeat(249)}`;
    await fill(note);
    assert.equal((await db.doc(`churches/C1/attendance/small:${id}/days/2026-10-16`).get()).get('note'), note);
  });

  test('聯合小組: 新朋友 and 決志 are kept, whole numbers within the count', async () => {
    await church();
    const id = await joy();
    const { id: peace } = await editSmallGroup(deps, caller('sundayLead'), {
      churchId: 'C1', op: 'save', group: { name: '平安小組', service: 'sunday', weekday: 5, every: 1 }, leads: ['mei'],
    });
    const fill = (more: object) => fillAttendanceTogether(deps, caller('joyLead'), {
      churchId: 'C1', key: `small:${id}`, day: '2026-10-16', count: 30, together: [`small:${peace}`], ...more,
    });
    // Which may be saved: testdata/attendance_day.json.
    await rejectsWith(fill({ newcomers: 31 }), 'unknown');
    await fill({ newcomers: 3, decisions: 0 });
    const day = await db.doc(`churches/C1/attendance/small:${id}/days/2026-10-16`).get();
    assert.deepEqual([day.get('newcomers'), day.get('decisions')], [3, 0]);
    await fill({});
    const again = await db.doc(`churches/C1/attendance/small:${id}/days/2026-10-16`).get();
    assert.deepEqual([again.get('newcomers'), again.get('decisions')], [undefined, undefined]);
  });

  test('聯合小組: never over one filled in, one of another service or not meeting that day, nor by another', async () => {
    await church();
    const id = await joy();
    const make = async (name: string, service: string, weekday: number, lead: string) =>
      (await editSmallGroup(deps, caller('pastor'), {
        churchId: 'C1', op: 'save', group: { name, service, weekday, every: 1 }, leads: [lead],
      })).id;
    const peace = await make('平安小組', 'sunday', 5, 'mei');
    const youth = await make('青年小組', 'youth', 5, 'youthLead');
    const monday = await make('週一小組', 'sunday', 1, 'pastor');
    const fill = (who: string, together: string[]) =>
      fillAttendanceTogether(deps, caller(who), { churchId: 'C1', key: `small:${id}`, day: '2026-10-16', count: 30, together });
    await rejectsWith(fill('joyLead', [`small:${youth}`]), 'unknown');
    await rejectsWith(fill('joyLead', [`small:${monday}`]), 'unknown');
    await rejectsWith(fill('mei', [`small:${peace}`]), 'permissionDenied');
    await db.doc(`churches/C1/attendance/small:${peace}/days/2026-10-16`).set({ count: 12, by: 'mei' });
    const filled = await rejectsWith(fill('joyLead', [`small:${peace}`]), 'unknown');
    assert.equal((filled as { details: { detail: string } }).details.detail, 'togetherFilled');
    assert.equal((await db.doc(`churches/C1/attendance/small:${peace}/days/2026-10-16`).get()).get('count'), 12);
  });
});

describe('負責回報, 聚會時間 and 其他聚會', () => {
  const at = (iso: string) => () => new Date(iso);

  test("those asked to fill in a service's 人數, its 招待, are reminded with its 負責人", async () => {
    await church();
    await roster('2026-10-18');
    await db.doc('churches/C1/attendance/service:sunday').set({ fillers: ['mei', 'gone'] });
    const { sent, messaging } = fakePush();
    await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
    assert.deepEqual(sent.map((s) => [...s.tokens].sort()), [['tok-mei', 'tok-sundayLead']]);
  });

  describe('a 負責人 taken off 負責回報 (leadsOff)', () => {
    test('is not reminded at 21:00 nor the next evening, but who is asked by name still is; put back, they are again', async () => {
      await church();
      await roster('2026-10-18');
      const asked = async (now: () => Date) => {
        const { sent, messaging } = fakePush();
        await sendAttendanceReminders({ db, messaging, now, appUrl });
        return sent.flatMap((s) => [...s.tokens]).sort();
      };
      await db.doc('churches/C1/attendance/service:sunday').set({ fillers: ['mei'], leadsOff: ['sundayLead'] });
      assert.deepEqual(await asked(sundayEvening), ['tok-mei']);
      assert.deepEqual(await asked(() => new Date('2026-10-19T21:00:00+08:00')), ['tok-mei']);
      await db.doc('churches/C1/attendance/service:sunday').update({ leadsOff: [] });
      assert.deepEqual(await asked(() => new Date('2026-10-18T21:00:00+08:00')), ['tok-mei', 'tok-sundayLead']);
    });

    test('with every 負責人 off and nobody else, nobody is asked, and 提醒 tells nobody', async () => {
      await church();
      await db.doc('churches/C1/members/mei').update({ groups: ['roster-editors', 'calendar-editors'], identities: [{ kind: 'office' }] });
      await roster('2026-10-18');
      await db.doc('churches/C1/attendance/service:sunday').set({ leadsOff: ['sundayLead'] });
      const { sent, messaging } = fakePush();
      assert.equal(await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl }), 0);
      const people = await remindAttendance({ ...deps, now: at('2026-10-20T09:00:00+08:00'), messaging, appUrl }, caller('mei'), {
        churchId: 'C1', key: 'service:sunday', day: '2026-10-18',
      });
      assert.deepEqual(people, { people: 0 });
      assert.deepEqual(sent, []);
    });

    test("a 事工's 負責人 off: only who fills it in is asked", async () => {
      await church();
      await db.doc('churches/C1/settings/ministries').set({ ministries: [{ id: 'media', name: '多媒體' }], ids: ['media'] });
      await db.doc('churches/C1/members/joyLead').update({ leadMinistries: ['media'] });
      await db.doc('churches/C1/attendance/ministry:media').set({ weekday: 7, fillers: ['mei'], leadsOff: ['joyLead'] });
      const { sent, messaging } = fakePush();
      await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
      assert.deepEqual(sent.flatMap((s) => [...s.tokens]), ['tok-mei']);
    });
  });

  describe('服事項目 as 負責回報 (2026-12-06)', () => {
    const usherDay = (day: string, duties: unknown[]) =>
      db.doc(`churches/C1/rosters/${day}_sunday`).set({ type: 'sunday', dateKey: day, duties });
    const asked = async () => {
      const { sent, messaging } = fakePush();
      await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
      return sent.flatMap((s) => [...s.tokens]).sort();
    };

    test('who is on the duty that day is reminded with the 負責人, and the ones ticked too', async () => {
      await church();
      await usherDay('2026-10-18', [
        { role: '招待', people: ['小美'], uids: { 小美: 'mei' } },
        { role: '司琴', people: ['阿宏'], uids: { 阿宏: 'pastor' } },
      ]);
      await db.doc('churches/C1/attendance/service:sunday').set({ fillerDuties: ['招待'] });
      assert.deepEqual(await asked(), ['tok-mei', 'tok-sundayLead']);
      await db.doc('churches/C1/attendance/service:sunday').set({ fillerDuties: ['招待'], fillers: ['joyLead'] });
      const { sent, messaging } = fakePush();
      await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
      assert.deepEqual(sent.flatMap((s) => [...s.tokens]).sort(), ['tok-joyLead', 'tok-mei', 'tok-sundayLead']);
    });

    test('nobody on the duty that day: the 負責人 are asked, as ever', async () => {
      await church();
      await usherDay('2026-10-18', [{ role: '招待', people: ['小美'], uids: {} }, { role: '司琴', people: ['小美'], uids: { 小美: 'mei' } }]);
      await db.doc('churches/C1/attendance/service:sunday').set({ fillerDuties: ['招待'] });
      assert.deepEqual(await asked(), ['tok-sundayLead']);
    });

    test('a name that is no longer on the duty holds nothing', async () => {
      await church();
      await usherDay('2026-10-18', [{ role: '招待', people: ['別人'], uids: { 小美: 'mei' } }]);
      await db.doc('churches/C1/attendance/service:sunday').set({ fillerDuties: ['招待'] });
      assert.deepEqual(await asked(), ['tok-sundayLead']);
    });

    test('once filled in, the one on the duty is asked nothing', async () => {
      await church();
      await usherDay('2026-10-18', [{ role: '招待', people: ['小美'], uids: { 小美: 'mei' } }]);
      await db.doc('churches/C1/attendance/service:sunday').set({ fillerDuties: ['招待'] });
      await db.doc('churches/C1/attendance/service:sunday/days/2026-10-18').set({ count: 80, by: 'mei' });
      assert.deepEqual(await asked(), []);
    });

    test('who is on the duty that day fills in the 人數 and takes them back; no one else does', async () => {
      await church();
      await usherDay('2026-10-18', [
        { role: '招待', people: ['小美'], uids: { 小美: 'mei' } },
        { role: '司琴', people: ['阿宏'], uids: { 阿宏: 'pastor' } },
      ]);
      await usherDay('2026-10-25', [{ role: '招待', people: [], uids: {} }]);
      await db.doc('churches/C1/attendance/service:sunday').set({ fillerDuties: ['招待'] });
      const fill = (who: string, day: string, more: object = { count: 80, note: ' 多一些 ' }) =>
        fillAttendanceByDuty(deps, caller(who), { churchId: 'C1', key: 'service:sunday', day, ...more });
      const read = () => db.doc('churches/C1/attendance/service:sunday/days/2026-10-18').get();
      await fill('mei', '2026-10-18');
      assert.deepEqual([(await read()).get('count'), (await read()).get('note'), (await read()).get('by')], [80, '多一些', 'mei']);
      await fill('mei', '2026-10-18', { count: 80, newcomers: 3, decisions: 1 });
      assert.deepEqual([(await read()).get('newcomers'), (await read()).get('decisions')], [3, 1]);
      await rejectsWith(fill('mei', '2026-10-18', { count: 80, newcomers: 81 }), 'unknown');
      await fill('mei', '2026-10-18', { none: true });
      assert.deepEqual([(await read()).get('none'), (await read()).get('count')], [true, undefined]);
      await rejectsWith(fill('pastor', '2026-10-18'), 'permissionDenied');
      await rejectsWith(fill('mei', '2026-10-25'), 'permissionDenied');
      await rejectsWith(fill('mei', '2026-10-18', { count: -1 }), 'unknown');
      await fill('mei', '2026-10-18', { clear: true });
      assert.equal((await read()).exists, false);
      await db.doc('churches/C1/attendance/service:sunday').set({});
      await rejectsWith(fill('mei', '2026-10-18'), 'permissionDenied');
    });
  });

  test('from 2026-11-26 a service is asked every time it meets, roster or not, but not on a 沒有聚會', async () => {
    await church();
    await db.doc('churches/C1/attendance/service:sunday').set({ every: 2, startsOn: '2026-10-11' });
    const { sent, messaging } = fakePush();
    await sendAttendanceReminders({ db, messaging, now: at('2026-11-29T21:00:00+08:00'), appUrl });
    assert.equal(sent.length, 1, 'no roster, and off its own every other week');
    await db.doc('churches/C1/rosters/2026-12-06_sunday').set({ type: 'sunday', dateKey: '2026-12-06', duties: [], noService: true });
    await sendAttendanceReminders({ db, messaging, now: at('2026-12-06T21:00:00+08:00'), appUrl });
    assert.equal(sent.length, 1);
  });

  test('a 小組 meets on the weeks of the month set, 第 1、3 個週五', async () => {
    await church();
    const id = await joy();
    await editSmallGroup(deps, caller('joyLead'), {
      churchId: 'C1', op: 'save', group: { id, name: '喜樂小組', service: 'sunday', weekday: 5, monthWeeks: [1, 3], startsOn: '2026-11-06' },
    });
    assert.deepEqual((await db.doc(`churches/C1/smallGroups/${id}`).get()).get('monthWeeks'), [1, 3]);
    const { sent, messaging } = fakePush();
    for (const day of ['2026-11-06', '2026-11-13', '2026-11-20']) {
      await sendAttendanceReminders({ db, messaging, now: at(`${day}T21:00:00+08:00`), appUrl });
    }
    assert.equal(sent.length, 2);
    await rejectsWith(
      editSmallGroup(deps, caller('joyLead'), {
        churchId: 'C1', op: 'save', group: { id, name: '喜樂小組', service: 'sunday', weekday: 5, monthWeeks: [0] },
      }),
      'unknown',
    );
  });

  test('a 其他聚會 asks those who fill it in, on its days; 行政 reminds them', async () => {
    await church();
    await db.doc('churches/C1/members/youthLead').update({ groups: ['roster-editors', 'calendar-editors'], identities: [{ kind: 'office' }] });
    await db.doc('churches/C1/gatherings/kids').set({ name: '兒童學習天地', weekday: 7, every: 1 });
    await db.doc('churches/C1/attendance/gathering:kids').set({ fillers: ['mei'] });
    const { sent, messaging } = fakePush();
    await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
    assert.deepEqual(sent.map((s) => [s.tokens, s.body, decodeURIComponent(s.link)]), [
      [['tok-mei'], '「兒童學習天地」10/18（週日）的聚會有幾個人？', '/c/C1?to=/home?fill=gathering:kids&day=2026-10-18'],
    ]);
    const remind = (who: string) =>
      remindAttendance({ ...deps, now: at('2026-10-20T09:00:00+08:00'), messaging, appUrl }, caller(who), {
        churchId: 'C1', key: 'gathering:kids', day: '2026-10-18',
      });
    await rejectsWith(remind('sundayLead'), 'permissionDenied');
    assert.deepEqual(await remind('youthLead'), { people: 1 });
  });

  test('a 事工 with a 聚會時間 asks its 負責人 and who fill it in, on its days; its 負責人 reminds them (#74)', async () => {
    await church();
    await db.doc('churches/C1/settings/ministries').set({ ministries: [{ id: 'media', name: '多媒體' }], ids: ['media'] });
    await db.doc('churches/C1/members/joyLead').update({ leadMinistries: ['media'] });
    await db.doc('churches/C1/attendance/ministry:media').set({ weekday: 7, fillers: ['mei'] });
    // A deleted 事工's is asked of nobody.
    await db.doc('churches/C1/attendance/ministry:gone').set({ weekday: 7, fillers: ['mei'] });
    // Nor one meeting another day.
    await db.doc('churches/C1/settings/ministries').update({ ministries: [{ id: 'media', name: '多媒體' }, { id: 'kids', name: '兒童' }], ids: ['media', 'kids'] });
    await db.doc('churches/C1/attendance/ministry:kids').set({ weekday: 3, fillers: ['mei'] });
    const { sent, messaging } = fakePush();
    await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
    assert.deepEqual(sent.map((s) => [[...s.tokens].sort(), s.body, decodeURIComponent(s.link)]), [
      [['tok-joyLead', 'tok-mei'], '「多媒體」10/18（週日）的聚會有幾個人？', '/c/C1?to=/home?fill=ministry:media&day=2026-10-18'],
    ]);
    const remind = (who: string) =>
      remindAttendance({ ...deps, now: at('2026-10-20T09:00:00+08:00'), messaging, appUrl }, caller(who), {
        churchId: 'C1', key: 'ministry:media', day: '2026-10-18',
      });
    await rejectsWith(remind('sundayLead'), 'permissionDenied');
    assert.deepEqual(await remind('joyLead'), { people: 1 });
  });

  test("聯合小組 by one asked to fill in the 小組's 人數", async () => {
    await church();
    const id = await joy();
    await db.doc(`churches/C1/attendance/small:${id}`).set({ fillers: ['mei'] });
    await fillAttendanceTogether(deps, caller('mei'), { churchId: 'C1', key: `small:${id}`, day: '2026-10-16', count: 12, together: [] });
    assert.equal((await db.doc(`churches/C1/attendance/small:${id}/days/2026-10-16`).get()).get('count'), 12);
    await rejectsWith(
      fillAttendanceTogether(deps, caller('youthLead'), { churchId: 'C1', key: `small:${id}`, day: '2026-10-16', count: 1, together: [] }),
      'permissionDenied',
    );
  });
});

describe('改到別天 (#93)', () => {
  const at = (iso: string) => () => new Date(iso);

  test('a service moved: asked on the day it moved to, not the one it moved from', async () => {
    await church();
    await db.doc('churches/C1/rosters/2026-12-06_sunday').set({ type: 'sunday', dateKey: '2026-12-06', duties: [], noService: true, movedTo: '2026-12-05' });
    await db.doc('churches/C1/rosters/2026-12-05_sunday').set({ type: 'sunday', dateKey: '2026-12-05', duties: [], movedFrom: '2026-12-06' });
    const { sent, messaging } = fakePush();
    await sendAttendanceReminders({ db, messaging, now: at('2026-12-05T21:00:00+08:00'), appUrl });
    assert.deepEqual(sent.map((s) => [s.tokens, s.body]), [[['tok-sundayLead'], '「主日崇拜」12/5（週六）的聚會有幾個人？']]);
    // The next evening: 12/5 once more, nothing of 12/6.
    await sendAttendanceReminders({ db, messaging, now: at('2026-12-06T21:00:00+08:00'), appUrl });
    assert.ok(sent.length >= 2, 'asked again of 12/5');
    assert.ok(sent.slice(1).every((s) => s.body.includes('12/5') && !s.body.includes('12/6')), sent.slice(1).map((s) => s.body).join('\n'));
  });

  test('a roster that says moved in and out at once: not asked, as the app reads it', async () => {
    await church();
    await db.doc('churches/C1/rosters/2026-12-05_sunday').set({ type: 'sunday', dateKey: '2026-12-05', duties: [], noService: true, movedTo: '2026-12-06', movedFrom: '2026-12-04' });
    const { sent, messaging } = fakePush();
    await sendAttendanceReminders({ db, messaging, now: at('2026-12-05T21:00:00+08:00'), appUrl });
    assert.deepEqual(sent.map((s) => s.body), []);
  });

  test('a 小組 meeting moved: asked on the day it moved to, and once more the next evening', async () => {
    await church();
    const id = await joy();
    await db.doc(`churches/C1/attendance/small:${id}`).set({ moves: { '2026-10-16': '2026-10-17' } }, { merge: true });
    const { sent, messaging } = fakePush();
    await sendAttendanceReminders({ db, messaging, now: at('2026-10-16T21:00:00+08:00'), appUrl });
    assert.equal(sent.length, 0);
    await sendAttendanceReminders({ db, messaging, now: at('2026-10-17T21:00:00+08:00'), appUrl });
    assert.deepEqual(sent.map((s) => [s.tokens, s.body]), [[['tok-joyLead'], '「喜樂小組」10/17（週六）的聚會有幾個人？']]);
    await sendAttendanceReminders({ db, messaging, now: at('2026-10-18T21:00:00+08:00'), appUrl });
    assert.equal(sent.length, 2, 'asked again');
    await fillAttendanceTogether(deps, caller('joyLead'), { churchId: 'C1', key: `small:${id}`, day: '2026-10-17', count: 8, together: [] });
    assert.equal((await db.doc(`churches/C1/attendance/small:${id}/days/2026-10-17`).get()).get('count'), 8);
  });

  test('聯合小組: never over a 小組 whose meeting moved off that day', async () => {
    await church();
    const id = await joy();
    const { id: peace } = await editSmallGroup(deps, caller('sundayLead'), {
      churchId: 'C1', op: 'save', group: { name: '平安小組', service: 'sunday', weekday: 5, every: 1 }, leads: ['mei'],
    });
    await db.doc(`churches/C1/attendance/small:${peace}`).set({ moves: { '2026-10-16': '2026-10-17' } }, { merge: true });
    await rejectsWith(fillAttendanceTogether(deps, caller('joyLead'), {
      churchId: 'C1', key: `small:${id}`, day: '2026-10-16', count: 30, together: [`small:${peace}`],
    }), 'unknown');
    assert.equal((await db.doc(`churches/C1/attendance/small:${peace}/days/2026-10-16`).get()).exists, false);
    assert.equal((await db.doc(`churches/C1/attendance/small:${id}/days/2026-10-16`).get()).exists, false);
  });

  test('a 事工 meeting moved to another weekday', async () => {
    await church();
    await db.doc('churches/C1/settings/ministries').set({ ministries: [{ id: 'media', name: '多媒體' }], ids: ['media'] });
    await db.doc('churches/C1/attendance/ministry:media').set({ weekday: 7, fillers: ['mei'], moves: { '2026-10-18': '2026-10-21' } });
    const { sent, messaging } = fakePush();
    await sendAttendanceReminders({ db, messaging, now: sundayEvening, appUrl });
    assert.equal(sent.length, 0);
    await sendAttendanceReminders({ db, messaging, now: at('2026-10-21T21:00:00+08:00'), appUrl });
    assert.deepEqual(sent.map((s) => [s.tokens, s.body]), [[['tok-mei'], '「多媒體」10/21（週三）的聚會有幾個人？']]);
  });
});

describe('每人每週紀錄', () => {
  test('filling in 人數 through the backend is recorded for who filled it in', async () => {
    await church();
    const id = await joy();
    await fillAttendanceTogether(deps, caller('joyLead'), { churchId: 'C1', key: `small:${id}`, day: '2026-10-16', count: 18, together: [] });
    assert.deepEqual(await actsOf('joyLead'), { report: ['C1'] });
    await rejectsWith(
      fillAttendanceTogether(deps, caller('youthLead'), { churchId: 'C1', key: `small:${id}`, day: '2026-10-16', count: 1, together: [] }),
      'permissionDenied',
    );
    assert.deepEqual(await actsOf('youthLead'), {}, 'refused');
  });

  test('by someone on the duty that day too, and a day cleared is not a report', async () => {
    await church();
    await db.doc('churches/C1/rosters/2026-10-18_sunday').set({
      type: 'sunday', dateKey: '2026-10-18', duties: [{ role: '招待', people: ['小美'], uids: { 小美: 'mei' } }],
    });
    await db.doc('churches/C1/attendance/service:sunday').set({ fillerDuties: ['招待'] });
    await fillAttendanceByDuty(deps, caller('mei'), { churchId: 'C1', key: 'service:sunday', day: '2026-10-18', clear: true });
    assert.deepEqual(await actsOf('mei'), {}, 'cleared');
    await fillAttendanceByDuty(deps, caller('mei'), { churchId: 'C1', key: 'service:sunday', day: '2026-10-18', count: 80 });
    assert.deepEqual(await actsOf('mei'), { report: ['C1'] });
  });
});
