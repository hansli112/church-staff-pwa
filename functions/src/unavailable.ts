import { FieldValue, Timestamp, type DocumentReference } from 'firebase-admin/firestore';

import { churchAccess } from './access.js';
import { recordAction } from './activity.js';
import { fail, isDateKey, record, type Caller, type Deps } from './common.js';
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
  const powers = powersOf(caller, []);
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
 * The months one has sent (送出 or 都可以服事), as stretches in order, none
 * touching another: a month between two stretches was never asked, so it
 * is not sent (testdata/church_rules.json, sentCovers).
 */
export type Sent = Months[];

/** Every month before this, to read a doc from before `sentMonths` as it meant. */
const EARLIEST = '2000-01';

/** Stretches [stretches] as one list: in order, those that overlap or run on made one. */
function joined(stretches: Months[]): Sent {
  const out: Months[] = [];
  for (const s of [...stretches].sort((a, b) => (a.from < b.from ? -1 : a.from > b.from ? 1 : 0))) {
    const last = out.at(-1);
    if (last && nextMonth(last.to) >= s.from) last.to = later(last.to, s.to);
    else out.push({ ...s });
  }
  return out;
}

/**
 * What unavailable/{uid} says was sent: its `sentMonths` stretches (any
 * that is not months, or ends before it begins, is nothing); one from
 * before them has only `sentThrough`, every month through it
 * (testdata/church_rules.json, sentMonthsRead).
 */
export function sentIn(doc: { get(field: string): unknown }): Sent {
  const kept = doc.get('sentMonths');
  if (Array.isArray(kept)) {
    return joined(
      kept.flatMap((s) => {
        const { from, to } = (s ?? {}) as Record<string, unknown>;
        return typeof from === 'string' && MONTH.test(from) && typeof to === 'string' && MONTH.test(to) && from <= to ? [{ from, to }] : [];
      }),
    );
  }
  const through = monthIn(doc, 'sentThrough');
  return through === null ? [] : [{ from: EARLIEST, to: through }];
}

/** The stretch of [sent] with [month] in it, if any. */
function sentAt(sent: Sent, month: string) {
  return sent.find((s) => s.from <= month && month <= s.to);
}

/**
 * Whether one who has sent [sent] has filled every month `from` to `to`
 * (testdata/church_rules.json, sentCovers).
 */
export function sentCovers(sent: Sent, from: string, to: string) {
  const s = sentAt(sent, from);
  return s !== undefined && s.to >= to;
}

/**
 * The months 通知同工填 and 再通知 ask, in [thisMonth], of one who was last
 * asked [before] (null: never) and has sent [sent]: stretched over
 * [before] while that is not all sent nor all gone by, from this month on;
 * then past the stretch sent that begins it, and before the one that ends
 * it (testdata/church_rules.json, askedMonths). Only for one who has not
 * sent every month of `ask`, so it is at least a month: for one who has,
 * `from` comes after `to`.
 */
export function askedMonths(ask: Months, before: Months | null, sent: Sent, thisMonth: string): Months {
  let months = { from: ask.from, to: ask.to };
  if (before !== null && before.to >= thisMonth && !sentCovers(sent, later(before.from, thisMonth), before.to)) {
    months = { from: [later(before.from, thisMonth), ask.from].sort()[0], to: later(before.to, ask.to) };
  }
  const first = sentAt(sent, months.from);
  const last = sentAt(sent, months.to);
  return { from: first ? nextMonth(first.to) : months.from, to: last ? prevMonth(last.from) : months.to };
}

/** The month before [m] (`YYYY-MM`). */
function prevMonth(m: string) {
  const [y, mo] = m.split('-').map(Number);
  return mo === 1 ? `${y - 1}-12` : `${y}-${String(mo - 1).padStart(2, '0')}`;
}

/**
 * What 送出 records as sent: [sent] and the months last asked [asked] (null:
 * never), joined where they run on (testdata/church_rules.json, sentOnSend).
 */
export function sentOnSend(asked: Months | null, sent: Sent): Sent {
  return asked === null ? sent : joined([...sent, asked]);
}

