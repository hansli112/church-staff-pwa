import { Timestamp, type DocumentSnapshot } from 'firebase-admin/firestore';
import type { Storage } from 'firebase-admin/storage';

import { churchAccess, churchClosed, churchId, isChurchOpen } from './access.js';
import { clearCache, forgetCalendar, type CalDeps } from './calendar.js';
import { forgetCalendarFeeds } from './calendarFeed.js';
import { forgetLinkSource, moveLinkFetch } from './churchLink.js';
import { followTimeZone } from './eventSync.js';
import { DAY_MS, fail, requireCaller, runEach, serverTime, text, type Caller, type Deps } from './common.js';
import { forgetInvites } from './invites.js';
import { forgetJoinedPushes } from './joinedPushes.js';
import { forgetHeldNotifications } from './nightHold.js';
import { requestState, takesJoinRequests } from './joinRequests.js';
import { languageOf, words } from './languages.js';
import { personName, TEXT_LIMITS } from './limits.js';
import { forgetPending } from './pendingMembers.js';
import { withZones, type Zone } from './staff.js';
import { forgetWebhook } from './webhook.js';
import { DEFAULT_TIME_ZONE, isChurchTimeZone, type ChurchTimeZone } from './timeZones.js';

/** How long a deleted church can be restored. */
export const RESTORE_DAYS = 30;

/**
 * Whether [name] is a web address, not a name: what someone pastes into the
 * name field when all they have is an invite link. Apps from before the join
 * page took a pasted link (the old ones) show 沒有成功 for it.
 */
export const isWebAddress = (name: string) => /^(?:[a-z][a-z0-9+.-]*:\/\/|www\.|marthasit\.com(?:\/|$))/i.test(name);

/** The church name in [v]: a name, not a web address. */
function churchName(v: unknown): string {
  const name = text(v, TEXT_LIMITS.churchName);
  if (isWebAddress(name)) fail('invalid-argument', 'unknown', 'nameIsUrl');
  return name;
}

/**
 * Creates a church with the caller as its admin. Two churches may have the
 * same name: nothing finds a church by its name.
 */
export async function createChurch(deps: Deps, caller: Caller | null, data: unknown) {
  const c = requireCaller(caller);
  const input = data as { name?: unknown; timeZone?: unknown; language?: unknown; country?: unknown } | null;
  const name = churchName(input?.name);
  const country = newChurchCountry(input?.country);
  return {
    churchId: await openChurch(deps, c, name, {
      timeZone: newChurchTimeZone(input?.timeZone),
      language: input?.language,
      extra: country ? { country } : undefined,
    }),
  };
}

/**
 * The countries the app has national holidays for (HolidayCountry in
 * app/lib/domain/holidays.dart). A church's `country` is one of these or
 * 'other' (its admin's pick, firestore.rules), or absent: the app then
 * goes by the time zone.
 */
export const HOLIDAY_COUNTRIES = ['TW', 'HK', 'MO', 'CN', 'SG', 'MY', 'US', 'CA', 'JP', 'KR', 'DE', 'GB', 'AU'] as const;

/**
 * The country a new church is in: its maker's phone's region when it is
 * one of [HOLIDAY_COUNTRIES] (the app sends no other), else none.
 */
export function newChurchCountry(v: unknown): string | undefined {
  if (v === undefined || v === null) return undefined;
  if (!(HOLIDAY_COUNTRIES as readonly unknown[]).includes(v)) fail('invalid-argument', 'unknown');
  return v as string;
}

/**
 * The time zone a new church is in: the one the app asks for (its maker's
 * phone's, zones.ts), or, from an app too old to ask, [DEFAULT_TIME_ZONE].
 */
export function newChurchTimeZone(v: unknown): ChurchTimeZone {
  if (v === undefined || v === null) return DEFAULT_TIME_ZONE;
  if (!isChurchTimeZone(v)) fail('invalid-argument', 'unknown');
  return v;
}

/**
 * The language of whoever makes a church: the one their app says it shows
 * ([asked], an AppLanguage tag), else the one it last said (users/{uid}.appLocale).
 */
export const makersLanguage = (asked: unknown, profile: DocumentSnapshot) => languageOf(asked ?? profile.get('appLocale'));

/**
 * Sets the church's time zone (admins). Its days, reminders and the
 * calendar's times follow; services' rosters keep their dates, events'
 * take their events' days on the new clock. The calendar's cached months,
 * which are the old zone's, are dropped, and the church link's next fetch
 * moves to its time on the new clock.
 */
