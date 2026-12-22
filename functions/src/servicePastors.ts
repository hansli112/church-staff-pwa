import { accessIn, churchAccess } from './access.js';
import { fail, record, strings, type Caller, type Deps } from './common.js';
import { asOnePastor, givenBy, identitiesOf, parse, pastorOfAll, pastorOffOf, PASTORS } from './identities.js';

/**
 * Who of the 牧者 leads a service (2026-12-22): every one, those made later
 * too, but those an admin took it off (`pastorOff`, identities.ts
 * pastorOffOf). An admin takes a service off one and gives it back, here
 * and not by the app's own write: someone who is its 負責人 too is taken
 * off both at once, and an older app's 牧者 of given services becomes one
 * of the one kind.
 */

type Doc = Record<string, unknown>;

/** What setServicePastor is asked: [service] led or not, and, giving it back (復原), whether as its 負責人 too. */
export interface ServicePastorAsk {
  service: string;
  leads: boolean;
  lead: boolean;
}

/**
 * What to write on [doc], a member's or, [pending], a pendingMembers doc,
 * so they lead [ask].service or not; and whether they were its 負責人
 * besides. [ids]: every service the church has or had. Refused (thrown)
 * for someone who is no 牧者.
 */
export function servicePastorWrite(doc: Doc, pending: boolean, ids: string[], ask: ServicePastorAsk): { update: Doc; wasLead: boolean } {
  const { service, leads } = ask;
  if (!ids.includes(service)) fail('invalid-argument', 'unknown');
  if (!identitiesOf(doc).some((i) => i.kind === 'pastor')) fail('failed-precondition', 'conflict');
  const one = { ...doc, ...asOnePastor(doc, ids, pending) };
  const stored = Array.isArray(one.identities) ? (one.identities as unknown[]) : [];
  const leadsIt = (v: unknown) => {
    const i = parse(v);
    return i?.kind === 'lead' && 'service' in i && i.service === service;
  };
  const wasLead = stored.some(leadsIt) || strings(one.leadTypes).includes(service);
  const others = pastorOffOf(one).filter((s) => s !== service);
  const types = strings(one.leadTypes).filter((s) => s !== service);
  // Someone with no account is 負責人 of nothing.
  const asLead = leads && !pending && (ask.lead || wasLead);
  const identities = [...stored.filter((v) => !leadsIt(v)), ...(asLead ? [{ kind: 'lead', service }] : [])];
  return {
    wasLead,
    update: {
      identities: identities.some((v) => { const i = parse(v); return i !== null && pastorOfAll(i); }) ? identities : [{ kind: 'pastor' }, ...identities],
      pastorOff: leads ? others : [...others, service],
      ...(!pending && {
        groups: [...new Set([...strings(one.groups), PASTORS])],
        leadTypes: asLead ? [...types, service] : types,
      }),
    },
  };
}

/**
 * Takes service `data.service` off 牧者 `data.uid` (a member, or a
 * pendingMembers ID), or gives it back (`data.leads`), by an admin. Taken
 * off, they are no 負責人 of it either: one write, and `wasLead` says
 * whether they were, for 復原 to give both back (`data.lead`).
 */
export async function setServicePastor(deps: Deps, caller: Caller | null, data: unknown) {
  const access = await churchAccess(deps, caller, data, 'admin');
  const input = record(data);
  const { uid, service, leads, lead = false } = input;
  if (typeof uid !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(uid) || typeof service !== 'string'
      || typeof leads !== 'boolean' || typeof lead !== 'boolean' || (lead && !leads)
      || Object.keys(input).some((k) => !['churchId', 'uid', 'service', 'leads', 'lead'].includes(k))) {
    fail('invalid-argument', 'unknown');
  }
  const root = deps.db.doc(`churches/${access.cid}`);
  return deps.db.runTransaction(async (tx) => {
    const { powers, docs: [settings, member, pending] } = await accessIn(
      tx,
      deps,
      access,
      root.collection('settings').doc('services'),
      root.collection('members').doc(uid),
      root.collection('pendingMembers').doc(uid),
    );
    if (!powers.admin) fail('permission-denied', 'permissionDenied');
    const them = member.exists ? member : pending;
    if (!them.exists) fail('not-found', 'notFound');
    const { update, wasLead } = servicePastorWrite(them.data()!, !member.exists, strings(settings.get('ids')), { service, leads, lead });
    tx.update(them.ref, { ...update, ...(member.exists && givenBy(access.caller.uid)) });
    return { wasLead };
  });
}
