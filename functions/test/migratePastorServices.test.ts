import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { applyPlan, planPastorServices, restorePastorServices, stillTakenOff } from '../scripts/migrate-pastor-services.js';
import { powersOf } from '../src/powers.js';
import { clearFirestore, db, seedChurch } from './support.js';

// The 牧者 of given services made the one kind of 牧者 (scripts/migrate-pastor-services.ts).

const ids = ['sunday', 'youth', 'old'];
const get = async (path: string) => (await db.doc(`churches/${path}`).get()).data()!;
const partly = (services: string[], more: Record<string, unknown> = {}) => ({ identities: [{ kind: 'pastor', services }], leadTypes: services, ...more });
const leads = (m: Record<string, unknown>) => ids.filter((s) => powersOf(m, ['sunday', 'youth']).leadsService(s));

beforeEach(async () => {
  await clearFirestore();
  await seedChurch('C1', { admin: 'admin', p: 'staff', both: 'staff', whole: 'staff', lead: 'staff' });
  await db.doc('churches/C1/settings/services').set({ services: [{ id: 'sunday', name: '主日' }, { id: 'youth', name: '青年' }], ids });
  await db.doc('churches/C1/members/p').update(partly(['sunday'], { notificationPrefs: { muted: ['reminder'] }, zones: [{ serviceType: 'youth', duties: [], smallGroups: [] }] }));
  await db.doc('churches/C1/members/both').update({
    groups: ['roster-editors'],
    identities: [{ kind: 'lead', service: 'sunday' }, { kind: 'pastor', services: ['sunday', 'youth'] }, { kind: 'lead', service: 'old' }],
    leadTypes: ['sunday', 'old', 'youth'],
  });
  await db.doc('churches/C1/members/whole').update({ groups: ['pastors'], identities: [{ kind: 'pastor' }], pastorOff: ['youth'] });
  await db.doc('churches/C1/members/lead').update({ identities: [{ kind: 'lead', service: 'sunday' }], leadTypes: ['sunday'] });
  await db.doc('churches/C1/pendingMembers/mei').set({ name: '美', identities: [{ kind: 'office' }, { kind: 'pastor', services: ['youth'] }] });
});

const paths = ['C1/members/p', 'C1/members/both', 'C1/members/whole', 'C1/members/lead', 'C1/pendingMembers/mei'];
const all = async () => Object.fromEntries(await Promise.all(paths.map(async (p) => [p, await get(p)] as const)));

