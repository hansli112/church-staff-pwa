import { Timestamp, type DocumentSnapshot } from 'firebase-admin/firestore';

import type { Via } from './rosterNews.js';
import { duties, dutiesByUid, names, type GroupMembers } from './rosters.js';
import { instantOf, nextDay, wallClock } from './timeZones.js';

/**
 * What a 服事表異動 is once read (rosterChange.ts), as everyone who hears
 * of it shares it (rosterNewsQueue.ts and its two audiences): who was put
 * on or taken off what, and when a held push goes out.
 */

export interface DutyDiff {
  /** uid → duties they were put on (people with an account). */
  added: Map<string, string[]>;
  /** uid → duties they were taken off. */
  removed: Map<string, string[]>;
  /** Per duty, the names put on and taken off: everyone, account or not. */
  duties: { duty: string; added: string[]; removed: string[] }[];
}

/**
 * Who was put on or taken off which duty between two versions of a day;
 * [groups], who is in the 小組 a duty is given to.
 */
export function diffDuties(before: unknown, after: unknown, groups: GroupMembers = new Map()): DutyDiff {
  const a = dutiesByUid(before, groups);
  const b = dutiesByUid(after, groups);
  const added = new Map<string, string[]>();
  const removed = new Map<string, string[]>();
  for (const [uid, roles] of b) {
    const was = new Set(a.get(uid) ?? []);
    const extra = roles.filter((r) => !was.has(r));
    if (extra.length) added.set(uid, extra);
  }
  for (const [uid, roles] of a) {
    const now = new Set(b.get(uid) ?? []);
    const gone = roles.filter((r) => !now.has(r));
    if (gone.length) removed.set(uid, gone);
  }
  const people = (v: unknown) => new Map(duties(v).map((d) => [d.role as string, names(d.people)]));
  const was = people(before);
  const now = people(after);
  const byDuty = [...new Set([...now.keys(), ...was.keys()])]
    .map((duty) => {
      const p = was.get(duty) ?? [];
      const q = now.get(duty) ?? [];
      return { duty, added: q.filter((x) => !p.includes(x)), removed: p.filter((x) => !q.includes(x)) };
    })
    .filter((d) => d.added.length || d.removed.length);
  return { added, removed, duties: byDuty };
}

/** One roster day's change, as everyone who hears about it sees it. */
export interface RosterChange extends DutyDiff {
  church: DocumentSnapshot;
  rosterId: string;
  dateKey: string;
  /** The service; null for an event's roster. */
  serviceId: string | null;
  /** The service's name, or the event's title. */
  serviceName: string;
  /** For an event's roster (活動的服事表): the calendar event. */
  event: { id: string; title: string } | null;
  /** An event's roster moved to another day: the day it was on. */
  movedFrom: string | null;
  /** uid → their duties on the roster as it is now. */
  holders: Map<string, string[]>;
  /** uid → their duties on it before this change. */
  previously: Map<string, string[]>;
  /** Where the write came from (rosterNews.ts). For a deleted day, how it
   * was last written. */
  via: Via;
  /** Who made the change (a member); null for the backend itself. */
  editor: { uid: string; name: string | null } | null;
  /** The day was just marked 沒有聚會: those taken off hear that instead. */
  noService: boolean;
  /** When the version this change starts from was written: for a new day, just before it was. */
  since: Timestamp | null;
  /** The day's duties as stored, before and after. */
  before: unknown;
  after: unknown;
  /** The day had no meeting before (沒有聚會), and has none now. */
  wasNoService: boolean;
  isNoService: boolean;
  /**
   * A service's meeting moved here from another day, or moved back off it
   * (改到別天, #93): its people and who oversees it hear of it on the day it
   * moved from, so not here.
   */
  movedIn: boolean;
  /** An event's roster: its groups (`service:<id>`…, none the church's; #87); null for a service's day. */
  groups: string[] | null;
}

/** The church's quiet hours, on its clock: from [QUIET_FROM]:00 to [QUIET_UNTIL]:00. */
export const QUIET_FROM = 22;
export const QUIET_UNTIL = 7;

/** When quiet hours on [timeZone]'s clock end, if [now] is in them; else null. */
export function quietUntil(timeZone: string, now: Date): Date | null {
  const wall = wallClock(timeZone, now.getTime());
  const hour = wall.getUTCHours();
  if (hour >= QUIET_UNTIL && hour < QUIET_FROM) return null;
  const today = wall.toISOString().slice(0, 10);
  const day = hour < QUIET_UNTIL ? today : nextDay(today);
  return new Date(instantOf(timeZone, `${day}T${String(QUIET_UNTIL).padStart(2, '0')}:00`));
}

/** How long a push waits after the last change to someone on a day. */
export const SETTLE_MS = 15 * 60_000;
/** How long it waits at most after the first, for someone who keeps editing. */
export const MAX_WAIT_MS = 60 * 60_000;

/**
 * When a push held since [firstAt], last changed at [lastAt], goes out:
 * [SETTLE_MS] after [lastAt], and [MAX_WAIT_MS] after it could first have
 * gone at the latest (an hour that runs into the night starts again at
 * 7:00); never in quiet hours on [timeZone]'s clock. So editing on at 7:00
 * is told with the night's once it settles.
 */
export function sendTime(timeZone: string, firstAt: Date, lastAt: Date): Date {
  const start = quietUntil(timeZone, firstAt) ?? firstAt;
  let latest = start.getTime() + MAX_WAIT_MS;
  // The hour ran into the night: it starts again at 7:00.
  const morning = quietUntil(timeZone, new Date(latest));
  if (morning) latest = morning.getTime() + MAX_WAIT_MS;
  const at = new Date(Math.min(lastAt.getTime() + SETTLE_MS, latest));
  return quietUntil(timeZone, at) ?? at;
}

// Firestore's (gRPC's) codes: an update() of a document that is not there,
// a create() of one that is, a write whose precondition failed.
export const NOT_FOUND = 5;
export const ALREADY_EXISTS = 6;
export const FAILED_PRECONDITION = 9;

/**
 * Whether a change starting from the version written at [since] starts
 * from an older one than what waits does ([baseAt]): triggers come in any
 * order, and the older "before" stands. Not once [baseAt] is gone (null).
 */
export function fromOlder(baseAt: unknown, since: Timestamp | null) {
  return baseAt instanceof Timestamp && since !== null
    && (since.seconds < baseAt.seconds || (since.seconds === baseAt.seconds && since.nanoseconds < baseAt.nanoseconds));
}
