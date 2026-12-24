/**
 * 首頁's 還沒有人接手 (#267): for each open 找人代, one small document per
 * person who may see it, churches/{cid}/openCovers/{requestId}_{uid}, with
 * what the row shows and nothing about who was asked or said 不方便. One
 * each, not a list of viewers on one document: who is missing from such a
 * list, or joins it later, would say who was asked. Only this writes them.
 */
import { isDeepStrictEqual } from 'node:util';

import type { DocumentSnapshot, Query } from 'firebase-admin/firestore';

import { strings, type Deps } from './common.js';
import { mayOversee } from './overseers.js';
import { leadsOf, nameOn, stillHolds } from './swaps.js';
import { dateKeyIn, timeZoneOf } from './timeZones.js';

/**
 * Who of [members] sees an open 找人代 (testdata/swaps.json, coverViewers):
 * [leadsOf] its duty, but [from], and whoever of [asked] has not [passed].
 */
export function coverViewers(members: DocumentSnapshot[], serviceId: string, duty: string, from: string, asked: string[], passed: string[]) {
  const asking = asked.filter((u) => !passed.includes(u));
  return leadsOf(members, serviceId, duty).filter((u) => u !== from && !asking.includes(u));
}

/** What [syncOpenCover] wrote, or with `apply` false would write. */
export interface CoverWrites {
  put: number;
  removed: number;
}

/**
 * Brings request [requestId]'s documents in church [cid] to what they should
 * be now, everything read again in one transaction: however often it runs,
 * and in whatever order the writes behind it come, it ends the same. None
 * unless it is an open 找人代 still to come, on a day with a 聚會, that the
 * roster still bears. Seen by whom the 找人代 pushes tell as leads
 * ([leadsOf]), but who asked, and whoever is asked and has not said 不方便
 * (theirs is under 等你回覆).
 */
export async function syncOpenCover(deps: Pick<Deps, 'db' | 'now'>, cid: string, requestId: string, apply = true): Promise<CoverWrites> {
  const church = deps.db.doc(`churches/${cid}`);
  const col = church.collection('openCovers');
  return deps.db.runTransaction(async (tx) => {
    const [root, request, kept] = await Promise.all([
      tx.get(church),
      tx.get(church.collection('swapRequests').doc(requestId)),
      tx.get(col.where('requestId', '==', requestId)),
    ]);
    const wanted = new Map<string, Record<string, string>>();
    const r = request.data();
    if (root.exists && r?.kind === 'cover' && r.status === 'open' && r.dateKey >= dateKeyIn(timeZoneOf(root), deps.now())) {
      const roster = await tx.get(church.collection('rosters').doc(r.rosterId));
      const name = nameOn(roster.get('duties'), r.duty, r.from);
      if (name !== null && roster.get('noService') !== true && stillHolds('cover', r.duty, r.from, null, roster.get('duties'), null)) {
        const members = await mayOversee(deps, cid, { serviceId: r.serviceId }, [r.duty], (q: Query) => tx.get(q));
        for (const uid of coverViewers(members, r.serviceId, r.duty, r.from, strings(r.asked), strings(r.passed))) {
          wanted.set(`${requestId}_${uid}`, {
            uid,
            requestId,
            serviceId: r.serviceId,
            dateKey: r.dateKey,
            rosterId: r.rosterId,
            duty: r.duty,
            from: r.from,
            fromName: name,
          });
        }
      }
    }
    const stale = kept.docs.filter((d) => !wanted.has(d.id));
    const same = new Set(kept.docs.filter((d) => isDeepStrictEqual(d.data(), wanted.get(d.id))).map((d) => d.id));
    const put = [...wanted].filter(([id]) => !same.has(id));
    if (apply) {
      for (const d of stale) tx.delete(d.ref);
      for (const [id, data] of put) tx.set(col.doc(id), data);
    }
    return { put: put.length, removed: stale.length };
  });
}

/**
 * [syncOpenCover] for every request of church [cid] that has documents or
 * may get them: the open ones, and those the documents here are of.
 */
export function syncOpenCovers(deps: Pick<Deps, 'db' | 'now'>, cid: string, apply = true) {
  return syncWhere(deps, cid, apply);
}

async function syncWhere(deps: Pick<Deps, 'db' | 'now'>, cid: string, apply: boolean, rosterId?: string): Promise<CoverWrites> {
  const church = deps.db.doc(`churches/${cid}`);
  const on = (q: Query) => (rosterId === undefined ? q : q.where('rosterId', '==', rosterId));
  const [open, kept] = await Promise.all([
    on(church.collection('swapRequests').where('status', '==', 'open')).get(),
    on(church.collection('openCovers')).get(),
  ]);
  const ids = new Set([
    ...open.docs.filter((d) => d.get('kind') === 'cover').map((d) => d.id),
    ...kept.docs.map((d) => d.get('requestId') as string),
  ]);
  const total = { put: 0, removed: 0 };
  for (const id of ids) {
    const one = await syncOpenCover(deps, cid, id, apply);
    total.put += one.put;
    total.removed += one.removed;
  }
  return total;
}

/** The fields of a member doc [leadsOf] turns on. */
const LEAD_FIELDS = ['role', 'groups', 'leadTypes', 'leadDuties', 'pastorOff'];

/**
 * A member of church [cid] joined, left, or was given or taken what makes
 * one see a 找人代: its rows are worked out again.
 */
export async function onCoversMemberWritten(
  deps: Pick<Deps, 'db' | 'now'>,
  cid: string,
  before: DocumentSnapshot | undefined,
  after: DocumentSnapshot | undefined,
) {
  const same = before?.exists === after?.exists && LEAD_FIELDS.every((f) => isDeepStrictEqual(before?.get(f), after?.get(f)));
  if (!same) await syncWhere(deps, cid, true);
}

/**
 * A service's day written: a 找人代 on it may show or not now, as when the
 * day is marked 沒有聚會 or unmarked, which changes no request.
 */
export async function onCoversRosterWritten(
  deps: Pick<Deps, 'db' | 'now'>,
  cid: string,
  before: DocumentSnapshot | undefined,
  after: DocumentSnapshot | undefined,
) {
  const same = ['duties', 'noService'].every((f) => isDeepStrictEqual(before?.get(f), after?.get(f)));
  const id = (after?.exists ? after : before)?.id;
  if (!same && id && !id.startsWith('ev_')) await syncWhere(deps, cid, true, id);
}
