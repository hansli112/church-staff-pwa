import { FieldValue, type DocumentSnapshot } from 'firebase-admin/firestore';

import { churchAccess, isChurchOpen } from './access.js';
import { recordAction } from './activity.js';
import { fail, isDateKey, record, type Caller, type Deps } from './common.js';
import { LIMITS, TEXT_LIMITS, withinTextLimit } from './limits.js';
import { ministriesOf } from './ministries.js';
import { attendanceGroupOf, findMembers, mayBeRemindedOfAttendance, powersOf, smallGroupService, type AttendanceGroup, type ChurchGroup } from './powers.js';
import { notifyMembers, type PushDeps } from './push.js';
import { holdersOf, keptServices } from './rosters.js';
import { dateKeyIn, timeZoneOf, timeZonesAt } from './timeZones.js';

/**
 * 人數統計 (#85): a church that turned it on (`attendanceSince` on the
 * church doc, the Sunday of the week it did, #316; before 2026-12-28, that
 * day) asks the leads of each group how many came to its meetings. A group is a service (`service:<id>`), a 小組
 * (`small:<id>`), a 其他聚會 (`gathering:<id>`, churches/{cid}/gatherings,
 * nothing but its name and 聚會時間) or a 事工 (`ministry:<id>`, #74,
 * whose 聚會時間 is on attendance/{key}: `weekday`, `every`, `startsOn`,
 * `monthWeeks`, as a 其他聚會's); its 人數 are
 * churches/{cid}/attendance/{key}/days/{dateKey} (`count` and `note`, or
 * `none` for 這次沒聚會). On attendance/{key} itself: its pauses (`pauses`,
 * each `{from, until}`, kept once over so the weeks they covered never
 * turn 未填), who else fills them in (`fillers`, uids: 負責回報), and a
 * service's 聚會時間 when not by its rosters (`everyWeek`, or `every` and
 * `startsOn`, or `monthWeeks`). The app writes them; firestore.rules keeps
 * who may, as powers.ts fillsAttendance and writesAttendance. A service
 * may also name 服事項目 (`fillerDuties`, 2026-12-06): whoever is on one in
 * that day's roster fills in that day's, and is reminded; a rule cannot
 * read the roster, so those writes go through `fillAttendanceByDuty`.
 */

/** The hour the leads are asked, on each church's clock. */
export const ATTENDANCE_HOUR = 21;

/**
 * When a group meets. A service, unless its 聚會時間 says otherwise: on
 * its [weekday], or any of its [weekdays] when it meets on several, when
 * that day has a roster ([roster], whether it has).
 * Else on [weekday], every [every] weeks (1 or 2) from [startsOn], a day
 * it met; or, with [monthWeeks], those weeks of each month (第 1、3 個週五),
 * from [startsOn] on.
 */
export interface Meets {
  weekday?: number;
  weekdays?: number[];
  roster?: boolean;
  every?: number;
  startsOn?: string;
  monthWeeks?: number[];
  /** A service's that meets on fewer weeks than every one: those weeks only, when not by its rosters. */
  weeks?: Weeks;
  /** 改到別天 (#93): a service's meeting was moved to the day asked about (its roster has movedFrom). */
  movedIn?: boolean;
  /** 改到別天 (#93): moved away from the day asked about (its roster has movedTo). */
  movedOut?: boolean;
}

/** Which weeks a service meets on its weekdays: every other (`every` 2) from `startsOn`, or `monthWeeks` of each month. */
export interface Weeks {
  every?: number;
  startsOn?: string;
  monthWeeks?: number[];
}

/** Whether [day], on its weekday, is one of [weeks]. */
export function onWeeks(weeks: Weeks, day: string): boolean {
  if (weeks.monthWeeks?.length) return weeks.monthWeeks.includes(weekOfMonth(day));
  if (weeks.every === 2 && weeks.startsOn) return Math.round((dayMs(day) - dayMs(weeks.startsOn)) / WEEK_MS) % 2 === 0;
  return true;
}

/** A pause: no meeting asked for from [from] until, not including, [until]. */
export interface Pause {
  from: string;
  until: string;
}

