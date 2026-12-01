import { FieldValue, Timestamp, type DocumentReference } from 'firebase-admin/firestore';

import { churchAccess } from './access.js';
import { fail, record, type Caller, type Deps } from './common.js';
import { LIMITS, TEXT_LIMITS, withinTextLimit } from './limits.js';
import { powersOf, type MemberFields } from './powers.js';
import { notifyMembers, type PushDeps } from './push.js';
import { dateKeyIn, timeZoneOf } from './timeZones.js';

/** A member doc as askedToFill reads it: who, and the duties of each 牧區. */
interface Listed {
  uid: string;
  zones?: { serviceType?: unknown; duties?: unknown }[];
}

/**
 * Whom 通知同工填 (#91) tells when [caller] asks for [serviceId]: everyone but
 * them on the list of a duty there they arrange
 * (testdata/church_rules.json, askedToFill).
 */
export function askedToFill(caller: MemberFields & { uid: string }, serviceId: string, members: Listed[]) {
  const powers = powersOf(caller);
  const led = powers.ledDuties(serviceId);
  const arranges = (duty: string) => powers.editsRosters(serviceId) || led.has(duty);
  return members
    .filter(
      (m) =>
        m.uid !== caller.uid &&
        (m.zones ?? []).some(
          (z) => z.serviceType === serviceId && Array.isArray(z.duties) && z.duties.some((d) => typeof d === 'string' && arranges(d)),
        ),
    )
    .map((m) => m.uid);
}

const MONTH = /^\d{4}-(0[1-9]|1[0-2])$/;

/** The later of two `YYYY-MM` months. */
function later(a: string, b: string) {
  return a > b ? a : b;
}

/** The month after [m] (`YYYY-MM`). */
function nextMonth(m: string) {
  const [y, mo] = m.split('-').map(Number);
  return mo === 12 ? `${y + 1}-01` : `${y}-${String(mo + 1).padStart(2, '0')}`;
}

/** The month [field] of [doc] is, if it is one. */
function monthIn(doc: { get(field: string): unknown }, field: string) {
  const m = doc.get(field);
  return typeof m === 'string' && MONTH.test(m) ? m : null;
}

/** Months `from` to `to` (`YYYY-MM`), both in. */
interface Months {
  from: string;
  to: string;
}

/**
 * Whether one sent through [through] (null: never) has filled the months
 * up to [to] (testdata/church_rules.json, filledThrough).
 */
export function filledThrough(through: string | null, to: string) {
  return through !== null && through >= to;
}

/**
 * The months 通知同工填 and 再通知 ask, in [thisMonth], of one who was last
 * asked [before] (null: never) and sent through [sentThrough] (null:
 * never): stretched over [before] while that is not sent through nor all
 * gone by, from this month on; then from the month after [sentThrough]
 * when that is in it (testdata/church_rules.json, askedMonths). Only for
 * one not [filledThrough] `ask.to`, so it is at least a month: for one who
 * is, `from` comes after `to`.
 */
export function askedMonths(ask: Months, before: Months | null, sentThrough: string | null, thisMonth: string): Months {
  const open = before !== null && before.to >= thisMonth && !filledThrough(sentThrough, before.to);
  const months = open
    ? { from: [later(before.from, thisMonth), ask.from].sort()[0], to: later(before.to, ask.to) }
    : { from: ask.from, to: ask.to };
  return sentThrough !== null && sentThrough >= months.from ? { ...months, from: nextMonth(sentThrough) } : months;
}

/**
 * What 送出 records as sent through: the later of the last month asked
 * [askedTo] and any sent through before [sentThrough]; null for neither
 * (testdata/church_rules.json, sentThroughOnSend).
 */
export function sentThroughOnSend(askedTo: string | null, sentThrough: string | null) {
  return [askedTo, sentThrough].filter((m) => m !== null).sort().at(-1) ?? null;
}