/**
 * 通知同工填 and 再通知 (#91), by anyone who arranges service
 * `data.serviceId`, for the months `data.from` to `data.to` (`YYYY-MM`):
 * one push each to those of [askedToFill] who have not sent every month of them. Each is told, in their own unavailable/{uid} as
 * `asked: {at, from, to}`, the months they have not sent: past the months
 * they sent that begin or end it, stretched over any they were asked before and have not sent,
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
    return [doc.id, { asked: from !== null && to !== null ? { from, to } : null, sent: sentIn(doc) }];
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
    writes.push([doc.ref, { asked: { at, ...m }, ...sentThroughOnAsk(m, doc.get('sentThrough'), Array.isArray(doc.get('sentMonths')), theirs.get(doc.id)?.sent ?? []) }]);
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

/**
 * What asking [asked] of one writes besides `asked`, for apps from before
 * `sentMonths`, which read `sentThrough` as every month through it: when
 * that reaches the months asked ([through], null: none), it goes down to
 * the month before them, so such an app shows them to fill in. One from
 * before `sentMonths` ([hasMonths] false) gets them from [sent] in the
 * same write, as the new reading depends on `sentThrough` for it.
 */
export function sentThroughOnAsk(asked: Months, through: unknown, hasMonths: boolean, sent: Sent): Record<string, unknown> {
  if (typeof through !== 'string' || !MONTH.test(through) || through < asked.from) return {};
  return hasMonths ? { sentThrough: prevMonth(asked.from) } : { sentMonths: sent, sentThrough: prevMonth(asked.from) };
}

/** What one has sent and was asked of 不能服事的日子, as their unavailable/{uid} keeps it. */
export interface Theirs {
  asked: Months | null;
  sent: Sent;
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
  const powers = powersOf(caller, []);
  const arranges = (serviceIds.includes(ask.serviceId) && powers.editsRosters(ask.serviceId)) || powers.ledDuties(ask.serviceId).size > 0;
  if (!arranges) fail('permission-denied', 'permissionDenied');
  const out = new Map<string, Months>();
  for (const uid of askedToFill(caller, ask.serviceId, members)) {
    const t = theirs.get(uid) ?? { asked: null, sent: [] };
    if (sentCovers(t.sent, ask.from, ask.to)) continue;
    out.set(uid, askedMonths({ from: ask.from, to: ask.to }, t.asked, t.sent, thisMonth));
  }
  return out;
}

/** 通知同工填 (#91): [tellUnfilled]. */
export const askUnavailable = tellUnfilled;

/** 再通知 (#91), from 誰填了 for the months it shows: [tellUnfilled]. */
export const remindUnavailable = tellUnfilled;

/**
 * 送出 or 都可以服事 (#91): the caller says their 不能服事的日子 are as they
 * are, answering what they were asked so far: sent (sentAt) the months
 * asked, joined to those sent before (sentMonths, and the latest of them
 * as sentThrough, for apps from before). With `data.month` (`YYYY-MM`, #128h),
 * only that month, which must be one asked: the others stay to send. Apps
 * from before send none, and send every month asked.
 */
export async function sendUnavailableDays(deps: Deps, caller: Caller | null, data: unknown) {
  const input = record(data);
  const month = input.month;
  if (Object.keys(input).some((k) => k !== 'churchId' && k !== 'month')
      || ('month' in input && (typeof month !== 'string' || !MONTH.test(month)))) fail('invalid-argument', 'unknown');
  const { cid, church, caller: c } = await churchAccess(deps, caller, data, 'member');
  const ref = deps.db.doc(`churches/${cid}/unavailable/${c.uid}`);
  await deps.db.runTransaction(async (tx) => {
    const theirs = await tx.get(ref);
    const [from, to] = [monthIn(theirs, 'asked.from'), monthIn(theirs, 'asked.to')];
    tx.set(
      ref,
      {
        sentAt: FieldValue.serverTimestamp(),
        ...sendWrite(
          from !== null && to !== null ? { from, to } : null,
          sentIn(theirs),
          month as string | undefined,
          monthIn(theirs, 'sentThrough'),
          dateKeyIn(timeZoneOf(church), deps.now()).slice(0, 7),
        ),
      },
      { merge: true },
    );
  });
  await recordAction(deps, c.uid, cid, 'unavailable');
  return {};
}

/**
 * What 送出 writes besides when: the months sent ([sentOnSend] of last
 * asked [asked] and [sent] before; null: never asked), and the latest of
 * them as `sentThrough`, which apps from before `sentMonths` read.
 * Sending only [month] (#128h): that month joined to [sent]; it must be
 * one of [asked] (thrown otherwise). Apps from before read `sentThrough`
 * as every month through it, so it moves to the end of the stretch sent
 * that begins at the first month asked not gone by ([thisMonth], default
 * the first asked), when that is later than [through] (null: none);
 * otherwise it stays, and they go on showing the months between as unsent.
 */