/** The church's 人數統計: on since [since]; the group's [pauses]. */
export interface AttendanceState {
  since: string;
  pauses: Pause[];
  /** 改到別天 (#93): a 小組's, 其他聚會's or 事工's meetings moved, from: to. */
  moves?: Record<string, string>;
}

const WEEK_MS = 7 * 86_400_000;
const dayMs = (day: string) => Date.parse(`${day}T00:00:00Z`);

/** 1 = Monday … 7 = Sunday. */
export const weekdayOf = (day: string) => ((new Date(dayMs(day)).getUTCDay() + 6) % 7) + 1;

/** Which of its weekday in its month [day] is: 1 for the first … 5 for a fifth. */
export const weekOfMonth = (day: string) => Math.floor((Number(day.slice(8)) - 1) / 7) + 1;

/**
 * Whether a group that [meets] so meets on [day] and is asked its 人數
 * (testdata/church_rules.json, attendanceDue).
 */
export function attendanceDue(meets: Meets, state: AttendanceState, day: string): boolean {
  if (day < state.since) return false;
  if (state.pauses.some((p) => p.from <= day && day < p.until)) return false;
  // 改到別天 (#93): a service's by its rosters (movedIn, movedOut).
  const moves = state.moves ?? {};
  if (meets.movedOut || Object.hasOwn(moves, day)) return false;
  if (meets.movedIn || Object.values(moves).includes(day)) return true;
  const on = meets.weekdays?.length ? meets.weekdays.includes(weekdayOf(day)) : weekdayOf(day) === meets.weekday;
  if (!on) return false;
  // A service by its rosters, or, on a 聚會時間 of its own, before it began.
  if ('roster' in meets && (!meets.startsOn || day < meets.startsOn)) return meets.roster === true;
  if (meets.startsOn && day < meets.startsOn) return false;
  if (meets.weeks && !onWeeks(meets.weeks, day)) return false;
  if (meets.monthWeeks?.length) return meets.monthWeeks.includes(weekOfMonth(day));
  const every = meets.every === 2 ? 2 : 1;
  if (!meets.startsOn) return every === 1;
  return Math.floor((dayMs(day) - dayMs(meets.startsOn)) / WEEK_MS) % every === 0;
}

/** A group that may meet on a day: its key, its name, and when it meets. */
export interface Due {
  key: string;
  name: string;
  meets: Meets;
}

/** Where a reminder of group [key]'s meeting on [day] takes its 負責人: that meeting's 填寫人數. */
export const fillLink = (key: string, day: string) => `/home?fill=${key}&day=${day}`;

/**
 * Run every hour on the hour: in the churches with 人數統計 on whose clock
 * says [ATTENDANCE_HOUR], one push to the leads of each group that met
 * today and has no 人數 yet (powers.ts remindedOfAttendance: a service's 負責人,
 * not its 牧者; a 小組's 小組長), and one more for yesterday's still
 * without (#93), unless they muted 人數統計提醒. Someone having filled it
 * in, marked 這次沒聚會, or met it with another 小組, asks no one; nobody
 * is asked a third time.
 */
export async function sendAttendanceReminders(deps: PushDeps & { now: () => Date }) {
  const now = deps.now();
  const due = timeZonesAt([ATTENDANCE_HOUR], now);
  if (due.size === 0) return 0;
  const churches = await deps.db.collection('churches').where('attendanceSince', '>', '').get();
  let sent = 0;
  for (const church of churches.docs) {
    if (!isChurchOpen(church) || !due.has(timeZoneOf(church))) continue;
    const cid = church.id;
    const today = dateKeyIn(timeZoneOf(church), now);
    const yesterday = new Date(dayMs(today) - 86_400_000).toISOString().slice(0, 10);
    const since = church.get('attendanceSince') as string;
    for (const [day, again] of [[today, false], [yesterday, true]] as const) {
      for (const g of await dueOn(deps, cid, day)) {
        const uids = await stillAsked(deps, cid, g, day, since);
        if (uids === null) continue;
        sent += await notifyMembers(deps, cid, uids, 'attendance', (w) => ({
          title: w.attendanceTitle,
          body: (again ? w.attendanceAgainBody : w.attendanceBody)(g.name, w.dateWithWeekday(day)),
          link: fillLink(g.key, day),
        }));
      }
    }
  }
  return sent;
}

