import { FieldValue, type DocumentSnapshot } from 'firebase-admin/firestore';
import type { Storage } from 'firebase-admin/storage';

import { CHURCH_ID, isChurchOpen } from './access.js';
import { dropConsents, type CalDeps } from './calendar.js';
import { forgetCalendarFeeds } from './calendarFeed.js';
import { runEach, strings, type Deps } from './common.js';
import { rosterGroups } from './eventRosters.js';
import { leaveFamilies } from './family.js';
import { identitiesOf, identitiesWrite, pastorOfAll, pastorOnly, renamedDuty, sameIdentity, type Identity } from './identities.js';
import type { NamedIdentity, Words } from './languages.js';
import { ministriesOf } from './ministries.js';
import { forgetNotificationsFrom } from './notificationList.js';
import { ICON_FILES, iconStoragePath, makeIcons } from './icons.js';
import { personName } from './limits.js';
import { overseersIn, type Overseen } from './overseers.js';
import { adminUids, notifyMembers, type PushDeps } from './push.js';
import { loggable } from './redact.js';
import { renameInChurch } from './renames.js';
import { rosterDay, rosterLink, serviceNames } from './rosters.js';
import { dateKeyIn, timeZoneOf } from './timeZones.js';

/**
 * Who made a Firestore write, from a trigger's auth context: the uid of a
 * person, or undefined for the backend itself (authType `system`).
 */
export const editorOf = (auth: { authType: string; authId?: string }) =>
  auth.authType === 'system' ? undefined : auth.authId;

/**
 * Who did it, for the weekly record (activity.ts): a person only. The backend
 * writing (Admin SDK) reaches a trigger as `service_account` in prod and as
 * `system` for the platform's own writes; neither is a person, and what a
 * callable does is recorded for its caller where it runs.
 */
export const personOf = (auth: { authType: string; authId?: string }) =>
  auth.authType === 'system' || auth.authType === 'service_account' ? undefined : auth.authId;

/**
 * A member doc deleted: removed by an admin, left on their own, or their
 * account deleted. The church's notifications in their 通知列表 go with
 * them, so do their 不能服事的日子 (#91), their place in a 家人 (family.ts)
 * and the link of their 服事 in the phone's calendar (calendarFeed.ts), and
 * their leaving is told to the admins; one failing never stops the others.
 * A calendar they connected is let go of by a trigger of its own
 * (`onConnectorRemoved`), which is tried again: this one is not, or the
 * admins would hear twice that they left.
 */
export async function onMemberDeleted(
  deps: Deps & PushDeps,
  cid: string,
  member: DocumentSnapshot,
  deletedBy: string | undefined,
) {
  return runEach(`member ${cid}/${member.id} deleted`, {
    memberLeft: () => onMemberLeft(deps, cid, member, deletedBy),
    notifications: () => forgetNotificationsFrom(deps.db, member.id, cid),
    unavailable: () => deps.db.doc(`churches/${cid}/unavailable/${member.id}`).delete().then(() => true),
    calendarFeed: () => forgetCalendarFeeds(deps, { uid: member.id, cid }).then(() => true),
    family: () => leaveFamilies(deps, cid, member.id).then(() => true),
  });
}

/**
 * A member doc changed. An admin who is no longer one cannot finish
 * connecting a calendar; one they connected stays, as long as they are in
 * the church (they may disconnect it themselves, calendarDisconnect).
 */
export async function onMemberUpdated(deps: CalDeps, cid: string, before: DocumentSnapshot, after: DocumentSnapshot) {
  if (before.get('role') !== 'admin' || after.get('role') === 'admin') return;
  await dropConsents(deps, cid, after.id);
}

/**
 * A member's name lives on each member doc (what the church sees) and on
 * users/{uid} (what they edit). Rules let them write only the latter, so
 * this copies a changed name to every church they belong to, and to the
 * rosters and staff orders there, which hold names.
 */
