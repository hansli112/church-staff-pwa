/**
 * 找人代 and 交換服事 a member asks for themselves (#92), on a day of a
 * service: churches/{cid}/swapRequests/{id}. 請人代 goes to everyone on the
 * duty's list who is free that day, and the first to say 我來 takes it; 交換
 * goes to one person on another day, who says 接受 or 不方便. Until then
 * who asked stays on the roster. Taken, the rosters change here (`via:
 * 'swap'`: the webhook hears, the two are told by these pushes), and the
 * service's leads hear who has it now; asked within [NUDGE_DAYS] of the
 * day, they hear at once that who asked cannot (#191). In the night (22:00 to 7:00 on the
 * church's clock) none of these pushes go out until 7:00. 找一位同工代 is a 請人代 of one person (`to`), ended by their
 * 不方便 as 交換 is. app/lib/domain/swap.dart keeps the
 * same rules; both run testdata/swaps.json.
 */
import { FieldValue, Timestamp, type DocumentSnapshot, type Transaction } from 'firebase-admin/firestore';

import { churchAccess } from './access.js';
import { recordAction } from './activity.js';
import { DAY_MS, fail, isDateKey, record, strings, type Caller, type Deps } from './common.js';
import type { Words } from './languages.js';
import { mayOversee, overseersOf, sees } from './overseers.js';
import { powersOf } from './powers.js';
import { notifyMembers, type PushDeps, type PushMessage } from './push.js';
import { loggable } from './redact.js';
import { quietUntil } from './heldPushes.js';
import { isEvent } from './eventRosters.js';
import { duties as dutiesOf, holders, names, serviceNames } from './rosters.js';
import { dateKeyIn, earliestDay, timeZoneOf, timeZonesAt } from './timeZones.js';

export type SwapKind = 'cover' | 'swap';
export type SwapStatus = 'open' | 'taken' | 'declined' | 'withdrawn' | 'voided';

/** How long after taking it 復原 still gives it back. */
export const UNDO_MS = 10 * 60e3;

/** The evening, on each church's clock, the leads hear of a cover nobody took. */
export const NUDGE_HOUR = 19;

/** How many days before the day a cover nobody took is told to the leads. */
export const NUDGE_DAYS = 3;

/**
 * The days left before [dateKey] on [today] (the church's clock) when 我不行
 * comes within [NUDGE_DAYS] of it, 0 on the day itself: the leads are then
 * told at once (#191). Null when there is longer, or it has gone by
 * (testdata/swaps.json, coverSoon).
 */
export function coverSoon(today: string, dateKey: string): number | null {
  const left = (Date.parse(dateKey) - Date.parse(today)) / DAY_MS;
  return left >= 0 && left <= NUDGE_DAYS ? left : null;
}

const ID = /^[A-Za-z0-9_-]{1,64}$/;

/** Whether [uid] is on [duty] in [list]: bound by uid, and the name still there. */
export function onDuty(list: unknown, duty: string, uid: string) {
  const d = dutiesOf(list).find((x) => x.role === duty);
  return holders(d).some((h) => h.uid === uid);
}

/** [uid]'s name on [duty] in [list], or null when they are not on it. */
export function nameOn(list: unknown, duty: string, uid: string) {
  const d = dutiesOf(list).find((x) => x.role === duty);
  return holders(d).find((h) => h.uid === uid)?.name ?? null;
}

/** Whether [name] is already written on [duty] in [list], bound or not. */
const nameOnDuty = (list: unknown, duty: string, name: string) =>
  names(dutiesOf(list).find((x) => x.role === duty)?.people).includes(name);

/** [list] with [uid] named [name] on [duty] where [replaced] was. */
export function replacedOnDuty(list: unknown, duty: string, replaced: string, uid: string, name: string) {
  return dutiesOf(list).map((d) => {
    if (d.role !== duty) return d;
    const old = holders(d).find((h) => h.uid === replaced)?.name;
    if (old === undefined) return d;
    const uids = Object.fromEntries(Object.entries(d.uids ?? {}).filter(([n]) => n !== old));
    return { ...d, people: names(d.people).map((p) => (p === old ? name : p)), uids: { ...uids, [name]: uid } };
  });
}

interface Listed {
  uid: string;
  name?: unknown;
  zones?: { serviceType?: unknown; duties?: unknown }[];
}

/** Spans of 不能服事的日子 (#91), as unavailable/{uid} keeps them. */
type Spans = { from: string; to: string; can?: string[] }[];

/**
 * Whether [spans] say [duty] of [serviceId] cannot be served on [dateKey]:
 * away, and not one they ticked as still possible (這天還可以做).
 */
const away = (spans: Spans | undefined, dateKey: string, serviceId: string, duty: string) =>
  (spans ?? []).some((s) => s.from <= dateKey && dateKey <= s.to && !s.can?.includes(`${serviceId}/${duty}`));

/**
 * Whom 請人代 asks for [from]'s [duty] on [dateKey] of [serviceId]
 * (testdata/swaps.json, coverAsked): everyone else on the duty's list who is
 * free that day, not on the duty already and not away, in [members]' order.
 * With [anyone] (找一位同工代, which asks one person alone), the list does
 * not matter: whoever else is free that day.
 */
export function coverAsked(members: Listed[], serviceId: string, dateKey: string, list: unknown, duty: string, from: string, unavailable: Record<string, Spans> = {}, anyone = false) {
  return members
    .filter(
      (m) =>
        m.uid !== from &&
        (anyone || (m.zones ?? []).some((z) => z.serviceType === serviceId && strings(z.duties).includes(duty))) &&
        !onDuty(list, duty, m.uid) &&
        !away(unavailable[m.uid], dateKey, serviceId, duty),
    )
    .map((m) => m.uid);
}

/**
 * Whether a request can still be taken (testdata/swaps.json, stillHolds):
 * who asked is on the duty on their day, and for 交換 the one asked is on it
 * on theirs, with neither on the other's day already.
 */
export function stillHolds(kind: SwapKind, duty: string, from: string, to: string | null, list: unknown, other: unknown) {
  if (!onDuty(list, duty, from)) return false;
  if (kind === 'cover') return true;
  return !!to && onDuty(other, duty, to) && !onDuty(list, duty, to) && !onDuty(other, duty, from);
}

/** A day of a service as [swapPartners] reads it. */
interface ServiceDay {
  type: unknown;
  dateKey: unknown;
  duties: unknown;
  noService?: unknown;
}

