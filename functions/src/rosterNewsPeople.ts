import { FieldValue, type DocumentSnapshot } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions/v2';

import { isChurchOpen } from './access.js';
import type { Deps } from './common.js';
import { familiesOf, notifyAbout } from './family.js';
import { ALREADY_EXISTS, NOT_FOUND, type RosterChange } from './heldPushes.js';
import type { Words } from './languages.js';
import type { PushDeps } from './push.js';
import { loggable } from './redact.js';
import { inScope, plannedAfter, plannedTold } from './rosterNews.js';
import type { Audience, Queue } from './rosterNewsQueue.js';
import { groupMembersOn, groupNamesIn, rosterDay, rosterLink, serviceNames, shownDuties, type RosterDay } from './rosters.js';
import { dateKeyIn, timeZoneOf } from './timeZones.js';

/**
 * 服事表異動 as the people put on or taken off a duty hear it: one of the
 * two audiences of rosterNewsQueue.ts. A held push
 * (`heldPushes/{cid}_{rosterId}_{uid}`) keeps what they had on the day
 * before the first change held (`roles`); once the editing settles each
 * hears in one push for the day what changed for them since: put on and
 * taken off again is no news, nor are their own edits or an import. A push
 * and its line in the 通知列表 go out together, so the list never shows a
 * change the push then takes back. Of one without an account, their 家人
 * hear (family.ts).
 *
 * 安排服事 (#90): a change made there waits at
 * `plannedPushes/{cid}_{rosterId}_{uid}` for 通知同工, and then each person
 * hears in one push what changed for them on all its days. One that fails
 * still waits, all of it, for the next 通知.
 */

/** What one person hears about one roster day, a push each. */
interface News {
  /** An event's roster moved to this day. */
  movedTo: string | null;
  added: string[];
  removed: string[];
  /** Taken off as the day has no meeting (沒有聚會). */
  noService?: boolean;
  /** And the day its meeting was moved to (改到別天, #93). */
  meetingTo?: string;
}

/** The roster day a push is about: its church, its link, how it reads. */
interface PushDay {
  cid: string;
  title: string;
  link: string;
  dateKey: string;
  name: string;
  event: { id: string; title: string } | null;
}

function pushDay(church: DocumentSnapshot, day: Pick<RosterDay, 'dateKey' | 'serviceId' | 'event'>, name: string): PushDay {
  return {
    cid: church.id,
    title: church.get('name') as string,
    link: rosterLink(day),
    dateKey: day.dateKey,
    name,
    event: day.event,
  };
}

/** One day of what [uid] hears in one push: [news] of [day], and [except], who alone made the changes. */
interface Told {
  day: PushDay;
  news: News;
  except?: string;
}

/**
 * Tells [uid] their news of [days] in one push; of one without an account,
 * their 家人 (family.ts), but [Told.except], who made the changes. One news
 * alone reads as it always did (you were put on, taken off); more are a
 * line a day. The push opens a day: the earliest they were put on, else the
 * earliest they were taken off, else the earliest ([days] come by date).
 */
