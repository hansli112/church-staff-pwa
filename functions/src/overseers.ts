import type { DocumentSnapshot } from 'firebase-admin/firestore';

import type { Deps } from './common.js';
import { dutyKey, PASTORS } from './identities.js';
import { groupOf, powersOf, type MemberFields } from './powers.js';

/**
 * Who oversees a roster (`rosterOversight`): told of its 服事表異動, of a
 * 找人代／交換 on it, of someone on it leaving the church. On a service's
 * day: the admins, 行政, the service's 負責人 and 牧者 (`leadTypes`; a
 * whole church's 牧者, the pastors group, every service's), all of it; a
 * duty's 負責人 (`leadDuties`), that duty's lines alone. On an event's roster: the admins, 行政, and its
 * group's 負責人 (a 小組's 小組長). One place decides it: whom, and which
 * lines each sees.
 */

/** What one sees of a roster: every line, or those of these duties. */
export type Sight = 'all' | ReadonlySet<string>;

/** A roster as its overseers are found: a service's day, or an event's of [group] (`service:<id>`…; '' the church's). */
export interface Overseen {
  serviceId: string | null;
  group?: string | null;
}

/** What [m] oversees of [of]; null for nothing. */
export function sightOf(m: MemberFields, of: Overseen): Sight | null {
  const p = powersOf(m);
  if (p.inGroup('roster-editors')) return 'all';
  if (of.serviceId !== null) {
    if (p.leadsService(of.serviceId)) return 'all';
    const led = p.ledDuties(of.serviceId);
    return led.size ? led : null;
  }
  const g = groupOf(of.group ?? '');
  return g && p.leads(g) ? 'all' : null;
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
export async function mayOversee(deps: Pick<Deps, 'db'>, cid: string, of: Overseen, duties: string[] = []) {
  const members = deps.db.collection(`churches/${cid}/members`);
  const queries = [members.where('role', '==', 'admin'), members.where('groups', 'array-contains', 'roster-editors')];
  if (of.serviceId !== null || groupOf(of.group ?? '')?.kind === 'service') queries.push(members.where('groups', 'array-contains', PASTORS));
  if (of.serviceId !== null) {
    queries.push(members.where('leadTypes', 'array-contains', of.serviceId));
    const keys = [...new Set(duties)].map((d) => dutyKey(of.serviceId!, d));
    for (let i = 0; i < keys.length; i += 30) queries.push(members.where('leadDuties', 'array-contains-any', keys.slice(i, i + 30)));
  } else {
    const g = groupOf(of.group ?? '');
    const field = g?.kind === 'service' ? 'leadTypes' : g?.kind === 'ministry' ? 'leadMinistries' : g ? 'leadSmallGroups' : null;
    if (g && field) queries.push(members.where(field, 'array-contains', g.id));
  }
  const found = new Map<string, DocumentSnapshot>();
  for (const q of await Promise.all(queries.map((q) => q.get()))) for (const d of q.docs) found.set(d.id, d);
  return [...found.values()];
}
