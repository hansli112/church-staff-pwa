import { FieldValue } from 'firebase-admin/firestore';

import { churchAccess } from './access.js';
import { fail, isDateKey, record, type Caller, type Deps } from './common.js';
import { LIMITS, TEXT_LIMITS, withinTextLimit } from './limits.js';
import { dateKeyIn, timeZoneOf } from './timeZones.js';

/**
 * 奉獻統計 (#135): a church that turned it on (`offeringSince` on the
 * church doc) records, for each service, what was given on each of its days:
 * churches/{cid}/offerings/{key}/days/{dateKey}, `amounts` ({categoryId:
 * minor units}), or `none` (這次沒收奉獻), and `confirmedBy`, free text.
 * A rule cannot hide fields, so the amounts are readable only by those
 * who see them (powers.ts seesOffering), and whoever merely fills them in
 * (`offerings/{key}.fillers`) learns only `filled/{dateKey}`, which has no
 * amount. Neither is written by a client: this callable writes both.
 */

const SERVICE = /^service:[A-Za-z0-9_-]{1,64}$/;
const WEEK_DAYS = 7;
const dayMs = (day: string) => Date.parse(`${day}T00:00:00Z`);

export async function fillOffering(deps: Deps, caller: Caller | null, data: unknown) {
  const input = record(data);
  const { key, day, amounts, none, confirmedBy = '', clear } = input;
  if (typeof key !== 'string' || !SERVICE.test(key) || !isDateKey(day)
      || typeof confirmedBy !== 'string' || !withinTextLimit(confirmedBy, TEXT_LIMITS.offeringConfirmedBy)
      || (none !== undefined && none !== true)
      || (clear !== undefined && clear !== true)
      || (clear === true && (amounts !== undefined || none !== undefined || confirmedBy !== ''))
      || (none === true && amounts !== undefined)
      || (clear !== true && none !== true && (typeof amounts !== 'object' || amounts === null || Array.isArray(amounts)))
      || Object.keys(input).some((k) => !['churchId', 'key', 'day', 'amounts', 'none', 'confirmedBy', 'clear'].includes(k))) {
    fail('invalid-argument', 'unknown');
  }
  const { cid, church, powers, member } = await churchAccess(deps, caller, data, 'member');
  if (typeof church.get('offeringSince') !== 'string') fail('failed-precondition', 'unknown');
  const [settings, state] = await Promise.all([
    deps.db.doc(`churches/${cid}/settings/offering`).get(),
    deps.db.doc(`churches/${cid}/offerings/${key}`).get(),
  ]);
  const config = { finance: stringsOf(settings.get('finance')), officeSees: settings.get('officeSees') === true };
  if (!powers.writesOffering(config, stringsOf(state.get('fillers')))) fail('permission-denied', 'permissionDenied');
  if (!powers.seesOffering(config)) {
    // A filler fills this week's: not a day to come, not one over a week ago.
    const today = dateKeyIn(timeZoneOf(church), deps.now());
    const age = (dayMs(today) - dayMs(day as string)) / 86400e3;
    if (age < 0 || age >= WEEK_DAYS) fail('permission-denied', 'permissionDenied');
  }
  const days = deps.db.doc(`churches/${cid}/offerings/${key}/days/${day}`);
  const filled = deps.db.doc(`churches/${cid}/offerings/${key}/filled/${day}`);
  if (clear === true) {
    await Promise.all([days.delete(), filled.delete()]);
    return {};
  }
  const by = { by: member.id, updatedAt: FieldValue.serverTimestamp() };
  if (none === true) {
    await Promise.all([
      days.set({ none: true, amounts: {}, confirmedBy, ...by }),
      filled.set({ none: true, by: member.id, at: FieldValue.serverTimestamp() }),
    ]);
    return {};
  }
  const ids = new Set(((settings.get('categories') as { id: string }[] | undefined) ?? []).map((c) => c.id));
  // A category deleted since keeps its old amounts, so a kept one is not rejected here for being gone
  // only when the day already had it.
  const was = (await days.get()).get('amounts') as Record<string, number> | undefined;
  const given = amounts as Record<string, unknown>;
  const clean: Record<string, number> = {};
  for (const [id, v] of Object.entries(given)) {
    if (!ids.has(id) && !(was && id in was)) fail('invalid-argument', 'unknown');
    if (typeof v !== 'number' || !Number.isInteger(v) || v < 0 || v > LIMITS.offeringAmount) fail('invalid-argument', 'unknown');
    if (v > 0) clean[id] = v;
  }
  await Promise.all([
    days.set({ amounts: clean, none: false, confirmedBy, ...by }),
    filled.set({ none: false, by: member.id, at: FieldValue.serverTimestamp() }),
  ]);
  return {};
}

const stringsOf = (v: unknown): string[] => (Array.isArray(v) ? v.filter((x): x is string => typeof x === 'string') : []);