async function tell(deps: PushDeps, cid: string, uid: string, days: Told[]) {
  if (!days.length) return 0;
  const family = (await familiesOf(deps, cid, [uid])).get(uid) ?? null;
  const names = await groupNamesIn(deps, cid, days.flatMap(({ news }) => [...news.added, ...news.removed]));
  const label = (w: Words, day: PushDay) => `${w.shortDate(day.dateKey)} ${day.name}`;
  // What each says: eventMoved, then what was put on, then what was taken off.
  const parts = (t: Told) => {
    const { day, news } = t;
    // [alone]: how it reads when it is all there is; none when it is a line of its own only.
    const out: { alone?: (w: Words, who: string | null) => string; line: (w: Words) => string }[] = [];
    if (news.movedTo && day.event) {
      const { title } = day.event;
      const say = (w: Words) => w.eventMoved(title, w.dateWithWeekday(news.movedTo!));
      out.push({ alone: say, line: say });
    }
    const added = (w: Words) => shownDuties(w, news.added, names);
    const removed = (w: Words) => shownDuties(w, news.removed, names);
    if (news.added.length) {
      // Put on and taken off on one day are one line.
      const both = news.removed.length > 0 && !news.noService;
      out.push({
        ...(both ? {} : { alone: (w: Words, who: string | null) => (who ? w.familyPutOn(who, label(w, day), added(w)) : w.putOn(label(w, day), added(w))) }),
        line: (w) => w.changeLine(label(w, day), added(w), both ? removed(w) : []),
      });
    }
    if (news.removed.length && news.noService && news.meetingTo) {
      const to = news.meetingTo;
      const say = (w: Words) => w.meetingMoved(label(w, day), w.dateWithWeekday(to));
      out.push({ alone: say, line: say });
    } else if (news.removed.length && news.noService) {
      const say = (w: Words) => w.noService(label(w, day));
      out.push({ alone: say, line: say });
    } else if (news.removed.length && !news.added.length) {
      out.push({
        alone: (w, who) => (who ? w.familyTakenOff(who, label(w, day), removed(w)) : w.takenOff(label(w, day), removed(w))),
        line: (w) => w.changeLine(label(w, day), [], removed(w)),
      });
    }
    return out;
  };
  // Those who made the changes are not told of them: a push each by who, but only when that is one of those told
  // (themself or a family); another's edits are one push with the rest.
  const byExcept = new Map<string | undefined, Told[]>();
  for (const t of days) {
    const key = t.except !== undefined && (t.except === uid || family?.to.includes(t.except)) ? t.except : undefined;
    byExcept.set(key, [...(byExcept.get(key) ?? []), t]);
  }
  let sent = 0;
  for (const [except, mine] of byExcept) {
    const all = mine.map((t) => ({ t, parts: parts(t) })).filter(({ parts: p }) => p.length);
    if (!all.length) continue;
    const alone = all.length === 1 && all[0].parts.length === 1 ? all[0].parts[0].alone : undefined;
    const lines = (w: Words) => all.flatMap(({ parts: p }) => p.map((x) => x.line(w)));
    const body = (w: Words, who: string | null) => (alone ? alone(w, who) : who ? w.familyRosterChanged(who, lines(w)) : w.rosterChanged(lines(w)));
    const first = all[0].t.day;
    const { link } = (all.find(({ t }) => t.news.added.length) ?? all.find(({ t }) => t.news.removed.length) ?? all[0]).t.day;
    sent += await notifyAbout(deps, cid, uid, 'rosterChange', (w, who) => ({ title: first.title, body: body(w, who), link }), except, family);
  }
  return sent;
}

/**
 * [uid]'s news since push [h] was held: from what they had then to [now], on
 * [dateKey]; [noService] when the day has no meeting now, [meetingTo] the
 * day its meeting moved to.
 */
function newsSince(h: DocumentSnapshot, now: string[], dateKey: string, event: boolean, noService = false, meetingTo?: string): News {
  const before = (h.get('roles') as string[] | undefined) ?? [];
  return {
    movedTo: event && dateKey !== h.get('dateKey') ? dateKey : null,
    added: now.filter((r) => !before.includes(r)),
    removed: before.filter((r) => !now.includes(r)),
    noService,
    ...(noService && meetingTo ? { meetingTo } : {}),
  };
}

/** Who alone made the changes held in [h], if a person did; their 家人 are not told of them. */
function soleEditor(h: DocumentSnapshot) {
  const by = h.get('by');
  return Array.isArray(by) && by.length === 1 && typeof by[0] === 'string' && by[0] ? by[0] : undefined;
}

/**
 * Takes [uid]'s part of [c] into held push [h] as if it had always been so:
 * a change they are not to hear about (their own, or an import's).
 */
async function absorb(h: DocumentSnapshot, c: RosterChange, uid: string) {
  const roles = (h.get('roles') as string[] | undefined) ?? [];
  const off = c.removed.get(uid) ?? [];
  const on = c.added.get(uid) ?? [];
  try {
    await h.ref.update({ roles: [...roles.filter((r) => !off.includes(r)), ...on.filter((r) => !roles.includes(r))] });
  } catch (e) {
    // Sent meanwhile.
    if ((e as { code?: number }).code !== NOT_FOUND) throw e;
  }
}

/**
 * Keeps planned push [p] as what still waits once [c] reaches [uid]: [told]
 * when it does some other way (rosterNews.ts plannedAfter). Gone once they
 * have on the day what they had before, so the button greys with nothing
 * to tell.
 */
async function settlePlanned(p: DocumentSnapshot, c: RosterChange, uid: string, told: boolean) {
  const roles = plannedAfter(
    (p.get('roles') as string[] | undefined) ?? [],
    c.previously.get(uid) ?? [],
    c.holders.get(uid) ?? [],
    told,
  );
  return roles === null ? p.ref.delete() : p.ref.update({ roles });
}