/**
 * Whom to ask for [g]'s 人數 of [day]: those reminded of it (powers.ts
 * remindedOfAttendance); null when nobody is to be asked, the day having
 * them already or the group not meeting then.
 */
async function stillAsked(deps: { db: PushDeps['db'] }, cid: string, g: Due, day: string, since: string) {
  const [state, filled] = await deps.db.getAll(
    deps.db.doc(`churches/${cid}/attendance/${g.key}`),
    deps.db.doc(`churches/${cid}/attendance/${g.key}/days/${day}`),
  );
  if (filled.exists) return null;
  if (!attendanceDue(g.meets, { since, pauses: pausesOf(state), moves: movesOf(state) }, day)) return null;
  const group = attendanceGroupOf(g.key)!;
  const leads = await findMembers(deps.db.collection(`churches/${cid}/members`), mayBeRemindedOfAttendance(group));
  // A service's 負責回報 by 服事項目: those on them that day are asked too.
  const roles = dutyRolesOf(group, state);
  const onDuty = roles.length > 0
    ? onDutyFillers(group, roles, (await deps.db.doc(`churches/${cid}/rosters/${day}_${group.id}`).get()).get('duties'))
    : [];
  const fillers = [...new Set([...fillersOf(state), ...onDuty])];
  const asked = await (fillers.length
    ? deps.db.getAll(...fillers.map((uid) => deps.db.doc(`churches/${cid}/members/${uid}`)))
    : []);
  return [...new Set([...leads, ...asked.filter((m) => m.exists)]
    .filter((m) => powersOf({ ...m.data(), uid: m.id }, []).remindedOfAttendance(group, fillers, leadsOffOf(state)))
    .map((m) => m.id))];
}

/** 改到別天 (#93): a 小組's, 其他聚會's or 事工's meetings moved, from: to, as attendance/{key} [d] has them. */
export function movesOf(d: DocumentSnapshot | undefined): Record<string, string> {
  const moves = d?.get('moves');
  if (!moves || typeof moves !== 'object') return {};
  return Object.fromEntries(Object.entries(moves as Record<string, unknown>).filter((e): e is [string, string] => typeof e[1] === 'string'));
}

/** Who else fills in a group's 人數 (負責回報), as attendance/{key} [d] has them. */
export function fillersOf(d: DocumentSnapshot | undefined): string[] {
  const list = d?.get('fillers');
  return (Array.isArray(list) ? list : []).filter((u): u is string => typeof u === 'string');
}

/** The 負責人 taken off a group's 負責回報 (leadsOff, uids), as attendance/{key} [d] has them: not reminded of its 人數. */
export function leadsOffOf(d: DocumentSnapshot | undefined): string[] {
  const list = d?.get('leadsOff');
  return (Array.isArray(list) ? list : []).filter((u): u is string => typeof u === 'string');
}

/**
 * 負責回報 named [pid], one without an account (#112): [uid] in their place
 * once they claim it or an admin merges them, asked once if already asked;
 * with [uid] null (deleted), dropped.
 */
export async function repointFillers(deps: Pick<Deps, 'db'>, cid: string, pid: string, uid: string | null) {
  const asked = await deps.db.collection(`churches/${cid}/attendance`).where('fillers', 'array-contains', pid).get();
  for (const d of asked.docs) {
    await deps.db.runTransaction(async (tx) => {
      const now = fillersOf(await tx.get(d.ref));
      if (!now.includes(pid)) return;
      tx.update(d.ref, { fillers: [...new Set(now.flatMap((u) => (u !== pid ? [u] : uid ? [uid] : [])))] });
    });
  }
}