describe('planning', () => {
  test('writes nothing, and says who is moved with what they led and lead', async () => {
    const before = await all();
    const plan = await planPastorServices(db);
    assert.deepEqual(plan.refused, []);
    assert.deepEqual(plan.moves.map((m) => m.path).sort(), ['churches/C1/members/both', 'churches/C1/members/p', 'churches/C1/pendingMembers/mei']);
    const p = plan.moves.find((m) => m.path.endsWith('/p'))!;
    assert.deepEqual(p.leads, ['sunday']);
    assert.deepEqual(p.after.pastorOff, ['youth', 'old']);
    assert.deepEqual(await all(), before);
  });

  test('says what the rules now let them see besides: 奉獻 of theirs, 人數 of what is no service’s', async () => {
    await db.doc('churches/C1').update({ offeringSince: '2026-10-01' });
    await db.doc('churches/C1/smallGroups/joy').set({ name: '喜樂', service: '' });
    await db.doc('churches/C1/smallGroups/hope').set({ name: '盼望', service: 'youth' });
    await db.doc('churches/C1/attendance/ministry:worship/days/2026-12-20').set({ count: 3 });
    await db.doc('churches/C1/attendance/small:joy/days/2026-12-20').set({ count: 3 });
    await db.doc('churches/C1/attendance/small:hope/days/2026-12-20').set({ count: 3 });
    const p = (await planPastorServices(db)).moves.find((m) => m.path.endsWith('/p'))!;
    assert.deepEqual(p.alsoSees, { offering: ['sunday'], attendance: ['ministry:worship', 'small:joy'] });
  });

  const alsoSees = async (who: string) => (await planPastorServices(db)).moves.find((m) => m.path.endsWith(`/${who}`))!.alsoSees;

  test('not what they see already: named 財務, 行政 let see the 奉獻, or asked to fill in the 人數', async () => {
    await db.doc('churches/C1').update({ offeringSince: '2026-10-01' });
    await db.doc('churches/C1/attendance/ministry:worship').set({ fillers: ['p'] });
    await db.doc('churches/C1/attendance/ministry:worship/days/2026-12-20').set({ count: 3 });
    await db.doc('churches/C1/settings/offering').set({ finance: ['p'], officeSees: false });
    assert.deepEqual(await alsoSees('p'), { offering: [], attendance: [] });
    assert.deepEqual((await alsoSees('both')).offering, ['sunday', 'youth']);
    await db.doc('churches/C1/settings/offering').set({ finance: [], officeSees: true });
    assert.deepEqual(await alsoSees('both'), { offering: [], attendance: [] });
    assert.deepEqual((await alsoSees('p')).offering, ['sunday']);
  });

  test('奉獻 turned off: the amounts kept from before are still read', async () => {
    assert.deepEqual((await alsoSees('both')).offering, []);
    await db.doc('churches/C1/offerings/service:youth/days/2026-12-20').set({ amounts: { a: 1 } });
    assert.deepEqual((await alsoSees('both')).offering, ['youth']);
    assert.deepEqual((await alsoSees('p')).offering, []);
  });

  test('a 小組 closed whose 人數 are kept: seen only by one nothing is taken off', async () => {
    await db.doc('churches/C1/attendance/small:gone/days/2026-12-20').set({ count: 3 });
    assert.deepEqual((await alsoSees('p')).attendance, []);
    await db.doc('churches/C1/members/p').update(partly(ids));
    assert.deepEqual((await alsoSees('p')).attendance, ['small:gone']);
  });

  test('refuses everyone of a church with a service not in its `ids`: it would come to be led', async () => {
    await db.doc('churches/C1/settings/services').update({ ids: ['sunday', 'old'] });
    const plan = await planPastorServices(db);
    assert.deepEqual(plan.moves, []);
    assert.equal(plan.refused.length, 3);
    assert.match(plan.refused[0].why, /youth/);
  });

  test('refuses one who would lead other services than now, or none the church has', async () => {
    await db.doc('churches/C1/members/p').update({ identities: [{ kind: 'pastor', services: ['sunday', 'youth'] }], leadTypes: ['sunday'] });
    await db.doc('churches/C1/members/both').update(partly(['old'], { groups: [] }));
    const plan = await planPastorServices(db);
    assert.deepEqual(plan.refused.map((r) => r.path).sort(), ['churches/C1/members/both', 'churches/C1/members/p']);
    assert.deepEqual(plan.moves.map((m) => m.path), ['churches/C1/pendingMembers/mei']);
  });
});

