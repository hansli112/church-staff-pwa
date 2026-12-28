import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { beforeEach, describe, test } from 'node:test';

import { Timestamp, type CollectionReference } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';

import { churchPreview, createChurch, deleteChurch, purgeDeletedChurches, renameChurch, restoreChurch, setChurchTimeZone, setHeardFrom, type PurgeDeps } from '../src/church.js';
import { memoryGoogle } from '../src/memoryGoogle.js';
import { addPending, callerKey, waitingFor } from '../src/pendingMembers.js';
import { seal } from '../src/sealing.js';
import { webhookSave } from '../src/webhook.js';
import { caller, clearFirestore, db, deps, purgeDeps, rejectsWith, seedChurch, setNow } from './support.js';

const rules = JSON.parse(readFileSync(new URL('../../testdata/church_rules.json', import.meta.url), 'utf8'));

beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-10-01T10:00:00+08:00'));
});

describe('createChurch', () => {
  test('creates the church, its admin and default services in one go', async () => {
    await db.doc('users/alice').set({ name: '愛麗絲' });
    const { churchId } = await createChurch(deps, caller('alice'), { name: ' 恩典堂 ' });

    const church = await db.doc(`churches/${churchId}`).get();
    assert.equal(church.get('name'), '恩典堂');
    assert.equal(church.get('status'), 'active');
    const member = await db.doc(`churches/${churchId}/members/alice`).get();
    assert.equal(member.get('role'), 'admin');
    assert.equal(member.get('name'), '愛麗絲');
    assert.equal(member.get('uid'), 'alice');
    const services = await db.doc(`churches/${churchId}/settings/services`).get();
    assert.deepEqual(services.get('ids'), ['sunday']);
  });

  test("its services are in its maker's language, and stay as they are", async () => {
    const services = async (cid: string) => (await db.doc(`churches/${cid}/settings/services`).get()).get('services');
    const { churchId: en } = await createChurch(deps, caller('alice'), { name: 'Grace Church', language: 'en' });
    assert.deepEqual(await services(en), rules.defaultServices.en);
    assert.equal((await services(en))[0].name, 'Sunday Service');

    // An app that does not say: the language it shows, else Chinese.
    await db.doc('users/bob').set({ name: 'Bob', appLocale: 'en' });
    const { churchId: bob } = await createChurch(deps, caller('bob'), { name: 'Bob Church' });
    assert.deepEqual(await services(bob), rules.defaultServices.en);
    const { churchId: zh } = await createChurch(deps, caller('carol'), { name: '恩典堂' });
    assert.deepEqual(await services(zh), rules.defaultServices['zh-Hant']);
  });

  test('rejects an unverified email', async () => {
    await rejectsWith(
      createChurch(deps, caller('bob', { emailVerified: false }), { name: '恩典堂' }),
      'unverifiedEmail',
    );
    assert.equal((await db.collection('churches').get()).size, 0);
  });

  test('rejects a signed-out caller', async () => {
    await rejectsWith(createChurch(deps, null, { name: '恩典堂' }), 'permissionDenied');
  });

  test('two churches may have the same name, each its own', async () => {
    const a = await createChurch(deps, caller('alice'), { name: '恩典堂' });
    const b = await createChurch(deps, caller('bob'), { name: '恩典堂' });
    assert.notEqual(a.churchId, b.churchId);
    assert.equal((await db.doc(`churches/${a.churchId}/members/alice`).get()).get('role'), 'admin');
    assert.equal((await db.doc(`churches/${b.churchId}/members/bob`).get()).get('role'), 'admin');
    assert.equal((await db.doc(`churches/${b.churchId}/members/alice`).get()).exists, false);
  });

  test('rejects empty and overlong names', async () => {
    await rejectsWith(createChurch(deps, caller('alice'), { name: '   ' }), 'unknown');
    await rejectsWith(createChurch(deps, caller('alice'), { name: 'x'.repeat(61) }), 'unknown');
  });

  test('rejects a web address as the name: the invite link someone pasted into the name field', async () => {
    const links = [
      'https://marthasit.com/c/abcdEFGHijkLmnOpQrst/join/ABCDE12345',
      'http://example.com',
      ' HTTPS://marthasit.com/c/x/join/ABC ',
      'www.example.com',
      'marthasit.com/c/x/join/ABC',
    ];
    for (const name of links) {
      const e = await rejectsWith(createChurch(deps, caller('alice'), { name }), 'unknown');
      assert.equal((e as { details?: { detail?: unknown } }).details?.detail, 'nameIsUrl');
    }
    assert.equal((await db.collection('churches').get()).size, 0);
  });

  test('a name with "/", or one Firestore would not take as an ID, is a name like any other', async () => {
    for (const name of ['生命樹平安堂/livingtreepeacechurch', '/', '.', '..', '__恩典__']) {
      const { churchId } = await createChurch(deps, caller('alice'), { name });
      assert.equal((await db.doc(`churches/${churchId}`).get()).get('name'), name);
    }
  });
});