/**
 * 通知同工填 and 再通知 (#91), by anyone who arranges service
 * `data.serviceId`, for the months `data.from` to `data.to` (`YYYY-MM`):
 * one push each to those of [askedToFill] who have not sent theirs through
 * `data.to`. Each is told, in their own unavailable/{uid} as
 * `asked: {at, from, to}`, the months they have not sent: after their
 * sentThrough, stretched over any they were asked before and have not sent,
 * from this month on; the push says those. Writes first, then pushes.
 * Returns how many people.
 */
async function tellUnfilled(deps: Deps & PushDeps, caller: Caller | null, data: unknown) {
  const input = record(data);
  const { serviceId, from, to } = input;
  if (typeof serviceId !== 'string' || !/^[A-Za-z0-9_-]{1,64}$/.test(serviceId)
      || typeof from !== 'string' || !MONTH.test(from) || typeof to !== 'string' || !MONTH.test(to) || to < from
      || Object.keys(input).some((k) => !['churchId', 'serviceId', 'from', 'to'].includes(k))) fail('invalid-argument', 'unknown');
  const { cid, church, member } = await churchAccess(deps, caller, data, { arranges: serviceId });
  const [members, settings] = await Promise.all([
    deps.db.collection(`churches/${cid}/members`).get(),
    deps.db.doc(`churches/${cid}/settings/services`).get(),
  ]);
  const me = { ...(member.data() as MemberFields), uid: member.id };
  const asked = askedToFill(me, serviceId, members.docs.map((m) => ({ ...(m.data() as Listed), uid: m.id })));
  const docs = asked.length ? await deps.db.getAll(...asked.map((uid) => deps.db.doc(`churches/${cid}/unavailable/${uid}`))) : [];
  const theirs = new Map(docs.map((doc) => {
    const [from, to] = [monthIn(doc, 'asked.from'), monthIn(doc, 'asked.to')];
    return [doc.id, { asked: from !== null && to !== null ? { from, to } : null, sentThrough: monthIn(doc, 'sentThrough') }];
  }));
  const months = askWrites(
    me,
    (settings.get('ids') as string[] | undefined) ?? [],
    members.docs.map((m) => ({ ...(m.data() as Listed), uid: m.id })),
    theirs,
    { serviceId, from, to },
    dateKeyIn(timeZoneOf(church), deps.now()).slice(0, 7),
  );
  const at = FieldValue.serverTimestamp();
  // Whom to tell which months, by `from|to`.
  const told = new Map<string, string[]>();
  const writes: [DocumentReference, Record<string, unknown>][] = [];
  for (const doc of docs) {
    const m = months.get(doc.id);
    if (!m) continue;
    writes.push([doc.ref, { asked: { at, ...m } }]);
    const key = `${m.from}|${m.to}`;
    told.set(key, [...(told.get(key) ?? []), doc.id]);
  }
  // A batch takes 500 writes at most.
  for (let i = 0; i < writes.length; i += 400) {
    const batch = deps.db.batch();
    for (const [ref, value] of writes.slice(i, i + 400)) batch.set(ref, value, { merge: true });
    await batch.commit();
  }
  for (const [key, uids] of told) {
    const [start, end] = key.split('|');
    await notifyMembers(deps, cid, uids, 'swap', (w) => ({
      title: church.get('name') as string,
      body: w.askUnavailable(start, end),
      link: '/me/unavailable',
    }));
  }
  return { people: months.size };
}

/** What one has sent and was asked of 不能服事的日子, as their unavailable/{uid} keeps it. */
export interface Theirs {
  asked: Months | null;
  sentThrough: string | null;
}

/**
 * What 通知同工填 and 再通知 write, as [caller] asked [ask] (`serviceId`,
 * months `from` to `to`), the church having had services [serviceIds],
 * its members [members], and [theirs] what each of those has sent and was
 * asked: the months asked of each told, by uid; or the reason refused
 * (thrown). Who arranges the service may (churchAccess `arranges`): its
 * roster editors, and the 負責人 of a duty there.
 */
