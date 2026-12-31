import type { DocumentSnapshot } from 'firebase-admin/firestore';

import { fail, record, type Caller, type Deps } from './common.js';
import { familiesOf } from './family.js';
import { devicesOf, mutes } from './push.js';
import { arrangedServices } from './rosterNewsQueue.js';

/**
 * Who has 服事表異動 off, for whoever is about to press 通知同工 (#341).
 * users/{uid} is its owner's alone to read; this says only who, never why,
 * on what device, or since when.
 */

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
 * kept, their only device's notifications off in its settings, or the kind turned off in this church; of one without an account,
 * none of their family but the caller, who is not told. One nobody would
 * be told of is not among them.
 *
 * By who may press 通知同工 for `data.serviceIds` (arrangedServices), of
 * anyone in the church: whoever arranges a duty may put anyone on it, on
 * its list or not (editLedDuties, firestore.rules), and tell them. Before
 * 完成 too: what is picked and not saved yet only the app knows, so nothing
 * here could check it. IDs of nobody in the church are left out.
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
  const without = ids.filter((id) => pending.has(id) && !members.has(id));
  const families = without.length ? await familiesOf(deps, a.cid, without) : new Map<string, { to: string[] }>();
  /** Who hears of each: themself, or their family. */
  const hear = new Map(ids.map((id) => [id, members.has(id) ? [id] : (families.get(id)?.to ?? []).filter((u: string) => u !== a.caller.uid)]));
  const on = await turnedOn(deps, a.cid, [...new Set([...hear.values()].flat())]);
  return { off: ids.filter((id) => hear.get(id)?.length && !hear.get(id)!.some((u) => on.has(u))) };
}

/**
 * Whether a push to [user] (a users doc) shows on a device of theirs. A
 * phone keeps its token when notifications are turned off in its settings,
 * and says so in `pushStatus`, one for all their devices: `denied` with
 * `tokenSaved` is a device whose token is kept, so with a single token it
 * is that one. Anything less certain (more tokens, no status, a status
 * from an older app or a device never registered) counts as reached.
 */
function reached(user: DocumentSnapshot) {
  const devices = devicesOf(user).length;
  const deniedHere = user.get('pushStatus.permission') === 'denied' && user.get('pushStatus.tokenSaved') === true;
  return devices > 1 || (devices === 1 && !deniedHere);
}

/** Of [uids], the members of church [cid] a push of 服事表異動 reaches (push.ts deliver, [reached]). */
async function turnedOn(deps: Pick<Deps, 'db'>, cid: string, uids: string[]) {
  if (!uids.length) return new Set<string>();
  const [members, users] = await Promise.all([
    deps.db.getAll(...uids.map((uid) => deps.db.doc(`churches/${cid}/members/${uid}`))),
    deps.db.getAll(...uids.map((uid) => deps.db.doc(`users/${uid}`))),
  ]);
  return new Set(uids.filter((_, i) => members[i].exists && !mutes(members[i], 'rosterChange') && reached(users[i])));
}