/**
 * Whom 和別週交換 may ask for [me]'s [duty] on [dateKey] of [serviceId]
 * (testdata/swaps.json, swapPartners): who is bound to it on the
 * service's [days] after [today], soonest first; but not a day [me] is on
 * it already, one on [me]'s day already, one without an account
 * ([hasAccount] false), who could never answer, one [away] on [me]'s day,
 * which they would come to, nor a day [me] is away on, which [me] would go
 * to. Each could take it ([stillHolds]).
 */
export function swapPartners(
  days: ServiceDay[],
  serviceId: string,
  dateKey: string,
  duty: string,
  me: string,
  today: string,
  hasAccount: (uid: string) => boolean,
  unavailable: Record<string, Spans> = {},
) {
  const mine = days.find((d) => d.type === serviceId && d.dateKey === dateKey)?.duties;
  const later = days
    .filter((d): d is ServiceDay & { dateKey: string } =>
      d.type === serviceId && typeof d.dateKey === 'string' && d.dateKey > today && d.dateKey !== dateKey && d.noService !== true
      && !onDuty(d.duties, duty, me) && !away(unavailable[me], d.dateKey, serviceId, duty))
    .sort((a, b) => (a.dateKey < b.dateKey ? -1 : a.dateKey > b.dateKey ? 1 : 0));
  return later.flatMap((d) => {
    const on = dutiesOf(d.duties).find((x) => x.role === duty);
    if (!on) return [];
    return holders(on).flatMap(({ name, uid }) => {
      if (uid === me || !hasAccount(uid) || onDuty(mine, duty, uid) || away(unavailable[uid], dateKey, serviceId, duty)) return [];
      return [{ uid, name, dateKey: d.dateKey }];
    });
  });
}

const requests = (deps: Pick<Deps, 'db'>, cid: string) => deps.db.collection(`churches/${cid}/swapRequests`);

const rosterOf = (deps: Pick<Deps, 'db'>, cid: string, rosterId: string) => deps.db.doc(`churches/${cid}/rosters/${rosterId}`);

/** The input every ask names: the service, the day, the duty. */
function dayOf(input: Record<string, unknown>) {
  const { serviceId, dateKey, duty } = input;
  if (typeof serviceId !== 'string' || !ID.test(serviceId) || !isDateKey(dateKey)
      || typeof duty !== 'string' || duty.length === 0 || duty.length > 200) fail('invalid-argument', 'unknown');
  return { serviceId, dateKey, duty };
}

/** A request as it reads in a push: its service and duty ([Words.dutyLine]), and its days. */
async function readable(deps: Pick<Deps, 'db'>, cid: string, r: FirebaseFirestore.DocumentData) {
  const service = (await serviceNames(deps, cid))(r.serviceId);
  return (w: Words) => ({
    line: w.dutyLine(service, [r.duty]),
    day: w.dateWithWeekday(r.dateKey),
    toDay: r.toDateKey ? w.dateWithWeekday(r.toDateKey) : '',
  });
}

/**
 * Who heard a request taken, or a cover nobody took, before anyone else
 * oversaw the roster: the service's 負責人 and 牧者 (`leadTypes`, the pastors group), and the
 * duty's 負責人 (`leadDuties`); with none, 行政 and the admins. Still told
 * as 找人代／交換 (`swap`), so their switch holds.
 */
export function leadsOf(members: DocumentSnapshot[], serviceId: string, duty: string) {
  const leads = members.filter((m) => {
    const p = powersOf(m.data() ?? {}, []);
    return p.leadsService(serviceId) || p.ledDuties(serviceId).has(duty);
  });
  const who = leads.length > 0 ? leads : members.filter((m) => powersOf(m.data() ?? {}, []).inGroup('roster-editors'));
  return who.map((m) => m.id);
}

/** Who hears of a duty's 找人代／交換. */
interface Leads {
  /** [leadsOf]: told as `swap`. */
  leads: string[];
  /** The rest who oversee the duty: told as `rosterOversight`. */
  overseers: string[];
}

/**
 * [Leads] in church [cid] now: [leadsOf], and who else oversees [duty] on
 * [serviceId]'s days (overseers.ts): the admins and 行政 when the duty has
 * a 負責人.
 */
async function leadsFor(deps: Pick<Deps, 'db'>, cid: string, serviceId: string, duty: string): Promise<Leads> {
  const members = await mayOversee(deps, cid, { serviceId }, [duty]);
  const leads = leadsOf(members, serviceId, duty);
  const overseers = [...overseersOf(members, { serviceId })]
    .filter(([uid, sight]) => sees(sight, duty) && !leads.includes(uid))
    .map(([uid]) => uid);
  return { leads, overseers };
}

/** Tells [who] [message], each once and as [Leads] says, but not [except]. */
async function notifyLeads(deps: PushDeps, cid: string, who: Leads, except: string[], message: (w: Words) => PushMessage) {
  const leads = who.leads.filter((u) => !except.includes(u));
  return (await notifyMembers(deps, cid, leads, 'swap', message))
    + (await notifyMembers(deps, cid, who.overseers.filter((u) => !except.includes(u) && !leads.includes(u)), 'rosterOversight', message));
}

/**
 * In [tx], [roster]'s [duty] with [b] where [a] was, and for 交換 [other]'s
 * with [a] where [b] was.
 */
function trade(
  tx: Transaction,
  duty: string,
  roster: DocumentSnapshot,
  other: DocumentSnapshot | null,
  a: { uid: string; name: string },
  b: { uid: string; name: string },
) {
  const write = (d: DocumentSnapshot, from: typeof a, to: typeof a) =>
    tx.update(d.ref, {
      duties: replacedOnDuty(d.get('duties'), duty, from.uid, to.uid, to.name),
      via: 'swap',
      updatedAt: FieldValue.serverTimestamp(),
    });
  write(roster, a, b);
  if (other) write(other, b, a);
}

/** Pushes a new request now, or at 7:00 when it is night at the church. */
async function sendOrHold(deps: Deps & PushDeps, church: DocumentSnapshot, ref: FirebaseFirestore.DocumentReference) {
  const until = quietUntil(timeZoneOf(church), deps.now());
  if (until) {
    await ref.update({ sendAt: Timestamp.fromDate(until) });
    return 0;
  }
  const request = await ref.get();
  const sent = sendRequest(deps, church, request);
  // A 請人代 is kept and shown to who it asks already: a push that fails does not undo that.
  return request.get('kind') === 'cover' ? sent.catch(pushFailed(church.id, ref.id)) : sent;
}

/** Logs a push of request [id] in church [cid] that failed, counting nobody told. */
const pushFailed = (cid: string, id: string) => (e: unknown) => {
  console.error(`swap push ${cid}/${id}`, loggable(e));
  return 0;
};

/** Everyone bound to a duty on [list] whose name is still there. */
const servingOn = (list: unknown) =>
  dutiesOf(list).flatMap((d) => holders(d).map((h) => h.uid));