/** The 服事項目 whose people fill in a service's 人數, as attendance/{key} [d] has them (fillerDuties). */
export function fillerDutiesOf(d: DocumentSnapshot | undefined): string[] {
  const list = d?.get('fillerDuties');
  return (Array.isArray(list) ? list : []).filter((u): u is string => typeof u === 'string');
}

/** The 服事項目 [group] names whose people fill in its 人數 (fillerDutiesOf): a service's only. */
export const dutyRolesOf = (group: AttendanceGroup, d: DocumentSnapshot | undefined): string[] =>
  group.kind === 'service' ? fillerDutiesOf(d) : [];

/**
 * Who fills in [group]'s 人數 of a day for being on one of the 服事項目 it
 * names ([roles]) in that day's roster [duties]: a service's, as the app's
 * AttendanceFillers (testdata/church_rules.json attendanceFillersOn).
 */
export const onDutyFillers = (group: AttendanceGroup, roles: readonly string[], duties: unknown): string[] =>
  group.kind === 'service' && roles.length > 0 ? holdersOf(duties, roles) : [];

/** The pauses attendance/{key} has. */
export function pausesOf(d: DocumentSnapshot | undefined): Pause[] {
  const list = d?.get('pauses');
  return (Array.isArray(list) ? list : []).filter(
    (p): p is Pause => typeof p?.from === 'string' && typeof p?.until === 'string',
  );
}

type Service = { id: string; name?: string; weekday?: number; weekdays?: number[]; enabled?: boolean } & Weeks;

/** The days service [s] meets: its `weekdays` when it meets on several, else its `weekday`. */
const weekdaysOf = (s: Pick<Service, 'weekday' | 'weekdays'>): number[] =>
  Array.isArray(s.weekdays) && s.weekdays.length > 0 ? s.weekdays : typeof s.weekday === 'number' ? [s.weekday] : [];

/**
 * Whether service [s] meets on [day] by its 聚會時間 alone: on one of its
 * weekdays, on its weeks. Its rosters are not asked: a day saved off them
 * is the caller's to add. The app's Service.meetsOn is the same
 * (testdata/weekly_roster.json, meets).
 */
export const meetsOn = (s: Pick<Service, 'weekday' | 'weekdays'> & Weeks, day: string) =>
  weekdaysOf(s).includes(weekdayOf(day)) && onWeeks(s, day);

/**
 * From this day on a service is asked every time it meets, roster or not
 * (2026-11-25: whether a meeting had a roster says nothing of whether it
 * met); before it, as it was. The app's domain/attendance.dart
 * everyMeetingFrom is the same.
 */
export const EVERY_MEETING_FROM = '2026-11-26';

/**
 * When a service meeting on [weekdays] meets on a day, [roster] whether
 * that day has one, [noService] whether it is marked 沒有聚會: every time
 * it meets, on its [weekdays] and its weeks ([weeks]: every other, or some
 * of each month), but not on a 沒有聚會; and on a day off its weeks it
 * still has a roster for (one saved before it changed). Before
 * [EVERY_MEETING_FROM], by its rosters, or every week from a 聚會時間 of
 * every week of its own ([time], attendance/service:<id> `everyWeek`,
 * 每週都填人數, #93) when that began first. The app's
 * domain/attendance.dart serviceMeets is the same
 * (testdata/church_rules.json, serviceMeets).
 */
export function serviceMeets(
  weekdays: number[],
  roster: boolean,
  time: Record<string, unknown> | undefined,
  weeks?: Weeks,
  noService = false,
  moved?: 'in' | 'out',
): Meets {
  if (moved === 'out') return { weekdays, movedOut: true };
  if (moved === 'in') return { weekdays, movedIn: true };
  if (noService) return { weekdays, roster: false };
  const own = meetsFrom(time);
  const repeats = weeks && (weeks.every === 2 || (weeks.monthWeeks?.length ?? 0) > 0);
  const everyWeek = time?.everyWeek === true && !own.monthWeeks && own.every !== 2;
  // Undefined: every time it meets, from always.
  const from = !everyWeek
    ? EVERY_MEETING_FROM
    : own.startsOn === undefined
      ? undefined
      : own.startsOn < EVERY_MEETING_FROM ? own.startsOn : EVERY_MEETING_FROM;
  return {
    weekdays,
    ...(from === undefined ? {} : { startsOn: from, roster }),
    ...(repeats && !roster ? { weeks } : {}),
  };
}

