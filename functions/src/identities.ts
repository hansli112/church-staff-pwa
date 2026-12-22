/**
 * 身分 (#82) on a member doc: `identities`, beside what the rules read of
 * them (`role`, `groups`, `leadTypes`, `leadMinistries`,
 * `leadSmallGroups`, `leadDuties`), and, on its own, what was taken off a
 * 牧者 (`pastorOff`, [pastorOffOf]; servicePastors.ts). Every backend write of someone's 身分 goes through
 * [withIdentities], as every app write goes through Member.withIdentities
 * (testdata/church_rules.json, memberIdentities and identityProjection).
 */

import { FieldValue, Timestamp, type DocumentSnapshot } from 'firebase-admin/firestore';

import { strings } from './common.js';
import { ministryStaffOf, smallGroupsOf, withZones, zonesOf } from './staff.js';

export type Identity =
  | { kind: 'admin' }
  | { kind: 'office' }
  | { kind: 'pastor'; services?: string[] }
  | { kind: 'lead'; service: string }
  | { kind: 'lead'; ministry: string }
  | { kind: 'lead'; smallGroup: string }
  | { kind: 'dutyLead'; service: string; duty: string };

/**
 * A 服事項目's 負責人 as the rules and the backend read it (`leadDuties`):
 * `<service>/<duty>`. Service IDs have no slash; the duty's name may.
 */
export const dutyKey = (service: string, duty: string) => `${service}/${duty}`;

/** [key] as a service and a duty, or null for one that is not a [dutyKey]. */
export function dutyOfKey(key: string): { service: string; duty: string } | null {
  const at = key.indexOf('/');
  return at > 0 && at < key.length - 1 ? { service: key.slice(0, at), duty: key.slice(at + 1) } : null;
}

/** One stored 身分; null for a kind not known. */
export function parse(v: unknown): Identity | null {
  const i = (v ?? {}) as Record<string, unknown>;
  if (i.kind === 'admin' || i.kind === 'office') return { kind: i.kind };
  if (i.kind === 'pastor') return Array.isArray(i.services) ? { kind: 'pastor', services: strings(i.services) } : { kind: 'pastor' };
  if (i.kind === 'dutyLead') {
    return typeof i.service === 'string' && typeof i.duty === 'string' && i.service !== '' && i.duty !== ''
      ? { kind: 'dutyLead', service: i.service, duty: i.duty }
      : null;
  }
  if (i.kind !== 'lead') return null;
  if (typeof i.service === 'string') return { kind: 'lead', service: i.service };
  if (typeof i.ministry === 'string') return { kind: 'lead', ministry: i.ministry };
  if (typeof i.smallGroup === 'string') return { kind: 'lead', smallGroup: i.smallGroup };
  return null;
}

const key = (i: Identity) => JSON.stringify(i);

export const sameIdentity = (a: Identity, b: Identity) => key(a) === key(b);

/** Whether [i] makes its holder an admin: 管理員 alone (a whole church's 牧者 no more, 2026-12-01). */
export const makesAdmin = (i: Identity) => i.kind === 'admin';

/**
 * Whether [i] is a 牧者 of the one kind (2026-12-22): the 負責人 of every
 * service, those made later too, but those taken off them ([pastorOffOf]);
 * the pastors group. The other, `services` given, is an older app's
 * ([asOnePastor]).
 */
export const pastorOfAll = (i: Identity) => i.kind === 'pastor' && i.services === undefined;

/**
 * The services an admin took off [m], a 牧者 (`pastorOff` on a member or
 * pendingMembers doc, 2026-12-22): they lead every other one, those made
 * later too. A deleted service stays on it, being kept in 奉獻統計 and
 * able to come back (復原). Nothing without the pastors group.
 */
export const pastorOffOf = (m: Record<string, unknown>) => strings(m.pastorOff);

/** Whether [stored], one of the 身分 a doc keeps, is 負責人 of service [service]. */
export function isLeadOf(stored: unknown, service: string) {
  const i = parse(stored);
  return i?.kind === 'lead' && 'service' in i && i.service === service;
}

/**
 * A 牧者 of given services (`services` on their 身分, led by `leadTypes`),
 * as every app before 2026-12-22 writes one, made the one kind of 牧者
 * leading the same: the fields to write on member doc [m], or, [pending],
 * a pendingMembers doc, whose 身分 come into effect once they join. [ids]:
 * every service the church has or had. Those they are the 負責人 of
 * besides stay, and so does every other field. Null for anyone else.
 */
