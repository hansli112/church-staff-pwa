import { FieldValue, Timestamp, type DocumentSnapshot } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';

import { isChurchOpen } from './access.js';
import type { Deps } from './common.js';
import { familiesOf } from './family.js';
import type { Words } from './languages.js';
import { overseersIn, sees, sightOf } from './overseers.js';
import { notifyMembers, type PushDeps } from './push.js';
import { loggable } from './redact.js';
import {
  diffDuties,
  earlier,
  FAILED_PRECONDITION,
  firstAtOf,
  NOT_FOUND,
  OVERSEER,
  sendTime,
  soleEditor,
  type RosterChange,
} from './heldPushes.js';
import { tellsOf } from './rosterNews.js';
import { duties, dutiesByUid, dutyOfRole, names, groupMembersOn, rosterDay, rosterLink, serviceNames } from './rosters.js';
import { dateKeyIn, timeZoneOf } from './timeZones.js';

/**
 * 服事表異動 told to who oversees the day (overseers.ts): every change made
 * in the app (`via` app or calendar), whoever made it, 沒有聚會 too. Held
 * as the pushes to the people on it are (rosterChange.ts): one for each of
 * them at `heldPushes/{cid}_{rosterId}_{uid}_o` (`role: 'overseer'`), with
 * the whole day as it was before the first change; once the editing
 * settles, each hears in one push what changed on it since, as far as they
 * see it (a duty's 負責人 their duty's lines). Put on and taken off again is
 * no news. Who alone made the changes is not told. One told as the one put
 * on or taken off (or as their 家人) hears that push, and this one apart
 * without the lines of the duties told there: none when no other is left.
 * An import, a claim, 安排服事 or a 找人代／交換 taken is told some other
 * way, or not at all: taken as given.
 *
 * 安排服事 (`via: 'plan'`) is told them when someone presses 通知 there
 * (rosterChange.ts notifyPlanned): until then each day waits at
 * `plannedPushes/{cid}_{rosterId}_o` (`role: 'overseer'`), the day as it
 * was before the first change waiting; then each but who pressed it hears
 * in one push, for all the days, what 通知 told of (a duty's 負責人's: their
 * duties), the lines they see, as above. In quiet hours at 7:00.
 */

const heldRef = (deps: Pick<Deps, 'db'>, cid: string, rosterId: string, uid: string) =>
  deps.db.doc(`heldPushes/${cid}_${rosterId}_${uid}_o`);

const plannedRef = (deps: Pick<Deps, 'db'>, cid: string, rosterId: string) => deps.db.doc(`plannedPushes/${cid}_${rosterId}_o`);

/** The pushes held for [c]'s overseers, by uid. */
async function heldFor(deps: Pick<Deps, 'db'>, c: RosterChange) {
  const q = await deps.db
    .collection('heldPushes')
    .where('cid', '==', c.church.id)
    .where('rosterId', '==', c.rosterId)
    .where('role', '==', OVERSEER)
    .get();
  return new Map(q.docs.map((d) => [d.get('uid') as string, d]));
}

/**
 * Holds [c] for who oversees its day, until the editing settles; those
 * held already wait longer. Sends nothing itself: returns 0.
 */
export async function overseeRosterChange(deps: PushDeps & Pick<Deps, 'now'>, c: RosterChange) {
  const tells = tellsOf(c.via);
  if (tells === 'nobody') return 0;
  // Told the usual way, or not at all: what 通知 tells later leaves it out.
  if (tells !== 'planned') {
    const p = await plannedRef(deps, c.church.id, c.rosterId).get();
    if (p.exists) await takeAsGiven(p, c);
  }
  const held = await heldFor(deps, c);
  if (tells !== 'now') {
    for (const h of held.values()) await takeAsGiven(h, c);
    return 0;
  }
  const news = c.duties.length > 0 || c.noService;
  const overseers = news
    ? await overseersIn(deps, c.church.id, { serviceId: c.serviceId, group: c.group }, c.duties.map((d) => d.duty))
    : new Map();
  for (const uid of new Set([...overseers.keys(), ...held.keys()])) await hold(deps, c, uid);
  return 0;
}