/**
 * Holds a push for each person put on or taken off a duty, until the
 * editing settles; one already held for them waits longer and tells this
 * as well. The editor is not told about their own change. An event's
 * roster moved to another day tells everyone on it. (One cancelled with
 * its event never gets here: see rosterChange.ts readRosterChange.)
 */
async function now(_deps: PushDeps, c: RosterChange, q: Queue) {
  const news = new Set([...c.added.keys(), ...c.removed.keys(), ...(c.event && c.movedFrom ? c.holders.keys() : [])]);

  // Told (once it settles), or the editor's own: what 通知同工 tells later leaves it out.
  for (const [uid, p] of await q.planned()) {
    if (news.has(uid) || uid === c.editor?.uid) await settlePlanned(p, c, uid, true);
  }
  const held = await q.held();
  if (c.editor) {
    news.delete(c.editor.uid);
    const own = held.get(c.editor.uid);
    if (own) await absorb(own, c, c.editor.uid);
  }
  for (const uid of news) await q.hold(uid);
  // The day is still being edited: the pushes held for it wait as well.
  for (const [uid, h] of held) {
    if (!news.has(uid)) await q.wait(h);
  }
}

/**
 * A change made in 安排服事: told to nobody yet. Each person put on or
 * taken off, but the editor, keeps what they had on the day before the
 * first such change, for 通知同工. A push held until the editing settles
 * tells only of what came before it.
 */
async function planned(deps: PushDeps, c: RosterChange, q: Queue, kept: () => void) {
  const uids = new Set([...c.added.keys(), ...c.removed.keys()]);
  // One of the 同工 without an account yet has no member to tell, but
  // maybe a family.
  if (uids.size) {
    const them = await deps.db.getAll(...[...uids].map((uid) => deps.db.doc(`churches/${c.church.id}/members/${uid}`)));
    const without = them.filter((m) => !m.exists).map((m) => m.id);
    const families = without.length ? await familiesOf(deps, c.church.id, without) : new Map();
    for (const id of without) if (!families.has(id)) uids.delete(id);
  }
  for (const [uid, h] of await q.held()) if (uids.has(uid)) await absorb(h, c, uid);
  const waiting = await q.planned();
  if (c.editor) {
    uids.delete(c.editor.uid);
    const own = waiting.get(c.editor.uid);
    if (own) await settlePlanned(own, c, c.editor.uid, true);
  }
  for (const uid of uids) {
    // Already waiting: on and off again leaves nothing to tell.
    const p = waiting.get(uid);
    if (p) {
      await settlePlanned(p, c, uid, false);
      continue;
    }
    const roles = plannedAfter(null, c.previously.get(uid) ?? [], c.holders.get(uid) ?? [], false);
    if (roles === null) continue;
    try {
      await deps.db.doc(`plannedPushes/${c.church.id}_${c.rosterId}_${uid}`).create({
        cid: c.church.id,
        rosterId: c.rosterId,
        uid,
        roles,
        dateKey: c.dateKey,
        serviceId: c.serviceId,
        serviceName: c.serviceName,
        // Set by 通知同工 in quiet hours: when it goes out.
        sendAt: null,
      });
    } catch (e) {
      if ((e as { code?: number }).code !== ALREADY_EXISTS) throw e;
    }
  }
  kept();
}

/** An import (or its undo) announces nothing: held and planned pushes take it as given. */
async function given(_deps: PushDeps, c: RosterChange, q: Queue) {
  for (const [uid, h] of await q.held()) await absorb(h, c, uid);
  for (const [uid, p] of await q.planned()) await settlePlanned(p, c, uid, true);
}

/**
 * [entries] (plannedPushes of [church]) as the days are now: for each, what
 * 通知 by [scopeOf] tells (rosterNews.ts plannedTold), or null for a day
 * gone by or cancelled.
 */