export function askWrites(
  caller: MemberFields & { uid: string },
  serviceIds: string[],
  members: Listed[],
  theirs: Map<string, Theirs>,
  ask: { serviceId: string } & Months,
  thisMonth: string,
): Map<string, Months> {
  if (ask.to < ask.from) fail('invalid-argument', 'unknown');
  const powers = powersOf(caller);
  const arranges = (serviceIds.includes(ask.serviceId) && powers.editsRosters(ask.serviceId)) || powers.ledDuties(ask.serviceId).size > 0;
  if (!arranges) fail('permission-denied', 'permissionDenied');
  const out = new Map<string, Months>();
  for (const uid of askedToFill(caller, ask.serviceId, members)) {
    const t = theirs.get(uid) ?? { asked: null, sentThrough: null };
    if (filledThrough(t.sentThrough, ask.to)) continue;
    out.set(uid, askedMonths({ from: ask.from, to: ask.to }, t.asked, t.sentThrough, thisMonth));
  }
  return out;
}

/** 通知同工填 (#91): [tellUnfilled]. */
export const askUnavailable = tellUnfilled;

/** 再通知 (#91), from 誰填了 for the months it shows: [tellUnfilled]. */
export const remindUnavailable = tellUnfilled;

/**
 * 送出 or 都可以服事 (#91): the caller says their 不能服事的日子 are as they
 * are, answering what they were asked so far: sent (sentAt) through the
 * later of the last month asked and any sent through before (sentThrough).
 */
export async function sendUnavailableDays(deps: Deps, caller: Caller | null, data: unknown) {
  const input = record(data);
  if (Object.keys(input).some((k) => k !== 'churchId')) fail('invalid-argument', 'unknown');
  const { cid, caller: c } = await churchAccess(deps, caller, data, 'member');
  const ref = deps.db.doc(`churches/${cid}/unavailable/${c.uid}`);
  await deps.db.runTransaction(async (tx) => {
    const theirs = await tx.get(ref);
    tx.set(ref, { sentAt: FieldValue.serverTimestamp(), ...sendWrite(monthIn(theirs, 'asked.to'), monthIn(theirs, 'sentThrough')) }, { merge: true });
  });
  return {};
}

/** What 送出 writes besides when, last asked through [askedTo] and sent through [sentThrough] (null: never). */
export function sendWrite(askedTo: string | null, sentThrough: string | null) {
  const through = sentThroughOnSend(askedTo, sentThrough);
  return through ? { sentThrough: through } : {};
}

const DAY = /^\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$/;

/**
 * A stretch of 不能服事的日子 as unavailable/{uid} keeps it: `by` who wrote
 * it, when not its owner, and `byName` their name then, for the owner's
 * page (one who arranges nothing cannot read the member list).
 */
export interface KeptSpan {
  from: string;
  to: string;
  note: string;
  by?: string;
  byName?: string;
}

/** Whose 不能服事的日子 are kept: their ID, and whether they have no account (pendingMembers). */
export interface UnavailableOwner {
  uid: string;
  pending: boolean;
}

/**
 * The stretches [caller] keeps as [owner]'s 不能服事的日子 (#91) from
 * `input.spans`, over [before] (what is kept, `updatedAt` in milliseconds;
 * null: nothing): or refused (thrown). Nobody by that ID ([owner] null) is
 * notFound; someone [caller] may not keep them for (unavailableWriting)
 * permissionDenied; and, with `input.since` (an app from before it sends
 * none), anything kept since [caller] saw them, `since` being when that
 * was (null: nothing yet), conflict: they look again. A stretch as it was
 * stays whoever wrote it; any other is [caller]'s, `by` them unless they
 * are [owner] (testdata/callables.json, saveUnavailable).
 */
