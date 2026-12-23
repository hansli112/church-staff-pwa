import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { beforeEach, describe, test } from 'node:test';

import { Timestamp } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';

import { deleteAccount } from '../src/account.js';
import { calendarAuthUrl, releaseCalendarIfConnector, type CalDeps } from '../src/calendar.js';
import { previewInvite, redeemInvite } from '../src/invites.js';
import { memoryGoogle } from '../src/memoryGoogle.js';
import { withIdentities, type Identity } from '../src/identities.js';
import { notifyMembers } from '../src/push.js';
import { renameMember } from '../src/renames.js';
import { seal } from '../src/sealing.js';
import {
  editorOf, personOf,
  onIdentitiesGiven,
  onLogoUploaded,
  onMemberDeleted,
  onMemberLeft,
  onMemberUpdated,
  syncProfileName,
} from '../src/triggers.js';
import { editService } from '../src/serviceSettings.js';
import { editSmallGroup } from '../src/smallGroups.js';
import { auth, caller, clearFirestore, db, deps, fakePush, recordWrites, rejectsWith, seedChurch, setNow } from './support.js';

const appUrl = 'https://app.example';
/** Joining tells the admins: pushed nowhere here. */
const joinDeps = { ...deps, messaging: fakePush().messaging, appUrl };

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-10-01T10:00:00+08:00'));
});

async function invite(
  code: string,
  cid: string,
  opts: { expiresAt?: Date; revoked?: boolean; zoneTypes?: unknown } = {},
) {
  await db.doc(`invites/${code}`).set({
    cid,
    churchName: cid,
    expiresAt: Timestamp.fromDate(opts.expiresAt ?? new Date('2026-10-08T00:00:00Z')),
    revoked: opts.revoked ?? false,
    ...(opts.zoneTypes === undefined ? {} : { zoneTypes: opts.zoneTypes }),
  });
}

describe('invites', () => {
  test('redeeming adds a staff member with the profile name', async () => {
    await seedChurch('C1', { alice: 'admin' });
    await invite('JOINME2026', 'C1');
    await db.doc('users/newbie').set({ name: '新同工' });

    const preview = await previewInvite(deps, caller('newbie'), { code: 'joinme2026' });
    assert.equal(preview.churchName, 'C1');
    const { churchId } = await redeemInvite(joinDeps, caller('newbie'), { code: 'JOINME2026' });

    assert.equal(churchId, 'C1');
    const member = await db.doc('churches/C1/members/newbie').get();
    assert.equal(member.get('role'), 'staff');
    assert.equal(member.get('name'), '新同工');
    assert.equal(member.get('uid'), 'newbie');
  });

  test('previews an invite before sign-in, so the login page can name the church', async () => {
    await seedChurch('C1', {});
    await invite('JOINME2026', 'C1');
    const preview = await previewInvite(deps, null, { code: 'JOINME2026' });
    assert.deepEqual(preview, { churchName: 'C1' }, 'signed out: only the name');
  });

  test("joining with an invite's 牧區 belongs to those still set up, with no duties", async () => {
    await seedChurch('C1', { alice: 'admin' });
    await db.doc('churches/C1/settings/services').set({
      services: [
        { id: 'sunday', name: '主日崇拜', weekday: 7, enabled: true, duties: ['司琴'] },
        { id: 'youth', name: '青年崇拜', weekday: 6, enabled: true, duties: [] },
      ],
      ids: ['sunday', 'youth', 'gone'],
    });
    await seedChurch('C2', { bob: 'admin' });
    await db.doc('churches/C2/settings/services').set({ services: [{ id: 'c2only', name: '別間的聚會' }], ids: ['c2only'] });
    // Another church's service, a removed one, a repeat and junk are dropped.
    await invite('JOINME2026', 'C1', { zoneTypes: ['youth', 'gone', 'c2only', 'sunday', 'youth', 7] });

    await redeemInvite(joinDeps, caller('newbie'), { code: 'JOINME2026' });

    const member = await db.doc('churches/C1/members/newbie').get();
    assert.deepEqual(member.get('zones'), [
      { serviceType: 'youth', duties: [], smallGroups: [] },
      { serviceType: 'sunday', duties: [], smallGroups: [] },
    ]);
    assert.deepEqual(member.get('zoneTypes'), ['youth', 'sunday']);
    // As one added by name (staff.ts newStaffFields): in no 小組, hearing everything.
    assert.deepEqual(member.get('smallGroups'), []);
    assert.deepEqual(member.get('notificationPrefs'), { muted: [] });
  });

  test('redeeming twice keeps one member doc and does not reset the role', async () => {
    await seedChurch('C1', { alice: 'admin', bob: 'leader' });
    await invite('JOINME2026', 'C1');
    await redeemInvite(joinDeps, caller('bob'), { code: 'JOINME2026' });
    assert.equal((await db.doc('churches/C1/members/bob').get()).get('role'), 'leader');
    assert.equal((await db.collection('churches/C1/members').get()).size, 2);
  });

  test('expired, revoked and unknown invites are rejected with a reason', async () => {
    await seedChurch('C1', { alice: 'admin' });
    await invite('EXPIRED00', 'C1', { expiresAt: new Date('2026-09-30T00:00:00Z') });
    await invite('REVOKED00', 'C1', { revoked: true });
    await rejectsWith(redeemInvite(joinDeps, caller('x'), { code: 'EXPIRED00' }), 'inviteExpired');
    await rejectsWith(redeemInvite(joinDeps, caller('x'), { code: 'REVOKED00' }), 'inviteInvalid');
    await rejectsWith(redeemInvite(joinDeps, caller('x'), { code: 'NOSUCH000' }), 'inviteInvalid');
    await rejectsWith(redeemInvite(joinDeps, caller('x'), { code: '../../x' }), 'inviteInvalid');
    assert.equal((await db.doc('churches/C1/members/x').get()).exists, false);
  });

  test('an invite to a suspended church does not work', async () => {
    await seedChurch('C1', { alice: 'admin' }, { status: 'suspended' });
    await invite('JOINME2026', 'C1');
    await rejectsWith(redeemInvite(joinDeps, caller('x'), { code: 'JOINME2026' }), 'inviteInvalid');
  });

  test('requires sign-in', async () => {
    await rejectsWith(redeemInvite(joinDeps, null, { code: 'JOINME2026' }), 'permissionDenied');
  });
});