export async function syncProfileName(
  deps: Deps,
  uid: string,
  before: DocumentSnapshot | undefined,
  after: DocumentSnapshot | undefined,
) {
  const raw = after?.get('name') as unknown;
  const name = personName(raw);
  if (!after?.exists || name === '') return 0;
  if (before?.get('name') === raw) return 0;
  const memberships = await deps.db.collectionGroup('members').where('uid', '==', uid).get();
  const stale = memberships.docs.filter((m) => m.get('name') !== name);
  // Each church's rosters and staff orders first, the member doc last: tried
  // again, the member still has the old name to find them by.
  await Promise.all(
    stale.map(async (m) => {
      const cid = m.ref.parent.parent!.id;
      await renameInChurch(deps, cid, uid, String(m.get('name') ?? ''), name);
      await m.ref.update({ name });
    }),
  );
  return stale.length;
}

/**
 * When someone leaves a church on their own (their own uid deleted the
 * doc, not an admin), tell the church's admins (同工退出, `memberLeft`),
 * and who oversees the services they were in and the days they are still
 * on (overseers.ts: 行政, those services' 負責人 and 牧者, an event's
 * group's; `rosterOversight`): which days from today, when any. The
 * admins open 同工; the others a page they can use: the first of those
 * days they oversee, else their service's 同工 (行政 the church's).
 */
export async function onMemberLeft(
  deps: PushDeps & Pick<Deps, 'now'>,
  cid: string,
  member: DocumentSnapshot,
  deletedBy: string | undefined,
) {
  if (!deletedBy || deletedBy !== member.id) return 0;
  const church = await deps.db.doc(`churches/${cid}`).get();
  if (!isChurchOpen(church)) return 0;
  const name = (member.get('name') as string | undefined) || null;
  const today = dateKeyIn(timeZoneOf(church), deps.now());
  const rosters = deps.db.collection(`churches/${cid}/rosters`);
  // An event's roster under way since before today too.
  const [ahead, ongoing, services] = await Promise.all([
    rosters.where('dateKey', '>=', today).get(),
    rosters.where('endDateKey', '>=', today).get(),
    serviceNames(deps, cid),
  ]);
  const docs = new Map([...ahead.docs, ...ongoing.docs].map((r) => [r.id, r]));
  const days = [...docs.values()]
    .map((r) => ({ r, day: rosterDay(r) }))
    .filter(({ day }) => day && !day.cancelled && day.holders.has(member.id))
    .sort((a, b) => a.day!.dateKey.localeCompare(b.day!.dateKey));
  // Each service (or event) once, its days in order.
  const serving = new Map<string, [string, string[]]>();
  for (const { day } of days) {
    const key = day!.event ? `ev:${day!.event.id}` : `service:${day!.serviceId}`;
    const [, keys] = serving.get(key) ?? [day!.name(services), []];
    serving.set(key, [day!.name(services), [...keys, day!.dateKey]]);
  }
  const zones = (member.get('zones') as { serviceType?: unknown }[] | undefined) ?? [];
  const theirs = new Set([
    ...strings(member.get('zoneTypes')),
    ...zones.map((z) => z?.serviceType).filter((t): t is string => typeof t === 'string'),
    ...days.flatMap(({ day }) => (day!.serviceId ? [day!.serviceId] : [])),
  ]);
  // Who oversees what, by service or event group: the admins and 行政 whatever they were in.
  const keyOf = (r: DocumentSnapshot, serviceId: string | null) =>
    serviceId ? `service:${serviceId}` : `group:${rosterGroups(r).join(' ')}`;
  const overseen = new Map<string, Overseen>([
    ['group:', { serviceId: null, groups: [] }],
    ...[...theirs].map((serviceId): [string, Overseen] => [`service:${serviceId}`, { serviceId }]),
    ...days.flatMap(({ r, day }): [string, Overseen][] =>
      day!.serviceId ? [] : [[keyOf(r, null), { serviceId: null, groups: rosterGroups(r) }]]),
  ]);
  const overseersOfKey = new Map<string, Set<string>>();
  for (const [key, of] of overseen) {
    overseersOfKey.set(key, new Set([...await overseersIn(deps, cid, of)].filter(([, sight]) => sight === 'all').map(([uid]) => uid)));
  }
  const office = overseersOfKey.get('group:')!;
  // What each opens (`?left`: as 同工退出 in the 通知列表): the first of
  // those days they oversee; with none, a service's 負責人 its 同工, 行政 the church's.
  const opens = (uid: string) => {
    const first = days.find(({ r, day }) => overseersOfKey.get(keyOf(r, day!.serviceId))?.has(uid));
    if (first) return `${rosterLink(first.day!)}?left`;
    const led = office.has(uid) ? undefined : [...theirs].find((id) => overseersOfKey.get(`service:${id}`)?.has(uid));
    return led ? `/me/groups/service/${led}/staff?left` : '/me/members';
  };
  const admins = await adminUids(deps.db, cid);
  const message = (link: string) => (w: Words) => ({
    title: church.get('name') as string,
    body: serving.size ? w.memberLeftServing(name, [...serving.values()]) : w.memberLeft(name),
    link,
  });
  const byLink = new Map<string, string[]>();
  for (const uid of new Set([...overseersOfKey.values()].flatMap((s) => [...s]))) {
    if (admins.includes(uid) || uid === member.id) continue;
    const link = opens(uid);
    byLink.set(link, [...(byLink.get(link) ?? []), uid]);
  }
  let sent = await notifyMembers(deps, cid, admins, 'memberLeft', message('/me/members'));
  for (const [link, uids] of byLink) sent += await notifyMembers(deps, cid, uids, 'rosterOversight', message(link));
  return sent;
}

