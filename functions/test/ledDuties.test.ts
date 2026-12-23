import assert from 'node:assert/strict';
import { beforeEach, test } from 'node:test';

import { FieldValue } from 'firebase-admin/firestore';

import { editLedDuties } from '../src/ledDuties.js';
import { onRosterWritten, readRosterChange } from '../src/rosterChange.js';
import { caller, clearFirestore, db, deps, fakePush, recordWrites, rejectsWith, seedChurch, settle } from './support.js';

// 服事項目的負責人: lead leads 司琴 and 敬拜 in 主日崇拜, and 敬拜 in 青年崇拜.
const leads = [
  { kind: 'dutyLead', service: 'sunday', duty: '司琴' },
  { kind: 'dutyLead', service: 'sunday', duty: '敬拜' },
  { kind: 'dutyLead', service: 'youth', duty: '敬拜' },
];

const duty = (role: string, people: string[] = [], uids: Record<string, string> = {}) => ({ role, people, uids });
const day = (duties: ReturnType<typeof duty>[], events: unknown[] = []) => ({ type: 'sunday', dateKey: '2030-10-06', duties, events });
const ID = '2030-10-06_sunday';

async function church() {
  await seedChurch('C1', { admin: 'admin', lead: 'staff', staff: 'staff' });
  await db.doc('churches/C1/settings/services').set({ services: [{ id: 'sunday', name: '主日崇拜' }, { id: 'youth', name: '青年崇拜' }], ids: ['sunday', 'youth'] });
  await db.doc('churches/C1/members/lead').update({ leadDuties: ['sunday/司琴', 'sunday/敬拜', 'youth/敬拜'], identities: leads });
}

beforeEach(clearFirestore);

test("a duty's 負責人 arranges the duties they lead, and only those", async () => {
  await church();
  const before = day([duty('司會', ['老王'], { 老王: 'admin' }), duty('司琴')]);
  await db.doc(`churches/C1/rosters/${ID}`).set(before);
  const after = day([duty('司會', ['老王'], { 老王: 'admin' }), duty('司琴', ['美玉'], { 美玉: 'staff' })]);
  await editLedDuties(deps, caller('lead'), { churchId: 'C1', before: { [ID]: before }, after: { [ID]: after }, via: 'app' });
  const saved = await db.doc(`churches/C1/rosters/${ID}`).get();
  assert.deepEqual(saved.get('duties'), after.duties);
  assert.equal(saved.get('via'), 'app');

  const other = day([duty('司會', ['美玉'], { 美玉: 'staff' }), duty('司琴', ['美玉'], { 美玉: 'staff' })]);
  await rejectsWith(
    editLedDuties(deps, caller('lead'), { churchId: 'C1', before: { [ID]: after }, after: { [ID]: other }, via: 'app' }),
    'permissionDenied',
  );
  assert.deepEqual((await db.doc(`churches/C1/rosters/${ID}`).get()).get('duties'), after.duties);
});

test("an older app's undecided is taken but not stored, and reads as empty in the conflict check", async () => {
  await church();
  const stored = day([{ ...duty('司會'), undecided: true } as ReturnType<typeof duty>, duty('司琴')]);
  await db.doc(`churches/C1/rosters/${ID}`).set(stored);
  // A newer app sends the day without it.
  const shown = day([duty('司會'), duty('司琴')]);
  const after = day([duty('司會'), duty('司琴', ['美玉'], { 美玉: 'staff' })]);
  await editLedDuties(deps, caller('lead'), { churchId: 'C1', before: { [ID]: shown }, after: { [ID]: after }, via: 'app' });
  assert.deepEqual((await db.doc(`churches/C1/rosters/${ID}`).get()).get('duties'), after.duties);
  // An older one still sends it.
  const left = day([duty('司會'), { ...duty('司琴'), undecided: true } as ReturnType<typeof duty>]);
  await editLedDuties(deps, caller('lead'), { churchId: 'C1', before: { [ID]: after }, after: { [ID]: left }, via: 'app' });
  assert.deepEqual((await db.doc(`churches/C1/rosters/${ID}`).get()).get('duties'), [duty('司會'), duty('司琴')]);
});