export function sendWrite(
  asked: Months | null,
  sent: Sent,
  month?: string,
  through: string | null = null,
  thisMonth?: string,
) {
  if (month === undefined) {
    const months = sentOnSend(asked, sent);
    const last = months.at(-1);
    return last ? { sentMonths: months, sentThrough: last.to } : {};
  }
  if (asked === null || month < asked.from || month > asked.to) fail('invalid-argument', 'unknown');
  const months = joined([...sent, { from: month, to: month }]);
  const reached = sentAt(months, thisMonth === undefined ? asked.from : later(asked.from, thisMonth))?.to;
  const sentThrough = reached !== undefined && (through === null || reached > through) ? reached : through;
  return { sentMonths: months, ...(sentThrough === null ? {} : { sentThrough }) };
}

/**
 * A stretch of 不能服事的日子 as unavailable/{uid} keeps it: `by` who wrote
 * it, when not its owner, and `byName` their name then, for the owner's
 * page (one who arranges nothing cannot read the member list).
 */
export interface KeptSpan {
  from: string;
  to: string;
  note: string;
  /** The duties they can still serve then (這天還可以做), each `<service>/<duty>`, sorted; none: not kept. */
  can?: string[];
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
 * was (null: nothing yet), conflict: they look again. A stretch without
 * `can` (an app from before it) keeps that of the one of the same days. A
 * stretch as it was stays whoever wrote it; any other is [caller]'s, `by` them unless they
 * are [owner] (testdata/callables.json, saveUnavailable). [current]: as
 * [powersOf] takes it.
 */
export function unavailableSave(
  caller: MemberFields & { uid: string; name?: unknown },
  owner: UnavailableOwner | null,
  before: { spans: unknown; updatedAt: number | null } | null,
  input: { spans: unknown; since?: unknown },
  current: readonly string[],
): KeptSpan[] {
  const kept = keptSpans(input.spans);
  if (!owner) fail('not-found', 'notFound');
  const self = owner.uid === caller.uid;
  if (!powersOf(caller, current).writesUnavailable(self ? 'self' : owner.pending ? 'pending' : 'member')) fail('permission-denied', 'permissionDenied');
  if ('since' in input && input.since !== (before?.updatedAt ?? null)) fail('aborted', 'conflict');
  const was = Array.isArray(before?.spans) ? (before.spans as Record<string, unknown>[]) : [];
  const mine = self ? {} : { by: caller.uid, byName: typeof caller.name === 'string' ? caller.name : '' };
  return kept.map(({ can: asked, ...days }) => {
    const sameDays = was.find((w) => w && w.from === days.from && w.to === days.to);
    const can = asked ?? canOf(sameDays);
    const s = { ...days, ...(can.length ? { can } : {}) };
    const same = was.find((w) => w && w.from === s.from && w.to === s.to && (w.note ?? '') === s.note && sameCan(canOf(w), can));
    if (!same) return { ...s, ...mine };
    return typeof same.by === 'string' ? { ...s, by: same.by, ...(typeof same.byName === 'string' ? { byName: same.byName } : {}) } : s;
  });
}

/** The duties a stretch as kept ticks. */
function canOf(span: unknown): string[] {
  const can = (span as { can?: unknown } | null | undefined)?.can;
  return Array.isArray(can) ? can.filter((k): k is string => typeof k === 'string') : [];
}

const sameCan = (a: string[], b: string[]) => a.length === b.length && a.every((k, i) => k === b[i]);

/** A service's ID and a duty's name: a service ID has no `/`. */
const CAN_KEY = /^[A-Za-z0-9_-]{1,64}\/.+$/s;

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
  const { cid, caller: c, member, current } = await churchAccess(deps, caller, data, 'member');
  const uid = typeof input.uid === 'string' ? input.uid : c.uid;
  const ref = deps.db.doc(`churches/${cid}/unavailable/${uid}`);
  const saved = await deps.db.runTransaction(async (tx) => {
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
      current,
    );
    // Later than what it was over, so a change made since always shows.
    const at = Timestamp.fromMillis(Math.max(deps.now().getTime(), (was ?? 0) + 1));
    // Merged: what they were asked, and when they sent, stay.
    tx.set(ref, { spans: kept, updatedAt: at }, { merge: true });
    return { updatedAt: at.toMillis() };
  });
  await recordAction(deps, c.uid, cid, 'unavailable');
  return saved;
}

/**
 * 不能服事的日子 [spans] as kept: each `{from, to, note}`, `from` no later
 * than `to`, the note trimmed, in order of `from`; and `can`, when sent
 * (absent stays absent, for [unavailableSave]): each once, sorted, at most
 * LIMITS.unavailableCan of `<service>/<duty>`; or refused (thrown).
 */