export async function setChurchTimeZone(deps: CalDeps, caller: Caller | null, data: unknown) {
  const { cid } = await churchAccess(deps, caller, data, 'admin');
  const timeZone = (data as { timeZone?: unknown }).timeZone;
  if (!isChurchTimeZone(timeZone)) fail('invalid-argument', 'unknown');
  await deps.db.runTransaction(async (tx) => {
    const ref = deps.db.doc(`churches/${cid}`);
    const church = await tx.get(ref);
    const moveFetch = await moveLinkFetch(deps, tx, cid, timeZone);
    // Closed since the access check: as any write there.
    if (!isChurchOpen(church)) churchClosed();
    tx.update(ref, { timeZone });
    moveFetch();
  });
  await clearCache(deps, cid);
  await followTimeZone(deps, cid, timeZone);
  return {};
}

/** Renames the church (an admin), as everyone in it sees it. */
export async function renameChurch(deps: Deps, caller: Caller | null, data: unknown) {
  const { cid } = await churchAccess(deps, caller, data, 'admin');
  const name = churchName((data as { name?: unknown }).name);
  await deps.db.runTransaction(async (tx) => {
    const ref = deps.db.doc(`churches/${cid}`);
    // Closed since the access check: as any write there.
    if (!isChurchOpen(await tx.get(ref))) churchClosed();
    tx.update(ref, { name });
  });
  return {};
}

/**
 * The answers to 你從哪裡知道馬大別忙 (HeardFrom in app/lib/data/backend.dart),
 * in the order offered. Codes only: no free text, so nothing personal.
 */
export const HEARD_FROM = ['friend', 'chat_group', 'search', 'app_store', 'instagram', 'facebook', 'threads', 'youtube', 'other'] as const;

/**
 * Where the church's maker heard of the app (an admin), asked once after
 * creating it: `heardFrom` on the church doc. Answering again replaces it.
 */
export async function setHeardFrom(deps: Deps, caller: Caller | null, data: unknown) {
  const { cid } = await churchAccess(deps, caller, data, 'admin');
  const answer = (data as { answer?: unknown }).answer;
  if (!(HEARD_FROM as readonly unknown[]).includes(answer)) fail('invalid-argument', 'unknown');
  await deps.db.runTransaction(async (tx) => {
    const ref = deps.db.doc(`churches/${cid}`);
    // Closed since the access check: as any write there.
    if (!isChurchOpen(await tx.get(ref))) churchClosed();
    tx.update(ref, { heardFrom: { answer, at: serverTime() } });
  });
  return {};
}

/**
 * Creates church [name] with [c] as its admin, in one transaction with the
 * name reservation. [services] and the admin's [zones] and [groups] come
 * from a move; [extra] goes on the church doc. Returns the church ID.
 *
 * Without [services], it starts with a Sunday service in its maker's
 * language ([makersLanguage]). It is the church's own from then on,
 * whoever reads it (testdata/church_rules.json, defaultServices).
 */
export async function openChurch(
  deps: Deps,
  c: Caller,
  name: string,
  opts: {
    services?: { services: unknown[]; ids: string[] };
    admin?: { name?: string; groups?: string[]; zones?: Zone[]; notificationPrefs?: { muted: string[]; reminderTiming?: string } };
    extra?: Record<string, unknown>;
    /** A church ID picked beforehand, e.g. for data written first. */
    cid?: string;
    timeZone?: ChurchTimeZone;
    /** The maker's app's language, an AppLanguage tag. */
    language?: unknown;
  } = {},
) {
  if (!c.emailVerified) fail('failed-precondition', 'unverifiedEmail');

  const { db } = deps;
  const churchRef = opts.cid ? db.doc(`churches/${opts.cid}`) : db.collection('churches').doc();
  const cid = churchRef.id;
  const profile = await db.doc(`users/${c.uid}`).get();
  const memberName = personName(opts.admin?.name) || personName(profile.get('name')) || personName(c.name);
  const defaults = words(makersLanguage(opts.language, profile)).newChurchServices;
  const services = opts.services ?? { services: defaults, ids: defaults.map((s) => s.id) };

  await db.runTransaction(async (tx) => {
    tx.create(churchRef, {
      name,
      status: 'active',
      createdBy: c.uid,
      createdAt: serverTime(),
      deletedAt: null,
      timeZone: opts.timeZone ?? DEFAULT_TIME_ZONE,
      ...opts.extra,
    });
    tx.create(churchRef.collection('members').doc(c.uid), {
      uid: c.uid,
      name: memberName,
      email: c.email ?? '',
      role: 'admin',
      groups: opts.admin?.groups ?? [],
      ...withZones(opts.admin?.zones ?? []),
      ...(opts.admin?.notificationPrefs ? { notificationPrefs: opts.admin.notificationPrefs } : {}),
      joinedAt: serverTime(),
    });
    tx.create(churchRef.collection('settings').doc('services'), { ...services, updatedAt: serverTime() });
  });
  return cid;
}