/**
 * A member given a 身分 by someone else (an admin, a 負責人 naming a
 * 小組長, the backend) is told what they are now: one push, opening 首頁,
 * where 開始使用 shows what to do first. Not what they gave themself, nor
 * what was taken away. Returns how many devices it reached.
 */
export async function onIdentitiesGiven(
  deps: PushDeps,
  cid: string,
  before: DocumentSnapshot,
  after: DocumentSnapshot,
  editor: string | undefined,
) {
  if (!after.exists) return 0;
  // Written by the backend: who asked it to, if it says.
  const write = identitiesWrite(before, after);
  editor ??= write?.by;
  if (editor === after.id) return 0;
  // A duty renamed is still led by whoever led it.
  const had = identitiesOf(before.data() ?? {}).map((i) => renamedDuty(i, write?.dutyRenamed));
  // A 牧者 of more services is told only of those added; of fewer, nothing.
  const pastorOf = new Set(had.flatMap((h) => (h.kind === 'pastor' ? (h.services ?? []) : [])));
  const same = onlyReshaped(before, after);
  const given = identitiesOf(after.data()!).flatMap((i): Identity[] => {
    if (had.some((h) => sameIdentity(h, i)) || (same && i.kind === 'pastor')) return [];
    if (i.kind !== 'pastor' || !i.services) return [i];
    const more = i.services.filter((s) => !pastorOf.has(s));
    return more.length > 0 ? [{ kind: 'pastor', services: more }] : [];
  });
  if (given.length === 0) return 0;
  const root = deps.db.doc(`churches/${cid}`);
  const smallGroupIds = given.flatMap((i) => ('smallGroup' in i ? [i.smallGroup] : []));
  const [church, services, ministries, ...smallGroups] = await deps.db.getAll(
    root,
    root.collection('settings').doc('services'),
    root.collection('settings').doc('ministries'),
    ...smallGroupIds.map((id) => root.collection('smallGroups').doc(id)),
  );
  if (!isChurchOpen(church)) return 0;
  const serviceList = (services.get('services') as { id: string; name: string }[] | undefined) ?? [];
  const service = (id: string) => serviceList.find((s) => s.id === id)?.name ?? id;
  const ministry = (id: string) => ministriesOf(ministries).find((m) => m.id === id)?.name ?? id;
  const smallGroup = (id: string) => (smallGroups.find((g) => g.id === id)?.get('name') as string | undefined) ?? id;
  const named = (i: Identity): NamedIdentity => {
    if (i.kind === 'admin' || i.kind === 'office') return i;
    if (i.kind === 'pastor') return { kind: 'pastor', of: i.services?.map(service) ?? null };
    if (i.kind === 'dutyLead') return { kind: 'lead', of: `${service(i.service)}${i.duty}` };
    if ('service' in i) return { kind: 'lead', of: service(i.service) };
    if ('ministry' in i) return { kind: 'lead', of: ministry(i.ministry) };
    return { kind: 'smallGroupLead', of: smallGroup(i.smallGroup) };
  };
  return notifyMembers(deps, cid, [after.id], 'identity', (w) => ({
    title: church.get('name') as string,
    body: w.identityGiven(given.map(named)),
    link: '/home',
  }));
}

