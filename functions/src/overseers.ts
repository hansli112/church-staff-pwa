import type { DocumentSnapshot } from 'firebase-admin/firestore';

import type { Deps } from './common.js';
import { findMembers, groupOf, groupsOf, mayEditAnyRoster, mayLead, mayLeadDuties, powersOf, type ChurchGroup, type MemberFields } from './powers.js';

/**
 * Who oversees a roster (`rosterOversight`): told of its 服事表異動, of a
 * 找人代／交換 on it, of someone on it leaving the church. On a service's
 * day: the admins, 行政, the service's 負責人 (`leadTypes`) and 牧者 (the
 * pastors group, but those it was taken off, `pastorOff`), all of it; a
 * duty's 負責人 (`leadDuties`), that duty's lines alone. On an event's roster: the admins, 行政, and its
 * group's 負責人 (a 小組's 小組長). One place decides it: whom, and which
 * lines each sees.
 */

/** What one sees of a roster: every line, or those of these duties. */
export type Sight = 'all' | ReadonlySet<string>;

/**
 * A roster as its overseers are found: a service's day, or an event's of
 * [groups] (`service:<id>`…, none the church's; #87), or [group], the one
 * an older record says.
 */
export interface Overseen {
  serviceId: string | null;
  group?: string | null;
  groups?: string[];
}

/** The groups of an event's roster [of] (#87): none the church's. */
const groupsOfOverseen = (of: Overseen) => groupsOf({ group: of.group ?? undefined, groups: of.groups });

/** What [m] oversees of [of]; null for nothing. */
export function sightOf(m: MemberFields, of: Overseen): Sight | null {
  const p = powersOf(m, []);
  if (p.inGroup('roster-editors')) return 'all';
  if (of.serviceId !== null) {
    if (p.leadsService(of.serviceId)) return 'all';
    const led = p.ledDuties(of.serviceId);
    return led.size ? led : null;
  }
  // Leading any group of the event is enough.
  return groupsOfOverseen(of).some((key) => {
    const g = groupOf(key);
    return g !== null && p.leads(g);
  })
    ? 'all'
    : null;
}

/** Whether [sight] takes in [duty]'s lines. */
export const sees = (sight: Sight, duty: string) => sight === 'all' || sight.has(duty);

/** Who of [members] oversees [of], uid → what they see. */
export function overseersOf(members: DocumentSnapshot[], of: Overseen): Map<string, Sight> {
  const out = new Map<string, Sight>();
  for (const m of members) {
    const sight = m.exists ? sightOf(m.data() ?? {}, of) : null;
    if (sight) out.set(m.id, sight);
  }
  return out;
}

/**
 * [overseersOf] the members of church [cid] who may oversee [of], read by
 * what makes them one: a duty's 負責人 only of [duties] (none: no duty's).
 */
export async function overseersIn(deps: Pick<Deps, 'db'>, cid: string, of: Overseen, duties: string[] = []) {
  return overseersOf(await mayOversee(deps, cid, of, duties), of);
}

/** The members of church [cid] who may oversee [of] ([overseersIn]'s), each once. */
export async function mayOversee(
  deps: Pick<Deps, 'db'>,
  cid: string,
  of: Overseen,
  duties: string[] = [],
  read?: Parameters<typeof findMembers>[2],
) {
  const groups: ChurchGroup[] =
    of.serviceId !== null ? [{ kind: 'service', id: of.serviceId }] : groupsOfOverseen(of).flatMap((key) => groupOf(key) ?? []);
  return findMembers(deps.db.collection(`churches/${cid}/members`), [
    ...mayEditAnyRoster(),
    ...groups.flatMap(mayLead),
    ...(of.serviceId !== null ? mayLeadDuties(of.serviceId, duties) : []),
  ], read);
}