/**
 * That who asked [r] cannot serve, [left] days before ([coverSoon]) and
 * [asked] asked instead: as the leads hear it, [say] its names.
 */
const cannotPush = (church: DocumentSnapshot, r: FirebaseFirestore.DocumentData, say: Awaited<ReturnType<typeof readable>>, left: number | null, asked: number) =>
  (w: Words) => ({
    title: church.get('name') as string,
    body: left === null
      ? w.cannotServe(say(w).day, say(w).line, r.fromName)
      : w.cannotServeSoon(say(w).day, say(w).line, r.fromName, left, asked),
    link: `/rosters/${r.serviceId}/${r.dateKey}`,
  });

/**
 * [request], held for the night, was turned down before it went out
 * (找一位同工代), so its push never told the leads (`soon`): they hear now,
 * once, that who asked cannot serve. Not once the day has gone by or has no
 * 聚會, who asked is off the duty, or they asked again since: that request
 * tells the leads itself, or they took it back.
 */
async function tellDeclined(deps: PushDeps & Pick<Deps, 'now'>, church: DocumentSnapshot, request: DocumentSnapshot) {
  const r = request.data()!;
  const left = coverSoon(dateKeyIn(timeZoneOf(church), deps.now()), r.dateKey);
  await request.ref.update({ soon: false });
  if (left === null) return 0;
  const [roster, theirs] = await Promise.all([
    rosterOf(deps, church.id, r.rosterId).get(),
    requests(deps, church.id).where('rosterId', '==', r.rosterId).where('from', '==', r.from).get(),
  ]);
  const since = theirs.docs.some((d) =>
    d.get('kind') === 'cover' && d.get('duty') === r.duty && d.get('createdAt').toMillis() > r.createdAt.toMillis());
  if (since || roster.get('noService') === true || !stillHolds('cover', r.duty, r.from, null, roster.get('duties'), null)) return 0;
  const [say, leads] = await Promise.all([readable(deps, church.id, r), leadsFor(deps, church.id, r.serviceId, r.duty)]);
  return notifyLeads(deps, church.id, leads, [r.from], cannotPush(church, r, say, left, 0));
}

/**
 * The push asking for [request]: to everyone 請人代 asked who has not said
 * 不方便, or 交換's one person. A 請人代 that asked nobody tells the leads
 * and the others serving that day instead. One asked as late as
 * [coverSoon] (`soon`) tells the leads as well, once.
 */
async function sendRequest(deps: PushDeps & Pick<Deps, 'now'>, church: DocumentSnapshot, request: DocumentSnapshot) {
  const r = request.data()!;
  const say = await readable(deps, church.id, r);
  const link = `/rosters/request/${request.id}`;
  const title = church.get('name') as string;
  const left = coverSoon(dateKeyIn(timeZoneOf(church), deps.now()), r.dateKey);
  if (r.kind === 'cover' && strings(r.asked).length === 0) {
    const [leads, roster] = await Promise.all([
      leadsFor(deps, church.id, r.serviceId, r.duty),
      rosterOf(deps, church.id, r.rosterId).get(),
    ]);
    // Who serves that day hears it as the leads do.
    const told = { leads: [...new Set([...leads.leads, ...servingOn(roster.get('duties'))])], overseers: leads.overseers };
    return notifyLeads(deps, church.id, told, [r.from], cannotPush(church, r, say, left, 0));
  }
  if (r.kind === 'cover') {
    const passed = strings(r.passed);
    const asking = strings(r.asked).filter((u) => !passed.includes(u));
    const tellSoon = async () => {
      await request.ref.update({ soon: false });
      // A lead who is asked hears that instead: one push each.
      return notifyLeads(deps, church.id, await leadsFor(deps, church.id, r.serviceId, r.duty), [r.from, ...asking], cannotPush(church, r, say, left, asking.length));
    };
    const leadsTold = r.soon === true && left !== null ? tellSoon().catch(pushFailed(church.id, request.id)) : Promise.resolve(0);
    const asks = await notifyMembers(deps, church.id, asking, 'swap', (w) => ({
      title,
      body: w.coverAsked(r.fromName, say(w).day, say(w).line),
      link,
    })).finally(() => leadsTold);
    return asks + (await leadsTold);
  }
  return notifyMembers(deps, church.id, [r.to], 'swap', (w) => ({
    title,
    body: w.swapAsked(r.fromName, say(w).day, say(w).toDay, say(w).line),
    link,
  }));
}

/**
 * Who asks, and their roster that day, still to come with them on it; and
 * [create] keeping the request, refused while one of theirs for the same
 * duty that day is open.
 */
async function asker(deps: Deps, caller: Caller | null, data: unknown) {
  const input = record(data);
  const day = dayOf(input);
  const a = await churchAccess(deps, caller, data, 'member');
  const today = dateKeyIn(timeZoneOf(a.church), deps.now());
  const roster = await rosterOf(deps, a.cid, `${day.dateKey}_${day.serviceId}`).get();
  // A day with no 聚會 has nobody serving to ask for, as the app hides it.
  if (roster.get('noService') === true) fail('failed-precondition', 'unknown');
  const name = askerName(today, day.dateKey, roster.get('duties'), day.duty, a.caller.uid);
  const create = async (fields: Record<string, unknown>) => {
    const ref = requests(deps, a.cid).doc();
    await deps.db.runTransaction(async (tx) => {
      const open = await tx.get(requests(deps, a.cid).where('from', '==', a.caller.uid).where('status', '==', 'open'));
      noneOpen(open.docs.map((d) => d.data()), roster.id, day.duty);
      tx.set(ref, {
        serviceId: day.serviceId,
        dateKey: day.dateKey,
        rosterId: roster.id,
        duty: day.duty,
        from: a.caller.uid,
        fromName: name,
        status: 'open',
        sendAt: null,
        createdAt: FieldValue.serverTimestamp(),
        ...fields,
      });
    });
    await recordAction(deps, a.caller.uid, a.cid, 'swap');
    return ref;
  };
  return { ...a, ...day, input, roster, today, create };
}

/**
 * 請人代 (#92): `data` names the service, the day and the duty of the
 * caller's. Asks everyone on the duty's list free that day ([coverAsked]),
 * at once or at 7:00 after a night. Returns how many; with none to ask,
 * the leads and the others serving that day hear the caller cannot
 * ([sendRequest]), and three days before nobody hears it again. Asked as
 * late as [coverSoon], the leads hear it at once either way (#191).
 *
 * With `data.to`, 找一位同工代: asks that one person alone, on the duty's
 * list or not but otherwise one [coverAsked] would ask (detail `away` when
 * they marked the day as one they cannot serve). Their 不方便 tells who asked and ends it, as 交換's.
 */