export function asOnePastor(m: Record<string, unknown>, ids: string[], pending = false): Record<string, unknown> | null {
  const stored = Array.isArray(m.identities) ? (m.identities as unknown[]) : [];
  const given = (v: unknown) => {
    const i = parse(v);
    return i?.kind === 'pastor' ? (i.services ?? null) : null;
  };
  if (!stored.some(given)) return null;
  const led = new Set(stored.flatMap((v) => given(v) ?? []));
  const storedWhole = stored.map(parse).some((i) => i !== null && pastorOfAll(i));
  const whole = pending ? storedWhole : strings(m.groups).includes(PASTORS);
  const first = stored.findIndex((v) => given(v) !== null);
  return {
    identities: stored.flatMap((v, at) => (given(v) === null ? [v] : at === first && !storedWhole ? [{ kind: 'pastor' }] : [])),
    pastorOff: (whole ? pastorOffOf(m) : ids).filter((s) => !led.has(s)),
    ...(!pending && {
      groups: [...new Set([...strings(m.groups), PASTORS])],
      leadTypes: strings(m.leadTypes).filter((s) => !led.has(s) || stored.some((v) => isLeadOf(v, s))),
    }),
  };
}

/** The permission group a whole church's 牧者 is in (firestore.rules hasValidGroups). */
export const PASTORS = 'pastors';

/** 行政's permission groups. */
export const OFFICE_GROUPS = ['roster-editors', 'calendar-editors'];

/**
 * Whether member doc [m] is a whole church's 牧者 and neither 管理員 nor
 * 行政: who hears of every service's 服事表異動 (`rosterOversight`) only
 * once they turn it on (2026-12-01). An admin or 行政 who is one too hears
 * of them, as the others of their kind.
 */
export function pastorOnly(m: Record<string, unknown>) {
  const held = identitiesOf(m);
  return held.some(pastorOfAll) && !held.some((i) => i.kind === 'admin' || i.kind === 'office');
}

/**
 * The 身分 member doc [m] holds, as the app reads it (Member.identities):
 * those stored, with 管理員 for role admin, 行政 for the old permission
 * groups and a whole church's 牧者 for the pastors group when none says
 * so, and a lead of what `leadTypes`,
 * `leadMinistries` and `leadSmallGroups` say they lead when none does (a
 * doc from before 身分, or a 小組長 an app from before #85 dropped).
 */
export function identitiesOf(m: Record<string, unknown>): Identity[] {
  const stored = (Array.isArray(m.identities) ? m.identities : []).map(parse).filter((i): i is Identity => i !== null);
  const admin = m.role === 'admin';
  const leadsService = (id: string) =>
    stored.some((i) => (i.kind === 'lead' && 'service' in i && i.service === id) || (i.kind === 'pastor' && (i.services ?? []).includes(id)));
  return [
    ...(admin && !stored.some(makesAdmin) ? [{ kind: 'admin' } as const] : []),
    ...(!admin && strings(m.groups).some((g) => OFFICE_GROUPS.includes(g)) && !stored.some((i) => i.kind === 'office')
      ? [{ kind: 'office' } as const]
      : []),
    ...stored,
    ...(strings(m.groups).includes(PASTORS) && !stored.some(pastorOfAll) ? [{ kind: 'pastor' } as const] : []),
    ...strings(m.leadTypes)
      .filter((s) => !leadsService(s))
      .map((service) => ({ kind: 'lead', service }) as const),
    ...strings(m.leadMinistries)
      .filter((g) => !stored.some((i) => 'ministry' in i && i.ministry === g))
      .map((ministry) => ({ kind: 'lead', ministry }) as const),
    ...strings(m.leadSmallGroups)
      .filter((g) => !stored.some((i) => 'smallGroup' in i && i.smallGroup === g))
      .map((smallGroup) => ({ kind: 'lead', smallGroup }) as const),
    ...strings(m.leadDuties)
      .filter((k) => !stored.some((i) => i.kind === 'dutyLead' && dutyKey(i.service, i.duty) === k))
      .flatMap((k) => {
        const d = dutyOfKey(k);
        return d ? [{ kind: 'dutyLead', ...d } as const] : [];
      }),
  ];
}

/**
 * 負責人 is a 同工 (2026-12-08): the fields to write so member doc [m] is
 * one of the 同工 of each service, 事工 and 小組 they lead in [next] and did
 * not before, and on the list of each 服事項目 they newly lead. Nothing for
 * one they led already (taken out of the 同工 or off the list on purpose,
 * they stay out), for a 牧者, nor for what they are one of already. Taking
 * 負責人 away takes no one out.
 */
function leadStaff(m: Record<string, unknown>, next: Identity[]) {
  const held = identitiesOf(m);
  return leadsMadeStaff(m, next.filter((i) => !held.some((h) => sameIdentity(h, i))));
}

/**
 * The fields that make member doc [m] one of the 同工 of what [leads] say
 * they lead (a 聚會, 事工 or 小組), and on the list of a 服事項目 they
 * lead, so far as they are not: what scripts/backfill-lead-staff.ts writes
 * for those who led before 2026-12-08.
 */