test('a day changed meanwhile is refused with conflict, not overwritten', async () => {
  await church();
  const shown = day([duty('司琴')]);
  const newer = day([duty('司琴', ['老王'], { 老王: 'admin' })]);
  await db.doc(`churches/C1/rosters/${ID}`).set(newer);
  await rejectsWith(
    editLedDuties(deps, caller('lead'), {
      churchId: 'C1', before: { [ID]: shown }, after: { [ID]: day([duty('司琴', ['美玉'], { 美玉: 'staff' })]) }, via: 'app',
    }),
    'conflict',
  );
  assert.deepEqual((await db.doc(`churches/C1/rosters/${ID}`).get()).get('duties'), newer.duties);
});

test('nor the day itself: its 特別活動 stay as they are, and it is not deleted', async () => {
  await church();
  const before = day([duty('司琴')]);
  await db.doc(`churches/C1/rosters/${ID}`).set(before);
  const tagged = day([duty('司琴')], [{ name: '聖餐', color: 0 }]);
  await rejectsWith(
    editLedDuties(deps, caller('lead'), { churchId: 'C1', before: { [ID]: before }, after: { [ID]: tagged }, via: 'app' }),
    'permissionDenied',
  );
  await rejectsWith(
    editLedDuties(deps, caller('lead'), { churchId: 'C1', before: { [ID]: before }, after: { [ID]: null }, via: 'app' }),
    'permissionDenied',
  );
});

test("an event's roster, in no service, is its group's 負責人's: a duty's 負責人 arranges nothing of it", async () => {
  await church();
  const ev = { kind: 'event', eventId: 'xmas', title: '聖誕晚會', dateKey: '2030-12-24', endDateKey: '2030-12-24', events: [] };
  const before = { ...ev, duties: [duty('敬拜'), duty('招待')] };
  await db.doc('churches/C1/rosters/ev_xmas').set(before);
  const after = { ...ev, duties: [duty('敬拜', ['美玉'], { 美玉: 'staff' }), duty('招待')] };
  await rejectsWith(
    editLedDuties(deps, caller('lead'), { churchId: 'C1', before: { ev_xmas: before }, after: { ev_xmas: after }, via: 'app' }),
    'permissionDenied',
  );
});

test('someone who leads no duty arranges nothing here', async () => {
  await church();
  const before = day([duty('司琴')]);
  await db.doc(`churches/C1/rosters/${ID}`).set(before);
  const after = day([duty('司琴', ['美玉'], { 美玉: 'staff' })]);
  await rejectsWith(
    editLedDuties(deps, caller('staff'), { churchId: 'C1', before: { [ID]: before }, after: { [ID]: after }, via: 'app' }),
    'permissionDenied',
  );
  // Nor a 事工's 負責人: a 事工 links no duty.
  await db.doc('churches/C1/settings/ministries').set({
    ministries: [{ id: 'worship', name: '敬拜團', duties: [{ service: 'sunday', duty: '司琴' }] }],
    ids: ['worship'],
  });
  await db.doc('churches/C1/members/lead').update({ leadDuties: [], identities: [], leadMinistries: ['worship'] });
  await rejectsWith(
    editLedDuties(deps, caller('lead'), { churchId: 'C1', before: { [ID]: before }, after: { [ID]: after }, via: 'app' }),
    'permissionDenied',
  );
});