export async function askCover(deps: Deps & PushDeps, caller: Caller | null, data: unknown) {
  const a = await asker(deps, caller, data);
  const to = a.input.to;
  if (Object.keys(a.input).some((k) => !['churchId', 'serviceId', 'dateKey', 'duty', 'to'].includes(k))
      || (to !== undefined && (typeof to !== 'string' || !ID.test(to)))) fail('invalid-argument', 'unknown');
  const [members, unavailable] = await Promise.all([
    deps.db.collection(`churches/${a.cid}/members`).get(),
    deps.db.collection(`churches/${a.cid}/unavailable`).get(),
  ]);
  const fields = coverFields(
    members.docs.map((m) => ({ ...(m.data() as Listed), uid: m.id })),
    a,
    a.roster.get('duties'),
    a.caller.uid,
    Object.fromEntries(unavailable.docs.map((d) => [d.id, d.get('spans') as Spans | undefined ?? []])),
    typeof to === 'string' ? to : null,
  );
  const ref = await a.create({ ...fields, soon: coverSoon(a.today, a.dateKey) !== null });
  await sendOrHold(deps, a.church, ref);
  return { id: ref.id, asked: fields.asked.length };
}

/**
 * Asking for [duty] on [dateKey] as [uid], [list] that day's duties: their
 * name on it; refused for a day gone by ([today] on the church's clock) or
 * a duty they are not on.
 */
export function askerName(today: string, dateKey: string, list: unknown, duty: string, uid: string): string {
  if (dateKey < today) fail('failed-precondition', 'unknown');
  const name = nameOn(list, duty, uid);
  if (name === null) fail('failed-precondition', 'unknown');
  return name;
}

/** Refused while one of [open] (the asker's open requests) is for [rosterId]'s [duty]. */
export function noneOpen(open: Record<string, unknown>[], rosterId: string, duty: string) {
  if (open.some((r) => r.rosterId === rosterId && r.duty === duty)) fail('already-exists', 'unknown');
}

/**
 * What 請人代 keeps of [from]'s [day] ([list] its duties), [members] and
 * who is [away] read: everyone [coverAsked] asks. With [to], 找一位同工代:
 * that one person, on the duty's list or not (2026-12-06; detail `away`
 * when only their 不能服事的日子 keep them out) and with a name, as
 * coverCandidates.
 */
export function coverFields(
  members: Listed[],
  day: { serviceId: string; dateKey: string; duty: string },
  list: unknown,
  from: string,
  away: Record<string, Spans>,
  to: string | null,
) {
  const free = coverAsked(members, day.serviceId, day.dateKey, list, day.duty, from, away);
  if (to === null) return { kind: 'cover', asked: free, passed: [] as string[], nudged: free.length === 0 };
  if (!coverAsked(members, day.serviceId, day.dateKey, list, day.duty, from, away, true).includes(to)) {
    const anyway = coverAsked(members, day.serviceId, day.dateKey, list, day.duty, from, {}, true);
    fail('failed-precondition', 'unknown', anyway.includes(to) ? 'away' : null);
  }
  const named = members.find((m) => m.uid === to)!.name;
  const toName = typeof named === 'string' ? named : '';
  // As coverCandidates: someone with no name could not be said in a push.
  if (!toName) fail('failed-precondition', 'unknown');
  return { kind: 'cover', asked: [to], passed: [] as string[], to, toName, nudged: false };
}

/**
 * 找一位同工代 (#92): whom the caller may ask to cover their duty on
 * `data`'s day, as `{ people, others }` (each `[{ uid, name }]`): `people`
 * those [coverAsked] would ask, in the members' order; `others` the rest
 * who are free that day, off the duty's list (2026-12-06). The app cannot
 * read the members or their 不能服事的日子 itself.
 */
export async function coverCandidates(deps: Deps, caller: Caller | null, data: unknown) {
  const a = await asker(deps, caller, data);
  if (Object.keys(a.input).some((k) => !['churchId', 'serviceId', 'dateKey', 'duty'].includes(k))) fail('invalid-argument', 'unknown');
  const [members, unavailable] = await Promise.all([
    deps.db.collection(`churches/${a.cid}/members`).get(),
    deps.db.collection(`churches/${a.cid}/unavailable`).get(),
  ]);
  const listed = members.docs.map((m) => ({ ...(m.data() as Listed), uid: m.id }));
  const free = (anyone: boolean) =>
    coverAsked(listed, a.serviceId, a.dateKey, a.roster.get('duties'), a.duty, a.caller.uid, spansOf(unavailable), anyone);
  const named = new Map(members.docs.map((m) => [m.id, (m.get('name') as string | undefined) ?? '']));
  const say = (uids: string[]) => uids.map((uid) => ({ uid, name: named.get(uid) ?? '' })).filter((p) => p.name);
  const people = free(false);
  return { people: say(people), others: say(free(true).filter((uid) => !people.includes(uid))) };
}

/** Everyone's 不能服事的日子 in [unavailable] (unavailable/{uid}), by uid. */
const spansOf = (unavailable: FirebaseFirestore.QuerySnapshot) =>
  Object.fromEntries(unavailable.docs.map((d) => [d.id, d.get('spans') as Spans | undefined ?? []]));

/**
 * 和別週交換 (#92): whom the caller may ask to swap their duty on `data`'s
 * day with, as `{ people: [{ uid, name, dateKey }] }`: [swapPartners] of
 * the service's days from tomorrow on. The app cannot read the others'
 * 不能服事的日子 itself.
 */
export async function swapCandidates(deps: Deps, caller: Caller | null, data: unknown) {
  const a = await asker(deps, caller, data);
  if (Object.keys(a.input).some((k) => !['churchId', 'serviceId', 'dateKey', 'duty'].includes(k))) fail('invalid-argument', 'unknown');
  const [days, members, unavailable] = await Promise.all([
    deps.db.collection(`churches/${a.cid}/rosters`).where('type', '==', a.serviceId).where('dateKey', '>', a.today).get(),
    deps.db.collection(`churches/${a.cid}/members`).get(),
    deps.db.collection(`churches/${a.cid}/unavailable`).get(),
  ]);
  const accounts = new Set(members.docs.map((m) => m.id));
  const mine = { type: a.serviceId, dateKey: a.dateKey, duties: a.roster.get('duties') };
  const later = days.docs.filter((d) => !isEvent(d)).map((d) => ({ type: d.get('type'), dateKey: d.get('dateKey'), duties: d.get('duties'), noService: d.get('noService') }));
  return {
    people: swapPartners([mine, ...later], a.serviceId, a.dateKey, a.duty, a.caller.uid, a.today, (uid) => accounts.has(uid), spansOf(unavailable)),
  };
}

