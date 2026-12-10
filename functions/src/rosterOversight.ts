import { FieldValue, type DocumentSnapshot } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';

import { isChurchOpen } from './access.js';
import type { Deps } from './common.js';
import { rosterGroups } from './eventRosters.js';
import { familiesOf } from './family.js';
import type { Words } from './languages.js';
import { overseersIn, sees, sightOf, type Sight } from './overseers.js';
import { notifyMembers, type PushDeps } from './push.js';
import { loggable } from './redact.js';
import { diffDuties, fromOlder, NOT_FOUND, type DutyDiff, type RosterChange } from './heldPushes.js';
import { inScope } from './rosterNews.js';
import type { Audience, HeldDay, Pressers, Press } from './rosterNewsQueue.js';
import { duties, dutiesByUid, dutyOfRole, names, groupMembersOn, rosterDay, rosterLink, serviceNames, type GroupMembers } from './rosters.js';
import { dateKeyIn, timeZoneOf } from './timeZones.js';

/**
 * 服事表異動 told to who oversees the day (overseers.ts): one of the two
 * audiences of rosterNewsQueue.ts. Every change made in the app (`via` app
 * or calendar), whoever made it, 沒有聚會 too, is held as the pushes to the
 * people on it are: one for each of them at `heldPushes/{cid}_{rosterId}_{uid}_o`
 * (`role: 'overseer'`), with the whole day as it was before the first
 * change; once the editing settles, each hears in one push what changed on
 * it since, as far as they see it (a duty's 負責人 their duty's lines). Put
 * on and taken off again is no news. Who alone made the changes is not
 * told. One told as the one put on or taken off (or as their 家人) hears
 * that push, and this one apart without the lines of the duties told
 * there: none when no other is left ([overseerHears]). An import, a claim,
 * 安排服事 or a 找人代／交換 taken is told some other way, or not at all:
 * taken as given.
 *
 * 安排服事 (`via: 'plan'`) is told them when someone presses 通知 there
 * (rosterNewsQueue.ts notifyPlanned): until then each day waits at
 * `plannedPushes/{cid}_{rosterId}_o` (`role: 'overseer'`), the day as it
 * was before the first change waiting; then each but who pressed it hears
 * in one push, for all the days, what 通知 told of (a duty's 負責人's: their
 * duties), the lines they see, as above. In quiet hours at 7:00. A push to
 * them that fails is not tried again.
 */

/** One duty's names put on and taken off. */
export type DutyLine = DutyDiff['duties'][number];

/**
 * Of [lines] (the duties' names put on and taken off), what who oversees
 * the day hears (#116f), as 分享成圖片 marks a change: a swap, or someone
 * taken off; not a blank filled in, nor one more beside who was there. So
 * of a duty one name is swapped for each one taken off, in order, and who
 * is put on beyond them is left out; a duty with nobody taken off tells
 * nothing.
 */
export function swapsAndRemovals(lines: DutyLine[]): DutyLine[] {
  return lines.filter((l) => l.removed.length).map((l) => ({ ...l, added: l.added.slice(0, l.removed.length) }));
}

/** A day's change as who oversees it hears of it. */
export interface OverseenChange {
  /** The day's duties as stored, before (the first change waiting) and now. */
  before: unknown;
  now: unknown;
  /** Who is in the 小組 a duty is given to (rosters.ts groupMembersOn). */
  groups: GroupMembers;
  /** Who made the changes ('' the backend): for the whole day, or by duty. */
  by: readonly string[] | Readonly<Record<string, readonly string[]>>;
  /** The duties 通知 told of (rosterNews.ts inScope); all when left out. */
  scope?: unknown;
  /** Who pressed 通知, and for which duties: they know those. */
  pressers?: Pressers;
  /** The day was just marked 沒有聚會. */
  noService?: boolean;
  /** And the day its meeting was moved to (改到別天, #93). */
  movedTo?: string;
}

/** What one overseer hears of a day: its lines, or that it has no meeting; and who made the changes. */
export type Heard = { noService: true; movedTo?: string; by: readonly string[] } | { noService?: false; lines: DutyLine[]; by: readonly string[] };

/** Who was put on or taken off which duties on [day], uid → those duties. */
export function changedOn(day: Pick<OverseenChange, 'before' | 'now' | 'groups'>) {
  const a = dutiesByUid(day.before, day.groups);
  const b = dutiesByUid(day.now, day.groups);
  const out = new Map<string, Set<string>>();
  for (const id of new Set([...a.keys(), ...b.keys()])) {
    const x = a.get(id) ?? [];
    const y = b.get(id) ?? [];
    const roles = [...x.filter((r) => !y.includes(r)), ...y.filter((r) => !x.includes(r))];
    if (roles.length) out.set(id, new Set(roles.map(dutyOfRole)));
  }
  return out;
}