test("a day not made yet: from the service's template, with people only on the duties it leads", async () => {
  await church();
  const mine = day([duty('司會'), duty('司琴', ['美玉'], { 美玉: 'staff' })]);
  await editLedDuties(deps, caller('lead'), { churchId: 'C1', before: { [ID]: null }, after: { [ID]: mine }, via: 'app' });
  const saved = await db.doc(`churches/C1/rosters/${ID}`).get();
  assert.deepEqual(saved.get('duties'), mine.duties);
  assert.equal(saved.get('type'), 'sunday');

  const other = '2030-10-13_sunday';
  await rejectsWith(
    editLedDuties(deps, caller('lead'), {
      churchId: 'C1',
      before: { [other]: null },
      after: { [other]: { ...day([duty('司會', ['美玉'], { 美玉: 'staff' })]), dateKey: '2030-10-13' } },
      via: 'app',
    }),
    'permissionDenied',
  );
  await rejectsWith(
    editLedDuties(deps, caller('lead'), {
      churchId: 'C1', before: { '2030-10-13_youth': null }, after: { '2030-10-13_youth': mine }, via: 'app',
    }),
    'unknown',
  );
});

test("a day as an older version stored it compares equal to the app's copy", async () => {
  await church();
  // No events, and a uid left behind by a name taken off.
  await db.doc(`churches/C1/rosters/${ID}`).set({ type: 'sunday', dateKey: '2030-10-06', duties: [{ role: '司琴', people: [], uids: { 老王: 'admin' } }] });
  const after = day([duty('司琴', ['美玉'], { 美玉: 'staff' })]);
  await editLedDuties(deps, caller('lead'), { churchId: 'C1', before: { [ID]: day([duty('司琴')]) }, after: { [ID]: after }, via: 'app' });
  assert.deepEqual((await db.doc(`churches/C1/rosters/${ID}`).get()).get('duties'), after.duties);
});

test('someone who leads nothing makes no day either, not even an empty one', async () => {
  await church();
  await rejectsWith(
    editLedDuties(deps, caller('staff'), { churchId: 'C1', before: { [ID]: null }, after: { [ID]: day([]) }, via: 'app' }),
    'permissionDenied',
  );
  const ev = { kind: 'event', eventId: 'fake', title: '假活動', dateKey: '2030-12-24', endDateKey: '2030-12-24', duties: [], events: [] };
  await rejectsWith(
    editLedDuties(deps, caller('lead'), { churchId: 'C1', before: { ev_fake: null }, after: { ev_fake: ev }, via: 'app' }),
    'permissionDenied',
  );
  assert.equal((await db.doc(`churches/C1/rosters/${ID}`).get()).exists, false);
});

test('the 負責人 hears nothing of their own change, made here; the others put on do', async () => {
  await church();
  await db.doc('users/lead').set({ fcm: { phone: 'tok-lead' } });
  await db.doc('users/staff').set({ fcm: { phone: 'tok-staff' } });
  const before = day([duty('司琴')]);
  await db.doc(`churches/C1/rosters/${ID}`).set(before);
  const after = day([duty('司琴', ['小李', '美玉'], { 小李: 'lead', 美玉: 'staff' })]);
  const writes = await recordWrites(() =>
    editLedDuties(deps, caller('lead'), { churchId: 'C1', before: { [ID]: before }, after: { [ID]: after }, via: 'app' }));
  const push = fakePush();
  const pushDeps = { ...deps, messaging: push.messaging, appUrl: 'https://app.example' };
  const [w] = writes.filter((x) => x.path.endsWith(ID));
  // Written by the backend: the trigger has no signed-in writer.
  await onRosterWritten(pushDeps, 'C1', w.before, w.after, undefined, 'led1');
  await settle(pushDeps);
  assert.deepEqual(push.sent.map((p) => p.tokens), [['tok-staff']]);
  assert.equal((await readRosterChange(deps, 'C1', w.before, w.after, undefined))?.editor?.uid, 'lead', 'and the webhook names them');

  // A later write by the backend (a swap taken) is not theirs.
  const ref = db.doc(`churches/C1/rosters/${ID}`);
  const was = await ref.get();
  await ref.update({ duties: [duty('司琴', ['美玉'], { 美玉: 'staff' })], via: 'swap', updatedAt: FieldValue.serverTimestamp() });
  assert.equal((await readRosterChange(deps, 'C1', was, await ref.get(), undefined))?.editor, null);

  // Nor one that leaves updatedAt as it was (a rename, a claim).
  await recordWrites(() =>
    editLedDuties(deps, caller('lead'), { churchId: 'C1', before: { [ID]: day([duty('司琴', ['美玉'], { 美玉: 'staff' })]) }, after: { [ID]: after }, via: 'app' }));
  const mine = await ref.get();
  await ref.update({ duties: [duty('司琴', ['小李', '美玉'], { 小李: 'lead', 美玉: 'lin' })] });
  assert.equal((await readRosterChange(deps, 'C1', mine, await ref.get(), undefined))?.editor, null);
});

