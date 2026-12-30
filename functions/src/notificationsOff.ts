import type { DocumentSnapshot } from 'firebase-admin/firestore';

import { fail, record, strings, type Caller, type Deps } from './common.js';
import { familiesOf } from './family.js';
import { devicesOf, mutes } from './push.js';
import { inScope } from './rosterNews.js';
import { readPlanned } from './rosterNewsPeople.js';
import { arrangedServices, readThrough } from './rosterNewsQueue.js';
import { dutiesByUid, dutyOfRole, groupMembersOn } from './rosters.js';
import { zonesOf } from './staff.js';
import { dateKeyIn, timeZoneOf } from './timeZones.js';

/**
 * Who has 服事表異動 off, for whoever is about to press 通知同工 (#341).
 * users/{uid} is its owner's alone to read; this says only who, never why,
 * on what device, or since when.
 */

/**
 * How long to wait for days just saved to be read. The app stops waiting 8
 * seconds after asking (RosterActions.whoIsOff): this leaves 3 of them for
 * the rest, and then says of whom it knows.
 */
const READ_WAIT_MS = 5_000;

/** An array of [max] IDs at most, or an invalid-argument failure. */
function idsIn(value: unknown, max: number): string[] {
  if (!Array.isArray(value) || value.length > max || value.some((v) => typeof v !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(v))) {
    fail('invalid-argument', 'unknown');
  }
  return [...new Set(value as string[])];
}

/**
 * Of `data.ids` (uids, and IDs of the 同工 without an account), those a push
 * of 服事表異動 would reach on no device, in the order given: no token
 * kept, or the kind turned off in this church; of one without an account,
 * none of their family but the caller, who is not told. One nobody would
 * be told of is not among them.
 *
 * By who may press 通知同工 for `data.serviceIds` (arrangedServices), and
 * only of those they could tell ([tellable]); the others are left out as if
 * they had it on. `data.rosterIds`: days just saved, as notifyPlanned's.
 *
 * Says nobody until the operator sets `platform/app.showNotificationsOff`:
 * the privacy policy has to say so first.
 */
export async function notificationsOff(deps: Deps, caller: Caller | null, data: unknown): Promise<{ off: string[] }> {
  const asked = idsIn(record(data).ids, 500);
  const a = await arrangedServices(deps, caller, data, ['ids']);
  if ((await deps.db.doc('platform/app').get()).get('showNotificationsOff') !== true) return { off: [] };
  const ids = asked.filter((id) => id !== a.caller.uid);
  if (!ids.length) return { off: [] };
  const church = deps.db.doc(`churches/${a.cid}`);
  const [members, pending] = await Promise.all(
    ['members', 'pendingMembers'].map(async (c) => {
      const docs = await deps.db.getAll(...ids.map((id) => church.collection(c).doc(id)));
      return new Map(docs.filter((d) => d.exists).map((d) => [d.id, d]));
    }),
  );
  const people = new Map([...pending, ...members]);
  const may = await tellable(deps, a, people);
  const without = ids.filter((id) => may.has(id) && !members.has(id));
  const families = without.length ? await familiesOf(deps, a.cid, without) : new Map<string, { to: string[] }>();
  /** Who hears of each: themself, or their family. */
  const hear = new Map(ids.filter((id) => may.has(id)).map((id) => [id, members.has(id) ? [id] : (families.get(id)?.to ?? []).filter((u: string) => u !== a.caller.uid)]));
  const on = await turnedOn(deps, a.cid, [...new Set([...hear.values()].flat())]);
  return { off: ids.filter((id) => hear.get(id)?.length && !hear.get(id)!.some((u) => on.has(u))) };
}

/** Of [uids], the members of church [cid] a push of 服事表異動 reaches (push.ts deliver). */
async function turnedOn(deps: Pick<Deps, 'db'>, cid: string, uids: string[]) {
  if (!uids.length) return new Set<string>();
  const [members, users] = await Promise.all([
    deps.db.getAll(...uids.map((uid) => deps.db.doc(`churches/${cid}/members/${uid}`))),
    deps.db.getAll(...uids.map((uid) => deps.db.doc(`users/${uid}`))),
  ]);
  return new Set(uids.filter((_, i) => members[i].exists && !mutes(members[i], 'rosterChange') && devicesOf(users[i]).length > 0));
}

/**
 * Of [people] (member and pending member docs of the church, by ID), those
 * the caller could tell with 通知同工: for admins and 行政, who arrange every
 * service, all of them. For a 負責人, of the services asked for ([a]) and
 * the duties of them they arrange, those
 * - on a duty's list; for one who arranges the whole service, also its 同工
 *   and its 小組;
 * - on a day ahead;
 * - with news waiting for 通知 (`plannedPushes`): taken off since.
 *
 * Someone from outside all of these, picked and not saved yet, is not among
 * them until 完成 saves the day.
 */
async function tellable(deps: Deps, a: Awaited<ReturnType<typeof arrangedServices>>, people: Map<string, DocumentSnapshot>) {
  if (a.powers.inGroup('roster-editors')) return new Set(people.keys());
  const { cid, services, scopes } = a;
  const whole = services.filter((s) => scopes.get(s) === null);
  const root = deps.db.doc(`churches/${cid}`);
  const groups = new Set(
    (await Promise.all(whole.map((s) => root.collection('smallGroups').where('service', '==', s).get()))).flatMap((q) => q.docs.map((d) => d.id)),
  );
  const may = new Set<string>();
  for (const [id, doc] of people) {
    const listed = zonesOf(doc.data()).some((z) => {
      if (!scopes.has(z.serviceType)) return false;
      return whole.includes(z.serviceType) || strings(z.duties).some(inScope(scopes.get(z.serviceType)));
    });
    if (listed || strings(doc.get('smallGroups')).some((g) => groups.has(g))) may.add(id);
  }
  const left = () => [...people.keys()].some((id) => !may.has(id));
  if (!left()) return may;

  const today = dateKeyIn(timeZoneOf(a.church), deps.now());
  const days = await Promise.all(services.map((s) => root.collection('rosters').where('type', '==', s).where('dateKey', '>=', today).get()));
  const inGroups = await groupMembersOn(deps, cid, ...days.flatMap((q) => q.docs.map((d) => d.get('duties'))));
  for (const [i, q] of days.entries()) {
    const mine = inScope(scopes.get(services[i]));
    for (const d of q.docs) {
      for (const [uid, duties] of dutiesByUid(d.get('duties'), inGroups)) {
        if (people.has(uid) && duties.some((r) => mine(dutyOfRole(r)))) may.add(uid);
      }
    }
  }
  if (!left()) return may;

  await readThrough(deps, cid, a.rosterIds, READ_WAIT_MS);
  const waiting = await deps.db.collection('plannedPushes').where('cid', '==', cid).where('serviceId', 'in', services).get();
  const theirs = waiting.docs.filter((e) => people.has(e.get('uid') as string));
  for (const { uid, told } of await readPlanned(deps, a.church, theirs, a.scopeOf)) {
    if (told?.added.length || told?.removed.length) may.add(uid);
  }
  return may;
}