/**
 * What [uid], who sees [sight] of the day, hears of [day]; null for
 * nothing. [families]: of those changed without an account, who hears for
 * them (family.ts familiesOf).
 *
 * The lines they see of the duties 通知 told of, but those they were told
 * of already: as the one put on or taken off (not by their own change),
 * as a 家人 of one, or as who pressed 通知 for them. Nothing when they
 * alone made the changes (of the whole day, or of the lines left), nor 沒有
 * 聚會 when they were told of the day already.
 */
export function overseerHears(
  day: OverseenChange,
  families: ReadonlyMap<string, { to: readonly string[] }>,
  uid: string,
  sight: Sight,
): Heard | null {
  const whole = Array.isArray(day.by) ? (day.by as readonly string[]) : null;
  const byDuty = whole ? null : (day.by as Readonly<Record<string, readonly string[]>>);
  const alone = (by: readonly string[]) => by.length === 1 && by[0] === uid;
  if (whole && alone(whole)) return null;
  const changes = changedOn(day);
  const editing = whole ? whole.includes(uid) : Object.values(byDuty!).some((by) => by.includes(uid));
  const heard = new Set([
    ...(editing ? [] : changes.get(uid) ?? []),
    ...[...changes].flatMap(([id, ds]) => (families.get(id)?.to.includes(uid) ? [...ds] : [])),
  ]);
  // Told 沒有聚會 already, as one on the day.
  if (day.noService) return heard.size ? null : { noService: true, ...(day.movedTo ? { movedTo: day.movedTo } : {}), by: whole ?? [] };
  const told = inScope(day.scope);
  const pressed = day.pressers?.has(uid) ? inScope(day.pressers.get(uid)) : () => false;
  const lines = swapsAndRemovals(
    diffDuties(day.before, day.now).duties.filter((d) => told(d.duty) && sees(sight, d.duty) && !heard.has(d.duty) && !pressed(d.duty)),
  );
  if (!lines.length) return null;
  const by = whole ?? [...new Set(lines.flatMap((d) => byDuty![d.duty] ?? []))];
  return alone(by) ? null : { lines, by };
}

/** The push body of [heard], a day labelled [label]. */
const bodyOf = (w: Words, heard: Heard, label: string, nameOf: (uid: string) => string | undefined) => {
  if (heard.noService) return heard.movedTo ? w.meetingMoved(label, w.dateWithWeekday(heard.movedTo)) : w.noService(label);
  const by = heard.by.map(nameOf).filter((x): x is string => !!x);
  return w.rosterEdited(by, label, heard.lines.map((d) => w.dutyChange(d.duty, d.added, d.removed)));
};

/**
 * Takes [c] into held push [h] as if the day had always been so: news told
 * some other way, or not at all. Only its own names put on and taken off,
 * so a change in the app to the same duty is still told.
 */
async function takeAsGiven(h: DocumentSnapshot, c: RosterChange) {
  const was = duties(h.get('dutiesBefore'));
  const now = duties(c.after);
  const record = (v: unknown) => (v && typeof v === 'object' && !Array.isArray(v) ? (v as Record<string, unknown>) : {});
  const given = [...was];
  for (const { duty, added, removed } of c.duties) {
    const at = given.findIndex((d) => d.role === duty);
    const base = at >= 0 ? given[at] : { role: duty, people: [], uids: {} };
    const after = now.find((d) => d.role === duty);
    const people = [...names(base.people).filter((x) => !removed.includes(x)), ...added.filter((x) => !names(base.people).includes(x))];
    const keep = (m: unknown, from: unknown) => Object.fromEntries(
      people.flatMap((x) => (x in record(m) ? [[x, record(m)[x]]] : x in record(from) ? [[x, record(from)[x]]] : [])),
    );
    const next = { ...base, people, uids: keep(after?.uids, base.uids), groups: keep(after?.groups, base.groups) };
    if (at >= 0) given[at] = next;
    else given.push(next);
  }
  try {
    await h.ref.update({ dutiesBefore: given, noServiceBefore: c.isNoService });
  } catch (e) {
    // Sent meanwhile.
    if ((e as { code?: number }).code !== NOT_FOUND) throw e;
  }
}

/** A kept day's `editedBy`: duty → who changed it there. */
const editorsOf = (v: unknown): Record<string, string[]> =>
  v && typeof v === 'object' && !Array.isArray(v)
    ? Object.fromEntries(Object.entries(v as Record<string, unknown>).map(([k, x]) => [k, names(x)]))
    : {};