/** The services, 小組, 其他聚會 and 事工 of church [cid] meeting on [day], before pauses and what was filled in. */
export async function dueOn(deps: { db: PushDeps['db'] }, cid: string, day: string): Promise<Due[]> {
  const weekday = weekdayOf(day);
  const [services, smallGroups, gatherings, ministryTimes, ministries, moved] = await Promise.all([
    deps.db.doc(`churches/${cid}/settings/services`).get(),
    deps.db.collection(`churches/${cid}/smallGroups`).where('weekday', '==', weekday).get(),
    deps.db.collection(`churches/${cid}/gatherings`).where('weekday', '==', weekday).get(),
    // Only a 事工's attendance/{key} has a weekday.
    deps.db.collection(`churches/${cid}/attendance`).where('weekday', '==', weekday).get(),
    deps.db.doc(`churches/${cid}/settings/ministries`).get(),
    // 改到別天 (#93): those with a meeting moved, to this day maybe. Read
    // whole (a church's groups), not queried on a map field no index has.
    deps.db.collection(`churches/${cid}/attendance`).get(),
  ]);
  const ministryNames = new Map(ministriesOf(ministries).map((m) => [`ministry:${m.id}`, m.name]));
  const kept = keptServices<Service>(services);
  // Every service's day: one it does not meet on may have its meeting moved to it.
  const rosters = kept.length === 0
    ? []
    : await deps.db.getAll(...kept.map((s) => deps.db.doc(`churches/${cid}/rosters/${day}_${s.id}`)));
  const meeting = kept
    .map((s, i) => ({ s, roster: rosters[i] }))
    .filter(({ s, roster }) => weekdaysOf(s).includes(weekday) || typeof roster.get('movedFrom') === 'string');
  const states = meeting.length === 0
    ? []
    : await deps.db.getAll(...meeting.map(({ s }) => deps.db.doc(`churches/${cid}/attendance/service:${s.id}`)));
  // Moved here, not on this weekday: the 小組, 其他聚會 and 事工 to read.
  const listed = new Set([...smallGroups.docs.map((g) => `small:${g.id}`), ...gatherings.docs.map((g) => `gathering:${g.id}`), ...ministryTimes.docs.map((d) => d.id)]);
  const movedIn = moved.docs.filter((d) => !listed.has(d.id) && Object.values(movesOf(d)).includes(day));
  const docOf = (key: string) => {
    const [kind, id] = key.split(':');
    return kind === 'small' ? `smallGroups/${id}` : kind === 'gathering' ? `gatherings/${id}` : null;
  };
  const movedDocs = await Promise.all(movedIn.map((d) => (docOf(d.id) ? deps.db.doc(`churches/${cid}/${docOf(d.id)}`).get() : d)));
  return [
    ...meeting.map(({ s, roster }, i) => ({
      key: `service:${s.id}`,
      name: s.name ?? '',
      // 沒有聚會 (noService): no 人數 to fill in; 改到別天 (#93), on the day it moved to.
      meets: serviceMeets(
        weekdaysOf(s),
        roster.exists,
        states[i]?.data(),
        s,
        roster.get('noService') === true,
        roster.get('noService') === true && typeof roster.get('movedTo') === 'string' ? 'out' : typeof roster.get('movedFrom') === 'string' ? 'in' : undefined,
      ),
    })),
    // A deleted service's 小組 went with it.
    ...[...smallGroups.docs, ...movedDocs.filter((g) => g.ref.parent.id === 'smallGroups' && g.exists)]
      .filter((g) => kept.some((s) => s.id === g.get('service')))
      .map((g) => ({
        key: `small:${g.id}`,
        name: (g.get('name') as string | undefined) ?? '',
        meets: meetsOf(g),
      })),
    ...[...gatherings.docs, ...movedDocs.filter((g) => g.ref.parent.id === 'gatherings' && g.exists)].map((g) => ({
      key: `gathering:${g.id}`,
      name: (g.get('name') as string | undefined) ?? '',
      meets: meetsOf(g),
    })),
    // A deleted 事工's 聚會時間 went with it.
    ...[...ministryTimes.docs, ...movedDocs.filter((d) => d.ref.parent.id === 'attendance')].filter((d) => ministryNames.has(d.id)).map((d) => ({
      key: d.id,
      name: ministryNames.get(d.id) ?? '',
      meets: meetsOf(d),
    })),
  ];
}