describe('deleteAccount', () => {
  test('removes every membership, the profile and the Auth user', async () => {
    const user = await auth.createUser({ email: 'leaver@example.com', password: 'secret123' });
    const uid = user.uid;
    await seedChurch('C1', { alice: 'admin', [uid]: 'staff' });
    await seedChurch('C2', { bob: 'admin', [uid]: 'admin' });
    await db.doc(`users/${uid}`).set({ name: '要走的人' });
    await db.doc('churches/C1/rosters/r1').set({
      type: 'sunday',
      dateKey: '2026-10-04',
      duties: [{ role: '司琴', people: ['要走的人'], uids: { 要走的人: uid } }],
    });

    await deleteAccount({ ...deps, auth }, caller(uid));

    assert.equal((await db.doc(`churches/C1/members/${uid}`).get()).exists, false);
    assert.equal((await db.doc(`churches/C2/members/${uid}`).get()).exists, false);
    assert.equal((await db.doc(`users/${uid}`).get()).exists, false);
    await assert.rejects(auth.getUser(uid));
    const roster = await db.doc('churches/C1/rosters/r1').get();
    assert.deepEqual(roster.get('duties')[0].people, ['要走的人'], 'names on rosters stay');
  });

  test('takes their activity records too, of every week and no one else\'s', async () => {
    const user = await auth.createUser({ email: 'gone@example.com' });
    await seedChurch('C1', { alice: 'admin', [user.uid]: 'staff' });
    await db.doc(`users/${user.uid}`).set({ name: 'x' });
    for (const week of ['2026-12-07', '2026-11-02', '2026-01-05']) {
      await db.doc(`activity/${week}/people/${user.uid}`).set({ opened: ['x'], acts: {} });
      await db.doc(`activity/${week}/people/alice`).set({ opened: ['x'], acts: {} });
    }
    setNow(new Date('2026-12-09T10:00:00+08:00'));
    await deleteAccount({ ...deps, auth }, caller(user.uid));
    for (const week of ['2026-12-07', '2026-11-02', '2026-01-05']) {
      assert.equal((await db.doc(`activity/${week}/people/${user.uid}`).get()).exists, false, week);
      assert.equal((await db.doc(`activity/${week}/people/alice`).get()).exists, true);
    }
  });

  test('the only admin of a church is told which church to hand over', async () => {
    await seedChurch('Solo', { alice: 'admin', bob: 'staff' });
    await seedChurch('Shared', { alice: 'admin', carol: 'admin' });
    const err = await rejectsWith(deleteAccount({ ...deps, auth }, caller('alice')), 'lastAdmin');
    assert.deepEqual((err as { details: { detail: string[] } }).details.detail, ['Solo']);
    assert.ok((await db.doc('churches/Solo/members/alice').get()).exists);
    assert.ok((await db.doc('churches/Shared/members/alice').get()).exists);
  });

  test('a church with no one else in it is deleted with the account, and can be cleaned up', async () => {
    const user = await auth.createUser({ email: 'alone@example.com' });
    setNow(new Date('2026-10-21T00:00:00Z'));
    await seedChurch('Alone', { [user.uid]: 'admin' });
    await seedChurch('Shared', { [user.uid]: 'admin', carol: 'admin' });
    await deleteAccount({ ...deps, auth }, caller(user.uid));
    const alone = await db.doc('churches/Alone').get();
    assert.equal(alone.get('status'), 'deleted');
    assert.equal((alone.get('deletedAt') as Timestamp).toDate().toISOString(), '2026-10-21T00:00:00.000Z');
    assert.equal((await db.doc('churches/Shared').get()).get('status'), 'active');
    assert.equal((await db.doc(`churches/Alone/members/${user.uid}`).get()).exists, false);
    await assert.rejects(auth.getUser(user.uid));
  });

  test('being the only admin of a deleted church does not block', async () => {
    const user = await auth.createUser({ email: 'gone@example.com' });
    await seedChurch('Gone', { [user.uid]: 'admin' }, { status: 'deleted' });
    await deleteAccount({ ...deps, auth }, caller(user.uid));
    assert.equal((await db.doc(`churches/Gone/members/${user.uid}`).get()).exists, false);
  });
});