/**
 * Keeps [c], a change made in 安排服事, for who oversees the day until
 * 通知 tells of it: the day before the first change waiting, and who
 * changed each duty.
 */
async function planOversight(deps: Pick<Deps, 'db'>, c: RosterChange) {
  if (!c.duties.length || c.serviceId === null) return;
  const ref = deps.db.doc(`plannedPushes/${c.church.id}_${c.rosterId}_o`);
  const by = c.editor?.uid ?? '';
  await deps.db.runTransaction(async (tx) => {
    const p = await tx.get(ref);
    const editedBy = editorsOf(p.get('editedBy'));
    for (const { duty } of c.duties) editedBy[duty] = [...new Set([...(editedBy[duty] ?? []), by])];
    if (!p.exists) {
      tx.create(ref, {
        cid: c.church.id,
        rosterId: c.rosterId,
        role: overseers.role,
        dutiesBefore: c.before ?? [],
        baseAt: c.since,
        dateKey: c.dateKey,
        serviceId: c.serviceId,
        serviceName: c.serviceName,
        editedBy,
        // Set by 通知 in quiet hours: when it goes out.
        sendAt: null,
      });
      return;
    }
    // A change written before the first kept and read after starts from an
    // older version; not once some of it is told (baseAt null).
    const older = fromOlder(p.get('baseAt'), c.since);
    tx.update(ref, { ...(older ? { dutiesBefore: c.before ?? [], baseAt: c.since } : {}), editedBy });
  });
}

/**
 * Tells who oversees them what 通知 told of [entries] (the days of one or
 * several services kept for who oversees them): one push each for all the
 * days, of every service they oversee, of the duties each entry's [press]
 * told of, as they see them ([overseerHears]).
 * What is told is taken from the entries; what is not still waits. A day
 * gone by, or a church no longer open, tells nothing. Returns how many
 * devices it reached.
 */
async function tellDays(deps: PushDeps & Pick<Deps, 'now'>, church: DocumentSnapshot, entries: DocumentSnapshot[], press: (e: DocumentSnapshot) => Press) {
  if (!entries.length) return 0;
  const cid = church.id;
  const [rosters, services] = await Promise.all([
    deps.db.getAll(...entries.map((e) => deps.db.doc(`churches/${cid}/rosters/${e.get('rosterId') as string}`))),
    serviceNames(deps, cid),
  ]);
  const groups = await groupMembersOn(deps, cid, ...rosters.map((r) => r.get('duties')), ...entries.map((e) => e.get('dutiesBefore')));
  const today = dateKeyIn(timeZoneOf(church), deps.now());
  const open = isChurchOpen(church);
  const days = entries
    .map((e, i) => {
      const roster = rosters[i];
      const day = rosterDay(roster, groups);
      const dateKey = day?.dateKey ?? (e.get('dateKey') as string);
      const gone = !open || !!day?.cancelled || (day?.lastDay ?? dateKey) < today;
      const now: unknown = roster.exists ? roster.get('duties') : [];
      const { scope, by: pressers } = press(e);
      const change: OverseenChange = { before: e.get('dutiesBefore'), now, groups, by: editorsOf(e.get('editedBy')), scope, pressers };
      const arranged = inScope(scope);
      const lines = gone ? [] : swapsAndRemovals(diffDuties(change.before, now).duties.filter((d) => arranged(d.duty)));
      return {
        e,
        dateKey,
        now,
        gone,
        lines,
        change,
        scope,
        serviceId: day?.serviceId ?? (e.get('serviceId') as string),
        name: day ? day.name(services) : (e.get('serviceName') as string),
      };
    })
    // By day, and of one day by service: not by how they were read.
    .sort((a, b) => a.dateKey.localeCompare(b.dateKey) || a.serviceId.localeCompare(b.serviceId));
  const told = days.filter((x) => x.lines.length);
  let sent = 0;
  if (told.length) {
    // Who oversees each service, by the duties told of it.
    const overseen = new Map<string, Awaited<ReturnType<typeof overseersIn>>>();
    for (const serviceId of new Set(told.map((x) => x.serviceId))) {
      const of = told.filter((x) => x.serviceId === serviceId);
      overseen.set(serviceId, await overseersIn(deps, cid, { serviceId }, [...new Set(of.flatMap((x) => x.lines.map((l) => l.duty)))]));
    }
    const families = await familiesOf(deps, cid, [...new Set(told.flatMap((x) => [...changedOn(x.change).keys()]))]);
    const editors = [...new Set(told.flatMap((x) => x.lines.flatMap((l) => (x.change.by as Record<string, string[]>)[l.duty] ?? [])).filter(Boolean))];
    const people = editors.length ? await deps.db.getAll(...editors.map((uid) => deps.db.doc(`churches/${cid}/members/${uid}`))) : [];
    const nameOf = new Map(people.map((m) => [m.id, m.get('name') as string | undefined]));
    const title = church.get('name') as string;
    for (const uid of new Set([...overseen.values()].flatMap((m) => [...m.keys()]))) {
      const mine = told.flatMap((x) => {
        const sight = overseen.get(x.serviceId)?.get(uid);
        if (!sight) return [];
        const heard = overseerHears(x.change, families, uid, sight);
        return heard ? [{ x, heard }] : [];
      });
      if (!mine.length) continue;
      const first = mine[0].x;
      try {
        sent += await notifyMembers(deps, cid, [uid], 'rosterOversight', (w) => ({
          title,
          body: mine.map(({ x, heard }) => bodyOf(w, heard, `${w.shortDate(x.dateKey)} ${x.name}`, (e) => nameOf.get(e))).join('\n'),
          link: rosterLink({ dateKey: first.dateKey, serviceId: first.serviceId, event: null }),
        }));
      } catch (e) {
        logger.error('Planned oversight push failed', { cid, uid, error: loggable(e).message });
      }
    }
  }
  for (const x of days) await keepPlanned(deps, x.e, x.gone ? null : x.scope, x.now);
  return sent;
}

