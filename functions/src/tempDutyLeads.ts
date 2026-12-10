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
    // The last day each duty is still on a roster not yet over, whoever put
    // it there; read once, and only when something is to be taken back.
    let planned: Map<string, string> | null = null;
    const plannedDays = async () => {
      if (planned) return planned;
      planned = new Map();
      for (const day of (await church.ref.collection('rosters').where('dateKey', '>=', today).get()).docs) {
        const { type, dateKey, duties } = day.data();
        if (typeof type !== 'string' || typeof dateKey !== 'string' || !Array.isArray(duties)) continue;
        for (const d of duties) {
          if (typeof d?.role !== 'string') continue;
          const key = dutyKey(type, d.role);
          if ((planned.get(key) ?? '') < dateKey) planned.set(key, dateKey);
        }
      }
      return planned;
    };
    const due = await church.ref.collection('members').where('tempDutyLeadsEnd', '<', today).get();
    for (const { ref } of due.docs) {
      const days = await plannedDays();
      revoked += await deps.db.runTransaction(async (tx) => {
        const member = await tx.get(ref);
        const marks = (member.get('tempDutyLeads') ?? {}) as Record<string, string>;
        const over = Object.entries(marks).filter(([, day]) => day < today).map(([k]) => k);
        if (!member.exists || over.length === 0) return 0;
        // A name still on a later day, put there by anyone, is not taken
        // back yet: its note moves to that day.
        const later = over.filter((k) => days.has(k));
        const gone = over.filter((k) => !days.has(k));
        const kept = {
          ...Object.fromEntries(Object.entries(marks).filter(([k]) => !over.includes(k))),
          ...Object.fromEntries(later.map((k) => [k, days.get(k)!])),
        };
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