// 事工負責人臨時加服事項目 (2026-12-10): media's 負責人 adds 攝影 to one day of 主日崇拜.
async function ministryChurch() {
  await seedChurch('C1', { admin: 'admin', media: 'staff', staff: 'staff' });
  await db.doc('churches/C1/settings/services').set({
    services: [{ id: 'sunday', name: '主日崇拜', duties: ['司會', '司琴'] }, { id: 'youth', name: '青年崇拜', duties: ['司會'] }],
    ids: ['sunday', 'youth'],
  });
  await db.doc('churches/C1/settings/ministries').set({ ministries: [{ id: 'media', name: '多媒體' }], ids: ['media'] });
  await db.doc('churches/C1/members/media').update({ leadMinistries: ['media'], identities: [{ kind: 'lead', ministry: 'media' }] });
}

test("a 事工's 負責人 adds a duty to one day and leads it: arranges it there, nothing else of the day", async () => {
  await ministryChurch();
  const before = day([duty('司會', ['老王'], { 老王: 'admin' }), duty('司琴')]);
  await db.doc(`churches/C1/rosters/${ID}`).set({ ...before, dutyOrder: ['司琴', '司會'] });
  const added = day([...before.duties, duty('攝影')]);
  await editLedDuties(deps, caller('media'), { churchId: 'C1', before: { [ID]: before }, after: { [ID]: added }, via: 'app' });

  const saved = await db.doc(`churches/C1/rosters/${ID}`).get();
  assert.deepEqual(saved.get('duties'), added.duties);
  assert.deepEqual(saved.get('dutyOrder'), ['司琴', '司會']);
  const me = await db.doc('churches/C1/members/media').get();
  assert.deepEqual(me.get('leadDuties'), ['sunday/攝影']);
  assert.deepEqual(me.get('identities'), [{ kind: 'lead', ministry: 'media' }, { kind: 'dutyLead', service: 'sunday', duty: '攝影' }]);
  assert.deepEqual(me.get('leadMinistries'), ['media']);
  assert.equal(me.get('identitiesBy'), undefined, 'nobody tells them what they did themselves');
  // The service's own duties stay as they were.
  assert.deepEqual((await db.doc('churches/C1/settings/services').get()).get('services')[0].duties, ['司會', '司琴']);

  // They lead it now: put someone on it, but not on another duty.
  const staffed = day([...before.duties, duty('攝影', ['美玉'], { 美玉: 'staff' })]);
  await editLedDuties(deps, caller('media'), { churchId: 'C1', before: { [ID]: added }, after: { [ID]: staffed }, via: 'app' });
  assert.deepEqual((await db.doc(`churches/C1/rosters/${ID}`).get()).get('duties'), staffed.duties);
  const other = day([duty('司會', ['美玉'], { 美玉: 'staff' }), duty('司琴'), staffed.duties[2]]);
  await rejectsWith(
    editLedDuties(deps, caller('media'), { churchId: 'C1', before: { [ID]: staffed }, after: { [ID]: other }, via: 'app' }),
    'permissionDenied',
  );
});