/**
 * Keeps of [e] (a day kept for who oversees it) what 通知 of [scope]
 * (null: all of it) did not tell, for the next 通知: those duties as they
 * were told ([told], the day as read), the rest as they were. Changes
 * kept meanwhile still wait. Gone once nothing is left.
 */
async function keepPlanned(deps: Pick<Deps, 'db'>, e: DocumentSnapshot, scope: unknown, told: unknown) {
  await deps.db.runTransaction(async (tx) => {
    const [p, roster] = await Promise.all([
      tx.get(e.ref),
      tx.get(deps.db.doc(`churches/${e.get('cid') as string}/rosters/${e.get('rosterId') as string}`)),
    ]);
    if (!p.exists) return;
    const now = roster.exists ? roster.get('duties') : [];
    const all = !Array.isArray(scope);
    const arranged = inScope(scope);
    const next = [...duties(p.get('dutiesBefore')).filter((d) => !all && !arranged(d.role as string)), ...duties(told).filter((d) => all || arranged(d.role as string))];
    const left = diffDuties(next, now).duties;
    if (!left.length) {
      tx.delete(e.ref);
      return;
    }
    const editedBy = editorsOf(p.get('editedBy'));
    tx.update(e.ref, {
      dutiesBefore: next,
      // Told in part: an older change read late no longer starts it over.
      baseAt: null,
      editedBy: Object.fromEntries(left.map((d) => [d.duty, editedBy[d.duty] ?? []])),
      sendAt: null,
      scope: FieldValue.delete(),
      pressedBy: FieldValue.delete(),
    });
  });
}