/**
 * 和別週交換 (#92): the caller's duty on `data`'s day, for `data.with`'s
 * on `data.withDateKey` of the same service, from tomorrow on. Asks that
 * one person, at once or at 7:00 after a night.
 */
export async function askSwap(deps: Deps & PushDeps, caller: Caller | null, data: unknown) {
  const a = await asker(deps, caller, data);
  const { with: to, withDateKey } = a.input;
  if (typeof to !== 'string' || !ID.test(to) || !isDateKey(withDateKey)
      || withDateKey === a.dateKey || withDateKey <= a.today
      || Object.keys(a.input).some((k) => !['churchId', 'serviceId', 'dateKey', 'duty', 'with', 'withDateKey'].includes(k))) {
    fail('invalid-argument', 'unknown');
  }
  const [other, them, theirSpans, mySpans] = await Promise.all([
    rosterOf(deps, a.cid, `${withDateKey}_${a.serviceId}`).get(),
    deps.db.doc(`churches/${a.cid}/members/${to}`).get(),
    deps.db.doc(`churches/${a.cid}/unavailable/${to}`).get(),
    deps.db.doc(`churches/${a.cid}/unavailable/${a.caller.uid}`).get(),
  ]);
  // As the asker's own day: nothing to swap onto a day with no 聚會.
  if (other.get('noService') === true) fail('failed-precondition', 'unknown');
  const ref = await a.create(swapFields(
    a.duty,
    a.caller.uid,
    { serviceId: a.serviceId, dateKey: a.dateKey, duties: a.roster.get('duties') },
    { to, withDateKey, id: other.id, duties: other.get('duties') },
    them.exists,
    { from: mySpans.get('spans') as Spans | undefined, to: theirSpans.get('spans') as Spans | undefined },
  ));
  await sendOrHold(deps, a.church, ref);
  return { id: ref.id };
}

/**
 * What 交換 keeps of [from]'s [duty] on [mine] (its day and duties) for
 * [other].to's on [other]'s day: refused unless it holds ([stillHolds]),
 * for one of the 同工 without an account ([member] false), who could never
 * answer, and by their 不能服事的日子 ([spans]) for one who cannot serve
 * [mine]'s day (detail `away`), or when [from] cannot serve theirs
 * ([swapPartners] lists neither).
 */
export function swapFields(
  duty: string,
  from: string,
  mine: { serviceId: string; dateKey: string; duties: unknown },
  other: { to: string; withDateKey: string; id: string; duties: unknown },
  member: boolean,
  spans: { from?: Spans; to?: Spans } = {},
) {
  if (!stillHolds('swap', duty, from, other.to, mine.duties, other.duties)) fail('failed-precondition', 'unknown');
  if (!member) fail('not-found', 'notFound');
  if (away(spans.to, mine.dateKey, mine.serviceId, duty)) fail('failed-precondition', 'unknown', 'away');
  if (away(spans.from, other.withDateKey, mine.serviceId, duty)) fail('failed-precondition', 'unknown');
  return { kind: 'swap', to: other.to, toName: nameOn(other.duties, duty, other.to), toDateKey: other.withDateKey, toRosterId: other.id };
}

/** Request `data.id` of the church `data.churchId`, read in [tx]; fails when there is none. */
async function requestIn(tx: Transaction, deps: Deps, cid: string, data: Record<string, unknown>) {
  if (typeof data.id !== 'string' || !ID.test(data.id)) fail('invalid-argument', 'unknown');
  const r = await tx.get(requests(deps, cid).doc(data.id));
  if (!r.exists) fail('not-found', 'notFound');
  return r;
}

/** Tells the leads [request] was taken, its own [ref] remembering they were told. */
async function tellLeads(deps: PushDeps, church: DocumentSnapshot, ref: FirebaseFirestore.DocumentReference, r: FirebaseFirestore.DocumentData) {
  await ref.update({ leadsAt: null, leadsTold: true });
  const say = await readable(deps, church.id, r);
  const leads = await leadsFor(deps, church.id, r.serviceId, r.duty);
  return notifyLeads(deps, church.id, leads, [r.from, r.taker], (w) => ({
    title: church.get('name') as string,
    body: r.kind === 'cover'
      ? w.covered(say(w).day, say(w).line, r.fromName, r.takerName)
      : w.swapped(say(w).line, r.fromName, say(w).day, r.takerName, say(w).toDay),
    link: `/rosters/${r.serviceId}/${r.dateKey}`,
  }));
}

/**
 * Answers request `data.id`: `data.yes` takes it (我來, 接受), changing the
 * rosters, and tells who asked, and the leads; otherwise 不方便, which for
 * 交換 tells who asked and closes it, and for
 * 請人代 only leaves it to the others. Fails when it is no longer open or no
 * longer holds (the roster changed: it is void), when the caller was not
 * asked, or for 請人代 is no longer on the duty's list, marked the day as one
 * they cannot serve, or is on it already. In the night who asked and the
 * leads hear at 7:00 (`fromAt`, `leadsAt`).
 */
export async function answerSwap(deps: Deps & PushDeps, caller: Caller | null, data: unknown) {
  const input = record(data);
  if (typeof input.yes !== 'boolean' || Object.keys(input).some((k) => !['churchId', 'id', 'yes'].includes(k))) fail('invalid-argument', 'unknown');
  const a = await churchAccess(deps, caller, data, 'member');
  const me = a.caller.uid;
  const today = dateKeyIn(timeZoneOf(a.church), deps.now());
  const until = quietUntil(timeZoneOf(a.church), deps.now());
  const fromAt = until ? Timestamp.fromDate(until) : null;
  const done = await deps.db.runTransaction(async (tx) => {
    const r = await requestIn(tx, deps, a.cid, input);
    const req = r.data()!;
    const answer = answerOf(me, req, input.yes as boolean);
    if (answer !== 'take') {
      tx.update(r.ref, answer === 'passed' ? { passed: FieldValue.arrayUnion(me) } : { status: 'declined', answeredAt: Timestamp.fromDate(deps.now()), fromAt });
      return { req: { ...req, status: 'declined' } as FirebaseFirestore.DocumentData, took: false, ref: r.ref };
    }
    const roster = await tx.get(rosterOf(deps, a.cid, req.rosterId));
    const other = req.kind === 'swap' ? await tx.get(rosterOf(deps, a.cid, req.toRosterId)) : null;
    const [member, unavailable] = req.kind === 'cover'
      ? await Promise.all([tx.get(a.member.ref), tx.get(deps.db.doc(`churches/${a.cid}/unavailable/${me}`))])
      : [null, null];
    const took = takenBy(me, req, today, {
      roster: roster.get('duties'),
      other: other?.get('duties'),
      off: roster.get('noService') === true || other?.get('noService') === true,
      member: member?.data() ?? {},
      spans: unavailable?.get('spans') as Spans | undefined,
    });
    if (!took) {
      tx.update(r.ref, { status: 'voided' });
      return null;
    }
    const { takerName } = took;
    trade(tx, req.duty, roster, other, { uid: req.from, name: req.fromName }, { uid: me, name: takerName });
    tx.update(r.ref, {
      status: 'taken',
      taker: me,
      takerName,
      answeredAt: Timestamp.fromDate(deps.now()),
      fromAt,
      leadsAt: fromAt,
      leadsTold: false,
    });
    return { req: { ...req, status: 'taken', taker: me, takerName } as FirebaseFirestore.DocumentData, took: true, ref: r.ref };
  });
  if (!done) fail('failed-precondition', 'unknown', 'swapClosed');
  if (until || (!done.took && done.req.kind === 'cover' && !done.req.to)) return {};
  await tellFrom(deps, a.church, done.req);
  if (done.took) await tellLeads(deps, a.church, done.ref, done.req);
  return {};
}