/** Marks the church deleted. Restorable for [RESTORE_DAYS] days. */
export async function deleteChurch(deps: Deps, caller: Caller | null, data: unknown) {
  const { cid } = await churchAccess(deps, caller, data, 'admin');
  await deps.db.runTransaction(async (tx) => {
    const ref = deps.db.doc(`churches/${cid}`);
    // Only an open church can be deleted, checked again here: deleting and
    // restoring a church the operator just suspended would reopen it.
    if (!isChurchOpen(await tx.get(ref))) churchClosed();
    tx.update(ref, { status: 'deleted', deletedAt: Timestamp.fromDate(deps.now()) });
  });
  return {};
}

/**
 * Reopens a church its admin deleted, within [RESTORE_DAYS] days. An open
 * church stays as it is; a suspended one, or one deleted too long ago, is
 * closed for good as far as its admin goes.
 */
export async function restoreChurch(deps: Deps, caller: Caller | null, data: unknown) {
  const { cid } = await churchAccess(deps, caller, data, 'admin', { closed: 'allow' });
  await deps.db.runTransaction(async (tx) => {
    const ref = deps.db.doc(`churches/${cid}`);
    const snap = await tx.get(ref);
    if (isChurchOpen(snap)) return;
    if (snap.get('status') !== 'deleted') churchClosed();
    const deletedAt = snap.get('deletedAt') as Timestamp | null;
    if (deletedAt && deps.now().getTime() - deletedAt.toMillis() > RESTORE_DAYS * DAY_MS) churchClosed();
    tx.update(ref, { status: 'active', deletedAt: null });
  });
  return {};
}

export type PurgeDeps = CalDeps & { bucket?: Pick<ReturnType<Storage['bucket']>, 'deleteFiles'> };

/**
 * Forgets everything kept about church [cid] outside its churches/{cid}
 * tree. Each store's own module says how; add a step here with any new
 * store that keeps something per church. The steps run side by side; it
 * throws, after all have run, when any failed.
 */
export function forgetChurch(deps: PurgeDeps, cid: string) {
  return runEach(`purge ${cid}`, {
    calendar: () => forgetCalendar(deps, cid),
    calendarFeeds: () => forgetCalendarFeeds(deps, { cid }),
    webhook: () => forgetWebhook(deps, cid),
    churchLink: () => forgetLinkSource(deps, cid),
    invites: () => forgetInvites(deps, cid),
    joinedPushes: () => forgetJoinedPushes(deps, cid),
    heldNotifications: () => forgetHeldNotifications(deps, cid),
    // Reads the pending members, so before the tree goes.
    pendingClaims: () => forgetPending(deps, cid),
    // The logo and the icons made from it.
    logo: async () => deps.bucket?.deleteFiles({ prefix: `churches/${cid}/` }),
  });
}

/**
 * Removes every church deleted more than [RESTORE_DAYS] days ago: what
 * other stores keep about it ([forgetChurch]), then the churches/{cid}
 * tree and its name reservation. A church whose stores could not all be
 * forgotten is left for the next run: the church doc is what finds them.
 */
export async function purgeDeletedChurches(deps: PurgeDeps) {
  const cutoff = Timestamp.fromMillis(deps.now().getTime() - RESTORE_DAYS * DAY_MS);
  const expired = await deps.db
    .collection('churches')
    .where('status', '==', 'deleted')
    .where('deletedAt', '<', cutoff)
    .get();
  const purged: string[] = [];
  for (const doc of expired.docs) {
    try {
      await forgetChurch(deps, doc.id);
    } catch {
      continue;
    }
    await deps.db.recursiveDelete(doc.ref);
    purged.push(doc.id);
  }
  return purged;
}

/**
 * Where the church page serves a church's logo, under its church URL. The
 * version is the logo's storage generation, so a new logo is a new URL.
 */
export function publicLogoPath(cid: string, version: string, file = 'logo.png') {
  return `/c/${cid}/icons/${version}/${file}`;
}

/**
 * Name and logo of an active church, for someone opening its church URL
 * who is not a member. Public: the same is on the church page anyway.
 * Also whether it takes requests to join (申請加入, #88) and, signed in,
 * how the caller's stands, and whether they are a member already (the
 * app showed them this page on a list of churches that was behind).
 */
export async function churchPreview(deps: Deps, caller: Caller | null, data: unknown) {
  const cid = churchId((data as { churchId?: unknown })?.churchId);
  const snap = await deps.db.doc(`churches/${cid}`).get();
  if (!isChurchOpen(snap)) fail('not-found', 'notFound');
  const version = snap.get('logoVersion') as string | undefined;
  const [joinRequest, member] = caller
    ? await Promise.all([
        requestState(deps, cid, caller.uid),
        deps.db.doc(`churches/${cid}/members/${caller.uid}`).get().then((m) => m.exists),
      ])
    : [null, false];
  return {
    churchId: cid,
    name: snap.get('name') as string,
    logoPath: version ? publicLogoPath(cid, version) : null,
    takesJoinRequests: takesJoinRequests(snap),
    joinRequest,
    member,
  };
}
