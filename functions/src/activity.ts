/**
 * 每人每週紀錄 (2026-12-14): who opened the app and who did a core thing in a
 * week, so the weekly report can count 這週 App 有幫到的同工. One doc per
 * person per week at activity/{Monday, Taipei}/people/{uid}, written only
 * here (rules give clients nothing), and kept about a year (`expireAt`, a TTL
 * policy in firestore.indexes.json):
 *
 *   opened   the days of the week the app was opened (users/{uid}.seenOn)
 *   acts     per kind of core action, the churches it was done in
 *
 * Every write is an arrayUnion on a merge, so a trigger run twice leaves the
 * same doc. Recording is a side effect: it never fails what the person did.
 */

import { isDeepStrictEqual } from 'node:util';

import { Timestamp, FieldValue, type DocumentSnapshot } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';

import { dateKeyUtc8, DAY_MS, type Deps } from './common.js';
import { editedByOf } from './rosterChange.js';
import { smallGroupsOf } from './staff.js';

/** The core actions: 回報人數, 填不能服事日, 找人代或交換, 加入小組, 改服事表或新增活動. */
export const ACTIONS = ['report', 'unavailable', 'swap', 'joinGroup', 'edit'] as const;
export type Action = (typeof ACTIONS)[number];

/** A week's records are kept this long after its Monday. */
const KEEP_DAYS = 380;

/** The Monday (`YYYY-MM-DD`) of the week of [day], a date key. */
export function mondayOf(day: string) {
  const d = new Date(`${day}T00:00:00Z`);
  return new Date(d.getTime() - ((d.getUTCDay() + 6) % 7) * DAY_MS).toISOString().slice(0, 10);
}

const refOf = (db: Deps['db'], week: string, uid: string) => db.doc(`activity/${week}/people/${uid}`);
const expiry = (week: string) => Timestamp.fromMillis(new Date(`${week}T00:00:00+08:00`).getTime() + KEEP_DAYS * DAY_MS);

async function write(deps: Pick<Deps, 'db'>, uid: string, day: string, fields: Record<string, unknown>) {
  try {
    const week = mondayOf(day);
    await refOf(deps.db, week, uid).set({ ...fields, expireAt: expiry(week), updatedAt: FieldValue.serverTimestamp() }, { merge: true });
    // The first record marks when records began; create never overwrites it.
    await deps.db.doc('activity/started').create({ on: day }).catch(() => undefined);
  } catch (e) {
    logger.warn('activity not recorded', { uid, day, error: String(e) });
  }
}

/** [uid] did [action] in church [cid], today (UTC+8). */
export const recordAction = (deps: Pick<Deps, 'db' | 'now'>, uid: string, cid: string, action: Action) =>
  write(deps, uid, dateKeyUtc8(deps.now()), { acts: { [action]: FieldValue.arrayUnion(cid) } });

/** users/{uid} written: a new `seenOn` is the app opened that day. */
export async function onSeenChanged(deps: Pick<Deps, 'db'>, uid: string, before: DocumentSnapshot | undefined, after: DocumentSnapshot | undefined) {
  const day = after?.exists ? (after.get('seenOn') as unknown) : undefined;
  if (typeof day !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(day) || before?.get('seenOn') === day) return;
  await write(deps, uid, day, { opened: FieldValue.arrayUnion(day) });
}

/**
 * A member doc written by [editor] (the person the trigger saw write it; none
 * when the backend wrote it): one more 小組 than before is [editor] adding
 * someone, recorded on whoever acted, not on the one added. The callable that
 * adds people records its caller itself (groupMembers.ts).
 */
export async function onGroupJoined(
  deps: Pick<Deps, 'db' | 'now'>,
  cid: string,
  editor: string | undefined,
  before: DocumentSnapshot | undefined,
  after: DocumentSnapshot | undefined,
) {
  if (!editor || !after?.exists) return;
  const had = new Set(smallGroupsOf(before?.data()));
  if (!smallGroupsOf(after.data()).some((g) => !had.has(g))) return;
  await recordAction(deps, editor, cid, 'joinGroup');
}

/**
 * A roster (a service's day or an event's) written: arranged by [editor], the
 * person the trigger saw write it, or whom the backend says wrote it
 * (ledDuties.ts `editedBy`). Duties changed, or an event made.
 */
export async function onRosterEdited(
  deps: Pick<Deps, 'db' | 'now'>,
  cid: string,
  editor: string | undefined,
  before: DocumentSnapshot | undefined,
  after: DocumentSnapshot | undefined,
) {
  const by = editor ?? editedByOf(before, after);
  if (!by || !after?.exists) return;
  const made = !before?.exists && after.id.startsWith('ev_');
  if (!made && isDeepStrictEqual(before?.get('duties'), after.get('duties'))) return;
  await recordAction(deps, by, cid, 'edit');
}

/** An attendance day written by [editor] in the app: a count or 這次沒聚會; not one cleared. */
export async function onAttendanceFilled(deps: Pick<Deps, 'db' | 'now'>, cid: string, editor: string | undefined, after: DocumentSnapshot | undefined) {
  if (editor && after?.exists) await recordAction(deps, editor, cid, 'report');
}

/** Delete [uid]'s records of every week still kept (deleting the account). */
export async function forgetActivity(deps: Pick<Deps, 'db' | 'now'>, uid: string) {
  const thisWeek = mondayOf(dateKeyUtc8(deps.now()));
  const writer = deps.db.bulkWriter();
  for (let i = 0; i <= Math.ceil(KEEP_DAYS / 7) + 1; i++) {
    const week = new Date(new Date(`${thisWeek}T00:00:00Z`).getTime() - i * 7 * DAY_MS).toISOString().slice(0, 10);
    void writer.delete(refOf(deps.db, week, uid));
  }
  await writer.close();
}

/** A week's records: uid → whether they opened the app, and what they did where. */
export async function readWeek(deps: Pick<Deps, 'db'>, week: string) {
  const snap = await deps.db.collection(`activity/${week}/people`).get();
  return new Map(snap.docs.map((d) => [d.id, {
    opened: ((d.get('opened') as unknown[] | undefined) ?? []).length > 0,
    acts: (d.get('acts') as Partial<Record<Action, string[]>> | undefined) ?? {},
  }]));
}