test('a 事工 lead adds one duty at a time, never one the service has, nor a name that is no name', async () => {
  await ministryChurch();
  const before = day([duty('司會', ['老王'], { 老王: 'admin' })]);
  await db.doc(`churches/C1/rosters/${ID}`).set(before);
  const ask = (after: ReturnType<typeof day>) =>
    editLedDuties(deps, caller('media'), { churchId: 'C1', before: { [ID]: before }, after: { [ID]: after }, via: 'app' });
  // 司琴 is the service's own, left off this day: not theirs to lead.
  await rejectsWith(ask(day([...before.duties, duty('司琴')])), 'permissionDenied');
  await rejectsWith(ask(day([...before.duties, duty('攝影'), duty('燈光')])), 'permissionDenied');
  await rejectsWith(ask(day([...before.duties, duty(' 攝影')])), 'permissionDenied');
  await rejectsWith(ask(day([...before.duties, duty('')])), 'permissionDenied');
  await rejectsWith(ask(day([...before.duties, duty('攝'.repeat(41))])), 'permissionDenied');
  await rejectsWith(ask(day([duty('司會', ['美玉'], { 美玉: 'staff' }), duty('攝影')])), 'permissionDenied');
  assert.deepEqual((await db.doc(`churches/C1/rosters/${ID}`).get()).get('duties'), before.duties);
  assert.deepEqual((await db.doc('churches/C1/members/media').get()).get('leadDuties') ?? [], []);
});

test('someone who leads no 事工 adds no duty: not a plain 同工, not a duty 負責人 of another one', async () => {
  await ministryChurch();
  const before = day([duty('司會')]);
  await db.doc(`churches/C1/rosters/${ID}`).set(before);
  const after = day([duty('司會'), duty('攝影')]);
  await rejectsWith(
    editLedDuties(deps, caller('staff'), { churchId: 'C1', before: { [ID]: before }, after: { [ID]: after }, via: 'app' }),
    'permissionDenied',
  );
  await db.doc('churches/C1/members/staff').update({ leadDuties: ['sunday/司琴'], identities: [{ kind: 'dutyLead', service: 'sunday', duty: '司琴' }] });
  await rejectsWith(
    editLedDuties(deps, caller('staff'), { churchId: 'C1', before: { [ID]: before }, after: { [ID]: after }, via: 'app' }),
    'permissionDenied',
  );
  assert.deepEqual((await db.doc(`churches/C1/rosters/${ID}`).get()).get('duties'), before.duties);
});

test('a day not made yet is made with the new duty, and its other duties empty; an event roster takes none', async () => {
  await ministryChurch();
  const made = day([duty('司會'), duty('司琴'), duty('攝影', ['美玉'], { 美玉: 'staff' })]);
  await rejectsWith(
    editLedDuties(deps, caller('media'), {
      churchId: 'C1', before: { [ID]: null }, after: { [ID]: day([duty('司會', ['老王'], { 老王: 'admin' }), duty('司琴'), duty('攝影')]) }, via: 'app',
    }),
    'permissionDenied',
  );
  await editLedDuties(deps, caller('media'), { churchId: 'C1', before: { [ID]: null }, after: { [ID]: made }, via: 'app' });
  const saved = await db.doc(`churches/C1/rosters/${ID}`).get();
  assert.deepEqual(saved.get('duties'), made.duties);
  assert.equal(saved.get('type'), 'sunday');
  assert.deepEqual((await db.doc('churches/C1/members/media').get()).get('leadDuties'), ['sunday/攝影']);

  const ev = { kind: 'event', eventId: 'xmas', title: '聖誕晚會', dateKey: '2030-12-24', endDateKey: '2030-12-24', events: [] };
  const evBefore = { ...ev, duties: [duty('招待')] };
  await db.doc('churches/C1/rosters/ev_xmas').set(evBefore);
  await rejectsWith(
    editLedDuties(deps, caller('media'), {
      churchId: 'C1', before: { ev_xmas: evBefore }, after: { ev_xmas: { ...ev, duties: [duty('招待'), duty('攝影')] } }, via: 'app',
    }),
    'permissionDenied',
  );
});