describe("a church's time zone", () => {
  test('a new church is in the one the app asks for; an older app asks for none and gets Taipei', async () => {
    const { churchId: la } = await createChurch(deps, caller('alice'), { name: '洛杉磯恩典堂', timeZone: 'America/Los_Angeles' });
    assert.equal((await db.doc(`churches/${la}`).get()).get('timeZone'), 'America/Los_Angeles');
    const { churchId: old } = await createChurch(deps, caller('alice'), { name: '恩典堂' });
    assert.equal((await db.doc(`churches/${old}`).get()).get('timeZone'), 'Asia/Taipei');
    await rejectsWith(createChurch(deps, caller('alice'), { name: '上海堂', timeZone: 'Asia/Kolkata' }), 'unknown');
    for (const timeZone of ['America/Argentina/Buenos_Aires', 'Europe/Rome', 'Europe/Madrid', 'Europe/Lisbon']) {
      const { churchId } = await createChurch(deps, caller('alice'), { name: '恩典堂', timeZone });
      assert.equal((await db.doc(`churches/${churchId}`).get()).get('timeZone'), timeZone);
    }
  });

  test('a new church is in the country the app asks for (its maker\'s phone\'s), else none', async () => {
    const { churchId: ca } = await createChurch(deps, caller('alice'), { name: 'Grace', timeZone: 'America/Toronto', country: 'CA' });
    assert.equal((await db.doc(`churches/${ca}`).get()).get('country'), 'CA');
    const { churchId: none } = await createChurch(deps, caller('alice'), { name: '恩典堂' });
    assert.equal((await db.doc(`churches/${none}`).get()).get('country'), undefined);
    await rejectsWith(createChurch(deps, caller('alice'), { name: 'Grâce', country: 'FR' }), 'unknown');
    await rejectsWith(createChurch(deps, caller('alice'), { name: 'Grâce', country: 'other' }), 'unknown');
  });

  test("an admin changes it: the calendar's cached months go, the church link's next fetch moves", async () => {
    await seedChurch('C1', { alice: 'admin', bob: 'staff' });
    setNow(new Date('2026-10-04T03:00:00+08:00'));
    await db.doc('calendarCache/C1_2026-10').set({ cid: 'C1', month: '2026-10', timeZone: 'Asia/Taipei', events: [] });
    await db.doc('linkSources/C1').set({ source: 'https://feed.example/x', fetchMinute: 270, lastAttemptDay: '2026-10-03', nextAt: Timestamp.fromDate(new Date('2026-10-04T04:30:00+08:00')) });
    await rejectsWith(setChurchTimeZone(purgeDeps, caller('bob'), { churchId: 'C1', timeZone: 'America/Chicago' }), 'permissionDenied');
    await rejectsWith(setChurchTimeZone(purgeDeps, caller('alice'), { churchId: 'C1', timeZone: 'Asia/Kolkata' }), 'unknown');
    await setChurchTimeZone(purgeDeps, caller('alice'), { churchId: 'C1', timeZone: 'America/Chicago' });
    assert.equal((await db.doc('churches/C1').get()).get('timeZone'), 'America/Chicago');
    assert.equal((await db.doc('calendarCache/C1_2026-10').get()).exists, false);
    // 14:00 on the 3rd in Chicago, tried there today already: tomorrow's 4:30.
    const nextAt = (await db.doc('linkSources/C1').get()).get('nextAt') as Timestamp;
    assert.equal(nextAt.toDate().toISOString(), new Date('2026-10-04T04:30:00-05:00').toISOString());
  });

  test('a church without a calendar changes it without a warning in the logs', async (t) => {
    await seedChurch('C1', { alice: 'admin' });
    const warn = t.mock.method(console, 'warn', () => {});
    await setChurchTimeZone(purgeDeps, caller('alice'), { churchId: 'C1', timeZone: 'America/Chicago' });
    assert.equal((await db.doc('churches/C1').get()).get('timeZone'), 'America/Chicago');
    assert.deepEqual(warn.mock.calls.map((c) => c.arguments[0]), []);
  });
});