/** When a 小組 or 其他聚會 [g] meets, as its doc has it; a service's 聚會時間 too, but its weekday. */
export const meetsOf = (g: DocumentSnapshot | undefined): Meets => meetsFrom(g?.data());

/** [meetsOf] a doc's [data]. */
function meetsFrom(data: Record<string, unknown> | undefined): Meets {
  const weekday = data?.weekday;
  const every = data?.every;
  const startsOn = data?.startsOn;
  const monthWeeks = data?.monthWeeks;
  return {
    ...(typeof weekday === 'number' ? { weekday } : {}),
    ...(every === 2 ? { every: 2 } : {}),
    ...(typeof startsOn === 'string' ? { startsOn } : {}),
    ...(Array.isArray(monthWeeks) && monthWeeks.length > 0 ? { monthWeeks: monthWeeks.filter((w) => typeof w === 'number') } : {}),
  };
}

const KEY = /^(service|ministry|small|gathering):[A-Za-z0-9_-]{1,64}$/;

/** The 小組 smallGroups/{id} [doc] has, with its service, for who may fill in its 人數. */
const smallGroupIn = (doc: DocumentSnapshot): Extract<ChurchGroup, { kind: 'small' }> => {
  return { kind: 'small', id: doc.id, service: doc.exists ? smallGroupService(doc.data()) : null };
};
const SMALL = /^small:[A-Za-z0-9_-]{1,64}$/;

/**
 * 提醒 on 人數總覽 (#93), by who fills in group `data.key`'s 人數
 * (powers.ts writesAttendance; a service's 負責人 and 牧者 too, #95): one
 * push to whoever is reminded of its 人數 of `data.day`, still without
 * them; at most once a day each group (remindedToday). Returns how many
 * people.
 */
export async function remindAttendance(deps: Deps & PushDeps, caller: Caller | null, data: unknown) {
  const input = record(data);
  const { key, day } = input;
  if (typeof key !== 'string' || !KEY.test(key) || !isDateKey(day)
      || Object.keys(input).some((k) => !['churchId', 'key', 'day'].includes(k))) fail('invalid-argument', 'unknown');
  const { cid, church, powers, member } = await churchAccess(deps, caller, data, 'member');
  if (!powers.overseesAttendance) {
    // A 小組's, by its service's 負責人 and 牧者 too.
    const group = SMALL.test(key)
      ? smallGroupIn(await deps.db.doc(`churches/${cid}/smallGroups/${key.slice('small:'.length)}`).get())
      : attendanceGroupOf(key)!;
    if (!powers.writesAttendance(group)) fail('permission-denied', 'permissionDenied');
  }
  const since = church.get('attendanceSince');
  const today = dateKeyIn(timeZoneOf(church), deps.now());
  if (typeof since !== 'string' || day > today) fail('failed-precondition', 'unknown');
  const g = (await dueOn(deps, cid, day)).find((d) => d.key === key);
  const uids = g ? await stillAsked(deps, cid, g, day, since) : null;
  // Filled in, or not meeting that day: the overview someone looks at is behind.
  if (!g || uids === null) fail('failed-precondition', 'conflict');
  // Not who pressed it, who may be one of them. With nobody else to
  // remind, the day's 提醒 is not used up.
  const told = uids.filter((u) => u !== member.id);
  if (told.length === 0) return { people: 0 };
  const asked = deps.db.doc(`churches/${cid}/attendanceAsks/${key}`);
  await deps.db.runTransaction(async (tx) => {
    if ((await tx.get(asked)).get('on') === today) fail('failed-precondition', 'unknown', 'remindedToday');
    tx.set(asked, { on: today, day, by: member.id, at: FieldValue.serverTimestamp() });
  });
  await notifyMembers(deps, cid, told, 'attendance', (w) => ({
    title: w.attendanceTitle,
    body: w.attendanceAgainBody(g.name, w.dateWithWeekday(day)),
    link: fillLink(key, day),
  }));
  return { people: told.length };
}

