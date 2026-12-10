import { duties as dutiesOf, names } from './rosters.js';

/**
 * One service's day as 每週服事表 (`roster.weekly`, weeklyRoster.ts) sends
 * it: its duties in order with who is on them, which changed since the
 * month's picture was shared, its 特別活動, or 沒有聚會 and why. Nothing is
 * read here: [weeklyDay] is handed the documents' data.
 *
 * The app decides what a day shows itself (app/lib/domain/shown_roster.dart,
 * share_changes.dart); testdata/weekly_roster.json holds both to the same
 * rows, and says where the webhook means to differ.
 */

/** A service as settings/services has it: what one of its days shows needs. */
export interface WeeklyService {
  id: string;
  name?: string;
  /** Its 服事項目, in order. */
  duties?: unknown;
}

/** One name on a duty: a uid when it is someone with an account, else null (no account, a 小組, a name typed). */
export interface Person {
  name: string;
  uid: string | null;
}

export interface WeeklyDuty {
  duty: string;
  people: Person[];
  /** Someone on it when the month's picture was shared is not now. */
  changed?: true;
  /** 待定 on purpose (先空著): nobody on it, and none is looked for. */
  undecided?: true;
}

export interface WeeklyServiceDay {
  date: string;
  serviceId: string;
  serviceName: string;
  noService: boolean;
  noServiceReason?: string;
  /** 改到別天 (#93): on a day with no meeting, the day it moved to. */
  movedTo?: string;
  /** 改到別天 (#93): the day this meeting moved from. */
  movedFrom?: string;
  /** Every name on the day's 特別活動 list as saved, its 每週主題 first: kept for receivers built on it; see [theme] and [specialEvents]. */
  events: string[];
  /** 每週主題: the roster's entries with no colour, two joined by ' · ' as the app shows them; null for none. */
  theme: string | null;
  /** 特別活動 only (those with a colour), as saved. */
  specialEvents: string[];
  duties: WeeklyDuty[];
}

/** A document's data, or none: not saved. */
type Data = Record<string, unknown> | undefined;

/**
 * What `roster.weekly` says of [service] on [day]. [roster]: that day's
 * roster, none when nobody saved it (every duty 待定). [shared]: the
 * month's picture last shared of the service (shareSnapshots), none when
 * never. [members]: the uids that are the church's members; a name bound
 * to anyone else is sent without one.
 */
export function weeklyDay({
  service,
  day,
  roster,
  shared,
  members,
}: {
  service: WeeklyService;
  day: string;
  roster: Data;
  shared: Data;
  members: ReadonlySet<string>;
}): WeeklyServiceDay {
  const { noService, noServiceReason } = noServiceOf(roster);
  // A day with no meeting is not compared.
  const picture = noService ? undefined : shared;
  return {
    date: day,
    serviceId: service.id,
    serviceName: service.name ?? '',
    noService,
    ...(noServiceReason ? { noServiceReason } : {}),
    ...(noService && typeof roster?.movedTo === 'string' ? { movedTo: roster.movedTo } : {}),
    ...(typeof roster?.movedFrom === 'string' ? { movedFrom: roster.movedFrom } : {}),
    events: tagNames(roster?.events),
    ...themeAndSpecialEvents(roster?.events),
    duties: dutiesInOrder(service.duties, roster?.duties, roster?.dutyOrder).map(({ role, duty }) => {
      const people = duty ? names(duty.people) : [];
      const uids = duty ? uidsOf(duty) : {};
      const groups = duty ? groupsOf(duty) : {};
      const now = people.map((name) => ({ name, id: groups[name] ? `group:${groups[name]}` : uids[name] }));
      return {
        duty: role,
        people: people.map((name): Person => ({ name, uid: !groups[name] && members.has(uids[name]) ? uids[name] : null })),
        ...(picture && changedSince(picture, day, role, now) ? { changed: true as const } : {}),
        ...(duty?.undecided === true && people.length === 0 ? { undecided: true as const } : {}),
      };
    }),
  };
}

/**
 * 沒有聚會, and why when it is written; only while it has none, trimmed.
 */
function noServiceOf(roster: Data): { noService: boolean; noServiceReason?: string } {
  const noService = roster?.noService === true;
  const reason = noService ? roster?.noServiceReason : undefined;
  return { noService, ...(typeof reason === 'string' && reason.trim() ? { noServiceReason: reason.trim() } : {}) };
}

