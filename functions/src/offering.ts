import { FieldValue } from 'firebase-admin/firestore';

import { attendanceDue, dueOn, pausesOf } from './attendance.js';
import { churchAccess, isChurchOpen } from './access.js';
import { fail, isDateKey, record, type Caller, type Deps } from './common.js';
import { LIMITS, TEXT_LIMITS, withinTextLimit } from './limits.js';
import { powersOf } from './powers.js';
import { notifyMembers, type PushDeps } from './push.js';
import { dateKeyIn, timeZoneOf, timeZonesAt } from './timeZones.js';

/**
 * 奉獻統計 (#135): a church that turned it on (`offeringSince` on the
 * church doc) records, for each service, what was given on each of its days:
 * churches/{cid}/offerings/{key}/days/{dateKey}, `amounts` ({categoryId:
 * minor units}), or `none` (這次沒收奉獻), and `confirmedBy`, free text.
 * A rule cannot hide fields, so the amounts are readable only by those
 * who see them (powers.ts seesOffering), and whoever merely fills them in
 * (`offerings/{key}.fillers`) learns only `filled/{dateKey}`, which has no
 * amount. Neither is written by a client: this callable writes both.
 */

const SERVICE = /^service:[A-Za-z0-9_-]{1,64}$/;
const WEEK_DAYS = 7;
const dayMs = (day: string) => Date.parse(`${day}T00:00:00Z`);

/**
 * Whether a member may change, or read back, service's 奉獻 of [day]
 * (testdata/church_rules.json, offeringChange): who see the amounts [sees]
 * any day; whoever merely fills in a day of the last week (today and the six
 * before), and only one nobody filled ([wasBy] null) or she did ([uid]).
 */
export function mayChangeOffering(sees: boolean, today: string, day: string, wasBy: string | null, uid: string): boolean {
  if (sees) return true;
  const age = (dayMs(today) - dayMs(day)) / 86400e3;
  return age >= 0 && age < WEEK_DAYS && (wasBy === null || wasBy === uid);
}

const stringsOf = (v: unknown): string[] => (Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : []);

/** What a caller needs of service [key] to be let in: the church has it on, who sees, and what she may do. */
async function offeringAccess(deps: Deps, caller: Caller | null, data: unknown, key: string) {
  const access = await churchAccess(deps, caller, data, 'member');
  if (typeof access.church.get('offeringSince') !== 'string') fail('failed-precondition', 'unknown');
  const [settings, state] = await Promise.all([
    deps.db.doc(`churches/${access.cid}/settings/offering`).get(),
    deps.db.doc(`churches/${access.cid}/offerings/${key}`).get(),
  ]);
  const config = { finance: stringsOf(settings.get('finance')), officeSees: settings.get('officeSees') === true };
  const service = key.slice('service:'.length);
  if (!access.powers.writesOffering(config, service, stringsOf(state.get('fillers')))) fail('permission-denied', 'permissionDenied');
  return { ...access, settings, config, fillers: stringsOf(state.get('fillers')), pauses: pausesOf(state), sees: access.powers.seesOffering(config, service), today: dateKeyIn(timeZoneOf(access.church), deps.now()) };
}

