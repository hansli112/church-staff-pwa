import { Timestamp, type DocumentSnapshot } from 'firebase-admin/firestore';

import { isChurchOpen } from './access.js';
import { runEach, type Deps } from './common.js';
import { isQuiet, movedBy, rosterGroups } from './eventRosters.js';
import { diffDuties, type RosterChange } from './heldPushes.js';
import type { PushDeps } from './push.js';
import { viaOf } from './rosterNews.js';
import { takeRosterChange } from './rosterNewsQueue.js';
import { dutiesByUid, groupMembersOn, rosterDay, serviceNames } from './rosters.js';
import { voidStaleSwaps } from './swaps.js';
import { dateKeyIn, earliestDay, timeZoneOf } from './timeZones.js';
import { queue } from './webhook.js';

/**
 * 服事表異動: one write of a roster day, read once into a [RosterChange],
 * then told to everyone who should hear about it: what waits to be pushed
 * to the people put on or taken off a duty and who oversees the day
 * (rosterNewsQueue.ts), and the church's webhook (roster notices are
 * batched, see webhook.ts). They go out independently: one failing never
 * stops the other. The webhook is not held; it is the church's.
 */

/**
 * The change one roster write makes, or null when there is nothing to tell:
 * not a roster, a past day (the church's; an event's last day), a church that is
 * not open, or nobody put on or taken off anything. An event's roster also
 * tells of a move to another day, and some of its writes tell nothing
 * (eventRosters.ts).
 */
export async function readRosterChange(
  deps: Deps,
  cid: string,
  before: DocumentSnapshot | undefined,
  after: DocumentSnapshot | undefined,
  editedBy: string | undefined,
): Promise<RosterChange | null> {
  const doc = after?.exists ? after : before;
  const day = rosterDay(doc);
  // Past everywhere, before reading the church for its own today.
  if (!day || day.lastDay < earliestDay(deps.now()) || isQuiet(before, after)) return null;
  const dutiesBefore = before?.exists ? before.get('duties') : [];
  const dutiesAfter = after?.exists ? after.get('duties') : [];
  // 服事交給小組: everyone in the 小組 holds the duty.
  const groups = await groupMembersOn(deps, cid, dutiesBefore, dutiesAfter);
  const diff = diffDuties(dutiesBefore, dutiesAfter, groups);
  const was = rosterDay(before)?.dateKey;
  const movedFrom = day.event && after?.exists && was && was !== day.dateKey ? was : null;
  const noService = after?.get('noService') === true && before?.get('noService') !== true;
  // 改到別天 (#93): a service's day a meeting moved to, made or taken back.
  const movedIn = !day.event && movedFromOf(before) !== movedFromOf(after);
  // A day marked 沒有聚會 with nobody on it yet is news to who oversees it.
  if (!diff.added.size && !diff.removed.size && !diff.duties.length && !movedFrom && !noService) return null;
  // A move calendarWrite made has no signed-in writer: it names who moved it.
  if (!editedBy && movedFrom) editedBy = movedBy(after);
  // Nor has a duty's 負責人's change (ledDuties.ts).
  editedBy ??= editedByOf(before, after);
  const [church, services, editor] = await Promise.all([
    deps.db.doc(`churches/${cid}`).get(),
    serviceNames(deps, cid),
    editedBy ? deps.db.doc(`churches/${cid}/members/${editedBy}`).get() : null,
  ]);
  if (!isChurchOpen(church) || day.lastDay < dateKeyIn(timeZoneOf(church), deps.now())) return null;
  // Nor a deleted service's: its rosters stay saved, out of sight (#121).
  if (!day.event && !services(day.serviceId!)) return null;
  return {
    ...diff,
    church,
    rosterId: doc!.id,
    dateKey: day.dateKey,
    serviceId: day.serviceId,
    serviceName: day.name(services),
    event: day.event,
    movedFrom,
    holders: dutiesByUid(dutiesAfter, groups),
    previously: dutiesByUid(dutiesBefore, groups),
    // A deleted day keeps the way it was last written: taking back an
    // import removes days no push announced, so none announces their going.
    via: viaOf(doc?.get('via')),
    editor: editedBy ? { uid: editedBy, name: (editor?.get('name') as string | undefined) || null } : null,
    noService,
    since: (before?.exists ? before.updateTime : justBefore(after?.createTime)) ?? null,
    before: dutiesBefore,
    after: dutiesAfter,
    wasNoService: before?.exists === true && before.get('noService') === true,
    isNoService: after?.exists === true && after.get('noService') === true,
    movedIn,
    groups: day.event ? rosterGroups(doc!) : null,
  };
}