export function unavailableSave(
  caller: MemberFields & { uid: string; name?: unknown },
  owner: UnavailableOwner | null,
  before: { spans: unknown; updatedAt: number | null } | null,
  input: { spans: unknown; since?: unknown },
): KeptSpan[] {
  const kept = keptSpans(input.spans);
  if (!owner) fail('not-found', 'notFound');
  const self = owner.uid === caller.uid;
  if (!powersOf(caller).writesUnavailable(self ? 'self' : owner.pending ? 'pending' : 'member')) fail('permission-denied', 'permissionDenied');
  if ('since' in input && input.since !== (before?.updatedAt ?? null)) fail('aborted', 'conflict');
  const was = Array.isArray(before?.spans) ? (before.spans as Record<string, unknown>[]) : [];
  const mine = self ? {} : { by: caller.uid, byName: typeof caller.name === 'string' ? caller.name : '' };
  return kept.map((s) => {
    const same = was.find((w) => w && w.from === s.from && w.to === s.to && (w.note ?? '') === s.note);
    if (!same) return { ...s, ...mine };
    return typeof same.by === 'string' ? { ...s, by: same.by, ...(typeof same.byName === 'string' ? { byName: same.byName } : {}) } : s;
  });
}

/** [value] (a Timestamp) in milliseconds; null when it is none. */
function millisOf(value: unknown) {
  return value instanceof Timestamp ? value.toMillis() : null;
}

/**
 * Keeps `data.spans` as the 不能服事的日子 (#91) of the caller, or of
 * `data.uid` for one who may ([unavailableSave]): at most
 * LIMITS.unavailableSpans stretches, each `{from, to, note}` with `from` no
 * later than `to` and a note of at most TEXT_LIMITS.unavailableNote
 * characters. Through here, not the rules, which cannot look inside a list:
 * everyone who arranges reads them all. `data.since` is when what the
 * caller changed was kept (`updatedAt`, milliseconds; null: nothing yet);
 * anything kept since is not written over. Answers when it was kept, for
 * the next change to say.
 */
export async function saveUnavailableDays(deps: Deps, caller: Caller | null, data: unknown) {
  const input = record(data);
  const spans = input.spans;
  if (!Array.isArray(spans) || spans.length > LIMITS.unavailableSpans
      || ('uid' in input && (typeof input.uid !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(input.uid)))
      || ('since' in input && input.since !== null && (typeof input.since !== 'number' || !Number.isInteger(input.since)))
      || Object.keys(input).some((k) => !['churchId', 'spans', 'uid', 'since'].includes(k))) fail('invalid-argument', 'unknown');
  keptSpans(spans);
  const { cid, caller: c, member } = await churchAccess(deps, caller, data, 'member');
  const uid = typeof input.uid === 'string' ? input.uid : c.uid;
  const ref = deps.db.doc(`churches/${cid}/unavailable/${uid}`);
  return deps.db.runTransaction(async (tx) => {
    const [theirs, account, pending] = await tx.getAll(
      ref,
      deps.db.doc(`churches/${cid}/members/${uid}`),
      deps.db.doc(`churches/${cid}/pendingMembers/${uid}`),
    );
    const owner = uid === c.uid || account.exists ? { uid, pending: false } : pending.exists ? { uid, pending: true } : null;
    const was = millisOf(theirs.get('updatedAt'));
    const kept = unavailableSave(
      { ...(member.data() as MemberFields & { name?: unknown }), uid: c.uid },
      owner,
      theirs.exists ? { spans: theirs.get('spans'), updatedAt: was } : null,
      { ...input, spans },
    );
    // Later than what it was over, so a change made since always shows.
    const at = Timestamp.fromMillis(Math.max(deps.now().getTime(), (was ?? 0) + 1));
    // Merged: what they were asked, and when they sent, stay.
    tx.set(ref, { spans: kept, updatedAt: at }, { merge: true });
    return { updatedAt: at.toMillis() };
  });
}

/**
 * 不能服事的日子 [spans] as kept: each `{from, to, note}`, `from` no later
 * than `to`, the note trimmed, in order of `from`; or refused (thrown).
 */