export async function fillOffering(deps: Deps, caller: Caller | null, data: unknown) {
  const input = record(data);
  const { key, day, amounts, none, confirmedBy = '', clear } = input;
  if (typeof key !== 'string' || !SERVICE.test(key) || !isDateKey(day)
      || typeof confirmedBy !== 'string' || !withinTextLimit(confirmedBy, TEXT_LIMITS.offeringConfirmedBy)
      || (none !== undefined && none !== true)
      || (clear !== undefined && clear !== true)
      || (clear === true && (amounts !== undefined || none !== undefined || confirmedBy !== ''))
      || (none === true && amounts !== undefined)
      || (clear !== true && none !== true && (typeof amounts !== 'object' || amounts === null || Array.isArray(amounts)))
      || Object.keys(input).some((k) => !['churchId', 'key', 'day', 'amounts', 'none', 'confirmedBy', 'clear'].includes(k))) {
    fail('invalid-argument', 'unknown');
  }
  const { cid, settings, sees, today, member } = await offeringAccess(deps, caller, data, key);
  const days = deps.db.doc(`churches/${cid}/offerings/${key}/days/${day}`);
  const filled = deps.db.doc(`churches/${cid}/offerings/${key}/filled/${day}`);
  // Read, check and write in one transaction: a filler saving the moment 財務 does
  // (both having read an empty day) must not write over what the other wrote.
  await deps.db.runTransaction(async (tx) => {
    const was = await tx.get(days);
    // Who merely fills in: this week's, and not what another filled.
    if (!mayChangeOffering(sees, today, day, was.exists ? (was.get('by') ?? '') : null, member.id)) fail('permission-denied', 'permissionDenied');
    // The two are written together: an amount without its marker would be asked for again.
    if (clear === true) {
      tx.delete(days);
      tx.delete(filled);
      return;
    }
    const by = { by: member.id, updatedAt: FieldValue.serverTimestamp() };
    if (none === true) {
      tx.set(days, { none: true, amounts: {}, confirmedBy, ...by });
      tx.set(filled, { none: true, by: member.id, at: FieldValue.serverTimestamp() });
      return;
    }
    // A type taken away (`removed`) takes no new amount, unless the day already has it.
    const ids = new Set(((settings.get('categories') as { id: string; removed?: boolean }[] | undefined) ?? []).filter((c) => c.removed !== true).map((c) => c.id));
    const had = was.get('amounts') as Record<string, number> | undefined;
    const clean: Record<string, number> = {};
    for (const [id, v] of Object.entries(amounts as Record<string, unknown>)) {
      if (!ids.has(id) && !(had && id in had)) fail('invalid-argument', 'unknown');
      if (typeof v !== 'number' || !Number.isInteger(v) || v < 0 || v > LIMITS.offeringAmount) fail('invalid-argument', 'unknown');
      if (v > 0) clean[id] = v;
    }
    tx.set(days, { amounts: clean, none: false, confirmedBy, ...by });
    tx.set(filled, { none: false, by: member.id, at: FieldValue.serverTimestamp() });
  });
  return {};
}

/**
 * What a filler, or one who sees the amounts, may read back of service
 * [key]: this week's days (today and the six before, the church's clock),
 * the amounts included, which `filled` leaves out. A filler reads only what
 * she filled; the rest of the history is read straight from `days` by those
 * who see it.
 */
export async function readOffering(deps: Deps, caller: Caller | null, data: unknown) {
  const { key } = record(data);
  if (typeof key !== 'string' || !SERVICE.test(key)) fail('invalid-argument', 'unknown');
  const { cid, sees, today, member } = await offeringAccess(deps, caller, data, key);
  const from = new Date(dayMs(today) - (WEEK_DAYS - 1) * 86400e3).toISOString().slice(0, 10);
  const snap = await deps.db.collection(`churches/${cid}/offerings/${key}/days`)
    .where('__name__', '>=', from).where('__name__', '<=', today).get();
  return {
    days: snap.docs
      .filter((d) => mayChangeOffering(sees, today, d.id, d.get('by') ?? '', member.id))
      .map((d) => ({
        day: d.id,
        amounts: (d.get('amounts') ?? {}) as Record<string, number>,
        none: d.get('none') === true,
        confirmedBy: (d.get('confirmedBy') ?? '') as string,
      })),
  };
}

/**
 * 提醒 on 奉獻統計 (#273), as 人數統計's (attendance.ts remindAttendance): by
 * admins, 行政 and who see the amounts, one push to those named to fill in
 * service `data.key`'s 奉獻 of `data.day`, still without it; at most once a
 * day each service (remindedToday). Says nothing of any amount. Returns
 * how many people; none and `late` when those named may no longer fill in a
 * day so far back ([mayChangeOffering]).
 */