describe('triggers', () => {
  test('a new profile name is copied to every membership', async () => {
    await seedChurch('C1', { alice: 'admin' });
    await seedChurch('C2', { alice: 'staff', bob: 'admin' });
    const before = await db.doc('users/alice').get();
    await db.doc('users/alice').set({ name: '新名字' });
    const after = await db.doc('users/alice').get();

    assert.equal(await syncProfileName(deps, 'alice', before, after), 2);
    assert.equal((await db.doc('churches/C1/members/alice').get()).get('name'), '新名字');
    assert.equal((await db.doc('churches/C2/members/alice').get()).get('name'), '新名字');
    assert.equal((await db.doc('churches/C2/members/bob').get()).get('name'), 'bob');
  });

  test('the rosters and staff orders that name them say the new name', async () => {
    await seedChurch('C1', { alice: 'staff', bob: 'admin' });
    await db.doc('churches/C1/members/alice').update({ name: '愛麗' });
    await db.doc('churches/C1/rosters/2026-10-04_sunday').set({
      type: 'sunday',
      duties: [
        { role: '司琴', people: ['愛麗'], uids: { 愛麗: 'alice' } },
        { role: '招待', people: ['bob', '愛麗'], uids: { bob: 'bob', 愛麗: 'alice' } },
      ],
    });
    await db.doc('churches/C1/staff_orders/sunday').set({ roles: { 招待: ['bob', '愛麗'], 司琴: ['愛麗'] } });
    const before = await db.doc('users/alice').get();
    await db.doc('users/alice').set({ name: '林愛麗' });
    const after = await db.doc('users/alice').get();

    assert.equal(await syncProfileName(deps, 'alice', before, after), 1);
    assert.deepEqual((await db.doc('churches/C1/rosters/2026-10-04_sunday').get()).get('duties'), [
      { role: '司琴', people: ['林愛麗'], uids: { 林愛麗: 'alice' } },
      { role: '招待', people: ['bob', '林愛麗'], uids: { bob: 'bob', 林愛麗: 'alice' } },
    ]);
    assert.deepEqual((await db.doc('churches/C1/staff_orders/sunday').get()).get('roles'), { 招待: ['bob', '林愛麗'], 司琴: ['林愛麗'] });
    assert.equal((await db.doc('churches/C1/members/alice').get()).get('name'), '林愛麗');
  });

  test('a profile name past 40 characters reaches the church cut to 40', async () => {
    await seedChurch('C1', { alice: 'staff' });
    const before = await db.doc('users/alice').get();
    await db.doc('users/alice').set({ name: `  ${'🙏'.repeat(45)}` });
    const after = await db.doc('users/alice').get();

    assert.equal(await syncProfileName(deps, 'alice', before, after), 1);
    assert.equal((await db.doc('churches/C1/members/alice').get()).get('name'), '🙏'.repeat(40));
  });

  test('leaving notifies the admins; removal by an admin does not', async () => {
    await seedChurch('C1', { alice: 'admin', carol: 'admin', bob: 'staff' });
    await db.doc('users/alice').set({ fcm: { phone: 'tok-alice' } });
    await db.doc('users/carol').set({ fcm: { phone: 'tok-carol', web: 'tok-carol-web' } });
    await db.doc('churches/C1/members/carol').update({ 'notificationPrefs.muted': ['memberLeft'] });
    const { messaging, sent } = fakePush();
    const bob = await db.doc('churches/C1/members/bob').get();

    assert.equal(await onMemberLeft({ ...deps, messaging, appUrl }, 'C1', bob, 'bob'), 1);
    assert.deepEqual(sent.map((p) => p.tokens), [['tok-alice']], 'carol muted it');
    assert.equal(await onMemberLeft({ ...deps, messaging, appUrl }, 'C1', bob, 'alice'), 0);

    await db.doc('users/alice').update({ appLocale: 'en' });
    await db.doc('churches/C1/members/bob').update({ name: '' });
    await onMemberLeft({ ...deps, messaging, appUrl }, 'C1', await db.doc('churches/C1/members/bob').get(), 'bob');
    assert.deepEqual(sent.at(-1)!.body, 'Someone left the church', 'in the language their app shows');
  });

  test('who oversees the services they were in hears it too, with the days from today they are still on', async () => {
    await seedChurch('C1', { boss: 'admin', office: 'staff', lead: 'staff', youth: 'staff', piano: 'staff', bob: 'staff' }, { name: '恩典堂' });
    await db.doc('churches/C1/settings/services').set({
      services: [{ id: 'sunday', name: '主日崇拜' }, { id: 'youth', name: '青年崇拜' }, { id: 'prayer', name: '禱告會' }],
      ids: ['sunday', 'youth', 'prayer'],
    });
    await db.doc('churches/C1/members/office').update({ groups: ['roster-editors', 'calendar-editors'] });
    await db.doc('churches/C1/members/lead').update({ leadTypes: ['sunday'] });
    await db.doc('churches/C1/members/youth').update({ leadTypes: ['youth'] });
    await db.doc('churches/C1/members/piano').update({ leadDuties: ['sunday/司琴'] });
    await db.doc('churches/C1/members/bob').update({ name: '陳志明', zoneTypes: ['sunday'], zones: [{ serviceType: 'sunday', duties: ['司琴'] }] });
    for (const uid of ['boss', 'office', 'lead', 'youth', 'piano']) await db.doc(`users/${uid}`).set({ fcm: { phone: `tok-${uid}` } });
    const on = (dateKey: string, type = 'sunday') =>
      db.doc(`churches/C1/rosters/${dateKey}_${type}`).set({ type, dateKey, duties: [{ role: '司琴', people: ['陳志明'], uids: { 陳志明: 'bob' } }] });
    await on('2026-09-27');
    await on('2026-12-06');
    await on('2026-12-20');
    await db.doc('churches/C1/rosters/2026-12-13_sunday').set({ type: 'sunday', dateKey: '2026-12-13', duties: [{ role: '司琴', people: ['陳志明'], uids: {} }] });
    const { messaging, sent } = fakePush();
    const bob = await db.doc('churches/C1/members/bob').get();
    await onMemberLeft({ ...deps, messaging, appUrl }, 'C1', bob, 'bob');
    const said = '「陳志明」退出了教會，還排在 12/6、12/20 主日崇拜';
    assert.deepEqual(sent.flatMap((p) => p.tokens.map((t) => [t, p.body])).sort(), [['tok-boss', said], ['tok-lead', said], ['tok-office', said]]);
    const kind = async (uid: string) => (await db.collection(`users/${uid}/notifications`).get()).docs.map((x) => x.get('kind'));
    assert.deepEqual(await kind('boss'), ['memberLeft'], 'the admins’ 同工退出, as it was');
    assert.deepEqual(await kind('lead'), ['rosterOversight']);
    // Each opens what they can use: the first of those days they oversee; the admins 同工.
    const opens = (uid: string) => decodeURIComponent(sent.find((p) => p.tokens.includes(`tok-${uid}`))!.link!.split('?to=')[1]);
    assert.equal(opens('boss'), '/me/members');
    assert.equal(opens('lead'), '/rosters/sunday/2026-12-06?left');
    assert.equal(opens('office'), '/rosters/sunday/2026-12-06?left');

    // On 青年崇拜 too, without being one of its 同工; on nothing from today.
    sent.length = 0;
    await on('2026-12-12', 'youth');
    await onMemberLeft({ ...deps, messaging, appUrl }, 'C1', bob, 'bob');
    assert.equal(sent.find((p) => p.tokens.includes('tok-youth'))!.body, '「陳志明」退出了教會，還排在 12/6、12/20 主日崇拜、12/12 青年崇拜');
    assert.equal(opens('youth'), '/rosters/youth/2026-12-12?left', 'the day of theirs');
    // A retreat under way since yesterday, its group's 負責人 told.
    await db.doc('churches/C1/members/youth').update({ leadMinistries: ['m1'] });
    await db.doc('churches/C1/rosters/ev_r1').set({
      kind: 'event', eventId: 'r1', title: '退修會', dateKey: '2026-09-30', endDateKey: '2026-10-02', group: 'ministry:m1',
      duties: [{ role: '司琴', people: ['陳志明'], uids: { 陳志明: 'bob' } }],
    });
    sent.length = 0;
    await onMemberLeft({ ...deps, messaging, appUrl }, 'C1', bob, 'bob');
    assert.equal(sent.find((p) => p.tokens.includes('tok-youth'))!.body, '「陳志明」退出了教會，還排在 9/30 退修會、12/6、12/20 主日崇拜、12/12 青年崇拜');
    assert.equal(opens('youth'), '/rosters/event/r1?left');
    assert.equal(opens('lead'), '/rosters/sunday/2026-12-06?left', 'not the event, which they do not oversee');
    await db.doc('churches/C1/rosters/ev_r1').delete();
    sent.length = 0;
    setNow(new Date('2026-12-21T10:00:00+08:00'));
    await onMemberLeft({ ...deps, messaging, appUrl }, 'C1', bob, 'bob');
    assert.deepEqual(sent.flatMap((p) => p.tokens.map((t) => [t, p.body])).sort(), [
      ['tok-boss', '「陳志明」退出了教會'],
      ['tok-lead', '「陳志明」退出了教會'],
      ['tok-office', '「陳志明」退出了教會'],
    ]);
    // On no day: a service's 負責人 its 同工, 行政 the church's.
    assert.equal(opens('lead'), '/me/groups/service/sunday/staff?left');
    assert.equal(opens('office'), '/me/members');
  });

  test('a 身分 someone else gives is pushed to its holder, named, and opens 首頁', async () => {
    await seedChurch('C1', { alice: 'admin', bob: 'staff' });
    await db.doc('churches/C1/settings/services').set({
      services: [
        { id: 'sunday', name: '主日崇拜', weekday: 7, enabled: true, duties: [] },
        { id: 'youth', name: '青年崇拜', weekday: 6, enabled: true, duties: [] },
      ],
      ids: ['sunday', 'youth'],
    });
    await db.doc('churches/C1/settings/ministries').set({ ministries: [{ id: 'm1', name: '敬拜團', duties: [] }], ids: ['m1'] });
    await db.doc('churches/C1/smallGroups/g1').set({ name: '喜樂小組', service: 'sunday' });
    await db.doc('users/bob').set({ fcm: { phone: 'tok-bob' } });
    const { messaging, sent } = fakePush();
    const push = { db, messaging, appUrl };
    const bob = () => db.doc('churches/C1/members/bob').get();
    const give = async (identities: Identity[], by: string | undefined) => {
      const before = await bob();
      await db.doc('churches/C1/members/bob').update(withIdentities(before.data()!, identities));
      return onIdentitiesGiven(push, 'C1', before, await bob(), by);
    };

    assert.equal(await give([{ kind: 'lead', service: 'sunday' }], 'alice'), 1);
    assert.deepEqual(sent.map((p) => [p.tokens, p.title, p.body, p.link]), [[['tok-bob'], 'C1', '你現在是「主日崇拜」的負責人', '/c/C1?to=%2Fhome']]);
    assert.equal(
      (await db.collection('users/bob/notifications').get()).docs[0].get('kind'),
      'identity',
      'in their 通知列表 as its own kind',
    );

    // Several at once, in one push: a 小組長 is named by the backend (editSmallGroup).
    await give(
      [{ kind: 'lead', service: 'sunday' }, { kind: 'lead', ministry: 'm1' }, { kind: 'lead', smallGroup: 'g1' }],
      undefined,
    );
    assert.equal(sent.at(-1)!.body, '你現在是「敬拜團」的負責人、「喜樂小組」的小組長', 'only what is new');

    await db.doc('users/bob').update({ appLocale: 'en' });
    await give([{ kind: 'pastor', services: ['sunday'] }], 'alice');
    assert.equal(sent.at(-1)!.body, 'New role: Pastor · 主日崇拜', 'in the language their app shows');
    await give([{ kind: 'pastor', services: ['sunday', 'youth'] }], 'alice');
    assert.equal(sent.at(-1)!.body, 'New role: Pastor · 青年崇拜', 'only the service added');

    const pushes = sent.length;
    assert.equal(await give([{ kind: 'pastor', services: ['youth'] }], 'alice'), 0, 'one taken off: nothing to tell');
    assert.equal(await give([], 'alice'), 0, 'taken away: nothing to tell');
    assert.equal(await give([{ kind: 'office' }], 'bob'), 0, 'not their own doing');
    assert.equal(sent.length, pushes);
    await db.doc('churches/C1').update({ status: 'suspended' });
    assert.equal(await give([{ kind: 'admin' }], 'alice'), 0, 'not in a closed church');
  });

  test('a 小組長 named by the backend is told, but not one who named themself', async () => {
    await seedChurch('C1', { alice: 'admin', bob: 'staff' });
    await db.doc('churches/C1/settings/services').set({ services: [{ id: 'sunday', name: '主日崇拜' }], ids: ['sunday'] });
    for (const uid of ['alice', 'bob']) await db.doc(`users/${uid}`).set({ fcm: { phone: `tok-${uid}` } });
    const { messaging, sent } = fakePush();
    const writes = await recordWrites(() => editSmallGroup(deps, caller('alice'), {
      churchId: 'C1', op: 'save', group: { name: '喜樂小組', service: 'sunday' }, leads: ['alice', 'bob'],
    }));
    for (const w of writes.filter((x) => x.path.includes('/members/'))) {
      // Written by the backend: the trigger has no signed-in writer.
      await onIdentitiesGiven({ db, messaging, appUrl }, 'C1', w.before, w.after, undefined);
    }
    assert.deepEqual(sent.map((p) => [p.tokens, p.body]), [[['tok-bob'], '你現在是「喜樂小組」的小組長']]);

    // Named again later by the backend, by no one: told.
    const before = await db.doc('churches/C1/members/alice').get();
    await db.doc('churches/C1/members/alice').update(withIdentities(before.data()!, [{ kind: 'admin' }, { kind: 'lead', service: 'sunday' }]));
    await onIdentitiesGiven({ db, messaging, appUrl }, 'C1', before, await db.doc('churches/C1/members/alice').get(), undefined);
    assert.deepEqual(sent.at(-1)!.tokens, ['tok-alice']);
  });

  test('renaming a duty tells none of its 負責人, but a later write giving one another 身分 tells them of it', async () => {
    await seedChurch('C1', { alice: 'admin', bob: 'staff', carol: 'staff' });
    const sunday = { id: 'sunday', name: '主日崇拜', weekday: 7, enabled: true, duties: ['司會', '司琴'], events: [] };
    await db.doc('churches/C1/settings/services').set({ services: [sunday], ids: ['sunday'] });
    for (const uid of ['alice', 'bob', 'carol']) {
      await db.doc(`churches/C1/members/${uid}`).update(withIdentities(
        (await db.doc(`churches/C1/members/${uid}`).get()).data()!,
        [...(uid === 'alice' ? [{ kind: 'admin' } as const] : []), { kind: 'dutyLead', service: 'sunday', duty: '司會' }],
      ));
      await db.doc(`users/${uid}`).set({ fcm: { phone: `tok-${uid}` } });
    }
    const { messaging, sent } = fakePush();
    const writes = await recordWrites(() => editService(deps, caller('alice'), {
      churchId: 'C1', before: sunday, after: { ...sunday, duties: ['主持', '司琴'] }, dutyRename: { from: '司會', to: '主持' },
    }));
    const members = writes.filter((x) => x.path.includes('/members/'));
    assert.equal(members.length, 3);
    for (const w of members) await onIdentitiesGiven({ db, messaging, appUrl }, 'C1', w.before, w.after, undefined);
    assert.deepEqual(sent, [], 'still the same 負責人, under its new name');
    assert.deepEqual((await db.doc('churches/C1/members/bob').get()).get('leadDuties'), ['sunday/主持']);

    // A later write that also gives bob 司琴: told of that only.
    const before = await db.doc('churches/C1/members/bob').get();
    const after = { ...before.data()!, ...withIdentities(before.data()!, [
      { kind: 'dutyLead', service: 'sunday', duty: '主持' }, { kind: 'dutyLead', service: 'sunday', duty: '司琴' },
    ]) };
    await db.doc('churches/C1/members/bob').set(after);
    await onIdentitiesGiven({ db, messaging, appUrl }, 'C1', before, await db.doc('churches/C1/members/bob').get(), 'alice');
    assert.deepEqual(sent.map((p) => [p.tokens, p.body]), [[['tok-bob'], '你現在是「主日崇拜司琴」的負責人']]);
  });

  test('dead tokens are removed, live ones kept', async () => {
    await seedChurch('C1', { alice: 'admin' });
    await db.doc('users/alice').set({ fcm: { old: 'dead', phone: 'live' } });
    const { messaging } = fakePush(['dead']);
    const n = await notifyMembers({ db, messaging, appUrl }, 'C1', ['alice'], 'reminder', () => ({ title: 't', body: 'b' }));
    assert.equal(n, 1);
    assert.deepEqual((await db.doc('users/alice').get()).get('fcm'), { phone: 'live' });
  });

  test('a token that failed for another reason is kept: a bad message or a busy FCM is not a dead device', async () => {
    await seedChurch('C1', { alice: 'admin' });
    await db.doc('users/alice').set({ fcm: { phone: 'p', tablet: 't' } });
    const { messaging } = fakePush([], { p: 'messaging/invalid-argument', t: 'messaging/internal-error' });
    const n = await notifyMembers({ db, messaging, appUrl }, 'C1', ['alice'], 'reminder', () => ({ title: 't', body: 'b' }));
    assert.equal(n, 0);
    assert.deepEqual((await db.doc('users/alice').get()).get('fcm'), { phone: 'p', tablet: 't' });
  });

  test('a token FCM calls invalid while others in the send went through is dropped', async () => {
    await seedChurch('C1', { alice: 'admin' });
    await db.doc('users/alice').set({ fcm: { phone: 'p', garbled: 'g' } });
    const { messaging } = fakePush([], { g: 'messaging/invalid-argument' });
    const n = await notifyMembers({ db, messaging, appUrl }, 'C1', ['alice'], 'reminder', () => ({ title: 't', body: 'b' }));
    assert.equal(n, 1);
    assert.deepEqual((await db.doc('users/alice').get()).get('fcm'), { phone: 'p' });
  });

  test('the web push opens an absolute HTTPS link, as FCM documents', async () => {
    await seedChurch('C1', { alice: 'admin' });
    await db.doc('users/alice').set({ fcm: { laptop: 'tok' } });
    const { messaging, sent } = fakePush();
    await notifyMembers({ db, messaging, appUrl }, 'C1', ['alice'], 'reminder', () => ({ title: 't', body: 'b', link: '/rosters' }));
    assert.equal(sent[0].webLink, 'https://app.example/c/C1?to=%2Frosters', 'through the church URL, so it opens this church');
  });

  test('another church never gets the push', async () => {
    await seedChurch('C1', { alice: 'admin' });
    await seedChurch('C2', { eve: 'admin' });
    await db.doc('users/eve').set({ fcm: { phone: 'tok-eve' } });
    const { messaging, sent } = fakePush();
    // eve is not a member of C1, so asking C1 to notify eve sends nothing.
    assert.equal(await notifyMembers({ db, messaging, appUrl }, 'C1', ['eve'], 'reminder', () => ({ title: 't', body: 'b' })), 0);
    assert.deepEqual(sent, []);
  });

  test('a logo upload bumps logoVersion; other paths are ignored', async () => {
    await seedChurch('C1', { alice: 'admin' });
    const logoDeps = { ...deps, bucket: getStorage().bucket('demo-martha.appspot.com') };
    assert.equal(await onLogoUploaded(logoDeps, 'churches/C1/logo.png', '123'), true);
    assert.equal((await db.doc('churches/C1').get()).get('logoVersion'), '123');
    assert.equal(await onLogoUploaded(logoDeps, 'other/thing.png', '1'), false);
  });
});

