/**
 * A duty a 事工's 負責人 added to one day leads them only until that day is
 * over (2026-12-10, #115). editLedDuties notes it on their member doc:
 *
 *   - `tempDutyLeads`: `{ '<service>/<duty>': 'YYYY-MM-DD' }`, the last day
 *     they added that name to;
 *   - `tempDutyLeadsEnd`: the earliest of those days, for the query below.
 *
 * A 身分 an admin gave, or one they held before adding the name to a day,
 * is not noted, so it is never taken back here.
 */

import { FieldValue } from 'firebase-admin/firestore';

import { dutyKey, identitiesOf, withIdentities } from './identities.js';
import { isChurchOpen } from './access.js';
import type { Deps } from './common.js';
import { dateKeyIn, timeZoneOf } from './timeZones.js';

/**
 * Takes back, in every open church, the duties whose last day is over in
 * the church's time zone. Safe to run again: each member is read and
 * written in one transaction, and what is gone is only cleared.
 */
export async function revokeOverDutyLeads(deps: Deps) {
  const now = deps.now();
  let revoked = 0;
  for (const church of (await deps.db.collection('churches').get()).docs) {
    if (!isChurchOpen(church)) continue;
    const today = dateKeyIn(timeZoneOf(church), now);
    const over = await church.ref.collection('members').where('tempDutyLeadsEnd', '<', today).get();
    for (const { ref } of over.docs) {
      revoked += await deps.db.runTransaction(async (tx) => {
        const member = await tx.get(ref);
        const marks = (member.get('tempDutyLeads') ?? {}) as Record<string, string>;
        const gone = Object.entries(marks).filter(([, day]) => day < today).map(([k]) => k);
        if (!member.exists || gone.length === 0) return 0;
        const kept = Object.fromEntries(Object.entries(marks).filter(([k]) => !gone.includes(k)));
        const held = identitiesOf(member.data()!);
        const rest = held.filter((i) => !(i.kind === 'dutyLead' && gone.includes(dutyKey(i.service, i.duty))));
        const ends = Object.values(kept);
        tx.update(ref, {
          ...(rest.length < held.length ? withIdentities(member.data()!, rest) : {}),
          tempDutyLeads: ends.length > 0 ? kept : FieldValue.delete(),
          tempDutyLeadsEnd: ends.length > 0 ? ends.reduce((a, b) => (a < b ? a : b)) : FieldValue.delete(),
        });
        return held.length - rest.length;
      });
    }
  }
  return revoked;
}