export async function readPlanned(
  deps: Pick<Deps, 'db' | 'now'>,
  church: DocumentSnapshot,
  entries: DocumentSnapshot[],
  scopeOf: (e: DocumentSnapshot) => unknown,
) {
  const cid = church.id;
  const today = dateKeyIn(timeZoneOf(church), deps.now());
  const rosters = new Map<string, DocumentSnapshot>();
  for (const id of new Set(entries.map((e) => e.get('rosterId') as string))) {
    rosters.set(id, await deps.db.doc(`churches/${cid}/rosters/${id}`).get());
  }
  const groups = await groupMembersOn(deps, cid, ...[...rosters.values()].map((r) => r.get('duties')));
  return entries.map((e) => {
    const uid = e.get('uid') as string;
    const day = rosterDay(rosters.get(e.get('rosterId') as string), groups);
    const dateKey = day?.dateKey ?? (e.get('dateKey') as string);
    const gone = day?.cancelled || (day?.lastDay ?? dateKey) < today;
    const roles = (e.get('roles') as string[] | undefined) ?? [];
    return { e, uid, day, dateKey, told: gone ? null : plannedTold(roles, day?.holders.get(uid) ?? [], inScope(scopeOf(e))) };
  });
}

/** Keeps of planned push [e] what still waits ([next]), for anyone's 通知; gone when nothing does. */
async function keepPlanned(e: DocumentSnapshot, next: string[] | null) {
  try {
    await (next === null ? e.ref.delete() : e.ref.update({ roles: next, sendAt: null, by: FieldValue.delete(), scope: FieldValue.delete() }));
  } catch (err) {
    // Gone meanwhile (settlePlanned): nothing waits.
    if ((err as { code?: number }).code !== NOT_FOUND) throw err;
  }
}