test('a name with a new line or another control character is no name: it could pass for another service\'s duty line', async () => {
  await ministryChurch();
  const before = day([duty('司會', ['老王'], { 老王: 'admin' }), duty('司琴')]);
  await db.doc(`churches/C1/rosters/${ID}`).set(before);
  for (const name of ['x\nyouth/y', '攝\n影', '攝\r影', '攝\t影', '攝\u0085影', '攝\u0000影']) {
    await rejectsWith(
      editLedDuties(deps, caller('media'), { churchId: 'C1', before: { [ID]: before }, after: { [ID]: day([...before.duties, duty(name)]) }, via: 'app' }),
      'permissionDenied',
    );
  }
  const me = await db.doc('churches/C1/members/media').get();
  assert.equal(me.get('leadDuties'), undefined);
  assert.deepEqual(me.get('identities'), [{ kind: 'lead', ministry: 'media' }]);
  assert.deepEqual((await db.doc(`churches/C1/rosters/${ID}`).get()).get('duties'), before.duties);
});

test('the 身分 a member may hold are firestore.rules\': past 20 nothing is added, and says so', async () => {
  await ministryChurch();
  const held = (n: number) => Array.from({ length: n }, (_, i) => ({ kind: 'dutyLead', service: 'youth', duty: `項目${i}` }));
  const lead = { kind: 'lead', ministry: 'media' };
  const before = day([duty('司會'), duty('司琴')]);
  await db.doc(`churches/C1/rosters/${ID}`).set(before);
  const ask = () =>
    editLedDuties(deps, caller('media'), { churchId: 'C1', before: { [ID]: before }, after: { [ID]: day([...before.duties, duty('攝影')]) }, via: 'app' });

  const full = [lead, ...held(19)];
  await db.doc('churches/C1/members/media').update({ identities: full, leadDuties: held(19).map((h) => `youth/${h.duty}`) });
  await rejectsWith(ask(), 'quotaExceeded');
  const me = await db.doc('churches/C1/members/media').get();
  assert.equal(me.get('identities').length, 20, 'as it was');
  assert.deepEqual((await db.doc(`churches/C1/rosters/${ID}`).get()).get('duties'), before.duties);

  // One short of it: the twentieth is the last.
  await db.doc('churches/C1/members/media').update({ identities: [lead, ...held(18)], leadDuties: held(18).map((h) => `youth/${h.duty}`) });
  await ask();
  assert.equal((await db.doc('churches/C1/members/media').get()).get('identities').length, 20);
});

test('a day not made yet keeps the service\'s duties when a new one is added: not made with only the new one', async () => {
  await ministryChurch();
  await rejectsWith(
    editLedDuties(deps, caller('media'), {
      churchId: 'C1', before: { [ID]: null }, after: { [ID]: day([duty('司會'), duty('攝影', ['美玉'], { 美玉: 'staff' })]) }, via: 'app',
    }),
    'permissionDenied',
  );
  await rejectsWith(
    editLedDuties(deps, caller('media'), { churchId: 'C1', before: { [ID]: null }, after: { [ID]: day([duty('攝影')]) }, via: 'app' }),
    'permissionDenied',
  );
  assert.equal((await db.doc(`churches/C1/rosters/${ID}`).get()).exists, false);
  assert.equal((await db.doc('churches/C1/members/media').get()).get('leadDuties'), undefined);
});

test('a name someone else already leads in the service is not added this way, on any day', async () => {
  await ministryChurch();
  // 攝影 is staff's, given by an admin; it is on some days, not on this one.
  await db.doc('churches/C1/members/staff').update({
    leadDuties: ['sunday/攝影'], identities: [{ kind: 'dutyLead', service: 'sunday', duty: '攝影' }],
  });
  const before = day([duty('司會'), duty('司琴')]);
  await db.doc(`churches/C1/rosters/${ID}`).set(before);
  await rejectsWith(
    editLedDuties(deps, caller('media'), { churchId: 'C1', before: { [ID]: before }, after: { [ID]: day([...before.duties, duty('攝影')]) }, via: 'app' }),
    'permissionDenied',
  );
  assert.equal((await db.doc('churches/C1/members/media').get()).get('leadDuties'), undefined);
  assert.deepEqual((await db.doc(`churches/C1/rosters/${ID}`).get()).get('duties'), before.duties);
  // The same name in another service is another duty: free to add there.
  const youthId = '2030-10-05_youth';
  const youth = { type: 'youth', dateKey: '2030-10-05', duties: [duty('司會')], events: [] };
  await db.doc(`churches/C1/rosters/${youthId}`).set(youth);
  await editLedDuties(deps, caller('media'), {
    churchId: 'C1', before: { [youthId]: youth }, after: { [youthId]: { ...youth, duties: [duty('司會'), duty('攝影')] } }, via: 'app',
  });
  assert.deepEqual((await db.doc('churches/C1/members/media').get()).get('leadDuties'), ['youth/攝影']);
});