/** [uid]'s held push of [c]'s day: the day before the first change, so later ones add up. */
async function hold(deps: PushDeps & Pick<Deps, 'now'>, c: RosterChange, uid: string) {
  const ref = heldRef(deps, c.church.id, c.rosterId, uid);
  const now = deps.now();
  const timeZone = timeZoneOf(c.church);
  const by = c.editor?.uid ?? '';
  await deps.db.runTransaction(async (tx) => {
    const h = await tx.get(ref);
    if (!h.exists) {
      tx.create(ref, {
        cid: c.church.id,
        rosterId: c.rosterId,
        uid,
        role: OVERSEER,
        dutiesBefore: c.before ?? [],
        noServiceBefore: c.wasNoService,
        dateKey: c.movedFrom ?? c.dateKey,
        serviceId: c.serviceId,
        serviceName: c.serviceName,
        event: c.event,
        group: c.group,
        baseAt: c.since,
        firstAt: now,
        lastAt: now,
        sendAt: sendTime(timeZone, now, now),
        by: [by],
      });
      return;
    }
    // A change written before the first held and read after starts from an older version.
    const baseAt = h.get('baseAt');
    const older = baseAt instanceof Timestamp && c.since !== null && earlier(c.since, baseAt);
    const firstAt = firstAtOf(h, now);
    tx.update(ref, {
      ...(older ? { dutiesBefore: c.before ?? [], noServiceBefore: c.wasNoService, baseAt: c.since } : {}),
      firstAt,
      lastAt: now,
      sendAt: sendTime(timeZone, firstAt, now),
      by: FieldValue.arrayUnion(by),
    });
  });
}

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

