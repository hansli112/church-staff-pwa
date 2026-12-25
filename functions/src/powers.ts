/**
 * What a member may do in their church (#82–#85), from the fields of their
 * member doc the security rules read (`role`, `groups`, `leadTypes`,
 * `leadMinistries`, `leadSmallGroups`, `leadDuties`, and the 身分 stored). The app's
 * Member answers the same questions: testdata/church_rules.json holds
 * both to every row. A callable asks [powersOf] its caller, never the
 * fields themselves.
 */

import type { CollectionReference, DocumentSnapshot, Query, QuerySnapshot } from 'firebase-admin/firestore';

import { strings } from './common.js';
import { dutyKey, dutyOfKey, identitiesOf, isLeadOf, pastorOffOf, PASTORS } from './identities.js';

/** The member fields what they may do is worked out from. */
export interface MemberFields {
  uid?: unknown;
  role?: unknown;
  groups?: unknown;
  identities?: unknown;
  leadTypes?: unknown;
  leadMinistries?: unknown;
  leadSmallGroups?: unknown;
  leadDuties?: unknown;
  /** The services an admin took off a 牧者 ([pastorOffOf]). */
  pastorOff?: unknown;
}

/**
 * A group of the church: a service, a 事工, or a 小組 (#85) with the
 * service it is in: '' in none ([smallGroupService]), null when there is no
 * such 小組 (closed, its 人數 kept) or it is not known.
 */
export type ChurchGroup =
  | { kind: 'service'; id: string }
  | { kind: 'ministry'; id: string }
  | { kind: 'small'; id: string; service: string | null };

/** The service smallGroups/{id} [doc] is in: '' for none, kept as '', null or not at all. */
export const smallGroupService = (doc: Record<string, unknown> | null | undefined) => (typeof doc?.service === 'string' ? doc.service : '');

const KINDS = '(service|ministry|small)';
const ID = '[A-Za-z0-9_-]{1,64}';

/** A group's key, as firestore.rules checks an event roster's `group` (test/parity.test.ts). */
export const GROUP_KEY = `${KINDS}:${ID}`;

const KEY = new RegExp(`^${KINDS}:(${ID})$`);

/**
 * The group key [key] names, `service:<id>`, `ministry:<id>` or
 * `small:<id>` (an event's group, a 人數's), a 小組's in
 * [smallGroupService]; null for anything else, the church's ('') too.
 */
export function groupOf(key: unknown, smallGroupService: string | null = null): ChurchGroup | null {
  const m = typeof key === 'string' ? KEY.exec(key) : null;
  if (!m) return null;
  const [, kind, id] = m;
  return kind === 'small' ? { kind, id, service: smallGroupService } : { kind: kind as 'service' | 'ministry', id };
}

/**
 * A group whose 人數 are asked for (人數統計, #85): a service, a 小組, a
 * 事工 (#74), or a 其他聚會 (`gathering:<id>`), which is nothing but that.
 */
export type AttendanceGroup = ChurchGroup | { kind: 'gathering'; id: string };

const ATTENDANCE_KEY = new RegExp(`^(service|ministry|small|gathering):(${ID})$`);

/** The group whose 人數 [key] names, a 小組's in [smallGroupService]; null for anything else. */
export function attendanceGroupOf(key: unknown, smallGroupService: string | null = null): AttendanceGroup | null {
  const m = typeof key === 'string' ? ATTENDANCE_KEY.exec(key) : null;
  if (!m) return null;
  const [, kind, id] = m;
  return kind === 'small' ? { kind, id, service: smallGroupService } : { kind: kind as 'service' | 'ministry' | 'gathering', id };
}

/** [value] as an event's group (#84): '' (the church's) or a group's key. */
export const isEventGroup = (value: unknown): value is string => value === '' || groupOf(value) !== null;

/**
 * How many groups an event may belong to (#87): its keys go to Google as
 * one private property, and a calendar event has 32kB for all of them
 * (https://developers.google.com/workspace/calendar/api/guides/extended-properties).
 */
export const MAX_EVENT_GROUPS = 10;