/**
 * Whether a 牧者 [before] is only kept by the other shape [after] (of given
 * services, or the one kind; identities.ts asOnePastor): moved
 * (scripts/migrate-pastor-services.ts), given a service back or taken off
 * it (setServicePastor), or restored. They were a 牧者 already, so are given
 * nothing, whatever they lead now. The list of what is taken off them
 * (`pastorOff`) tells: those write it, or take it away; an older app, which
 * makes one of the other kind by an admin's choice, leaves it be.
 */
function onlyReshaped(before: DocumentSnapshot, after: DocumentSnapshot) {
  const pastors = (d: DocumentSnapshot) => identitiesOf(d.data() ?? {}).filter((i) => i.kind === 'pastor');
  const [was, now] = [pastors(before), pastors(after)];
  if (was.length === 0 || now.length === 0 || was.some(pastorOfAll) === now.some(pastorOfAll)) return false;
  const listed = (d: DocumentSnapshot) => d.get('pastorOff') !== undefined;
  return now.some(pastorOfAll) ? listed(after) : listed(before) && !listed(after);
}

/**
 * A member made a whole church's 牧者, neither 管理員 nor 行政
 * ([pastorOnly]): every service's 服事表異動 (`rosterOversight`) muted
 * until they turn it on (設定 → 通知). Only as they become one: what
 * they chose since stays, and so does what a 牧者 of given services chose
 * when made the one kind ([onlyReshaped]). Returns whether
 * it muted it.
 */
export async function onPastorMade(deps: Pick<Deps, 'db'>, cid: string, before: DocumentSnapshot, after: DocumentSnapshot) {
  if (!after.exists || !pastorOnly(after.data()!) || (before.exists && pastorOnly(before.data()!))) return false;
  if (onlyReshaped(before, after)) return false;
  await after.ref.update({ 'notificationPrefs.muted': FieldValue.arrayUnion('rosterOversight') });
  return true;
}

export type LogoDeps = Deps & { bucket: Pick<ReturnType<Storage['bucket']>, 'file' | 'getFiles'> };

/**
 * After a logo upload: make the home-screen icons next to it, then bump the
 * church's logoVersion so apps refetch it and the church page links the new
 * icons (logoIcons says they exist for that version). A logo that cannot be
 * read still gets its version; the church page then uses it as is.
 */
export async function onLogoUploaded(deps: LogoDeps, path: string, generation: string) {
  const match = new RegExp(`^churches/(${CHURCH_ID})/logo\\.png$`).exec(path);
  if (!match) return false;
  const cid = match[1];
  const ref = deps.db.doc(`churches/${cid}`);
  if (!(await ref.get()).exists) return false;

  let icons = false;
  try {
    const [logo] = await deps.bucket.file(path).download();
    const made = await makeIcons(logo);
    await Promise.all(
      ICON_FILES.map((f) =>
        deps.bucket.file(iconStoragePath(cid, generation, f)).save(made[f], { contentType: 'image/png', resumable: false }),
      ),
    );
    icons = true;
  } catch (e) {
    console.error(`onLogoUploaded: no icons for ${cid}`, loggable(e));
  }

  const applied = await deps.db.runTransaction(async (tx) => {
    const current = (await tx.get(ref)).get('logoVersion') as string | undefined;
    // Two uploads close together can finish out of order; the newer wins.
    if (current && /^\d+$/.test(current) && /^\d+$/.test(generation) && BigInt(current) > BigInt(generation)) return false;
    tx.update(ref, { logoVersion: generation, logoIcons: icons ? generation : FieldValue.delete() });
    return true;
  });

  // Icons of older logos are no longer linked from anywhere. Never touch a
  // newer upload's: its trigger may still be about to link them. A late,
  // older upload removes only its own.
  const [files] = await deps.bucket.getFiles({ prefix: `churches/${cid}/logo-` });
  const versionOf = (name: string) => /\/logo-(\d+)-[^/]+$/.exec(name)?.[1];
  const stale = files.filter((f) => {
    const v = versionOf(f.name);
    if (!v || !/^\d+$/.test(generation)) return false;
    return applied ? BigInt(v) < BigInt(generation) : v === generation;
  });
  await Promise.all(stale.map((f) => f.delete({ ignoreNotFound: true })));
  return true;
}