describe('renameChurch', () => {
  test('an admin renames the church, trimmed; others may not, nor to nothing', async () => {
    await seedChurch('C1', { alice: 'admin', bob: 'staff' });
    await rejectsWith(renameChurch(deps, caller('bob'), { churchId: 'C1', name: '甲' }), 'permissionDenied');
    await rejectsWith(renameChurch(deps, caller('alice'), { churchId: 'C1', name: '  ' }), 'unknown');
    await rejectsWith(renameChurch(deps, caller('alice'), { churchId: 'C1', name: 'https://marthasit.com/c/x/join/ABC' }), 'unknown');
    await renameChurch(deps, caller('alice'), { churchId: 'C1', name: ' 恩典之家 ' });
    assert.equal((await db.doc('churches/C1').get()).get('name'), '恩典之家');
  });
});

describe('setHeardFrom', () => {
  const heard = async () => (await db.doc('churches/C1').get()).get('heardFrom');

  test('an admin says where they heard of the app, and may say again', async () => {
    await seedChurch('C1', { alice: 'admin' });
    await setHeardFrom(deps, caller('alice'), { churchId: 'C1', answer: 'friend' });
    assert.equal((await heard()).answer, 'friend');
    assert.ok((await heard()).at instanceof Timestamp);
    await setHeardFrom(deps, caller('alice'), { churchId: 'C1', answer: 'youtube' });
    assert.equal((await heard()).answer, 'youtube');
  });

  test('takes each of the options offered, and nothing else', async () => {
    await seedChurch('C1', { alice: 'admin' });
    for (const answer of ['friend', 'chat_group', 'search', 'app_store', 'instagram', 'facebook', 'threads', 'youtube', 'other']) {
      await setHeardFrom(deps, caller('alice'), { churchId: 'C1', answer });
      assert.equal((await heard()).answer, answer);
    }
    for (const answer of ['ai', 'Friend', 'my neighbour 0912-345-678', '', 1, null, undefined, ['friend']]) {
      await rejectsWith(setHeardFrom(deps, caller('alice'), { churchId: 'C1', answer }), 'unknown');
    }
    assert.equal((await heard()).answer, 'other');
  });

  test('only an admin of an open church', async () => {
    await seedChurch('C1', { alice: 'admin', bob: 'staff' });
    await seedChurch('C2', { eve: 'admin' });
    const ask = (uid: string | null) => setHeardFrom(deps, uid ? caller(uid) : null, { churchId: 'C1', answer: 'friend' });
    await rejectsWith(ask('bob'), 'permissionDenied');
    await rejectsWith(ask('eve'), 'permissionDenied');
    await assert.rejects(ask(null));
    for (const status of ['suspended', 'deleted']) {
      await db.doc('churches/C1').update({ status });
      await assert.rejects(ask('alice'), status);
    }
    assert.equal(await heard(), undefined);
  });
});