/**
 * [value] as the groups an event belongs to (#87), in the order given
 * (the first one's color is the event's): group keys, a repeat dropped,
 * none meaning the church's. A key that is not a group's, '' among
 * others (the church's is on its own), or more than MAX_EVENT_GROUPS is
 * none (null). The church's alone, `['']`, is `[]`.
 */
export function eventGroupsOf(value: unknown): string[] | null {
  if (!Array.isArray(value)) return null;
  const keys = [...new Set(value as unknown[])];
  if (!keys.every(isEventGroup)) return null;
  if (keys.includes('')) return keys.length === 1 ? [] : null;
  return keys.length <= MAX_EVENT_GROUPS ? (keys as string[]) : null;
}

/** The groups [e] is of (#87), none being the church's: its `groups`, else the one `group` an older cache or app says. */
export const groupsOf = (e: { group?: string; groups?: string[] } | null | undefined): string[] =>
  e?.groups ?? (e?.group ? [e.group] : []);

/**
 * Google's private properties for [groups]: every key as JSON in
 * `marthaGroups`, the first in `marthaGroup` for what only reads that
 * (#87). Both are always written together, the church's as `[]`: a
 * `marthaGroups` left behind would win over a new `marthaGroup` on read.
 */
export const groupProperties = (groups: string[]) => ({ marthaGroup: groups[0] ?? '', marthaGroups: JSON.stringify(groups) });

/** The groups Google's private properties [p] say (#87): `marthaGroups` when it reads, else the one `marthaGroup`. */
export function groupsFromProperties(p: { marthaGroup?: string; marthaGroups?: string } | undefined): string[] {
  if (typeof p?.marthaGroups === 'string') {
    try {
      const groups = eventGroupsOf(JSON.parse(p.marthaGroups));
      if (groups) return groups;
    } catch {
      // Not JSON: what marthaGroup says.
    }
  }
  return isEventGroup(p?.marthaGroup) && p.marthaGroup ? [p.marthaGroup] : [];
}

export type Powers = ReturnType<typeof powersOf>;

/**
 * One Firestore query on a church's members, the fields [powersOf] reads
 * being what it asks about. Who *may* hold a power is read by these, and
 * then asked [powersOf] one by one: a way to hold a power gets its query
 * here, beside the judging, so a notification never skips those who hold
 * it by the new way.
 */
export interface MemberQuery {
  field: 'role' | 'groups' | 'leadTypes' | 'leadMinistries' | 'leadSmallGroups' | 'leadDuties';
  op: '==' | 'array-contains' | 'array-contains-any';
  value: string | string[];
}

/** Those who may edit rosters of any service (`editsRosters`' [inGroup]): admins and 行政. */
export const mayEditAnyRoster = (): MemberQuery[] => [
  { field: 'role', op: '==', value: 'admin' },
  { field: 'groups', op: 'array-contains', value: 'roster-editors' },
];

/** Those who may lead [g] ([Powers.leads]): a service's also every 牧者, some of whom it was taken off. */
export function mayLead(g: ChurchGroup): MemberQuery[] {
  if (g.kind === 'service') {
    return [
      { field: 'groups', op: 'array-contains', value: PASTORS },
      { field: 'leadTypes', op: 'array-contains', value: g.id },
    ];
  }
  return [{ field: g.kind === 'ministry' ? 'leadMinistries' : 'leadSmallGroups', op: 'array-contains', value: g.id }];
}

/** Those who may lead any of [duties] of [service] ([Powers.ledDuties]), asked in batches Firestore takes. */
export function mayLeadDuties(service: string, duties: string[]): MemberQuery[] {
  const keys = [...new Set(duties)].map((d) => dutyKey(service, d));
  const out: MemberQuery[] = [];
  for (let i = 0; i < keys.length; i += 30) out.push({ field: 'leadDuties', op: 'array-contains-any', value: keys.slice(i, i + 30) });
  return out;
}

/** Those who may be reminded of [group]'s 人數 by what they lead ([Powers.remindedOfAttendance]; its `fillers` are asked by uid). */
export function mayBeRemindedOfAttendance(group: AttendanceGroup): MemberQuery[] {
  if (group.kind === 'service') return [{ field: 'leadTypes', op: 'array-contains', value: group.id }];
  if (group.kind === 'small') return [{ field: 'leadSmallGroups', op: 'array-contains', value: group.id }];
  if (group.kind === 'ministry') return [{ field: 'leadMinistries', op: 'array-contains', value: group.id }];
  return [];
}

