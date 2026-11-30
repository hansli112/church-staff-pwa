import { FieldValue, type DocumentReference } from 'firebase-admin/firestore';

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
 * Keeps `data.spans` as the caller's 不能服事的日子 (#91): at most
 * LIMITS.unavailableSpans stretches, each `{from, to, note}` with `from`
 * no later than `to` and a note of at most TEXT_LIMITS.unavailableNote
 * characters. Through here, not the rules, which cannot look inside a list:
 * everyone who arranges reads them all.
 */
export async function saveUnavailableDays(deps: Deps, caller: Caller | null, data: unknown) {
  const input = record(data);
  const spans = input.spans;
  if (!Array.isArray(spans) || spans.length > LIMITS.unavailableSpans
      || Object.keys(input).some((k) => !['churchId', 'spans'].includes(k))) fail('invalid-argument', 'unknown');
  const kept = keptSpans(spans);
  const { cid, caller: c } = await churchAccess(deps, caller, data, 'member');
  // Merged: what they were asked, and when they sent, stay.
  await deps.db.doc(`churches/${cid}/unavailable/${c.uid}`).set({
    spans: kept,
    updatedAt: FieldValue.serverTimestamp(),
  }, { merge: true });
  return {};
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
