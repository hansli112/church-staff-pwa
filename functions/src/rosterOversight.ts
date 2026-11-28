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
 */

const heldRef = (deps: Pick<Deps, 'db'>, cid: string, rosterId: string, uid: string) =>
  deps.db.doc(`heldPushes/${cid}_${rosterId}_${uid}_o`);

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