/** The members of [members] any of [queries] finds, each once. */
export async function findMembers(
  members: CollectionReference,
  queries: MemberQuery[],
  read: (q: Query) => Promise<QuerySnapshot> = (q) => q.get(),
): Promise<DocumentSnapshot[]> {
  const found = new Map<string, DocumentSnapshot>();
  for (const q of await Promise.all(queries.map((q) => read(members.where(q.field, q.op, q.value))))) {
    for (const d of q.docs) found.set(d.id, d);
  }
  return [...found.values()];
}

/** Who the church lets see its 奉獻 besides admins and 牧者 (settings/offering): its 財務, by uid, and whether 行政 do. */
export interface OfferingAccess {
  finance: string[];
  officeSees: boolean;
}

/** What of a service its 負責人 and 牧者 change: its duties and color (serviceDutyEditing). */
const SERVICE_DUTY_KEYS = new Set(['duties', 'manyDuties', 'color']);

/** Whether [powersOf] member doc [m] needs the services the church has: a 牧者 with any taken off. */
export const needsServices = (m: MemberFields) =>
  m.role !== 'admin' && strings(m.groups).includes(PASTORS) && pastorOffOf(m as Record<string, unknown>).length > 0;

/**
 * What member doc [m] may do. [current]: the IDs of the services the
 * church has now (rosters.ts keptServices), which a 牧者 some services
 * were taken off ([needsServices]) is asked against for whether any is
 * left. churchAccess gives them (`[]` when not [needsServices], nothing
 * then being asked of them). `[]` does, too, where neither `makesEvents`,
 * `arrangesRosters` nor `writesUnavailable` is asked, the ones it decides.
 */