test('a name someone else leads is refused with a reason of its own', async () => {
  await ministryChurch();
  await db.doc('churches/C1/members/staff').update({
    leadDuties: ['sunday/攝影'], identities: [{ kind: 'dutyLead', service: 'sunday', duty: '攝影' }],
  });
  const before = day([duty('司會'), duty('司琴')]);
  await db.doc(`churches/C1/rosters/${ID}`).set(before);
  await assert.rejects(
    editLedDuties(deps, caller('media'), { churchId: 'C1', before: { [ID]: before }, after: { [ID]: day([...before.duties, duty('攝影')]) }, via: 'app' }),
    (e: { code: string; details: { reason?: string; detail?: string } }) => e.code === 'permission-denied' && e.details.detail === 'dutyHasLead',
  );
});

test('a duty added on a day is theirs until that day is over: noted by day, the latest day of that name kept', async () => {
  await ministryChurch();
  const later = { type: 'sunday', dateKey: '2030-10-13', duties: [duty('司會'), duty('司琴')], events: [] };
  const laterId = '2030-10-13_sunday';
  const earlier = day([duty('司會'), duty('司琴')]);
  await db.doc(`churches/C1/rosters/${laterId}`).set(later);
  await db.doc(`churches/C1/rosters/${ID}`).set(earlier);
  const add = (id: string, before: { duties: ReturnType<typeof duty>[] }) =>
    editLedDuties(deps, caller('media'), {
      churchId: 'C1',
      before: { [id]: id === ID ? earlier : later },
      after: { [id]: { ...(id === ID ? earlier : later), duties: [...before.duties, duty('攝影')] } },
      via: 'app',
    });
  await add(laterId, later);
  let me = await db.doc('churches/C1/members/media').get();
  assert.deepEqual(me.get('tempDutyLeads'), { 'sunday/攝影': '2030-10-13' });
  assert.equal(me.get('tempDutyLeadsEnd'), '2030-10-13');
  // The same name on an earlier day: they lead it already, the later day stays.
  await add(ID, earlier);
  me = await db.doc('churches/C1/members/media').get();
  assert.deepEqual(me.get('tempDutyLeads'), { 'sunday/攝影': '2030-10-13' });
  assert.deepEqual(me.get('leadDuties'), ['sunday/攝影']);
});

test('a duty an admin gave them stays theirs: adding that name on a day notes nothing to take back', async () => {
  await ministryChurch();
  await db.doc('churches/C1/members/media').update({
    leadDuties: ['sunday/攝影'],
    identities: [{ kind: 'lead', ministry: 'media' }, { kind: 'dutyLead', service: 'sunday', duty: '攝影' }],
  });
  const before = day([duty('司會'), duty('司琴')]);
  await db.doc(`churches/C1/rosters/${ID}`).set(before);
  await editLedDuties(deps, caller('media'), {
    churchId: 'C1', before: { [ID]: before }, after: { [ID]: day([...before.duties, duty('攝影')]) }, via: 'app',
  });
  const me = await db.doc('churches/C1/members/media').get();
  assert.equal(me.get('tempDutyLeads'), undefined);
  assert.equal(me.get('tempDutyLeadsEnd'), undefined);
});