/**
 * A day's duties in order: the service's [listed] 服事項目, each whether on
 * the roster or not (n8n prints one with nobody as 待定, marked
 * [WeeklyDuty.undecided] when left so on purpose), then those on
 * the roster ([onRoster]) no longer the service's, while someone is on one,
 * as saved. Each with the roster's duty of it, the first, if it has one.
 * The day's own order ([dayOrder], `dutyOrder`, #114c) comes first when it has
 * one, as app/lib/domain/shown_roster.dart: the ones it lists, then the rest
 * as above; a name in it that is neither is ignored.
 */
function dutiesInOrder(listed: unknown, onRoster: unknown, dayOrder?: unknown) {
  const roles = Array.isArray(listed) ? listed.filter((d): d is string => typeof d === 'string') : [];
  const saved = dutiesOf(onRoster);
  const extra = saved.map((d) => d.role as string).filter((r, i, all) => !roles.includes(r) && all.indexOf(r) === i);
  const first = Array.isArray(dayOrder) ? dayOrder.filter((d): d is string => typeof d === 'string') : [];
  return [...new Set([...first, ...roles, ...extra])]
    .map((role) => ({ role, duty: saved.find((d) => d.role === role) }))
    .filter(({ role, duty }) => roles.includes(role) || (duty !== undefined && names(duty.people).length > 0));
}

/**
 * A roster's 特別活動, by name, as saved: its 每週主題 (one with no colour)
 * among them, first as the app saves it, not told apart (the webhook's
 * `events`; [themeAndSpecialEvents] tells them apart).
 */
const tagNames = (v: unknown) =>
  (Array.isArray(v) ? v : []).map((e) => (e as { name?: unknown })?.name).filter((n): n is string => typeof n === 'string');

/**
 * A roster's `events` told apart: its 每週主題 (no colour; two, as an older
 * day may have, joined by ' · ' as app/lib/domain/shown_roster.dart does) and
 * its 特別活動 (with a colour), by name as saved. One with no name is neither.
 */
function themeAndSpecialEvents(v: unknown): { theme: string | null; specialEvents: string[] } {
  const named = (Array.isArray(v) ? v : []).filter((e): e is { name: string; color?: unknown } => typeof (e as { name?: unknown })?.name === 'string');
  const theme = named.filter((e) => e.color == null).map((e) => e.name);
  return { theme: theme.length ? theme.join(' · ') : null, specialEvents: named.filter((e) => e.color != null).map((e) => e.name) };
}

/** A duty's names bound to an account, to its uid. */
export const uidsOf = (d: { uids?: unknown }): Record<string, string> =>
  d.uids && typeof d.uids === 'object' && !Array.isArray(d.uids)
    ? Object.fromEntries(Object.entries(d.uids as Record<string, unknown>).filter((e): e is [string, string] => typeof e[1] === 'string' && e[1] !== ''))
    : {};

const groupsOf = (d: { groups?: unknown }): Record<string, string> =>
  d.groups && typeof d.groups === 'object' && !Array.isArray(d.groups)
    ? Object.fromEntries(Object.entries(d.groups as Record<string, unknown>).filter((e): e is [string, string] => typeof e[1] === 'string'))
    : {};

/** A name in a shared picture (shareSnapshots), as the app writes it. */
interface SharedName {
  name: string;
  id?: string;
}

/**
 * Whether [role] on [day] is not as the picture [shared] showed it: someone
 * on it then is not now, as 分享成圖片 marks 換人 and 拿掉
 * (app/lib/domain/share_changes.dart). A cell filled in or someone added
 * beside is no change; a day or duty the picture did not have is not
 * compared. Each cell on its own: the picture's 已更新, marking none when
 * too many changed, is the app's alone.
 */
function changedSince(shared: Record<string, unknown>, day: string, role: string, now: SharedName[]) {
  const duties = shared.duties;
  if (!Array.isArray(duties) || !duties.includes(role)) return false;
  const days = shared.days;
  const then = (Array.isArray(days) ? days : []).find((d) => d?.date === day);
  if (!then) return false;
  const cell = (Array.isArray(then.duties) ? then.duties : []).find((d: { role?: unknown }) => d?.role === role);
  const was = (Array.isArray(cell?.people) ? cell.people : []).filter((p: SharedName) => typeof p?.name === 'string') as SharedName[];
  const who = (p: SharedName) => (typeof p.id === 'string' ? p.id : `name:${p.name}`);
  return was.some((p) => !now.some((q) => who(q) === who(p) || q.name === p.name));
}
