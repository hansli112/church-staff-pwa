import type { DocumentSnapshot } from 'firebase-admin/firestore';

import { repointFillers } from './attendance.js';
import { dropAsksFor } from './claimAsks.js';
import type { Deps } from './common.js';
import { leaveFamilies, repointFamily } from './family.js';
import { rewriteDutiesOf } from './renames.js';
import { dropUnavailable, moveUnavailable } from './unavailable.js';

/**
 * Where a pending member's id is kept besides pendingMembers/{id} itself,
 * and what becomes of it in each of the two ways they go:
 *
 * - [handOver]: they claim it or an admin merges them into [uid]: the
 *   store points at [uid] instead.
 * - [forget]: pendingMembers/{id} is deleted: the store lets go of them.
 *
 * Each store says both (null: nothing to do, as it says why), so adding one
 * means deciding both at once. Claiming, merging and deleting (claim.ts,
 * pendingMembers.ts) go through [handOver] and [forget] only; a store
 * not listed here is one they leave behind (test/pendingRefs.test.ts).
 */
export interface PendingStore {
  name: string;
  handOver: ((deps: Deps, cid: string, pending: DocumentSnapshot, uid: string) => Promise<unknown>) | null;
  forget: ((deps: Pick<Deps, 'db'>, cid: string, pid: string) => Promise<unknown>) | null;
}

/** Member [uid]'s name in church [cid]. */
const memberName = async (deps: Pick<Deps, 'db'>, cid: string, uid: string) =>
  String((await deps.db.doc(`churches/${cid}/members/${uid}`).get()).get('name') ?? '');

/** In the order they are handed over. */
export const PENDING_STORES: readonly PendingStore[] = [
  {
    // Every duty naming them, wherever it is bound (an old binding too), `via: 'claim'`: the same person
    // on the same days, so nobody is told they were put on or taken off (rosterNews.ts); the webhook
    // hears, as of an import. Deleted, their name stays on the days, unbound: nothing to do.
    name: 'rosters',
    handOver: (deps, cid, pending, uid) =>
      rewriteDutiesOf(
        deps,
        cid,
        pending.id,
        (pending.get('rosterIds') as string[] | undefined) ?? [],
        (d) =>
          Object.values(d.uids ?? {}).includes(pending.id)
            ? { ...d, uids: Object.fromEntries(Object.entries(d.uids ?? {}).map(([name, u]) => [name, u === pending.id ? uid : u])) }
            : d,
        { via: 'claim' },
      ),
    forget: null,
  },
  {
    name: 'families',
    handOver: async (deps, cid, pending, uid) => repointFamily(deps, cid, pending.id, uid, await memberName(deps, cid, uid)),
    forget: (deps, cid, pid) => leaveFamilies(deps, cid, pid),
  },
  {
    name: 'unavailable',
    handOver: (deps, cid, pending, uid) => moveUnavailable(deps, cid, pending.id, uid),
    forget: (deps, cid, pid) => dropUnavailable(deps, cid, pid),
  },
  {
    // 負責回報 of attendance only: offering's fillers are picked among members with an account (offering.dart), never a pending member.
    name: 'fillers',
    handOver: (deps, cid, pending, uid) => repointFillers(deps, cid, pending.id, uid),
    forget: (deps, cid, pid) => repointFillers(deps, cid, pid, null),
  },
  {
    // Asks to claim them: answered by the claim or merge itself, nothing to hand over.
    name: 'asks',
    handOver: null,
    forget: (deps, cid, pid) => dropAsksFor(deps, cid, pid),
  },
  // Kept as they were, nothing to do (decided, not forgotten): each says why.
  {
    // The queue of pushes about to go (rosterNewsPeople.ts), keyed by the uid on the day. Gone once sent or stale;
    // one keyed by a pending member's id reaches nobody, as nobody has that id as a uid.
    name: 'plannedPushes',
    handOver: null,
    forget: null,
  },
  {
    // The same, held back for the night (rosterNewsQueue.ts).
    name: 'heldPushes',
    handOver: null,
    forget: null,
  },
  {
    // A picture of a month as it was shared (people's ids in it): history, kept as shared.
    // Its changes are told by id or name (weeklyDay.ts changedSince), so a claimed name is no change.
    name: 'shareSnapshots',
    handOver: null,
    forget: null,
  },
];

/**
 * Pending member [pending] is [uid] now: every store points at [uid]. Before
 * pendingMembers/{id} goes (dropPending), whose going is [forget].
 */
export async function handOver(deps: Deps, cid: string, pending: DocumentSnapshot, uid: string) {
  for (const store of PENDING_STORES) await store.handOver?.(deps, cid, pending, uid);
}

/** pendingMembers/{pid} is deleted: every store lets go of them. Claimed or merged, they were handed over first. */
export async function forget(deps: Pick<Deps, 'db'>, cid: string, pid: string) {
  for (const store of PENDING_STORES) await store.forget?.(deps, cid, pid);
}