export function powersOf(m: MemberFields, current: readonly string[]) {
  const admin = m.role === 'admin';
  const groups = strings(m.groups);
  const services = strings(m.leadTypes);
  const ministries = strings(m.leadMinistries);
  const smallGroups = strings(m.leadSmallGroups);
  const duties = strings(m.leadDuties).flatMap((k) => dutyOfKey(k) ?? []);
  const identities = identitiesOf(m as Record<string, unknown>);
  /** Admin, or in permission group [g] (行政 is both). */
  const inGroup = (g: 'roster-editors' | 'calendar-editors') => admin || groups.includes(g);

  /**
   * A 牧者: the 負責人 of every service, those made later too (2026-12-01),
   * but those taken off them (testdata/pastor_services.json).
   */
  const pastor = groups.includes(PASTORS);
  const off = pastor ? pastorOffOf(m as Record<string, unknown>) : [];

  /** Whether they are a 牧者 of service [id]. */
  const pastorOf = (id: string) => pastor && !off.includes(id);

  /** Whether they lead service [id], as its 負責人 or 牧者. */
  const leadsService = (id: string) => pastorOf(id) || services.includes(id);

  /** Whether they lead any service, a 牧者 one the church has now. */
  const leadsAnyService = services.length > 0 || (pastor && (off.length === 0 || current.some(pastorOf)));

  /** Whether they lead [g] itself: its 負責人 or 牧者, or a 小組's 小組長. */
  const leads = (g: ChurchGroup) =>
    g.kind === 'service' ? leadsService(g.id) : g.kind === 'ministry' ? ministries.includes(g.id) : smallGroups.includes(g.id);

  /**
   * Whether they lead service [id] a 小組 is in, or, it being in none
   * (''), everything: a 牧者 nothing was taken off (firestore.rules managesIn).
   */
  const leadsServiceOf = (id: string) => (id === '' ? pastor && off.length === 0 : leadsService(id));

  /** Whether they lead [g] or, for a 小組, the service it is in. */
  const manages = (g: ChurchGroup) => leads(g) || (g.kind === 'small' && g.service !== null && leadsServiceOf(g.service));

  /** Whether they write every event, whoever's: admins and calendar-editors (行政). */
  const writesAnyEvent = inGroup('calendar-editors');

  const self = {
    admin,
    inGroup,
    leadsService,
    leads,
    manages,
    writesAnyEvent,
    /** The 事工 they lead. */
    ministries,

    /**
     * The duties they arrange on a day of [serviceType] without arranging
     * all of it, as those duties' 負責人 (`leadDuties`); none on an event's
     * roster (null), which its group's 負責人 arrange.
     */
    ledDuties: (serviceType: string | null) =>
      new Set(serviceType === null ? [] : duties.filter((d) => d.service === serviceType).map((d) => d.duty)),

    /** A plain 同工: no 身分, whatever the rules read for one. */
    plain: identities.length === 0,

    /** Whether they make any events: admins, 行政, and whoever leads a group, its own (Member.makesEvents). */
    makesEvents: writesAnyEvent || leadsAnyService || ministries.length > 0 || smallGroups.length > 0,

    /**
     * Whether they arrange any roster, and so see everyone's 不能服事的日子
     * (#91, unavailableReading): admins, 行政, and the 負責人 of a service
     * (its 牧者 too), a 事工 or a duty.
     */
    arrangesRosters: inGroup('roster-editors') || leadsAnyService || ministries.length > 0 || duties.length > 0,

    /**
     * Whether they keep the 不能服事的日子 of [target] (unavailableWriting):
     * their own (`self`); admins and 行政 anyone's (`member`); whoever else
     * arranges a roster only those without an account (`pending`), who
     * have nobody to keep theirs.
     */
    writesUnavailable: (target: 'self' | 'member' | 'pending') =>
      target === 'self' || inGroup('roster-editors') || (target === 'pending' && (leadsAnyService || ministries.length > 0 || duties.length > 0)),

    /**
     * Whether they may save a change to service [service] that changes
     * [changes], its keys in settings/services that differ
     * (serviceDutyEditing): admins anything; its 負責人 and 牧者 only its
     * duties, which take several people (2026-12-02) and its color
     * (2026-12-11).
     */
    editsService: (service: string, changes: Iterable<string>) =>
      admin || (leadsService(service) && [...changes].every((k) => SERVICE_DUTY_KEYS.has(k))),

    /** Whether they edit the rosters of service [type]: admins, 行政, and its 負責人 and 牧者. */
    editsRosters: (type: string) => inGroup('roster-editors') || leadsService(type),

    /**
     * Whether they may change an event of groups [before] (null: none
     * yet) to groups [after] (null: deleted) (eventWriting, #87), no
     * groups being the church's: admins and 行政 any; a group's 負責人 only
     * events of groups they all lead, as they were and as they would be,
     * never the church's. So they cannot take away a group they do not lead.
     */
    mayWriteEvent(before: readonly string[] | null, after: readonly string[] | null) {
      if (writesAnyEvent) return true;
      const own = (keys: readonly string[] | null) =>
        keys === null || (keys.length > 0 && keys.every((key) => { const g = groupOf(key); return g !== null && leads(g); }));
      return own(before) && own(after) && (before !== null || after !== null);
    },

    /**
     * Whether they may change a 小組 of service [before] (null: none yet)
     * to service [after] (null: closed) (smallGroupEditing), '' being in
     * none: admins any; a service's 負責人 and 牧者 those in it, and a 牧者
     * nothing was taken off those in none.
     */
    mayEditSmallGroup(before: string | null, after: string | null) {
      if (admin) return true;
      return (before !== null || after !== null) && [before, after].every((s) => s === null || leadsServiceOf(s));
    },

    /**
     * Whether they may set when 小組 [group] meets, and nothing else of it
     * (smallGroupScheduling): who may change it, and its 小組長.
     */
    schedulesSmallGroup: (group: ChurchGroup & { kind: 'small' }) =>
      leads(group) || (group.service !== null && self.mayEditSmallGroup(group.service, group.service)),

    /**
     * Whether they may add [target] to [group] or take them out
     * (groupMembership): an admin anyone; 行政 anyone but an admin; the
     * group's 負責人 (a 小組's, its service's too) only a plain 同工, since
     * giving or taking a 身分 is the admin's.
     */
    mayMove: (target: MemberFields, group: ChurchGroup) =>
      admin || (inGroup('roster-editors') && !powersOf(target, []).admin) || (manages(group) && powersOf(target, []).plain),

    /**
     * Whether they may put anyone on the list of [duty] in service
     * [service], or take them off it (dutyListEditing, #94): admins and 行政
     * any; a service's 負責人 and 牧者 its duties; a duty's 負責人 that duty.
     * Being on a list gives nothing, so whoever is put on it may hold a 身分.
     */
    editsDutyList: (service: string, duty: string) =>
      self.editsRosters(service) || duties.some((d) => d.service === service && d.duty === duty),

    /**
     * Whether they see every group's 人數 and put them together (人數總覽,
     * #93): admins and 行政.
     */
    overseesAttendance: inGroup('roster-editors'),

    /**
     * Whether they see the 人數 of [group] in 人數總覽: who puts them
     * together, every group's; a 牧者, those of the services they lead and
     * the 小組 in them, and every 事工's, 其他聚會's and 小組's in no
     * service, whatever was taken off them (2026-12-22); a closed 小組's
     * only when nothing was, there being no saying whose it is.
     */
    seesAttendance: (group: ChurchGroup | AttendanceGroup) =>
      inGroup('roster-editors')
      || (pastor
        && (off.length === 0
          || (group.kind === 'service'
            ? pastorOf(group.id)
            : group.kind !== 'small' || group.service === '' || (group.service !== null && pastorOf(group.service))))),

    /**
     * Whether they fill in the 人數 of [group], and set when it meets and
     * who else fills them in (attendanceAccess): admins and 行政 any, a
     * 其他聚會's too; a service's 負責人 and 牧者 its own and its 小組'; a
     * 小組長 their 小組's; a 事工's 負責人 theirs (#74). Those asked to (`fillers` on attendance/{key})
     * fill them in too, and nothing else ([fillsAttendance]).
     */
    writesAttendance: (group: ChurchGroup | AttendanceGroup) =>
      inGroup('roster-editors') || (group.kind !== 'gathering' && manages(group)),

    /** Whether they fill in the 人數 of [group], of whose [fillers] they may be one. */
    fillsAttendance: (group: ChurchGroup | AttendanceGroup, fillers: string[] = []) =>
      self.writesAttendance(group) || (typeof m.uid === 'string' && fillers.includes(m.uid)),

    /** Whether they see the 人數 of [group]: who fills them in, and who sees them all the same. */
    readsAttendance: (group: ChurchGroup | AttendanceGroup, fillers: string[] = []) =>
      self.fillsAttendance(group, fillers) || self.seesAttendance(group),

    /**
     * Whether they see the amounts of service [service]'s 奉獻
     * (offeringAccess, #135): admins, its 牧者, whoever the church named 財務
     * ([config].finance), and 行政 once the church turned that on
     * ([config].officeSees, off until then).
     */
    seesOffering: (config: OfferingAccess, service: string) =>
      admin || pastorOf(service) || (typeof m.uid === 'string' && config.finance.includes(m.uid))
      || (config.officeSees && inGroup('roster-editors')),

    /**
     * Whether they enter service [service]'s 奉獻 through fillOffering: who see
     * them, 行政 (whether the church lets them see or not), and those asked
     * to ([fillers]). A filler sees none, only whether a week is filled in.
     */
    writesOffering: (config: OfferingAccess, service: string, fillers: string[] = []) =>
      self.seesOffering(config, service) || inGroup('roster-editors') || (typeof m.uid === 'string' && fillers.includes(m.uid)),

    /**
     * Whether they are reminded of the 人數 of [group] (attendanceReminded):
     * a service's 負責人, by a `lead` 身分 of it, not its 牧者; a 小組's
     * 小組長; a 事工's 負責人 (#74), unless taken off its 負責回報 (`leadsOff`). Those asked to
     * fill them in are too, by the group's `fillers`.
     */
    remindedOfAttendance: (group: ChurchGroup | AttendanceGroup, fillers: string[] = [], leadsOff: string[] = []) =>
      (typeof m.uid === 'string' && fillers.includes(m.uid))
      || (!(typeof m.uid === 'string' && leadsOff.includes(m.uid))
        && (group.kind === 'small'
          ? smallGroups.includes(group.id)
          : group.kind === 'ministry'
            ? ministries.includes(group.id)
            : group.kind === 'service' && identities.some((i) => isLeadOf(i, group.id)))),
  };
  return self;
}