/**
 * 聯合小組 (#93): 小組 `data.key`'s 人數 of `data.day`, a count with a note
 * or none (這次沒聚會), met together with the 小組 `data.together`, by
 * who fills in its 人數 (writesAttendance). Each of those is in the same
 * service, meets that day, and has nothing filled in but having met with
 * this one: it is kept as `with` this one, `together` on this one's. One
 * left out since is cleared, unless its own 小組長 has filled it in.
 */
export async function fillAttendanceTogether(deps: Deps, caller: Caller | null, data: unknown) {
  const input = record(data);
  const { key, day, together } = input;
  if (typeof key !== 'string' || !SMALL.test(key) || !isDateKey(day)
      || !Array.isArray(together) || together.length > LIMITS.attendanceTogether
      || together.some((t) => typeof t !== 'string' || !SMALL.test(t) || t === key)
      || new Set(together).size !== together.length
      || Object.keys(input).some((k) => !['churchId', 'key', 'day', 'count', 'note', 'none', 'together', 'newcomers', 'decisions'].includes(k))) {
    fail('invalid-argument', 'unknown');
  }
  const filled = attendanceDayOf(input);
  const others = together as string[];
  const { cid, church, powers, member } = await churchAccess(deps, caller, data, 'member');
  const since = church.get('attendanceSince');
  if (typeof since !== 'string') fail('failed-precondition', 'unknown');
  const smallGroup = (k: string) => deps.db.doc(`churches/${cid}/smallGroups/${k.slice('small:'.length)}`);
  const dayOf = (k: string) => deps.db.doc(`churches/${cid}/attendance/${k}/days/${day}`);
  await deps.db.runTransaction(async (tx) => {
    const [host, hostState] = await Promise.all([tx.get(smallGroup(key)), tx.get(deps.db.doc(`churches/${cid}/attendance/${key}`))]);
    const { service } = smallGroupIn(host);
    if (!host.exists || !powers.fillsAttendance(smallGroupIn(host), fillersOf(hostState))) {
      fail('permission-denied', 'permissionDenied');
    }
    const was = await tx.get(dayOf(key));
    const before = Array.isArray(was.get('together')) ? (was.get('together') as string[]) : [];
    const left = before.filter((k) => !others.includes(k) && SMALL.test(k));
    const [groups, states, days, leftDays] = await Promise.all([
      Promise.all(others.map((k) => tx.get(smallGroup(k)))),
      Promise.all(others.map((k) => tx.get(deps.db.doc(`churches/${cid}/attendance/${k}`)))),
      Promise.all(others.map((k) => tx.get(dayOf(k)))),
      Promise.all(left.map((k) => tx.get(dayOf(k)))),
    ]);
    others.forEach((_, i) => {
      const g = groups[i];
      if (!g.exists || smallGroupIn(g).service !== service || !attendanceDue(meetsOf(g), { since, pauses: pausesOf(states[i]), moves: movesOf(states[i]) }, day)) {
        fail('invalid-argument', 'unknown');
      }
      if (days[i].exists && days[i].get('with') !== key) fail('failed-precondition', 'unknown', 'togetherFilled');
    });
    const by = { by: member.id, updatedAt: FieldValue.serverTimestamp() };
    tx.set(dayOf(key), {
      ...filled,
      ...(others.length > 0 ? { together: others } : {}),
      ...by,
    });
    for (const k of others) tx.set(dayOf(k), { with: key, ...by });
    left.forEach((k, i) => {
      if (leftDays[i].get('with') === key) tx.delete(dayOf(k));
    });
  });
  await recordAction(deps, member.id, cid, 'report');
  return {};
}