export const people: Audience = {
  heldId: (uid) => uid,

  keeps(c, uid) {
    // Taken off as the day was marked 沒有聚會: told so, if it still is.
    const off = c.noService && c.removed.has(uid);
    return { base: { roles: c.previously.get(uid) ?? [] }, created: { noService: off }, updated: off ? { noService: true } : {} };
  },

  now,
  planned,
  given,

  /**
   * One push for what changed for the person on their [days]: on each the
   * difference between what they had then and have now. A day that has
   * passed, a cancelled event, or a church no longer open tells nothing.
   */
  async tellHeld(deps, church, services, days, take) {
    const cid = church.id;
    const uid = days[0].held.get('uid') as string;
    const open = isChurchOpen(church);
    const today = dateKeyIn(timeZoneOf(church), deps.now());
    const groups = await groupMembersOn(deps, cid, ...days.map(({ roster }) => roster.get('duties')));
    const told: Told[] = [];
    for (const { held: h, roster } of days) {
      if (!(await take(h)) || !open) continue;
      try {
      // A deleted day reads as it was when first held.
      const day = rosterDay(roster, groups);
      const was = {
        dateKey: h.get('dateKey') as string,
        serviceId: h.get('serviceId') as string | null,
        event: h.get('event') as PushDay['event'],
      };
      if (day?.cancelled || (day?.lastDay ?? was.dateKey) < today) continue;
      const about = day ? pushDay(church, day, day.name(services)) : pushDay(church, was, h.get('serviceName') as string);
      const noService = roster.get('noService') === true;
      const movedTo = noService ? (roster.get('movedTo') as string | undefined) : undefined;
      const news = newsSince(h, day?.holders.get(uid) ?? [], about.dateKey, about.event !== null, noService && h.get('noService') === true, movedTo);
      told.push({ day: about, news, except: soleEditor(h) });
      } catch (e) {
        // One day that cannot be read does not stop the others.
        logger.error('Held roster push failed', { cid, uid, rosterId: h.get('rosterId'), error: loggable(e).message });
      }
    }
    told.sort((x, y) => x.day.dateKey.localeCompare(y.day.dateKey) || x.day.name.localeCompare(y.day.name));
    try {
      return await tell(deps, cid, uid, told);
    } catch (e) {
      logger.error('Held roster push failed', { cid, uid, error: loggable(e).message });
      return 0;
    }
  },

  /**
   * Tells everyone in [entries] what changed for them since, one push each
   * for all their days: those still ahead, as the days are now, of the
   * duties each was pressed for. Not who pressed it: of one without an
   * account, their 家人 hear, but them. What is told is taken from the
   * entries; what is not still waits. A church no longer open tells
   * nothing, and forgets them.
   */
  async tellPlanned(deps, church, entries, press) {
    if (!isChurchOpen(church)) {
      for (const e of entries) await e.ref.delete();
      return 0;
    }
    const cid = church.id;
    const byOf = (e: DocumentSnapshot) => [...press(e).by.keys()][0] as string | undefined;
    const services = await serviceNames(deps, cid);
    const byUid = new Map<string, Awaited<ReturnType<typeof readPlanned>>>();
    for (const r of await readPlanned(deps, church, entries, (e) => press(e).scope)) byUid.set(r.uid, [...(byUid.get(r.uid) ?? []), r]);
    let told = 0;
    for (const [uid, mine] of byUid) {
      // [date, service, duties]
      const on: [string, string, string[]][] = [];
      const off: [string, string, string[]][] = [];
      const served = new Set<string>();
      type Opens = { serviceId: string | null; dateKey: string; event: PushDay['event'] };
      // The day the push opens: the earliest they were put on, else the earliest taken off (as [tell], #338c).
      let putOn: Opens | null = null;
      let takenOff: Opens | null = null;
      // The earliest; of two on one day, the first by service, not by how they were read.
      const earlier = (was: Opens | null, at: Opens) =>
        !was || at.dateKey < was.dateKey || (at.dateKey === was.dateKey && (at.serviceId ?? '') < (was.serviceId ?? '')) ? at : was;
      for (const { e, day, dateKey, told: news } of mine) {
        // Their own 通知: they know.
        if (!news || uid === byOf(e)) continue;
        if (!news.added.length && !news.removed.length) continue;
        const service = day ? day.name(services) : (e.get('serviceName') as string);
        if (news.added.length) on.push([dateKey, service, news.added]);
        if (news.removed.length) off.push([dateKey, service, news.removed]);
        served.add(service);
        const serviceId = day?.serviceId ?? (e.get('serviceId') as string | null);
        const opens = { serviceId, dateKey, event: day?.event ?? null };
        if (news.added.length) putOn = earlier(putOn, opens);
        else takenOff = earlier(takenOff, opens);
      }
      const opened = putOn ?? takenOff;
      if (opened) {
        // Of several services, one push for all: each line says its own.
        const service = [...served].join(' / ');
        const about = pushDay(church, opened, service);
        const names = await groupNamesIn(deps, cid, [...on, ...off].flatMap(([, , duties]) => duties));
        const lines = (w: Words, list: [string, string, string[]][]) =>
          [...list]
            .sort(([a, x], [b, y]) => a.localeCompare(b) || x.localeCompare(y))
            .map(([k, name, duties]) => w.dutyLine(served.size > 1 ? `${name} ${w.shortDate(k)}` : w.shortDate(k), shownDuties(w, duties, names)));
        const by = mine.map(({ e }) => byOf(e)).find(Boolean);
        try {
          const family = (await familiesOf(deps, cid, [uid])).get(uid) ?? null;
          await notifyAbout(deps, cid, uid, 'rosterChange', (w, who) => ({
            title: about.title,
            body: who ? w.familyPlanned(who, service, lines(w, on), lines(w, off)) : w.planned(service, lines(w, on), lines(w, off)),
            link: about.link,
          }), by, family);
          // One without an account whose family is only the one pressing it hears of nobody (app: heardBy).
          const heard = !family || family.to.some((u) => u !== by) || (await deps.db.doc(`churches/${cid}/members/${uid}`).get()).exists;
          if (heard) told++;
        } catch (err) {
          logger.error('Planned roster push failed', { cid, uid, error: loggable(err).message });
          // Not told: all of it still waits, for the next 通知.
          for (const { e } of mine) await keepPlanned(e, (e.get('roles') as string[] | undefined) ?? []);
          continue;
        }
      }
      for (const { e, told: news } of mine) await keepPlanned(e, news?.next ?? null);
    }
    return told;
  },

  /**
   * Those with something of [scope] to hear go at 7:00 (not who pressed
   * it: they know, and theirs is told); those pressed tonight already, for
   * other duties, go with theirs.
   */
  async pressAtNight(deps, church, entries, scopeOf, by, press) {
    const people = new Set<string>();
    for (const { e, uid, told } of await readPlanned(deps, church, entries.filter((d) => d.get('sendAt') == null), scopeOf)) {
      if (!told?.added.length && !told?.removed.length) {
        // Back as it was: nothing waits, as by day.
        if (told && told.next === null) await keepPlanned(e, null);
        continue;
      }
      // Their own: they know.
      if (uid === by) await keepPlanned(e, told.next);
      else {
        await press(e, { by });
        people.add(uid);
      }
    }
    // Pressed tonight already, for other duties: theirs go at 7:00 too.
    for (const { e, uid, told } of await readPlanned(deps, church, entries.filter((d) => d.get('sendAt') != null), scopeOf)) {
      if ((!told?.added.length && !told?.removed.length) || uid === by) continue;
      await press(e, {});
      people.add(uid);
    }
    return people.size;
  },
};