describe('delete and restore', () => {
  test('an admin deletes and restores within 30 days', async () => {
    await seedChurch('C1', { alice: 'admin', bob: 'staff' });
    await deleteChurch(deps, caller('alice'), { churchId: 'C1' });
    assert.equal((await db.doc('churches/C1').get()).get('status'), 'deleted');

    setNow(new Date('2026-10-20T10:00:00+08:00'));
    await restoreChurch(deps, caller('alice'), { churchId: 'C1' });
    const church = await db.doc('churches/C1').get();
    assert.equal(church.get('status'), 'active');
    assert.equal(church.get('deletedAt'), null);
    assert.ok((await db.doc('churches/C1/members/bob').get()).exists, 'data is intact');
  });

  test('a non-admin, or an admin of another church, cannot delete', async () => {
    await seedChurch('C1', { alice: 'admin', bob: 'staff' });
    await seedChurch('C2', { eve: 'admin' });
    await rejectsWith(deleteChurch(deps, caller('bob'), { churchId: 'C1' }), 'permissionDenied');
    await rejectsWith(deleteChurch(deps, caller('eve'), { churchId: 'C1' }), 'permissionDenied');
    assert.equal((await db.doc('churches/C1').get()).get('status'), 'active');
  });

  test('purge removes churches deleted over 30 days ago, and only those', async () => {
    await seedChurch('Old', { alice: 'admin' });
    await seedChurch('Recent', { bob: 'admin' });
    await seedChurch('Live', { carol: 'admin' });
    await db.doc('churches/Old/rosters/r1').set({ type: 'sunday', dateKey: '2026-08-02' });
    await db.doc('invites/ABCDEFGH').set({ cid: 'Old' });
    await db.doc('linkSources/Old').set({ source: 'https://x.example' });
    await db.doc('churches/Old').update({
      status: 'deleted',
      deletedAt: Timestamp.fromDate(new Date('2026-08-25T00:00:00Z')),
    });
    await db.doc('churches/Recent').update({
      status: 'deleted',
      deletedAt: Timestamp.fromDate(new Date('2026-09-20T00:00:00Z')),
    });

    const purged = await purgeDeletedChurches(purgeDeps);

    assert.deepEqual(purged, ['Old']);
    assert.equal((await db.doc('churches/Old').get()).exists, false);
    assert.equal((await db.doc('churches/Old/rosters/r1').get()).exists, false);
    assert.equal((await db.doc('churches/Old/members/alice').get()).exists, false);
    assert.equal((await db.doc('invites/ABCDEFGH').get()).exists, false);
    assert.equal((await db.doc('linkSources/Old').get()).exists, false);
    assert.ok((await db.doc('churches/Recent').get()).exists);
    assert.ok((await db.doc('churches/Live').get()).exists);
  });

  test('restore fails after 30 days', async () => {
    await seedChurch('C1', { alice: 'admin' });
    await deleteChurch(deps, caller('alice'), { churchId: 'C1' });
    setNow(new Date('2026-11-05T10:00:00+08:00'));
    await rejectsWith(restoreChurch(deps, caller('alice'), { churchId: 'C1' }), 'churchClosed');
  });
});

describe('suspension', () => {
  test('an admin cannot delete-and-restore their way out of a suspension', async () => {
    await seedChurch('C1', { alice: 'admin' }, { status: 'suspended' });
    await rejectsWith(deleteChurch(deps, caller('alice'), { churchId: 'C1' }), 'churchClosed');
    await rejectsWith(restoreChurch(deps, caller('alice'), { churchId: 'C1' }), 'churchClosed');
    assert.equal((await db.doc('churches/C1').get()).get('status'), 'suspended');
  });
});