/** The day a service's meeting on [d] was moved from (改到別天, #93), or null. */
function movedFromOf(d: DocumentSnapshot | undefined): string | null {
  const from = d?.exists ? d.get('movedFrom') : undefined;
  return typeof from === 'string' ? from : null;
}

/** The instant before [t]. */
function justBefore(t: Timestamp | undefined) {
  if (!t) return undefined;
  return t.nanoseconds ? new Timestamp(t.seconds, t.nanoseconds - 1) : new Timestamp(t.seconds - 1, 999_999_999);
}

/**
 * Who made the write from [before] to [after] through the backend
 * (ledDuties.ts `editedBy`), when this very write said so: it set
 * `updatedAt`, and `editedBy.at` with it. A later write by the backend
 * leaves it behind, and is not theirs.
 */
export function editedByOf(before: DocumentSnapshot | undefined, after: DocumentSnapshot | undefined): string | undefined {
  const by = after?.exists ? after.get('editedBy') : undefined;
  const at = by?.at;
  const updatedAt = after?.get('updatedAt');
  const was = before?.exists ? before.get('updatedAt') : undefined;
  if (typeof by?.uid !== 'string' || !(at instanceof Timestamp) || !(updatedAt instanceof Timestamp)) return undefined;
  if (!at.isEqual(updatedAt) || (was instanceof Timestamp && was.isEqual(updatedAt))) return undefined;
  return by.uid;
}

/** Queues the change for the church's webhook, keyed by [id]; false when not queued. */
export async function queueRosterChange(deps: Deps, c: RosterChange, id: string) {
  if (!c.duties.length) return false;
  return queue(deps, c.church, id, {
    date: c.dateKey,
    serviceId: c.serviceId,
    serviceName: c.serviceName,
    eventId: c.event?.id ?? null,
    title: c.event?.title ?? null,
    duties: c.duties,
    actorUid: c.editor?.uid ?? null,
    actorName: c.editor?.name ?? null,
    via: c.via,
  });
}

/**
 * The onRosterWritten trigger: reads the change once and tells the push
 * and the webhook side by side. [eventId] keys the webhook's outbox entry,
 * so a retried event queues nothing twice. Throws, after both have run,
 * when either failed.
 *
 * Imports: a whole import is news once, not once per day. It sends no
 * push (that would be one per person per day) and goes to the webhook,
 * where the batch says `imported`.
 */
export async function onRosterWritten(
  deps: Deps & PushDeps,
  cid: string,
  before: DocumentSnapshot | undefined,
  after: DocumentSnapshot | undefined,
  editedBy: string | undefined,
  eventId: string,
) {
  return tellRosterWritten(deps, cid, before, after, editedBy, eventId);
}

async function tellRosterWritten(
  deps: Deps & PushDeps,
  cid: string,
  before: DocumentSnapshot | undefined,
  after: DocumentSnapshot | undefined,
  editedBy: string | undefined,
  eventId: string,
) {
  const change = await readRosterChange(deps, cid, before, after, editedBy);
  if (!change) {
    await takeRosterChange(deps, cid, null, after);
    return null;
  }
  const { push, webhook } = await runEach(`roster change ${cid}/${change.event ? `ev_${change.event.id}` : `${change.dateKey}_${change.serviceId}`}`, {
    // The people on the day and who oversees it (rosterNewsQueue.ts).
    push: () => takeRosterChange(deps, cid, change, after),
    webhook: () => queueRosterChange(deps, change, eventId),
    // 找人代／交換 (#92) the roster no longer bears, or bears again (復原).
    swaps: () => voidStaleSwaps(deps, cid, (after ?? before)!.id, { before, after }),
  });
  return { push, webhook };
}