/** One meeting's 人數 as kept on attendance/{key}/days/{day}: 這次沒聚會, or how many came. */
export type AttendanceDay =
  | { none: true }
  | { count: number; note?: string; newcomers?: number; decisions?: number };

/**
 * The 人數 of a day [input] holds (`none`, or `count` with `note`,
 * `newcomers` and `decisions`), as they are kept: the note trimmed and left
 * out when blank. 這次沒聚會 with nothing else; else a whole number from 0
 * to LIMITS.attendanceCount, a note within TEXT_LIMITS.attendanceNote, and
 * 新朋友 and 決志 each left out or a whole number from 0 to the count; or
 * fails invalid-argument. Its other fields are the caller's. The app's
 * domain/attendance.dart validAttendanceDay is the same
 * (testdata/attendance_day.json).
 */
export function attendanceDayOf(input: Record<string, unknown>): AttendanceDay {
  const { count, note = '', none, newcomers, decisions } = input;
  if (none === true) {
    if (count !== undefined || note !== '' || newcomers !== undefined || decisions !== undefined) fail('invalid-argument', 'unknown');
    return { none: true };
  }
  if (none !== undefined || typeof count !== 'number' || !Number.isInteger(count) || count < 0 || count > LIMITS.attendanceCount
      || typeof note !== 'string' || !withinTextLimit(note, TEXT_LIMITS.attendanceNote)
      || ![newcomers, decisions].every((n) => n === undefined || (typeof n === 'number' && Number.isInteger(n) && n >= 0 && n <= count))) {
    fail('invalid-argument', 'unknown');
  }
  const kept = note.trim();
  return {
    count,
    ...(kept ? { note: kept } : {}),
    ...(newcomers === undefined ? {} : { newcomers: newcomers as number }),
    ...(decisions === undefined ? {} : { decisions: decisions as number }),
  };
}

const SERVICE = /^service:[A-Za-z0-9_-]{1,64}$/;

/**
 * 負責回報 by 服事項目 (2026-12-06): service `data.key`'s 人數 of `data.day`
 * (a count with a note, or `none`; or `clear` to take them back), by who is
 * on one of the duties it names (`fillerDuties`) in that day's roster, not
 * one taken off it. Others write them straight to Firestore
 * (fillsAttendance); a rule cannot walk a roster's duties.
 */
export async function fillAttendanceByDuty(deps: Deps, caller: Caller | null, data: unknown) {
  const input = record(data);
  const { key, day, count, note = '', none, clear, newcomers, decisions } = input;
  if (typeof key !== 'string' || !SERVICE.test(key) || !isDateKey(day)
      || (clear === true
        ? count !== undefined || note !== '' || none !== undefined || newcomers !== undefined || decisions !== undefined
        : clear !== undefined)
      || Object.keys(input).some((k) => !['churchId', 'key', 'day', 'count', 'note', 'none', 'clear', 'newcomers', 'decisions'].includes(k))) {
    fail('invalid-argument', 'unknown');
  }
  const filled = clear === true ? null : attendanceDayOf(input);
  const { cid, member } = await churchAccess(deps, caller, data, 'member');
  const [state, roster] = await Promise.all([
    deps.db.doc(`churches/${cid}/attendance/${key}`).get(),
    deps.db.doc(`churches/${cid}/rosters/${day}_${key.slice('service:'.length)}`).get(),
  ]);
  const group = attendanceGroupOf(key)!;
  if (!onDutyFillers(group, dutyRolesOf(group, state), roster.get('duties')).includes(member.id)) {
    fail('permission-denied', 'permissionDenied');
  }
  const ref = deps.db.doc(`churches/${cid}/attendance/${key}/days/${day}`);
  if (filled === null) {
    await ref.delete();
    return {};
  }
  await ref.set({
    ...filled,
    by: member.id,
    updatedAt: FieldValue.serverTimestamp(),
  });
  await recordAction(deps, member.id, cid, 'report');
  return {};
}