describe('purging forgets everything about the church', () => {
  const bucket = getStorage().bucket('demo-martha.appspot.com');
  const key = randomBytes(32).toString('base64');
  const meiKey = callerKey(caller('mei', { email: 'mei@example.com' }))!;

  /** A church with something in every store that keeps anything per church. */
  async function everyStore(cid: string, pendingId: string) {
    await seedChurch(cid, { [`${cid.toLowerCase()}-admin`]: 'admin' });
    const admin = caller(`${cid.toLowerCase()}-admin`);
    const d = { ...deps, secretKey: key };
    await db.doc(`churches/${cid}/rosters/2026-10-04_sunday`).set({ type: 'sunday', dateKey: '2026-10-04', duties: [] });
    // Calendar
    await db.doc(`calendarTokens/${cid}`).set({ token: seal(`refresh-${cid}`, key), connectedBy: admin.uid, calendarId: 'cal' });
    await db.doc(`churches/${cid}/settings/calendar`).set({ connected: true, calendarId: 'cal' });
    await db.doc(`calendarCache/${cid}_2026-10`).set({ cid, month: '2026-10', events: [] });
    await db.doc(`calendarStates/state-${cid}`).set({ cid, uid: admin.uid });
    // Webhook
    await webhookSave(d, admin, { churchId: cid, url: 'https://n8n.example/hook', events: { calendar: true, roster: true } });
    await db.doc(`webhookOutbox/${cid}/rosterChanges/ev1`).set({ date: '2026-10-04', at: Timestamp.now() });
    // Church link
    await db.doc(`churches/${cid}/settings/link`).set({ source: 'https://daily.example/today.json' });
    await db.doc(`linkSources/${cid}`).set({ fetchMinute: 270, nextAt: Timestamp.now() });
    // Invites
    await db.doc(`invites/INVITE${cid.toUpperCase()}`).set({ cid, expiresAt: Timestamp.now() });
    // A pending member from a move, in the index shared with other churches
    const w = db.bulkWriter();
    addPending(deps, w, cid, { uid: pendingId, email: 'mei@example.com', data: { name: '美玉' } });
    await w.close();
    // Logo and icons
    await bucket.file(`churches/${cid}/logo.png`).save('png');
    await bucket.file(`churches/${cid}/logo-1-icon-192.png`).save('png');
  }

  /** Every document in the database, with its data, and every stored file. */
  async function everything() {
    const out: string[] = [];
    const walk = async (cols: CollectionReference[]) => {
      for (const c of cols) {
        for (const ref of await c.listDocuments()) {
          const snap = await ref.get();
          if (snap.exists) out.push(`${ref.path} ${JSON.stringify(snap.data())}`);
          await walk(await ref.listCollections());
        }
      }
    };
    await walk(await db.listCollections());
    const [files] = await bucket.getFiles({ prefix: 'churches/' });
    return [...out, ...files.map((f) => f.name)].sort();
  }

  function purgeWith(over: Partial<PurgeDeps> = {}) {
    const { google, calls } = memoryGoogle();
    const revoked = calls.revoked;
    const d: PurgeDeps = { ...purgeDeps, secretKey: key, google, config: { ...purgeDeps.config, tokenKey: key }, bucket, ...over };
    return { d, revoked };
  }

  beforeEach(async () => {
    await bucket.deleteFiles({ prefix: 'churches/' });
    await everyStore('Gone', 'p-gone');
    await everyStore('Live', 'p-live');
    await db.doc('churches/Gone').update({ status: 'deleted', deletedAt: Timestamp.fromDate(new Date('2026-08-01T00:00:00Z')) });
  });

  test('nothing about the purged church is left; another church keeps all of its own', async () => {
    const before = await everything();
    const stores = ['calendarTokens/Gone', 'calendarCache/Gone_', 'calendarStates/state-Gone', 'webhookSecrets/Gone',
      'webhookOutbox/Gone/', 'linkSources/Gone', 'invites/INVITEGONE', 'pendingIndex/',
      'churches/Gone/settings/webhook', 'churches/Gone/logo.png'];
    for (const store of stores) {
      assert.ok(before.some((line) => line.startsWith(store) && /gone/i.test(line)), `seeded ${store}`);
    }
    const { d, revoked } = purgeWith();

    assert.deepEqual(await purgeDeletedChurches(d), ['Gone']);

    const after = await everything();
    assert.deepEqual(after.filter((line) => /gone/i.test(line)), []);
    const live = (lines: string[]) => lines.filter((line) => !/gone/i.test(line) && !line.startsWith('pendingIndex/'));
    assert.deepEqual(live(after), live(before));
    assert.deepEqual(await waitingFor(deps, meiKey), [['Live', 'p-live']]);
    assert.deepEqual(revoked, ['refresh-Gone'], 'its Google grant is revoked');
  });

  test('a store that cannot be forgotten leaves the church for the next run', async () => {
    const failing = { deleteFiles: async () => Promise.reject(new Error('storage down')) };
    const { d } = purgeWith({ bucket: failing });

    assert.deepEqual(await purgeDeletedChurches(d), []);
    assert.ok((await db.doc('churches/Gone').get()).exists, 'found again tomorrow');
    assert.equal((await db.doc('linkSources/Gone').get()).exists, false, 'the other stores were still forgotten');

    assert.deepEqual(await purgeDeletedChurches(purgeWith().d), ['Gone']);
    assert.deepEqual((await everything()).filter((line) => /gone/i.test(line)), []);
  });
});

describe('churchPreview', () => {
  test('anyone, even signed out, gets an active church’s name and logo', async () => {
    await seedChurch('Grace', { pastor: 'admin' }, { name: '恩典堂', logoVersion: '17' });
    assert.deepEqual(await churchPreview(deps, null, { churchId: 'Grace' }), {
      churchId: 'Grace',
      name: '恩典堂',
      logoPath: '/c/Grace/icons/17/logo.png',
      takesJoinRequests: true,
      joinRequest: null,
      member: false,
    });
    await seedChurch('Plain', {});
    assert.equal((await churchPreview(deps, caller('x'), { churchId: 'Plain' })).logoPath, null);
  });

  test('a suspended, deleted or unknown church is not found', async () => {
    await seedChurch('Closed', {}, { status: 'suspended' });
    await seedChurch('Gone', {}, { status: 'deleted' });
    for (const churchId of ['Closed', 'Gone', 'Nope']) {
      await rejectsWith(churchPreview(deps, caller('x'), { churchId }), 'notFound');
    }
    await rejectsWith(churchPreview(deps, null, { churchId: '../x' }), 'unknown');
  });
});