export const overseers: Audience = {
  role: 'overseer',
  heldId: (uid) => `${uid}_o`,

  keeps: (c) => ({ base: { dutiesBefore: c.before ?? [], noServiceBefore: c.wasNoService }, created: { groups: c.groups } }),

  /** Holds [c] for who oversees its day, until the editing settles; those held already wait longer. */
  async now(deps, c, q) {
    // Told now: what 通知 tells later leaves it out.
    for (const p of (await q.planned()).values()) await takeAsGiven(p, c);
    const held = await q.held();
    const news = c.duties.length > 0 || c.noService;
    const overseers = news
      ? await overseersIn(deps, c.church.id, { serviceId: c.serviceId, groups: c.groups ?? [] }, c.duties.map((d) => d.duty))
      : new Map();
    for (const uid of new Set([...overseers.keys(), ...held.keys()])) await q.hold(uid);
  },

  async planned(deps, c, q, kept) {
    await planOversight(deps, c);
    kept();
    for (const h of (await q.held()).values()) await takeAsGiven(h, c);
  },

  async given(_deps, c, q) {
    for (const p of (await q.planned()).values()) await takeAsGiven(p, c);
    for (const h of (await q.held()).values()) await takeAsGiven(h, c);
  },

  /** One push for what changed on their days since they were held, the lines they see: a line a day. */
  async tellHeld(deps, church, services, days, take) {
    const cid = church.id;
    const uid = days[0].held.get('uid') as string;
    const taken: HeldDay[] = [];
    for (const d of days) if (await take(d.held)) taken.push(d);
    if (!taken.length || !isChurchOpen(church)) return 0;
    const dutiesNow = (roster: DocumentSnapshot) => (roster.exists ? roster.get('duties') : []);
    const groups = await groupMembersOn(deps, cid, ...taken.flatMap(({ held, roster }) => [dutiesNow(roster), held.get('dutiesBefore')]));
    const today = dateKeyIn(timeZoneOf(church), deps.now());
    const heldDays = taken.flatMap(({ held: h, roster }) => {
      const day = rosterDay(roster, groups);
      const was = {
        dateKey: h.get('dateKey') as string,
        serviceId: h.get('serviceId') as string | null,
        event: h.get('event') as { id: string; title: string } | null,
      };
      const about = day ?? was;
      if (day?.cancelled || (day?.lastDay ?? was.dateKey) < today) return [];
      // Held before #87 says only `group`.
      const heldGroups = (h.get('groups') as string[] | undefined) ?? (h.get('group') ? [h.get('group') as string] : []);
      const noService = roster.get('noService') === true;
      const change: OverseenChange = {
        before: h.get('dutiesBefore'),
        now: dutiesNow(roster),
        groups,
        by: (h.get('by') as string[] | undefined) ?? [],
        noService: noService && h.get('noServiceBefore') !== true,
        ...(noService && typeof roster.get('movedTo') === 'string' ? { movedTo: roster.get('movedTo') as string } : {}),
      };
      return [{
        about,
        name: day ? day.name(services) : (h.get('serviceName') as string),
        of: { serviceId: about.serviceId, groups: roster.exists ? rosterGroups(roster) : heldGroups },
        change,
      }];
    });
    if (!heldDays.length) return 0;
    // Who was told as the one put on or taken off, or as their 家人.
    const families = await familiesOf(deps, cid, [...new Set(heldDays.flatMap((x) => [...changedOn(x.change).keys()]))]);
    const editors = [...new Set(heldDays.flatMap((x) => [...(x.change.by as string[])]).filter(Boolean))];
    const people = await deps.db.getAll(...[...new Set([uid, ...editors])].map((id) => deps.db.doc(`churches/${cid}/members/${id}`)));
    const member = new Map(people.map((m) => [m.id, m]));
    const me = member.get(uid);
    if (!me?.exists) return 0;
    const mine = heldDays
      .flatMap((x) => {
        const sight = sightOf(me.data() ?? {}, x.of);
        const heard = sight && overseerHears(x.change, families, uid, sight);
        return heard ? [{ x, heard }] : [];
      })
      .sort((a, b) => a.x.about.dateKey.localeCompare(b.x.about.dateKey) || a.x.name.localeCompare(b.x.name));
    if (!mine.length) return 0;
    try {
      return await notifyMembers(deps, cid, [uid], 'rosterOversight', (w) => ({
        title: church.get('name') as string,
        body: mine.map(({ x, heard }) => bodyOf(w, heard, `${w.shortDate(x.about.dateKey)} ${x.name}`, (e) => member.get(e)?.get('name') as string | undefined)).join('\n'),
        link: mine.length === 1 ? rosterLink(mine[0].x.about) : '/home',
      }));
    } catch (e) {
      logger.error('Oversight push failed', { cid, uid, error: loggable(e).message });
      return 0;
    }
  },

  /** Every service's days at once, one push each. */
  async tellPlanned(deps, church, entries, press) {
    return tellDays(deps, church, entries, press);
  },

  /** Those not pressed yet with something of [scope] go at 7:00; those pressed tonight already, so far wider. */
  async pressAtNight(deps, _church, entries, scopeOf, by, press) {
    for (const e of entries) {
      if (e.get('sendAt') == null && !(await linesOf(deps, e, scopeOf(e))).length) continue;
      try {
        await press(e, { [`pressedBy.${by}`]: scopeOf(e) });
      } catch (err) {
        // Gone meanwhile: nothing waits.
        if ((err as { code?: number }).code !== NOT_FOUND) throw err;
      }
    }
    return 0;
  },

  failed: { held: 'Held oversight push failed', planned: 'Planned oversight failed' },
};

/** What of [e] (a day kept for who oversees it) 通知 of [scope] tells, as the day is now. */
async function linesOf(deps: Pick<Deps, 'db'>, e: DocumentSnapshot, scope: unknown) {
  const roster = await deps.db.doc(`churches/${e.get('cid') as string}/rosters/${e.get('rosterId') as string}`).get();
  return swapsAndRemovals(diffDuties(e.get('dutiesBefore'), roster.exists ? roster.get('duties') : []).duties.filter((d) => inScope(scope)(d.duty)));
}