/** Who was put on or taken off which duties between [a] and [b] (dutiesByUid's), uid → those duties. */
function changedIn(a: Map<string, string[]>, b: Map<string, string[]>) {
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
 * Sends [held], the due pushes of one roster day held for its overseers:
 * each what changed on the day since it was held, the lines they see. A
 * day that has passed, a cancelled event, or a church no longer open tells
 * nothing. Returns how many devices it reached.
 */
export async function sendOversight(deps: PushDeps & Pick<Deps, 'now'>, held: DocumentSnapshot[]) {
  const first = held[0];
  const cid = first.get('cid') as string;
  const [church, roster, services] = await Promise.all([
    deps.db.doc(`churches/${cid}`).get(),
    deps.db.doc(`churches/${cid}/rosters/${first.get('rosterId') as string}`).get(),
    serviceNames(deps, cid),
  ]);
  const taken: DocumentSnapshot[] = [];
  for (const h of held) {
    // Taken as it was read: one a change has just held longer waits for it.
    try {
      await h.ref.delete({ lastUpdateTime: h.updateTime });
      taken.push(h);
    } catch (e) {
      if ((e as { code?: number }).code !== FAILED_PRECONDITION) throw e;
    }
  }
  const nowDuties = roster.exists ? roster.get('duties') : [];
  const groups = await groupMembersOn(deps, cid, nowDuties, ...taken.map((h) => h.get('dutiesBefore')));
  const day = rosterDay(roster, groups);
  const was = {
    dateKey: first.get('dateKey') as string,
    serviceId: first.get('serviceId') as string | null,
    event: first.get('event') as { id: string; title: string } | null,
  };
  const about = day ?? was;
  const lastDay = day?.lastDay ?? was.dateKey;
  if (!taken.length || !isChurchOpen(church) || day?.cancelled || lastDay < dateKeyIn(timeZoneOf(church), deps.now())) return 0;
  const name = day ? day.name(services) : (first.get('serviceName') as string);
  const of = { serviceId: about.serviceId, group: roster.exists ? ((roster.get('group') as string | undefined) ?? '') : (first.get('group') as string | null) };
  const title = church.get('name') as string;
  const link = rosterLink(about);
  const label = (w: Words) => `${w.shortDate(about.dateKey)} ${name}`;
  const noService = roster.get('noService') === true;

  // Who was told as the one put on or taken off, or as their 家人.
  const holders = dutiesByUid(nowDuties, groups);
  const changed = new Map(taken.map((h) => [h.id, changedIn(dutiesByUid(h.get('dutiesBefore'), groups), holders)]));
  const families = await familiesOf(deps, cid, [...new Set([...changed.values()].flatMap((s) => [...s.keys()]))]);
  const editors = [...new Set(taken.flatMap((h) => (h.get('by') as string[] | undefined) ?? []).filter(Boolean))];
  const people = await deps.db.getAll(
    ...[...new Set([...taken.map((h) => h.get('uid') as string), ...editors])].map((uid) => deps.db.doc(`churches/${cid}/members/${uid}`)),
  );
  const member = new Map(people.map((m) => [m.id, m]));

  let sent = 0;
  for (const h of taken) {
    const uid = h.get('uid') as string;
    const m = member.get(uid);
    const sight = m?.exists ? sightOf(m.data() ?? {}, of) : null;
    if (!sight || soleEditor(h) === uid) continue;
    const changes = changed.get(h.id)!;
    // Their own change of themself is not told them (rosterChange.ts absorbs it).
    const editing = ((h.get('by') as string[] | undefined) ?? []).includes(uid);
    // The duties they were told of as the one put on or taken off, or as a 家人 of one: not again here.
    const told = new Set([
      ...(editing ? [] : changes.get(uid) ?? []),
      ...[...changes].flatMap(([id, ds]) => (families.get(id)?.to.includes(uid) ? [...ds] : [])),
    ]);
    const marked = noService && h.get('noServiceBefore') !== true;
    // Told 沒有聚會 already, as one on the day.
    if (marked && told.size) continue;
    const lines = diffDuties(h.get('dutiesBefore'), nowDuties).duties.filter((d) => sees(sight, d.duty) && !told.has(d.duty));
    if (!marked && !lines.length) continue;
    const by = ((h.get('by') as string[] | undefined) ?? [])
      .map((e) => member.get(e)?.get('name') as string | undefined)
      .filter((x): x is string => !!x);
    try {
      sent += await notifyMembers(deps, cid, [uid], 'rosterOversight', (w) => ({
        title,
        body: marked
          ? w.noService(label(w))
          : w.rosterEdited(by, label(w), lines.map((d) => w.dutyChange(d.duty, d.added, d.removed))),
        link,
      }));
    } catch (e) {
      logger.error('Oversight push failed', { cid, uid, error: loggable(e).message });
    }
  }
  return sent;
}

/** Who pressed 通知 for a day kept for who oversees it, uid → the duties it told of (null: all). */
export type Pressers = Map<string, string[] | null>;

/** Which duties 通知 tells of: those in [scope], or all of them (null). */
const inScope = (scope: unknown) => (duty: string) => !Array.isArray(scope) || scope.includes(duty);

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
export async function planOversight(deps: Pick<Deps, 'db'>, c: RosterChange) {
  if (!c.duties.length || c.serviceId === null) return;
  const ref = plannedRef(deps, c.church.id, c.rosterId);
  const by = c.editor?.uid ?? '';
  await deps.db.runTransaction(async (tx) => {
    const p = await tx.get(ref);
    const editedBy = editorsOf(p.get('editedBy'));
    for (const { duty } of c.duties) editedBy[duty] = [...new Set([...(editedBy[duty] ?? []), by])];
    if (!p.exists) {
      tx.create(ref, {
        cid: c.church.id,
        rosterId: c.rosterId,
        role: OVERSEER,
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
    const baseAt = p.get('baseAt');
    const older = baseAt instanceof Timestamp && c.since !== null && earlier(c.since, baseAt);
    tx.update(ref, { ...(older ? { dutiesBefore: c.before ?? [], baseAt: c.since } : {}), editedBy });
  });
}

/** What of [e] (a day kept for who oversees it) 通知 of [scope] tells, as the day is now. */
async function linesOf(deps: Pick<Deps, 'db'>, e: DocumentSnapshot, scope: unknown) {
  const roster = await deps.db.doc(`churches/${e.get('cid') as string}/rosters/${e.get('rosterId') as string}`).get();
  return diffDuties(e.get('dutiesBefore'), roster.exists ? roster.get('duties') : []).duties.filter((d) => inScope(scope)(d.duty));
}

/**
 * 通知 pressed by [by] in quiet hours, of [scope] ('s duties; null all):
 * those of [entries] (the service's days kept for who oversees them) with
 * something of it go at [until]; those pressed tonight already, so far
 * wider.
 */
export async function holdPlannedOversight(deps: Pick<Deps, 'db'>, entries: DocumentSnapshot[], scope: string[] | null, by: string, until: Date) {
  for (const e of entries) {
    const pressed = e.get('sendAt') != null;
    if (!pressed && !(await linesOf(deps, e, scope)).length) continue;
    const was = e.get('scope') as string[] | null | undefined;
    const wider = !Array.isArray(was) || scope === null ? null : [...new Set([...was, ...scope])];
    try {
      await e.ref.update({
        ...(pressed ? { scope: wider } : { sendAt: until, scope }),
        [`pressedBy.${by}`]: scope,
      });
    } catch (err) {
      // Gone meanwhile: nothing waits.
      if ((err as { code?: number }).code !== NOT_FOUND) throw err;
    }
  }
}

/** Who pressed 通知 for [e] in quiet hours (`pressedBy`). */
export function pressersOf(e: DocumentSnapshot): Pressers {
  const v = e.get('pressedBy');
  if (!v || typeof v !== 'object' || Array.isArray(v)) return new Map();
  return new Map(Object.entries(v as Record<string, unknown>).map(([uid, s]) => [uid, Array.isArray(s) ? names(s) : null]));
}

/**
 * Tells who oversees them what 通知 told of [entries] (one service's days
 * kept for who oversees them): one push each for all the days, of the
 * duties of each entry's [scopeOf], as they see them; not the duties one
 * pressed it for ([pressersOf]), nor those one alone changed. One put on or
 * taken off (or whose 家人 was) hears that by 通知, and not the line again.
 * What is told is taken from the entries; what is not still waits. A day
 * gone by, or a church no longer open, tells nothing. As the held ones
 * (sendOversight), a push that fails is not tried again. Returns how many
 * devices it reached.
 */
export async function sendPlannedOversight(
  deps: PushDeps & Pick<Deps, 'now'>,
  church: DocumentSnapshot,
  entries: DocumentSnapshot[],
  scopeOf: (e: DocumentSnapshot) => unknown,
  pressersOf: (e: DocumentSnapshot) => Pressers,
) {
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
      const arranged = inScope(scopeOf(e));
      const lines = gone ? [] : diffDuties(e.get('dutiesBefore'), now).duties.filter((d) => arranged(d.duty));
      return {
        e,
        dateKey,
        now,
        gone,
        lines,
        serviceId: day?.serviceId ?? (e.get('serviceId') as string),
        name: day ? day.name(services) : (e.get('serviceName') as string),
        changed: changedIn(dutiesByUid(e.get('dutiesBefore'), groups), dutiesByUid(now, groups)),
        editedBy: editorsOf(e.get('editedBy')),
        pressers: pressersOf(e),
      };
    })
    .sort((a, b) => a.dateKey.localeCompare(b.dateKey));
  const told = days.filter((x) => x.lines.length);
  let sent = 0;
  if (told.length) {
    const overseers = await overseersIn(deps, cid, { serviceId: told[0].serviceId }, [...new Set(told.flatMap((x) => x.lines.map((l) => l.duty)))]);
    const families = await familiesOf(deps, cid, [...new Set(told.flatMap((x) => [...x.changed.keys()]))]);
    const editors = [...new Set(told.flatMap((x) => x.lines.flatMap((l) => x.editedBy[l.duty] ?? [])).filter(Boolean))];
    const people = editors.length ? await deps.db.getAll(...editors.map((uid) => deps.db.doc(`churches/${cid}/members/${uid}`))) : [];
    const nameOf = new Map(people.map((m) => [m.id, m.get('name') as string | undefined]));
    const title = church.get('name') as string;
    for (const [uid, sight] of overseers) {
      const mine = told.flatMap((x) => {
        const editing = Object.values(x.editedBy).some((by) => by.includes(uid));
        // Told by 通知 as the one put on or taken off (not their own change), or as a 家人 of one.
        const heard = new Set([
          ...(editing ? [] : x.changed.get(uid) ?? []),
          ...[...x.changed].flatMap(([id, ds]) => (families.get(id)?.to.includes(uid) ? [...ds] : [])),
        ]);
        const pressed = x.pressers.has(uid) ? inScope(x.pressers.get(uid)) : () => false;
        const seen = x.lines.filter((d) => sees(sight, d.duty) && !heard.has(d.duty) && !pressed(d.duty));
        const by = [...new Set(seen.flatMap((d) => x.editedBy[d.duty] ?? []))];
        // Who alone made those changes knows them.
        if (!seen.length || (by.length === 1 && by[0] === uid)) return [];
        return [{ x, lines: seen, by: by.map((e) => nameOf.get(e)).filter((n): n is string => !!n) }];
      });
      if (!mine.length) continue;
      const first = mine[0].x;
      try {
        sent += await notifyMembers(deps, cid, [uid], 'rosterOversight', (w) => ({
          title,
          body: mine
            .map(({ x, lines, by }) => w.rosterEdited(by, `${w.shortDate(x.dateKey)} ${x.name}`, lines.map((d) => w.dutyChange(d.duty, d.added, d.removed))))
            .join('\n'),
          link: rosterLink({ dateKey: first.dateKey, serviceId: first.serviceId, event: null }),
        }));
      } catch (e) {
        logger.error('Planned oversight push failed', { cid, uid, error: loggable(e).message });
      }
    }
  }
  for (const x of days) await keepPlannedOversight(deps, x.e, x.gone ? null : scopeOf(x.e), x.now);
  return sent;
}

/**
 * Keeps of [e] (a day kept for who oversees it) what 通知 of [scope]
 * (null: all of it) did not tell, for the next 通知: those duties as they
 * were told ([told], the day as read), the rest as they were. Changes
 * kept meanwhile still wait. Gone once nothing is left.
 */
async function keepPlannedOversight(deps: Pick<Deps, 'db'>, e: DocumentSnapshot, scope: unknown, told: unknown) {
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