/**
 * How [me] answering [yes] to request [req] goes, before anything else is
 * read: `passed` (請人代's 不方便, left to the others), `declined` (one
 * person asked said 不方便) or `take`; refused unless they were asked and
 * it is open.
 */
export function answerOf(me: string, req: Record<string, unknown>, yes: boolean): 'passed' | 'declined' | 'take' {
  const asked = req.kind === 'cover' ? strings(req.asked).includes(me) : req.to === me;
  if (!asked) fail('permission-denied', 'permissionDenied');
  if (req.status !== 'open') fail('failed-precondition', 'unknown', 'swapClosed');
  if (yes) return 'take';
  // 請人代 leaves it to the others; one person asked (交換, 找一位同工代) ends it.
  return req.kind === 'cover' && !req.to ? 'passed' : 'declined';
}

/**
 * [me] taking request [req] ([answerOf] said `take`) on [today], the
 * rosters, their member doc and 不能服事的日子 read: the taker's name, and
 * the duties of its day and for 交換 the other's after; null when it is
 * void (a day gone by, or it no longer holds). 請人代 is refused unless
 * they are still on the duty's list, free that day, not on it already, and
 * no one of their name is.
 */
export function takenBy(
  me: string,
  req: Record<string, unknown>,
  today: string,
  read: { roster: unknown; other: unknown; off?: boolean; member: Record<string, unknown>; spans: Spans | undefined },
) {
  const [duty, from, dateKey] = [String(req.duty), String(req.from), String(req.dateKey)];
  const swap = req.kind === 'swap';
  const late = dateKey < today || (swap && String(req.toDateKey) < today);
  if (late || read.off || !stillHolds(req.kind as SwapKind, duty, from, swap ? String(req.to) : null, read.roster, read.other)) return null;
  const takerName = swap ? String(req.toName ?? '') : typeof read.member.name === 'string' ? read.member.name : '';
  if (!swap) {
    const listed = ((read.member.zones as Listed['zones']) ?? []).some((z) => z.serviceType === req.serviceId && strings(z.duties).includes(duty));
    // One asked by name (找一位同工代) need not be on the list.
    if ((!listed && req.to !== me) || away(read.spans, dateKey, String(req.serviceId), duty) || !takerName || onDuty(read.roster, duty, me) || nameOnDuty(read.roster, duty, takerName)) {
      fail('failed-precondition', 'unknown');
    }
  }
  return {
    takerName,
    roster: replacedOnDuty(read.roster, duty, from, me, takerName),
    other: swap ? replacedOnDuty(read.other, duty, me, from, String(req.fromName ?? '')) : null,
  };
}

/**
 * Tells who asked how [r] was answered: taken (我來, 接受) or, when one
 * person was asked, 不方便.
 */
async function tellFrom(deps: PushDeps, church: DocumentSnapshot, r: FirebaseFirestore.DocumentData) {
  const say = await readable(deps, church.id, r);
  const taken = r.status === 'taken';
  return notifyMembers(deps, church.id, [r.from], 'swap', (w) => ({
    title: church.get('name') as string,
    body: taken
      ? (r.kind === 'cover' ? w.coverTaken(r.takerName, say(w).day, say(w).line) : w.swapTaken(r.takerName, say(w).toDay, say(w).line))
      : (r.kind === 'swap' ? w.swapDeclined(r.toName, say(w).day, say(w).line) : w.coverDeclined(r.toName, say(w).day, say(w).line)),
    link: `/rosters/${r.serviceId}/${taken && r.kind === 'swap' ? r.toDateKey : r.dateKey}`,
  }));
}

/**
 * Who asked, [me], taking back request [req]: its new status, `withdrawn`;
 * refused unless they asked it and it is still open.
 */
export function withdrawOf(me: string, req: Record<string, unknown>) {
  if (req.from !== me) fail('permission-denied', 'permissionDenied');
  if (req.status !== 'open') fail('failed-precondition', 'unknown', 'swapClosed');
  return 'withdrawn';
}

/**
 * The taker, [me], undoing request [req] at [now] (milliseconds), the duties
 * of its day (`roster`) and for 交換 of the other's (`other`) read: the
 * duties as they go back, and what the request becomes, `open` (請人代 with
 * nobody asked by name: it asks the others again) or `declined`. Refused
 * unless they took it, within [UNDO_MS] (that long exactly is still in
 * time), and the duties are as taking left them.
 */
export function undoOf(me: string, req: Record<string, unknown>, now: number, read: { roster: unknown; other: unknown }) {
  if (req.taker !== me) fail('permission-denied', 'permissionDenied');
  const took = (req.answeredAt as Timestamp | undefined)?.toMillis() ?? 0;
  if (req.status !== 'taken' || now - took > UNDO_MS) fail('failed-precondition', 'unknown', 'swapClosed');
  const [duty, from] = [String(req.duty), String(req.from)];
  // As taking left them: the taker where who asked was, and for 交換 who
  // asked on the other day.
  const asLeft = req.kind === 'cover'
    ? onDuty(read.roster, duty, me) && !onDuty(read.roster, duty, from)
    : stillHolds('swap', duty, me, from, read.roster, read.other);
  if (!asLeft) fail('failed-precondition', 'conflict');
  return {
    roster: replacedOnDuty(read.roster, duty, me, from, String(req.fromName ?? '')),
    other: req.kind === 'swap' ? replacedOnDuty(read.other, duty, from, me, String(req.takerName ?? '')) : null,
    then: req.kind === 'cover' && !req.to ? ('open' as const) : ('declined' as const),
  };
}