describe('moving', () => {
  test('before and after they lead the same; everything else stays; once', async () => {
    const before = await all();
    const plan = await planPastorServices(db);
    assert.deepEqual(await applyPlan(db, plan.moves), { written: plan.moves.map((m) => m.path), skipped: [] });
    const after = await all();
    for (const path of ['C1/members/p', 'C1/members/both']) assert.deepEqual(leads(after[path]), leads(before[path]), path);
    const p = after['C1/members/p'];
    assert.deepEqual(p, { ...before['C1/members/p'], groups: ['pastors'], identities: [{ kind: 'pastor' }], leadTypes: [], pastorOff: ['youth', 'old'] });
    const both = after['C1/members/both'];
    assert.deepEqual(both.groups, ['roster-editors', 'pastors'], 'groups as they were');
    assert.deepEqual(both.identities, [{ kind: 'lead', service: 'sunday' }, { kind: 'pastor' }, { kind: 'lead', service: 'old' }]);
    assert.deepEqual(both.leadTypes, ['sunday', 'old']);
    assert.deepEqual(both.pastorOff, ['old']);
    assert.deepEqual(after['C1/pendingMembers/mei'], { name: '美', identities: [{ kind: 'office' }, { kind: 'pastor' }], pastorOff: ['sunday', 'old'] });
    for (const path of ['C1/members/whole', 'C1/members/lead']) assert.deepEqual(after[path], before[path]);
    assert.deepEqual((await planPastorServices(db)).moves, [], 'nothing left to move');
  });

  test('anyone who would see more: nothing is written, unless that is asked for', async () => {
    await db.doc('churches/C1/attendance/ministry:worship/days/2026-12-20').set({ count: 3 });
    const before = await all();
    const { moves } = await planPastorServices(db);
    await assert.rejects(applyPlan(db, moves), /--allow-seeing-more/);
    assert.deepEqual(await all(), before);
    assert.equal((await applyPlan(db, moves, { seeingMore: true })).written.length, 3);
  });

  test('half way: each is one or the other, leading the same', async () => {
    const before = await all();
    const plan = await planPastorServices(db);
    await applyPlan(db, plan.moves.slice(0, 1));
    const half = await all();
    for (const path of ['C1/members/p', 'C1/members/both']) assert.deepEqual(leads(half[path]), leads(before[path]), path);
    const rest = await planPastorServices(db);
    assert.equal(rest.moves.length, plan.moves.length - 1);
  });

  test('one changed since the plan is left, to be planned again', async () => {
    const plan = await planPastorServices(db);
    await db.doc('churches/C1/members/p').update(partly(['youth']));
    assert.deepEqual((await applyPlan(db, plan.moves)).skipped, ['churches/C1/members/p']);
    assert.deepEqual((await get('C1/members/p')).leadTypes, ['youth']);
  });

  test('a service made since the plan leaves it, too: it would be led', async () => {
    const plan = await planPastorServices(db);
    await db.doc('churches/C1/settings/services').update({ ids: [...ids, 'new'] });
    assert.equal((await applyPlan(db, plan.moves)).written.length, 0);
  });

  test('one church alone', async () => {
    await seedChurch('C2', { admin: 'admin', q: 'staff' });
    await db.doc('churches/C2/settings/services').set({ services: [{ id: 'sunday', name: '主日' }], ids: ['sunday'] });
    await db.doc('churches/C2/members/q').update(partly(['sunday']));
    assert.deepEqual((await planPastorServices(db, ['C2'])).moves.map((m) => m.path), ['churches/C2/members/q']);
    assert.equal((await planPastorServices(db)).moves.length, 4);
  });
});

describe('restoring', () => {
  test('each as it was, but one changed since, which is left and said', async () => {
    const before = await all();
    const { moves } = await planPastorServices(db);
    await applyPlan(db, moves);
    await db.doc('churches/C1/members/both').update({ pastorOff: ['old', 'youth'] });
    // Read back from the backup file.
    const kept = JSON.parse(JSON.stringify(moves)) as typeof moves;
    assert.equal((await restorePastorServices(db, kept, false)).written.length, 2, 'a preview');
    assert.deepEqual((await get('C1/members/p')).groups, ['pastors']);
    const done = await restorePastorServices(db, kept, true);
    assert.deepEqual(done.skipped, ['churches/C1/members/both']);
    const after = await all();
    assert.deepEqual(after['C1/members/p'], before['C1/members/p']);
    assert.deepEqual(after['C1/pendingMembers/mei'], before['C1/pendingMembers/mei']);
    assert.deepEqual((await restorePastorServices(db, kept, true)).written, [], 'once');
  });

  test('who has services taken off still, in the backup or not, is named: the rules from before would show them every one', async () => {
    const { moves } = await planPastorServices(db);
    const left = async () => (await stillTakenOff(db)).pastors.sort();
    assert.deepEqual(await left(), ['churches/C1/members/whole']);
    await applyPlan(db, moves);
    await db.doc('churches/C1/members/both').update({ pastorOff: ['old', 'youth'] });
    await restorePastorServices(db, moves, true);
    await db.doc('churches/C1/members/lead').update({ pastorOff: [] });
    assert.deepEqual(await left(), ['churches/C1/members/both', 'churches/C1/members/whole']);
    await db.doc('churches/C1/pendingMembers/mei').update({ identities: [{ kind: 'pastor' }], pastorOff: ['old'] });
    assert.equal((await left()).length, 3);
  });

  test('who is no 牧者 of the whole church now is named apart: nothing shows them more', async () => {
    await db.doc('churches/C1/members/p').update({ pastorOff: ['youth'] });
    await db.doc('churches/C1/members/lead').update({ pastorOff: ['youth'] });
    await db.doc('churches/C1/pendingMembers/mei').update({ pastorOff: ['old'] });
    const { pastors, others } = await stillTakenOff(db);
    assert.deepEqual(pastors, ['churches/C1/members/whole']);
    assert.deepEqual(others.sort(), ['churches/C1/members/lead', 'churches/C1/members/p', 'churches/C1/pendingMembers/mei']);
  });
});