describe('member triggers', () => {
  const key = randomBytes(32).toString('base64');
  let revoked: string[];
  let cal: CalDeps;

  /** C1 with admins alice (who connected the calendar) and bob, and staff carol. */
  async function connected() {
    await seedChurch('C1', { alice: 'admin', bob: 'admin', carol: 'staff' });
    await db.doc('calendarTokens/C1').set({ token: seal('refresh-alice', key), connectedBy: 'alice', calendarId: 'cal' });
    await db.doc('churches/C1/settings/calendar').set({ connected: true });
    await db.doc('users/alice').set({ fcm: { phone: 'tok-alice' } });
    await db.doc('users/bob').set({ fcm: { phone: 'tok-bob' } });
  }

  /** Changes a member doc and returns it before and after. */
  async function change(uid: string, fields: Record<string, unknown>) {
    const ref = db.doc(`churches/C1/members/${uid}`);
    const before = await ref.get();
    await ref.update(fields);
    return [before, await ref.get()] as const;
  }

  beforeEach(() => {
    const { google, calls } = memoryGoogle();
    revoked = calls.revoked;
    cal = { ...deps, secretKey: key, google, config: { clientId: '', clientSecret: '', redirectUri: '', appUrl, tokenKey: key } };
  });

  test('who made a write: a person, or nobody for the backend itself', () => {
    assert.equal(editorOf({ authType: 'unknown', authId: 'alice' }), 'alice');
    assert.equal(editorOf({ authType: 'service_account', authId: 'sa@example.com' }), 'sa@example.com');
    assert.equal(editorOf({ authType: 'system', authId: 'anything' }), undefined);
    assert.equal(editorOf({ authType: 'unauthenticated' }), undefined);
  });

  test('who counts as having done it for the weekly record: a person, never the backend (system or service account)', () => {
    assert.equal(personOf({ authType: 'unknown', authId: 'alice' }), 'alice');
    assert.equal(personOf({ authType: 'service_account', authId: 'sa@example.com' }), undefined);
    assert.equal(personOf({ authType: 'system', authId: 'anything' }), undefined);
    assert.equal(personOf({ authType: 'unauthenticated' }), undefined);
  });

  test('an admin made staff keeps the calendar they connected going', async () => {
    await connected();
    await onMemberUpdated(cal, 'C1', ...(await change('alice', { role: 'staff' })));
    assert.deepEqual(revoked, []);
    assert.equal((await db.doc('calendarTokens/C1').get()).get('connectedBy'), 'alice');
  });

  test('demotion or leaving clears only that connector’s unfinished OAuth states, even before any grant exists', async () => {
    for (const changeKind of ['demoted', 'left']) {
      await clearFirestore();
      await seedChurch('C1', { alice: 'admin', bob: 'admin' });
      await seedChurch('C2', { alice: 'admin' });
      const stateFor = async (uid: string, churchId: string) => {
        const { url } = await calendarAuthUrl(cal, caller(uid), { churchId });
        return db.doc(`calendarStates/${new URL(url).searchParams.get('state')}`);
      };
      const own = await stateFor('alice', 'C1');
      const otherAdmin = await stateFor('bob', 'C1');
      const otherChurch = await stateFor('alice', 'C2');
      if (changeKind === 'demoted') {
        await onMemberUpdated(cal, 'C1', ...(await change('alice', { role: 'staff' })));
      } else {
        const alice = await db.doc('churches/C1/members/alice').get();
        await alice.ref.delete();
        const { messaging, sent } = fakePush();
        assert.deepEqual(await onMemberDeleted({ ...cal, messaging, appUrl }, 'C1', alice, undefined), { memberLeft: 0, notifications: 0, unavailable: true, calendarFeed: true, family: true });
        assert.equal(await releaseCalendarIfConnector({ ...cal, messaging, appUrl }, 'C1', 'alice'), false);
        assert.deepEqual(sent, [], 'removed by nobody: no push');
      }
      assert.equal((await own.get()).exists, false, changeKind);
      assert.equal((await otherAdmin.get()).exists, true, 'another admin’s consent stays');
      assert.equal((await otherChurch.get()).exists, true, 'the other church is independent');
      assert.deepEqual(revoked, [], 'there was nothing to revoke');
    }
  });

  test('other member changes keep the calendar', async () => {
    await connected();
    await onMemberUpdated(cal, 'C1', ...(await change('alice', { name: '愛麗絲' })));
    await onMemberUpdated(cal, 'C1', ...(await change('bob', { role: 'staff' })));
    await onMemberUpdated(cal, 'C1', ...(await change('carol', { role: 'admin' })));
    assert.equal((await db.doc('calendarTokens/C1').get()).exists, true);
  });

  test('the connector leaving: the calendar goes and the admins hear, independently', async () => {
    await connected();
    const { messaging, sent } = fakePush();
    const alice = await db.doc('churches/C1/members/alice').get();
    await alice.ref.delete();
    assert.deepEqual(await onMemberDeleted({ ...cal, messaging, appUrl }, 'C1', alice, 'alice'), { memberLeft: 1, notifications: 0, unavailable: true, calendarFeed: true, family: true });
    assert.deepEqual([revoked, sent.length], [[], 1], 'the calendar is the other trigger’s, which is tried again');
    assert.equal(await releaseCalendarIfConnector({ ...cal, messaging, appUrl }, 'C1', 'alice'), true);
    assert.deepEqual(revoked, ['refresh-alice']);
    assert.deepEqual(sent.map((p) => p.tokens), [['tok-bob'], ['tok-bob']]);
    assert.ok(sent.some((p) => p.title === 'Google 日曆已中斷連接'));
  });

  test('the push failing still releases the calendar', async () => {
    await connected();
    const push = fakePush();
    push.goDown();
    const { messaging } = push;
    const alice = await db.doc('churches/C1/members/alice').get();
    await alice.ref.delete();
    await assert.rejects(onMemberDeleted({ ...cal, messaging, appUrl }, 'C1', alice, 'alice'), /fcm unreachable/);
    await releaseCalendarIfConnector({ ...cal, messaging, appUrl }, 'C1', 'alice');
    assert.equal((await db.doc('calendarTokens/C1').get()).exists, false);
  });
});