/**
 * 復原 of taking request `data.id`, by whoever took it, within [UNDO_MS]
 * and while the rosters are still as it left them: they go back. 請人代 is
 * open again and asks the others once more; 交換 ends as if they had said
 * 不方便. Who asked hears so, and the leads when they had heard it was
 * taken. Undone in the night before who asked heard it was taken (`fromAt`
 * still waiting), they hear nothing now: for 請人代 there is no news, and
 * otherwise at 7:00 they hear the one asked could not.
 */
export async function undoSwap(deps: Deps & PushDeps, caller: Caller | null, data: unknown) {
  const input = record(data);
  if (Object.keys(input).some((k) => !['churchId', 'id'].includes(k))) fail('invalid-argument', 'unknown');
  const a = await churchAccess(deps, caller, data, 'member');
  const me = a.caller.uid;
  const { req, ref, waiting } = await deps.db.runTransaction(async (tx) => {
    const r = await requestIn(tx, deps, a.cid, input);
    const req = r.data()!;
    if (req.taker !== me) fail('permission-denied', 'permissionDenied');
    const roster = await tx.get(rosterOf(deps, a.cid, req.rosterId));
    const other = req.kind === 'swap' ? await tx.get(rosterOf(deps, a.cid, req.toRosterId)) : null;
    const undone = undoOf(me, req, deps.now().getTime(), { roster: roster.get('duties'), other: other?.get('duties') });
    const write = (d: DocumentSnapshot, duties: unknown) =>
      tx.update(d.ref, { duties, via: 'swap', updatedAt: FieldValue.serverTimestamp() });
    write(roster, undone.roster);
    if (other) write(other, undone.other);
    const gone = { taker: FieldValue.delete(), takerName: FieldValue.delete(), leadsAt: FieldValue.delete(), leadsTold: FieldValue.delete() };
    const waiting = req.fromAt instanceof Timestamp;
    // 請人代 opens again for the others; one person asked ends as if they had said 不方便.
    tx.update(r.ref, undone.then === 'open'
      ? { ...gone, status: 'open', answeredAt: FieldValue.delete(), passed: FieldValue.arrayUnion(me), fromAt: null }
      : { ...gone, status: 'declined', answeredAt: Timestamp.fromDate(deps.now()) });
    return { req, ref: r.ref, waiting };
  });
  const say = await readable(deps, a.cid, req);
  const title = a.church.get('name') as string;
  const back = (w: Words) =>
    req.kind === 'swap' ? w.swapUndone(req.takerName, say(w).day, say(w).line)
    : req.to ? w.coverUndone(req.takerName, say(w).day, say(w).line)
    : w.takenBack(req.takerName, say(w).day, say(w).line);
  if (!waiting) await notifyMembers(deps, a.cid, [req.from], 'swap', (w) => ({ title, body: back(w), link: `/rosters/${req.serviceId}/${req.dateKey}` }));
  if (req.leadsTold) {
    const leads = await leadsFor(deps, a.cid, req.serviceId, req.duty);
    // Not 「還是你」: the day is who asked's again, not the leads'.
    const toLeads = (w: Words) =>
      req.kind === 'swap' ? w.swapBackTo(req.takerName, req.fromName)
      : req.to ? w.backTo(req.takerName, say(w).day, say(w).line, req.fromName)
      : back(w);
    await notifyLeads(deps, a.cid, leads, [req.from, me], (w) => ({ title, body: toLeads(w), link: `/rosters/${req.serviceId}/${req.dateKey}` }));
  }
  if (req.kind === 'cover' && !req.to) await sendOrHold(deps, a.church, ref);
  return {};
}

/** 收回: who asked takes back their open request `data.id`. */
export async function withdrawSwap(deps: Deps, caller: Caller | null, data: unknown) {
  const input = record(data);
  if (Object.keys(input).some((k) => !['churchId', 'id'].includes(k))) fail('invalid-argument', 'unknown');
  const a = await churchAccess(deps, caller, data, 'member');
  await deps.db.runTransaction(async (tx) => {
    const r = await requestIn(tx, deps, a.cid, input);
    tx.update(r.ref, { status: withdrawOf(a.caller.uid, r.data()!) });
  });
  return {};
}

/**
 * Who is on [duty] in [list], as one string: each name with whom or which
 * 小組 it is bound to, whatever the order.
 */
function onDutyNow(list: unknown, duty: string) {
  const d = dutiesOf(list).find((x) => x.role === duty);
  const { uids, groups } = (d ?? {}) as { uids?: Record<string, string>; groups?: Record<string, string> };
  return JSON.stringify(names(d?.people).map((n) => [n, uids?.[n] ?? '', groups?.[n] ?? '']).sort());
}

/** One write of a roster day, as its trigger has it. */
export interface RosterWrite {
  before: DocumentSnapshot | undefined;
  after: DocumentSnapshot | undefined;
}

/**
 * A roster of church [cid] written: its open requests that no longer hold
 * (who asked is off it, or the one asked off theirs) are void, each read
 * again with the rosters in a transaction, so one taken meanwhile stays
 * taken. Returns how many.
 *
 * With [write], the write itself, one voided by it remembers who was on the
 * duty before and after (`undo`), and a later write putting that back
 * ([reopenUndone]) opens it again: 復原, or the same by hand.
 */
export async function voidStaleSwaps(deps: Pick<Deps, 'db' | 'now'>, cid: string, rosterId: string, write?: RosterWrite) {
  if (write) await reopenUndone(deps, cid, rosterId, write);
  const col = requests(deps, cid);
  const [mine, theirs] = await Promise.all([
    col.where('rosterId', '==', rosterId).where('status', '==', 'open').get(),
    col.where('toRosterId', '==', rosterId).where('status', '==', 'open').get(),
  ]);
  let voided = 0;
  for (const found of [...mine.docs, ...theirs.docs]) {
    voided += await deps.db.runTransaction(async (tx) => {
      const r = await tx.get(found.ref);
      const req = r.data();
      if (req?.status !== 'open') return 0;
      const roster = await tx.get(rosterOf(deps, cid, req.rosterId));
      const other = req.toRosterId ? await tx.get(rosterOf(deps, cid, req.toRosterId)) : null;
      const holds = (a: unknown, b: unknown) => stillHolds(req.kind, req.duty, req.from, req.to ?? null, a, b);
      if (holds(roster.get('duties'), other?.get('duties'))) return 0;
      let undo: Record<string, unknown> | null = null;
      if (write) {
        const own = req.rosterId === rosterId;
        const now = (own ? roster : other)?.get('duties');
        const before = write.before?.get('duties');
        const was = onDutyNow(before, req.duty);
        const left = onDutyNow(write.after?.get('duties'), req.duty);
        // Only when this write alone did it: it held before, and nothing
        // has touched the duty since.
        if (was !== left && left === onDutyNow(now, req.duty) && holds(own ? before : roster.get('duties'), own ? other?.get('duties') : before)) {
          undo = { rosterId, was, left, at: Timestamp.fromDate(deps.now()) };
        }
      }
      tx.update(r.ref, { status: 'voided', ...(undo ? { undo } : {}) });
      return 1;
    });
  }
  return voided;
}