export function keptSpans(spans: unknown): { from: string; to: string; note: string; can?: string[] }[] {
  if (!Array.isArray(spans) || spans.length > LIMITS.unavailableSpans) fail('invalid-argument', 'unknown');
  return spans.map((s) => {
    const { from, to, note = '', can } = record(s);
    if (can !== undefined && (!Array.isArray(can) || can.length > LIMITS.unavailableCan
        || !can.every((k) => typeof k === 'string' && k.length <= LIMITS.unavailableCanKey && CAN_KEY.test(k)))) fail('invalid-argument', 'unknown');
    if (!isDateKey(from) || !isDateKey(to) || to < from
        || typeof note !== 'string' || !withinTextLimit(note, TEXT_LIMITS.unavailableNote)
        || Object.keys(record(s)).some((k) => !['from', 'to', 'note', 'can'].includes(k))) fail('invalid-argument', 'unknown');
    return { from, to, note: note.trim(), ...(can === undefined ? {} : { can: [...new Set(can as string[])].sort() }) };
  }).sort((a, b) => a.from.localeCompare(b.from));
}

/** The day after [day] (`YYYY-MM-DD`). */
function dayAfter(day: string) {
  const d = new Date(`${day}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + 1);
  return d.toISOString().slice(0, 10);
}

/** The day before [day] (`YYYY-MM-DD`). */
function dayBefore(day: string) {
  const d = new Date(`${day}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() - 1);
  return d.toISOString().slice(0, 10);
}

/**
 * [theirs] and [pending]'s stretches (each a list as unavailable/{uid}
 * keeps them) as one person's, for one who had no account claimed by one
 * who has: a day ticks only what every stretch over it ticks, so a claim
 * never ticks a day more. In order, those that overlap or touch and tick
 * the same made one, with the first note that says something, written by
 * whoever wrote it when all were by someone else, else theirs; at most
 * LIMITS.unavailableSpans, the earliest.
 */
export function joinedSpans(theirs: unknown, pending: unknown): KeptSpan[] {
  const valid = (list: unknown) =>
    (Array.isArray(list) ? list : []).filter(
      (s): s is KeptSpan => !!s && isDateKey(s.from) && isDateKey(s.to) && s.from <= s.to,
    );
  // By first day, those of one day as they were.
  const all = [...valid(theirs), ...valid(pending)].sort((a, b) => a.from.localeCompare(b.from));
  // Where what covers a day may change.
  const edges = [...new Set(all.flatMap((s) => [s.from, dayAfter(s.to)]))].sort();
  const runs: { from: string; to: string; can: string[]; of: Set<KeptSpan> }[] = [];
  for (let i = 0; i + 1 < edges.length; i++) {
    const [from, to] = [edges[i], dayBefore(edges[i + 1])];
    const of = all.filter((s) => s.from <= from && from <= s.to);
    if (of.length === 0) continue;
    const can = of.map(canOf).reduce((a, b) => a.filter((k) => b.includes(k)));
    const last = runs.at(-1);
    if (last && dayAfter(last.to) === from && sameCan(last.can, can)) {
      last.to = to;
      for (const s of of) last.of.add(s);
    } else {
      runs.push({ from, to, can, of: new Set(of) });
    }
  }
  return runs.slice(0, LIMITS.unavailableSpans).map((run) => {
    const of = all.filter((s) => run.of.has(s));
    const { by, byName } = of[0];
    return {
      from: run.from,
      to: run.to,
      note: of.map((s) => (typeof s.note === 'string' ? s.note : '')).find((n) => n !== '') ?? '',
      ...(run.can.length ? { can: run.can } : {}),
      ...(of.every((s) => typeof s.by === 'string') ? { by, ...(typeof byName === 'string' ? { byName } : {}) } : {}),
    };
  });
}

/**
 * [spans] (as unavailable/{uid} keeps them) once duty [from] of [service]
 * is named [to]: ticked under the new name, a tick of [to] left from a
 * duty taken away before gone; null when no stretch ticks either.
 */
export function renamedCanSpans(spans: unknown, service: string, from: string, to: string): KeptSpan[] | null {
  const [was, now] = [`${service}/${from}`, `${service}/${to}`];
  const list = Array.isArray(spans) ? (spans as KeptSpan[]) : [];
  if (!list.some((s) => canOf(s).some((k) => k === was || k === now))) return null;
  return list.map((s) => {
    const { can: _, ...rest } = s;
    const can = canOf(s).filter((k) => k !== now).map((k) => (k === was ? now : k)).sort();
    return can.length ? { ...rest, can } : rest;
  });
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