describe('改同工的名字 (renameMember)', () => {
  test('an admin or 行政 renames someone in this church only, on its rosters too', async () => {
    await seedChurch('C1', { lead: 'admin', office: 'staff', alice: 'staff', bob: 'staff' });
    await seedChurch('C2', { alice: 'staff', carol: 'admin' });
    await db.doc('churches/C1/members/office').update({ groups: ['roster-editors', 'calendar-editors'] });
    await db.doc('churches/C1/rosters/2026-10-04_sunday').set({
      type: 'sunday',
      duties: [{ role: '司琴', people: ['alice', 'bob'], uids: { alice: 'alice', bob: 'bob' } }],
    });
    assert.deepEqual(await renameMember(deps, caller('lead'), { churchId: 'C1', uid: 'alice', name: ' 林愛麗 ' }), {});
    assert.equal((await db.doc('churches/C1/members/alice').get()).get('name'), '林愛麗');
    assert.equal((await db.doc('churches/C2/members/alice').get()).get('name'), 'alice', 'another church calls her as it does');
    assert.deepEqual((await db.doc('churches/C1/rosters/2026-10-04_sunday').get()).get('duties'), [
      { role: '司琴', people: ['林愛麗', 'bob'], uids: { 林愛麗: 'alice', bob: 'bob' } },
    ]);
    await renameMember(deps, caller('office'), { churchId: 'C1', uid: 'bob', name: '林小寶' });
    assert.equal((await db.doc('churches/C1/members/bob').get()).get('name'), '林小寶');
    await renameMember(deps, caller('lead'), { churchId: 'C1', uid: 'alice', name: '林愛麗' });
    assert.equal((await db.doc('churches/C1/members/alice').get()).get('name'), '林愛麗', 'her own name again');
  });

  test('her own new account name is hers everywhere again', async () => {
    await seedChurch('C1', { lead: 'admin', alice: 'staff' });
    await renameMember(deps, caller('lead'), { churchId: 'C1', uid: 'alice', name: '林愛麗' });
    const before = await db.doc('users/alice').get();
    await db.doc('users/alice').set({ name: '愛麗絲' });
    await syncProfileName(deps, 'alice', before, await db.doc('users/alice').get());
    assert.equal((await db.doc('churches/C1/members/alice').get()).get('name'), '愛麗絲');
  });

  test('only an admin or 行政, of someone in the church, to a name', async () => {
    await seedChurch('C1', { lead: 'admin', alice: 'staff', sundayLead: 'staff' });
    await db.doc('churches/C1/members/sundayLead').update({ leadTypes: ['sunday'] });
    await rejectsWith(renameMember(deps, caller('alice'), { churchId: 'C1', uid: 'lead', name: '壞人' }), 'permissionDenied');
    await rejectsWith(renameMember(deps, caller('sundayLead'), { churchId: 'C1', uid: 'alice', name: '愛麗' }), 'permissionDenied');
    await db.doc('churches/C1/members/alice').update({ groups: ['roster-editors', 'calendar-editors'] });
    await rejectsWith(renameMember(deps, caller('alice'), { churchId: 'C1', uid: 'lead', name: '牧師' }), 'permissionDenied');
    await rejectsWith(renameMember(deps, caller('lead'), { churchId: 'C1', uid: 'nobody', name: '愛麗' }), 'notFound');
    await db.doc('churches/C1/pendingMembers/old-huang').set({ name: '黃鎮台' });
    await rejectsWith(renameMember(deps, caller('lead'), { churchId: 'C1', uid: 'alice', name: '黃 鎮台' }), 'duplicateName');
    await rejectsWith(renameMember(deps, caller('lead'), { churchId: 'C1', uid: 'alice', name: 'Lead' }), 'duplicateName');
    await rejectsWith(renameMember(deps, caller('lead'), { churchId: 'C1', uid: 'alice', name: '  ' }), 'unknown');
    await rejectsWith(renameMember(deps, caller('lead'), { churchId: 'C1', uid: 'alice', name: '愛麗', extra: 1 }), 'unknown');
    assert.equal((await db.doc('churches/C1/members/lead').get()).get('name'), 'lead', 'not an admin, by 行政');
  });
});