export function leadsMadeStaff(m: Record<string, unknown>, leads: Identity[]) {
  const zones = zonesOf(m);
  const next = zones.map((z) => ({ ...z, duties: [...z.duties] }));
  for (const i of leads) {
    if (i.kind !== 'lead' && i.kind !== 'dutyLead') continue;
    if (!('service' in i)) continue;
    let zone = next.find((z) => z.serviceType === i.service);
    if (!zone) next.push((zone = { serviceType: i.service, duties: [], smallGroups: [] }));
    if (i.kind === 'dutyLead' && !zone.duties.includes(i.duty)) zone.duties.push(i.duty);
  }
  const changed = JSON.stringify(next) !== JSON.stringify(zones);
  const fresh = leads.filter((i) => i.kind === 'lead');
  const ministries = fresh.flatMap((i) => ('ministry' in i ? [i.ministry] : [])).filter((g) => !ministryStaffOf(m).includes(g));
  const small = fresh.flatMap((i) => ('smallGroup' in i ? [i.smallGroup] : [])).filter((g) => !smallGroupsOf(m).includes(g));
  return {
    ...(changed && withZones(next)),
    ...(ministries.length > 0 && { ministryStaff: [...ministryStaffOf(m), ...new Set(ministries)] }),
    ...(small.length > 0 && { smallGroups: [...smallGroupsOf(m), ...new Set(small)] }),
  };
}

/**
 * Member doc [m] holding [next] as their 身分: the fields to write, with
 * what the rules read set to match. 管理員 is role admin, 行政 the two
 * permission groups, a whole church's 牧者 the pastors group. One made the
 * 負責人 of a 聚會, 事工 or 小組 is one of its 同工 too, and a 服事項目's is on its
 * list ([leadStaff]).
 */
export function withIdentities(m: Record<string, unknown>, next: Identity[]) {
  const identities = [...new Map(next.map((i) => [key(i), i])).values()];
  const admin = identities.some(makesAdmin);
  const role = admin ? 'admin' : m.role === 'admin' || typeof m.role !== 'string' ? 'staff' : m.role;
  const each = (f: (i: Identity) => string[]) => [...new Set(identities.flatMap(f))];
  return {
    role,
    groups: [...(identities.some((i) => i.kind === 'office') ? OFFICE_GROUPS : []), ...(identities.some(pastorOfAll) ? [PASTORS] : [])],
    identities,
    leadTypes: each((i) => (i.kind === 'lead' && 'service' in i ? [i.service] : i.kind === 'pastor' ? (i.services ?? []) : [])),
    leadMinistries: each((i) => ('ministry' in i ? [i.ministry] : [])),
    leadSmallGroups: each((i) => ('smallGroup' in i ? [i.smallGroup] : [])),
    leadDuties: each((i) => (i.kind === 'dutyLead' ? [dutyKey(i.service, i.duty)] : [])),
    ...leadStaff(m, identities),
  };
}

/** A 服事項目 renamed: its 負責人 lead it under [to] now. */
export interface DutyRenamed { service: string; from: string; to: string }

/**
 * Beside a backend write of someone's 身分, who asked for it
 * (`identitiesBy`): the trigger that tells them what they were given has
 * no signed-in writer then ([identitiesWrite]). A duty renamed says so
 * (`identitiesBy.dutyRenamed`): its 負責人 are given nothing new.
 */
export const givenBy = (uid: string, dutyRenamed?: DutyRenamed) => ({
  identitiesBy: { uid, at: FieldValue.serverTimestamp(), ...(dutyRenamed && { dutyRenamed }) },
});

/**
 * Who gave the 身分 written from [before] to [after] through the backend
 * ([givenBy]), and the duty it renamed, when this very write said so: a
 * later write leaves the last one's behind.
 */
export function identitiesWrite(before: DocumentSnapshot, after: DocumentSnapshot): { by: string; dutyRenamed?: DutyRenamed } | undefined {
  const by = after.get('identitiesBy');
  const was = before.get('identitiesBy.at');
  if (typeof by?.uid !== 'string' || !(by.at instanceof Timestamp)) return undefined;
  if (was instanceof Timestamp && was.isEqual(by.at)) return undefined;
  const r = by.dutyRenamed as Record<string, unknown> | undefined;
  const dutyRenamed = typeof r?.service === 'string' && typeof r.from === 'string' && typeof r.to === 'string'
    ? { service: r.service, from: r.from, to: r.to }
    : undefined;
  return { by: by.uid, ...(dutyRenamed && { dutyRenamed }) };
}

/** [i] under the duty's new name when [renamed] is its duty. */
export const renamedDuty = (i: Identity, renamed: DutyRenamed | undefined): Identity =>
  renamed && i.kind === 'dutyLead' && i.service === renamed.service && i.duty === renamed.from
    ? { kind: 'dutyLead', service: i.service, duty: renamed.to }
    : i;