export async function remindOffering(deps: Deps & PushDeps, caller: Caller | null, data: unknown) {
  const input = record(data);
  const { key, day } = input;
  if (typeof key !== 'string' || !SERVICE.test(key) || !isDateKey(day)
      || Object.keys(input).some((k) => !['churchId', 'key', 'day'].includes(k))) fail('invalid-argument', 'unknown');
  const { cid, church, powers, member, config, sees, today, fillers, pauses } = await offeringAccess(deps, caller, data, key);
  if (!sees && !powers.overseesAttendance) fail('permission-denied', 'permissionDenied');
  if (day > today) fail('failed-precondition', 'unknown');
  const since = church.get('offeringSince') as string;
  const g = (await dueOn(deps, cid, day)).find((d) => d.key === key);
  const filled = await deps.db.doc(`churches/${cid}/offerings/${key}/filled/${day}`).get();
  // Filled in, not meeting that day, or its 奉獻統計 off then: the page someone
  // looks at is behind.
  if (!g || filled.exists || !attendanceDue(g.meets, { since, pauses }, day)) fail('failed-precondition', 'conflict');
  // Not who pressed it. With nobody else to remind, the day's 提醒 is not used up.
  const others = (await membersOf(deps, cid, fillers)).filter((m) => m.id !== member.id);
  if (others.length === 0) return { people: 0 };
  // Only who may still fill [day] in: a week on, those who see the amounts.
  const service = key.slice('service:'.length);
  const told = others
    .filter((m) => mayChangeOffering(powersOf({ ...m.data(), uid: m.id }, []).seesOffering(config, service), today, day, null, m.id))
    .map((m) => m.id);
  if (told.length === 0) return { people: 0, late: true };
  const asked = deps.db.doc(`churches/${cid}/offeringAsks/${key}`);
  await deps.db.runTransaction(async (tx) => {
    if ((await tx.get(asked)).get('on') === today) fail('failed-precondition', 'unknown', 'remindedToday');
    tx.set(asked, { on: today, day, by: member.id, at: FieldValue.serverTimestamp() });
  });
  await askToFill(deps, cid, told, key, g.name, day, true);
  return { people: told.length };
}

/** Those of [uids] still 同工 of the church. */
async function membersOf(deps: { db: Deps['db'] }, cid: string, uids: string[]) {
  if (uids.length === 0) return [];
  const members = await deps.db.getAll(...uids.map((uid) => deps.db.doc(`churches/${cid}/members/${uid}`)));
  return members.filter((m) => m.exists);
}

/** One push asking [uids] for [name]'s 奉獻 of [day], or [again]. */
const askToFill = (deps: PushDeps, cid: string, uids: string[], key: string, name: string, day: string, again: boolean) =>
  notifyMembers(deps, cid, uids, 'offering', (w) => ({
    title: w.offeringTitle,
    body: (again ? w.offeringAgainBody : w.offeringBody)(name, w.dateWithWeekday(day)),
    link: offeringLink(key, day),
  }));

/**
 * Where a reminder takes who fills in service [key]'s 奉獻: 奉獻統計, opening
 * the 填寫 of [day] (the app's OfferingFillFromLink). An app from before
 * that ignores the query and shows the page.
 */
export const offeringLink = (key: string, day: string) => `/me/offering?fill=${key}&day=${day}`;

/**
 * Run every hour on the hour: in the churches with 奉獻統計 on whose clock
 * says 21:00 (as 人數統計), one push to those named to fill in each service
 * that met today and has no 奉獻 yet, and one more for yesterday's still
 * without, unless they muted 奉獻提醒.
 */
export async function sendOfferingReminders(deps: PushDeps & { now: () => Date }) {
  const now = deps.now();
  const due = timeZonesAt([21], now);
  if (due.size === 0) return 0;
  const churches = await deps.db.collection('churches').where('offeringSince', '>', '').get();
  let sent = 0;
  for (const church of churches.docs) {
    if (!isChurchOpen(church) || !due.has(timeZoneOf(church))) continue;
    const cid = church.id;
    const today = dateKeyIn(timeZoneOf(church), now);
    const yesterday = new Date(dayMs(today) - 86_400_000).toISOString().slice(0, 10);
    const since = church.get('offeringSince') as string;
    for (const [day, again] of [[today, false], [yesterday, true]] as const) {
      for (const g of await dueOn(deps, cid, day)) {
        if (!g.key.startsWith('service:')) continue;
        const [state, filled] = await deps.db.getAll(
          deps.db.doc(`churches/${cid}/offerings/${g.key}`),
          deps.db.doc(`churches/${cid}/offerings/${g.key}/filled/${day}`),
        );
        // Not while its own 奉獻統計 is off; 人數統計's pauses are not its.
        if (filled.exists || !attendanceDue(g.meets, { since, pauses: pausesOf(state) }, day)) continue;
        const uids = (await membersOf(deps, cid, stringsOf(state.get('fillers')))).map((m) => m.id);
        if (uids.length === 0) continue;
        sent += await askToFill(deps, cid, uids, g.key, g.name, day, again);
      }
    }
  }
  return sent;
}