export function keptSpans(spans: unknown): { from: string; to: string; note: string }[] {
  if (!Array.isArray(spans) || spans.length > LIMITS.unavailableSpans) fail('invalid-argument', 'unknown');
  return spans.map((s) => {
    const { from, to, note = '' } = record(s);
    if (typeof from !== 'string' || !DAY.test(from) || typeof to !== 'string' || !DAY.test(to) || to < from
        || typeof note !== 'string' || !withinTextLimit(note, TEXT_LIMITS.unavailableNote)
        || Object.keys(record(s)).some((k) => !['from', 'to', 'note'].includes(k))) fail('invalid-argument', 'unknown');
    return { from, to, note: note.trim() };
  }).sort((a, b) => a.from.localeCompare(b.from));
}

/** The day after [day] (`YYYY-MM-DD`). */
function dayAfter(day: string) {
  const d = new Date(`${day}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + 1);
  return d.toISOString().slice(0, 10);
}

/**
 * [theirs] and [pending]'s stretches (each a list as unavailable/{uid}
 * keeps them) as one person's, for one who had no account claimed by one
 * who has: in order, those that overlap or touch made one, with the first
 * note that says something, written by whoever wrote it when both were by
 * someone else, else theirs; at most LIMITS.unavailableSpans, the earliest.
 */
export function joinedSpans(theirs: unknown, pending: unknown): KeptSpan[] {
  const valid = (list: unknown) =>
    (Array.isArray(list) ? list : []).filter(
      (s): s is KeptSpan => !!s && typeof s.from === 'string' && DAY.test(s.from) && typeof s.to === 'string' && DAY.test(s.to) && s.from <= s.to,
    );
  const writer = (s: KeptSpan) =>
    typeof s.by === 'string' ? { by: s.by, ...(typeof s.byName === 'string' ? { byName: s.byName } : {}) } : {};
  const all = [...valid(theirs), ...valid(pending)].sort((a, b) => a.from.localeCompare(b.from));
  const out: KeptSpan[] = [];
  for (const s of all) {
    const last = out.at(-1);
    if (last && s.from <= dayAfter(last.to)) {
      out[out.length - 1] = {
        from: last.from,
        to: s.to > last.to ? s.to : last.to,
        note: last.note || (typeof s.note === 'string' ? s.note : ''),
        ...(last.by && s.by ? writer(last) : {}),
      };
    } else {
      out.push({ from: s.from, to: s.to, note: typeof s.note === 'string' ? s.note : '', ...writer(s) });
    }
  }
  return out.slice(0, LIMITS.unavailableSpans);
}

/**
 * The 不能服事的日子 kept for [pid], one without an account, become [uid]'s
 * when they claim it or an admin merges them ([joinedSpans] with any of
 * their own); what they were asked and sent stays theirs. Before
 * pendingMembers/{pid} goes: its going drops what is left
 * ([dropUnavailable]).
 */
export async function moveUnavailable(deps: Pick<Deps, 'db' | 'now'>, cid: string, pid: string, uid: string) {
  const from = deps.db.doc(`churches/${cid}/unavailable/${pid}`);
  const to = deps.db.doc(`churches/${cid}/unavailable/${uid}`);
  await deps.db.runTransaction(async (tx) => {
    const [pending, theirs] = await tx.getAll(from, to);
    if (!pending.exists) return;
    const spans = joinedSpans(theirs.get('spans'), pending.get('spans'));
    const was = millisOf(theirs.get('updatedAt'));
    tx.set(to, { spans, updatedAt: Timestamp.fromMillis(Math.max(deps.now().getTime(), (was ?? 0) + 1)) }, { merge: true });
    tx.delete(from);
  });
}

/** 不能服事的日子 kept for [pid], one without an account, gone with them. */
export async function dropUnavailable(deps: Pick<Deps, 'db'>, cid: string, pid: string) {
  await deps.db.doc(`churches/${cid}/unavailable/${pid}`).delete();
}