/**
 * Opens again the requests voided by a change to [rosterId] that [write]
 * takes back exactly: within [UNDO_MS] of voiding, still to come, held by
 * the rosters as they are, and not asked again since. Nobody is asked anew.
 * Once the duty has become anything else, or later than that, they stay
 * void for good. Each is read again in a
 * transaction, so the writes may be heard in any order, and again.
 */
async function reopenUndone(deps: Pick<Deps, 'db' | 'now'>, cid: string, rosterId: string, write: RosterWrite) {
  const found = await requests(deps, cid).where('undo.rosterId', '==', rosterId).get();
  if (found.empty) return;
  const church = await deps.db.doc(`churches/${cid}`).get();
  const today = dateKeyIn(timeZoneOf(church), deps.now());
  for (const doc of found.docs) {
    await deps.db.runTransaction(async (tx) => {
      const r = await tx.get(doc.ref);
      const req = r.data();
      if (req?.status !== 'voided' || req.undo?.rosterId !== rosterId) return;
      const { was, left, at } = req.undo;
      const drop = { undo: FieldValue.delete() };
      // Too late for 復原: the same name set later is a new arrangement.
      if (deps.now().getTime() - at.toMillis() > UNDO_MS) {
        tx.update(r.ref, drop);
        return;
      }
      const roster = await tx.get(rosterOf(deps, cid, req.rosterId));
      const other = req.toRosterId ? await tx.get(rosterOf(deps, cid, req.toRosterId)) : null;
      const now = onDutyNow((req.rosterId === rosterId ? roster : other)?.get('duties'), req.duty);
      // Nothing since it was voided.
      if (now === left) return;
      if (now !== was) {
        tx.update(r.ref, drop);
        return;
      }
      // Put back, but by this write? The one that did may be heard later.
      if (onDutyNow(write.before?.get('duties'), req.duty) !== left || onDutyNow(write.after?.get('duties'), req.duty) !== was) return;
      const theirs = await tx.get(requests(deps, cid).where('rosterId', '==', req.rosterId).where('from', '==', req.from));
      const since = theirs.docs.some((d) => d.get('duty') === req.duty && d.get('createdAt').toMillis() > req.createdAt.toMillis());
      const past = req.dateKey < today || (req.toDateKey !== undefined && req.toDateKey < today);
      const back = !since && !past && stillHolds(req.kind, req.duty, req.from, req.to ?? null, roster.get('duties'), other?.get('duties'));
      tx.update(r.ref, back ? { ...drop, status: 'open' } : drop);
    });
  }
}

/**
 * Every hour: requests asked in the night go out once morning comes (one
 * turned down by then tells the leads instead, [tellDeclined]), and
 * so does the news of one answered in the night, to who asked and the
 * leads; open ones whose day has
 * gone by everywhere are void; and at [NUDGE_HOUR] on a church's clock, a
 * 請人代 nobody took [NUDGE_DAYS] days before its day is told to the leads,
 * once.
 */
export async function sendSwapPushes(deps: PushDeps & Pick<Deps, 'now'>) {
  const now = deps.now();
  const churches = new Map<string, DocumentSnapshot>();
  const churchOf = async (d: DocumentSnapshot) => {
    const cid = d.ref.parent.parent!.id;
    if (!churches.has(cid)) churches.set(cid, await deps.db.doc(`churches/${cid}`).get());
    return churches.get(cid)!;
  };
  let told = 0;
  const due = await deps.db.collectionGroup('swapRequests').where('sendAt', '<=', Timestamp.fromDate(now)).get();
  for (const r of due.docs) {
    await r.ref.update({ sendAt: null });
    const church = await churchOf(r);
    if (r.get('status') === 'open') told += await sendRequest(deps, church, r);
    else if (r.get('status') === 'declined' && r.get('soon') === true) told += await tellDeclined(deps, church, r).catch(pushFailed(church.id, r.id));
  }
  const answered = await deps.db.collectionGroup('swapRequests').where('fromAt', '<=', Timestamp.fromDate(now)).get();
  for (const r of answered.docs) {
    await r.ref.update({ fromAt: null });
    if (['taken', 'declined'].includes(r.get('status'))) told += await tellFrom(deps, await churchOf(r), r.data());
  }
  const leads = await deps.db.collectionGroup('swapRequests').where('leadsAt', '<=', Timestamp.fromDate(now)).get();
  for (const r of leads.docs) {
    if (r.get('status') === 'taken') told += await tellLeads(deps, await churchOf(r), r.ref, r.data());
    else await r.ref.update({ leadsAt: null });
  }
  const past = await deps.db.collectionGroup('swapRequests').where('status', '==', 'open').where('dateKey', '<', earliestDay(now)).get();
  for (const r of past.docs) await r.ref.update({ status: 'voided' });

  const zones = timeZonesAt([NUDGE_HOUR], now);
  if (zones.size === 0) return told;
  const inThreeDays = (z: string) => dateKeyIn(z, new Date(now.getTime() + NUDGE_DAYS * DAY_MS));
  for (const day of new Set([...zones].map(inThreeDays))) {
    const open = await deps.db.collectionGroup('swapRequests').where('status', '==', 'open').where('dateKey', '==', day).get();
    for (const r of open.docs) {
      const req = r.data();
      if (req.kind !== 'cover' || req.nudged) continue;
      const church = await churchOf(r);
      const zone = timeZoneOf(church);
      if (!zones.has(zone) || inThreeDays(zone) !== day) continue;
      await r.ref.update({ nudged: true });
      const say = await readable(deps, church.id, req);
      told += await notifyLeads(deps, church.id, await leadsFor(deps, church.id, req.serviceId, req.duty), [req.from], (w) => ({
        title: church.get('name') as string,
        body: w.uncovered(say(w).day, say(w).line),
        link: `/rosters/${req.serviceId}/${req.dateKey}`,
      }));
    }
  }
  return told;
}
