import { createHmac, randomBytes, randomUUID } from 'node:crypto';

import { Timestamp, type DocumentSnapshot, type QueryDocumentSnapshot } from 'firebase-admin/firestore';

import { churchAccess, isChurchOpen } from './access.js';
import { fail, isHttps, type Caller, type Deps } from './common.js';
import { LIMITS } from './limits.js';
import { ministriesOf } from './ministries.js';
import { groupsOf } from './powers.js';
import { keptServices } from './rosters.js';
import { seal, unseal } from './sealing.js';
import { dateKeyIn, timeZoneOf, wallClock } from './timeZones.js';
import { loggable } from './redact.js';
import type { Via } from './rosterNews.js';

/**
 * 外部通知 (webhooks): a church's admin gives an https URL; the backend
 * makes the secret, and POSTs a JSON notice there when the calendar or the rosters
 * change, and, if asked, the week's rosters once a week (weeklyRoster.ts),
 * e.g. for n8n to forward to a LINE group.
 *
 * Callers only say what happened in which church ([notify], [queue]); this
 * module decides whether it goes out (the church is open, has a URL and
 * has that event's group on), wraps it in the envelope every notice
 * shares, signs it and records how it went.
 *
 * - churches/{cid}/settings/webhook: what admins see (URL, which events,
 *   when 每週服事表 goes, the last delivery). Backend writes only; admins
 *   read.
 * - webhookSecrets/{cid}: the secret, sealed (sealing.ts) with the key the
 *   wiring gives as `secretKey`. No client reads or writes it; admins read
 *   it through [webhookSecret]. One a church typed before secrets were
 *   always made here is kept and read the same way.
 * - webhookOutbox/{cid}/rosterChanges/{id}, .../calendarChanges/{id}:
 *   roster and calendar changes not sent yet. Backend only.
 *
 * 每天一則 (`digestHour` in the settings): instead of a notice per calendar
 * change and one per 5 minutes of roster changes, both are kept in the
 * outbox and go as one `digest.daily` at that hour on the church's clock
 * (sendDigests); nothing changed, nothing sent.
 *
 * Each notice is signed: X-Martha-Signature is `sha256=` and the hex
 * HMAC-SHA256 of `<X-Martha-Timestamp>.<body>`, so a receiver can check it
 * came from here and is not a replay. One attempt, 5 seconds, no redirects,
 * no retries; a failure is recorded and never fails what the user did.
 */
export type WebhookDeps = Deps & { secretKey: string };

/** Events and the switch that turns each on. */
export type WebhookEvent =
  | 'ping'
  | 'calendar.created'
  | 'calendar.updated'
  | 'calendar.deleted'
  | 'roster.changed'
  | 'roster.weekly'
  | 'digest.daily';
export type EventGroup = 'calendar' | 'roster' | 'weekly';
export const groupOf = (event: WebhookEvent): EventGroup | null =>
  event === 'ping' || event === 'digest.daily' ? null : event === 'roster.weekly' ? 'weekly' : event.startsWith('calendar.') ? 'calendar' : 'roster';

/**
 * 每週服事表 (`roster.weekly`, weeklyRoster.ts): on [weekday] (1 Monday …
 * 7 Sunday) at [hour] on the church's clock, the next 7 days' rosters of
 * its services but those in [skip]. Turned on by `events.weekly`.
 */
export interface Weekly {
  weekday: number;
  hour: number;
  skip: string[];
}

/** The hours it may go at, as the duty reminders' (notifications.ts REMINDER_HOURS); Monday 19:00 until set. */
export const WEEKLY_HOURS = { first: 6, last: 22 } as const;
/** The hours 每天一則 may go at: the whole day, since what takes a webhook is mostly a system (DigestHours in models.dart). */
export const DIGEST_HOURS = { first: 0, last: 23 } as const;
export const WEEKLY_DEFAULT: Weekly = { weekday: 1, hour: 19, skip: [] };

const isWeekly = (v: unknown): v is Weekly => {
  const w = v as Partial<Weekly> | null | undefined;
  return (
    typeof w === 'object' && w !== null &&
    Number.isInteger(w.weekday) && w.weekday! >= 1 && w.weekday! <= 7 &&
    Number.isInteger(w.hour) && w.hour! >= WEEKLY_HOURS.first && w.hour! <= WEEKLY_HOURS.last &&
    Array.isArray(w.skip) && w.skip.length <= LIMITS.services &&
    w.skip.every((s) => typeof s === 'string' && s.length > 0 && s.length <= 100)
  );
};

/** The church's 每週服事表 as [settings] has it, or the default. */
export const weeklyOf = (settings: DocumentSnapshot): Weekly => {
  const w = settings.get('weekly');
  return isWeekly(w) ? { weekday: w.weekday, hour: w.hour, skip: w.skip } : WEEKLY_DEFAULT;
};

/** The church's 每天一則 hour (0–23 on its clock, as [DIGEST_HOURS]), or null: changes go out as they happen. */
export const digestHourOf = (settings: DocumentSnapshot): number | null => {
  const h = settings.get('digestHour');
  return Number.isInteger(h) && h >= DIGEST_HOURS.first && h <= DIGEST_HOURS.last ? (h as number) : null;
};

/** Roster changes are batched: at most this many are listed in one notice. */
export const MAX_LISTED = 200;

const TIMEOUT_MS = 5000;

export const settingsRef = (deps: Deps, cid: string) => deps.db.doc(`churches/${cid}/settings/webhook`);
const secretRef = (deps: Deps, cid: string) => deps.db.doc(`webhookSecrets/${cid}`);
const outboxRef = (deps: Deps, cid: string) => deps.db.doc(`webhookOutbox/${cid}`);

export interface Delivery {
  ok: boolean;
  status: number | null;
  error: 'timeout' | 'network' | 'http' | null;
}

export const signature = (secret: string, timestamp: string, body: string) =>
  `sha256=${createHmac('sha256', secret).update(`${timestamp}.${body}`).digest('hex')}`;

const newSecret = () => `whsec_${randomBytes(24).toString('base64url')}`;

async function storeSecret(deps: WebhookDeps, cid: string, secret: string) {
  await secretRef(deps, cid).set({ secret: seal(secret, deps.secretKey), updatedAt: Timestamp.fromDate(deps.now()) });
}

/** What webhookSave keeps when an older app does not say: the church's settings as they stand. */
export interface WebhookKept { weeklyOn: boolean; weekly: Weekly; digestHour: number | null; calendarGroups: string[] | null }

export const webhookKept = (settings: DocumentSnapshot): WebhookKept => ({
  weeklyOn: settings.get('events.weekly') === true,
  weekly: weeklyOf(settings),
  digestHour: digestHourOf(settings),
  calendarGroups: calendarGroupsIn(settings.get('calendarGroups')),
});

/**
 * 哪些活動: the groups whose calendar events get notices, `church` (全教會),
 * `service:<id>` (a 聚會, its 小組's events too) or `ministry:<id>`. Null:
 * all (the default; later 聚會 and 事工 are not in a list).
 */
const CALENDAR_GROUP = /^(church|(service|ministry):[^\s:]{1,100})$/;
const calendarGroupsIn = (v: unknown): string[] | null =>
  Array.isArray(v) ? v.filter((k): k is string => typeof k === 'string' && CALENDAR_GROUP.test(k)) : null;

/** What webhookSave sets: the URL and events, when 每週服事表 goes, and 每天一則's hour (null: 立即). */
export interface WebhookSet {
  url: string;
  events: { calendar: boolean; roster: boolean; weekly: boolean };
  weekly: Weekly;
  digestHour: number | null;
  calendarGroups: string[] | null;
}

const hourOk = (h: unknown) => Number.isInteger(h) && (h as number) >= DIGEST_HOURS.first && (h as number) <= DIGEST_HOURS.last;

/**
 * What webhookSave sets for [data], or null for a null URL (webhooks off,
 * the secret forgotten): an https URL, a 每週服事表 and 每天一則 hour in
 * range. What an older app leaves out stays as it was ([kept], read only
 * when needed). The app's memory backend decides the same
 * (testdata/callables.json, webhookSave).
 */
export function webhookSet(data: unknown, kept: () => WebhookKept): WebhookSet | null {
  const input = data as { url?: unknown; events?: { calendar?: unknown; roster?: unknown; weekly?: unknown }; weekly?: unknown; digestHour?: unknown; calendarGroups?: unknown };
  if (input.url === null) return null;
  if (typeof input.url !== 'string' || input.url.length > LIMITS.url || !isHttps(input.url.trim())) {
    fail('invalid-argument', 'unknown', 'notHttps');
  }
  if (input.weekly !== undefined && !isWeekly(input.weekly)) fail('invalid-argument', 'unknown');
  if (input.digestHour !== undefined && input.digestHour !== null && !hourOk(input.digestHour)) fail('invalid-argument', 'unknown');
  const groups = input.calendarGroups;
  if (groups !== undefined && groups !== null) {
    if (!Array.isArray(groups) || groups.length > LIMITS.webhookCalendarGroups || !groups.every((k) => typeof k === 'string' && CALENDAR_GROUP.test(k))) {
      fail('invalid-argument', 'unknown');
    }
  }
  const current = kept();
  // Apps from before 每週服事表 send neither: what was set stays.
  const weeklyOn = input.events?.weekly === undefined ? current.weeklyOn : input.events.weekly === true;
  const weekly = input.weekly === undefined ? current.weekly : (input.weekly as Weekly);
  // Apps from before 每天一則 send no digestHour: what was set stays; null is 立即.
  const digestHour = input.digestHour === undefined ? current.digestHour : (input.digestHour as number | null);
  return {
    url: input.url.trim(),
    events: { calendar: input.events?.calendar === true, roster: input.events?.roster === true, weekly: weeklyOn },
    weekly: { weekday: weekly.weekday, hour: weekly.hour, skip: weekly.skip },
    digestHour,
    // Apps from before 哪些活動 send none: what was set stays; null is all.
    calendarGroups: groups === undefined ? current.calendarGroups : groups === null ? null : [...new Set(groups as string[])],
  };
}

/**
 * Sets the URL and which events are on (admins). The first time, a secret
 * is made; it is returned then, for apps from before [webhookSecret] that
 * show it once. A null URL turns webhooks off and forgets the secret.
 */
export async function webhookSave(deps: WebhookDeps, caller: Caller | null, data: unknown) {
  const { cid } = await churchAccess(deps, caller, data, 'admin');
  const settings = settingsRef(deps, cid);
  const current = await settings.get();
  const set = webhookSet(data, () => webhookKept(current));
  if (set === null) {
    await forgetWebhook(deps, cid);
    return { secret: null };
  }
  let generated: string | null = null;
  if (!(await secretRef(deps, cid).get()).exists) {
    generated = newSecret();
    await storeSecret(deps, cid, generated);
  }
  const { digestHour, calendarGroups } = set;
  await settings.set({
    url: set.url,
    events: set.events,
    weekly: set.weekly,
    // The church's day it last went: once a week, whatever is saved since.
    ...(current.get('weeklySentOn') ? { weeklySentOn: current.get('weeklySentOn') } : {}),
    // 每天一則: the hour it goes, and the church's day it last did.
    ...(digestHour !== null ? { digestHour } : {}),
    // 哪些活動: left out is all.
    ...(calendarGroups !== null ? { calendarGroups } : {}),
    ...(current.get('digestSentOn') ? { digestSentOn: current.get('digestSentOn') } : {}),
    lastDelivery: current.get('lastDelivery') ?? null,
    updatedAt: Timestamp.fromDate(deps.now()),
  });
  return { secret: generated };
}

/**
 * Replaces the secret with a new one (admins); the old one stops signing
 * at once. Returns the new one, for apps from before [webhookSecret].
 */
export async function webhookRotateSecret(deps: WebhookDeps, caller: Caller | null, data: unknown) {
  const { cid } = await churchAccess(deps, caller, data, 'admin');
  if (!(await settingsRef(deps, cid).get()).exists) fail('failed-precondition', 'unknown');
  const secret = newSecret();
  await storeSecret(deps, cid, secret);
  return { secret };
}

/** The secret notices are signed with, in plain text (admins). */
export async function webhookSecret(deps: WebhookDeps, caller: Caller | null, data: unknown) {
  const { cid } = await churchAccess(deps, caller, data, 'admin');
  const sealed = await secretRef(deps, cid).get();
  if (!sealed.exists) fail('failed-precondition', 'unknown');
  return { secret: unseal(sealed.get('secret') as string, deps.secretKey) };
}

/** Sends a ping now and returns how it went (admins). */
export async function webhookTest(deps: WebhookDeps, caller: Caller | null, data: unknown) {
  const { church } = await churchAccess(deps, caller, data, 'admin');
  const result = await notify(deps, church, 'ping', {});
  if (!result) fail('failed-precondition', 'unknown');
  return result;
}

/**
 * Deletes the settings, the secret and anything still queued: webhooks
 * turned off, or the church purged.
 */
export async function forgetWebhook(deps: Deps, cid: string) {
  await settingsRef(deps, cid).delete();
  await secretRef(deps, cid).delete();
  await deps.db.recursiveDelete(outboxRef(deps, cid));
}

/**
 * The church's webhook settings when [event] would go out now: the church
 * is open, has a URL and has [event]'s group turned on (ping always).
 */
async function wanted(deps: Deps, church: DocumentSnapshot, event: WebhookEvent) {
  if (!isChurchOpen(church)) return null;
  const settings = await settingsRef(deps, church.id).get();
  const group = groupOf(event);
  if (!settings.get('url') || (group && settings.get(`events.${group}`) !== true)) return null;
  return settings;
}

/** A church: its ID, or its doc when the caller has read it already. */
export type ChurchRef = string | DocumentSnapshot;

const churchDoc = async (deps: Deps, church: ChurchRef) =>
  typeof church === 'string' ? deps.db.doc(`churches/${church}`).get() : church;

/**
 * Tells [church]'s webhook that [event] happened, with [details] (the
 * fields that event documents). Returns how it went, or null when nothing
 * was sent (see [wanted]). Never throws.
 */
export async function notify(
  deps: WebhookDeps,
  church: ChurchRef,
  event: WebhookEvent,
  details: Record<string, unknown>,
): Promise<Delivery | null> {
  try {
    return await deliver(deps, await churchDoc(deps, church), event, details);
  } catch (e) {
    console.error(`webhook ${event} for ${typeof church === 'string' ? church : church.id} failed`, loggable(e));
    return null;
  }
}

/**
 * Every notice's body: what happened (`action`, the part of the event
 * after the dot; a ping has none), which church, its time zone, then
 * [details].
 */
export function envelope(church: DocumentSnapshot, event: WebhookEvent, details: Record<string, unknown>) {
  const action = event.includes('.') ? event.slice(event.indexOf('.') + 1) : undefined;
  return {
    ...(action ? { action } : {}),
    source: 'martha',
    churchId: church.id,
    churchName: (church.get('name') as string | undefined) ?? '',
    timeZone: timeZoneOf(church),
    ...details,
  };
}

/** Signs and sends one notice, and records the outcome as the last delivery. */
async function deliver(
  deps: WebhookDeps,
  church: DocumentSnapshot,
  event: WebhookEvent,
  details: Record<string, unknown>,
): Promise<Delivery | null> {
  const [settings, sealed] = await Promise.all([wanted(deps, church, event), secretRef(deps, church.id).get()]);
  if (!settings || !sealed.exists) return null;
  const body = JSON.stringify(envelope(church, event, details));
  const timestamp = String(Math.floor(deps.now().getTime() / 1000));
  const secret = unseal(sealed.get('secret') as string, deps.secretKey);
  let result: Delivery;
  try {
    const res = await deps.fetch(settings.get('url') as string, {
      method: 'POST',
      redirect: 'manual',
      signal: AbortSignal.timeout(TIMEOUT_MS),
      headers: {
        'content-type': 'application/json',
        'user-agent': 'martha-webhook',
        'x-martha-event': event,
        'x-martha-delivery': randomUUID(),
        'x-martha-timestamp': timestamp,
        'x-martha-signature': signature(secret, timestamp, body),
      },
      body,
    });
    // Redirects are not followed: a 3xx is a failure like any non-2xx.
    result = res.status >= 200 && res.status < 300 ? { ok: true, status: res.status, error: null } : { ok: false, status: res.status, error: 'http' };
    await res.body?.cancel().catch(() => {});
  } catch (e) {
    const name = (e as { name?: string }).name;
    result = { ok: false, status: null, error: name === 'TimeoutError' || name === 'AbortError' ? 'timeout' : 'network' };
  }
  await settings.ref.update({ lastDelivery: { ...result, event, at: Timestamp.fromDate(deps.now()) } });
  return result;
}

/** One roster change as `roster.changed` lists it. */
export interface QueuedRosterChange {
  date: string;
  /** null for an event's roster. */
  serviceId: string | null;
  /** The service's name, or the event's title. */
  serviceName: string;
  /** The calendar event of an event's roster (活動的服事表), else null. */
  eventId: string | null;
  title: string | null;
  duties: { duty: string; added: string[]; removed: string[] }[];
  actorUid: string | null;
  actorName: string | null;
  /** Where the roster write came from (rosterNews.ts). */
  via: Via;
}

/**
 * `roster.changed` is batched: [queue] adds one change to [church]'s
 * outbox, if the church would get roster notices now, and every 5 minutes
 * [sendQueued] sends each church's outbox as one notice and empties it.
 * A whole import is one notice.
 *
 * One document per change, keyed by [id] (the trigger's event id), so a
 * burst of writes never contends on a single document and a retried
 * trigger adds nothing twice. Returns whether it was queued.
 */
export async function queue(deps: Deps, church: ChurchRef, id: string, change: QueuedRosterChange) {
  const doc = await churchDoc(deps, church);
  if (!(await wanted(deps, doc, 'roster.changed'))) return false;
  await outboxRef(deps, doc.id).collection('rosterChanges').doc(id).set({ ...change, at: Timestamp.fromDate(deps.now()) });
  return true;
}

/** A group an event is, as the notices name it: `church`, `service:<id>` or `ministry:<id>`, and its name. */
export interface NoticeGroup { key: string; name: string }

// Not a list (a notice queued before `groups`) is the church's; an empty
// list is an event whose 聚會 and 事工 are all deleted, which is nobody's.
const groupKeysOf = (groups: unknown): string[] =>
  Array.isArray(groups) ? groups.map((g) => String((g as NoticeGroup)?.key)) : ['church'];

/**
 * Whether [settings]' 哪些活動 has one of [groups] (a notice's `groups`), or
 * one of [before] (the groups an edited event was in, if it moved).
 */
const isChecked = (settings: DocumentSnapshot, groups: unknown, before?: unknown): boolean => {
  const checked = calendarGroupsIn(settings.get('calendarGroups'));
  return checked === null || [...groupKeysOf(groups), ...(before === undefined ? [] : groupKeysOf(before))].some((k) => checked.includes(k));
};

/**
 * The groups [event] is for a notice, named: the church's (`church`, the
 * church's name) when it has none, 聚會 and 事工 by name; a 小組 is its
 * 聚會. A deleted 聚會 or 事工 has no name and is left out.
 */
export async function calendarGroupsOf(deps: Deps, church: ChurchRef, event: { group?: string; groups?: string[] }): Promise<NoticeGroup[]> {
  const doc = await churchDoc(deps, church);
  const keys = groupsOf(event);
  if (keys.length === 0) return [{ key: 'church', name: String(doc.get('name') ?? '') }];
  const base = `churches/${doc.id}`;
  const [services, ministries] = await Promise.all([deps.db.doc(`${base}/settings/services`).get(), deps.db.doc(`${base}/settings/ministries`).get()]);
  const serviceName = new Map(keptServices<{ id: string; name: string }>(services).map((x) => [x.id, x.name]));
  const ministryName = new Map(ministriesOf(ministries).map((m) => [m.id, m.name]));
  const out = new Map<string, string>();
  for (const key of keys) {
    let k = key;
    if (key.startsWith('small:')) {
      const small = await deps.db.doc(`${base}/smallGroups/${key.slice('small:'.length)}`).get();
      const service = small.get('service');
      if (typeof service !== 'string') continue;
      k = `service:${service}`;
    }
    const name = k.startsWith('service:') ? serviceName.get(k.slice('service:'.length)) : k.startsWith('ministry:') ? ministryName.get(k.slice('ministry:'.length)) : undefined;
    if (name !== undefined) out.set(k, name);
  }
  return [...out].map(([key, name]) => ({ key, name }));
}

/** A calendar change as `digest.daily` lists it: what the event notice says, and when. */
export type QueuedCalendarChange = { action: 'created' | 'updated' | 'deleted'; at: string } & Record<string, unknown>;

/**
 * Tells [church]'s webhook of a calendar change ([action], `calendar.<action>`
 * with [details]): at once, or, if the church has 每天一則 on and would get
 * calendar notices, kept in the outbox for its `digest.daily`. Never throws.
 */
export async function notifyCalendar(
  deps: WebhookDeps,
  church: ChurchRef,
  action: QueuedCalendarChange['action'],
  details: Record<string, unknown>,
  event?: { group?: string; groups?: string[] },
  before?: { group?: string; groups?: string[] },
): Promise<Delivery | null> {
  try {
    const doc = await churchDoc(deps, church);
    const settings = await wanted(deps, doc, `calendar.${action}`);
    if (!settings) return null;
    // 哪些活動: the notice says which groups the event is, and goes if one is checked.
    if (event) details = { ...details, groups: await calendarGroupsOf(deps, doc, event) };
    // An event moved out of a checked group is told too, so the receiver can drop it.
    const was = event && before ? await calendarGroupsOf(deps, doc, before) : undefined;
    if (!isChecked(settings, details.groups, was)) return null;
    if (digestHourOf(settings) !== null) {
      await outboxRef(deps, doc.id)
        .collection('calendarChanges')
        .doc(randomUUID())
        .set({ action, details, ...(was ? { groupsBefore: was } : {}), at: Timestamp.fromDate(deps.now()) });
      return null;
    }
    return await deliver(deps, doc, `calendar.${action}`, details);
  } catch (e) {
    console.error(`webhook calendar.${action} for ${typeof church === 'string' ? church : church.id} failed`, loggable(e));
    return null;
  }
}

const byTime = (a: QueryDocumentSnapshot, b: QueryDocumentSnapshot) =>
  (a.get('at') as Timestamp).toMillis() - (b.get('at') as Timestamp).toMillis();

const rosterChangesOf = (docs: QueryDocumentSnapshot[]) =>
  [...docs]
    .sort(byTime)
    .map((d) => d.data())
    .map((c): QueuedRosterChange => ({
      date: c.date,
      serviceId: c.serviceId,
      serviceName: c.serviceName,
      eventId: c.eventId ?? null,
      title: c.title ?? null,
      duties: c.duties,
      actorUid: c.actorUid,
      actorName: c.actorName,
      via: c.via,
    }));

const rosterBody = (changes: QueuedRosterChange[]) => ({
  count: changes.length,
  imported: changes.some((c) => c.via === 'import'),
  changes: changes.slice(0, MAX_LISTED),
  more: Math.max(0, changes.length - MAX_LISTED),
});

async function deleteAll(deps: Deps, docs: QueryDocumentSnapshot[]) {
  const w = deps.db.bulkWriter();
  for (const d of docs) void w.delete(d.ref);
  await w.close();
}

interface Queued {
  roster: QueryDocumentSnapshot[];
  calendar: QueryDocumentSnapshot[];
}

/** Every church's outbox: its roster and calendar changes not sent yet. */
async function queuedByChurch(deps: Deps) {
  const byChurch = new Map<string, Queued>();
  for (const kind of ['roster', 'calendar'] as const) {
    for (const d of (await deps.db.collectionGroup(`${kind}Changes`).get()).docs) {
      const cid = d.ref.parent.parent?.id;
      if (!cid || d.ref.parent.parent?.parent.id !== 'webhookOutbox') continue;
      const entry = byChurch.get(cid) ?? { roster: [], calendar: [] };
      entry[kind].push(d);
      byChurch.set(cid, entry);
    }
  }
  return byChurch;
}

/**
 * Every 5 minutes: one `roster.changed` notice per church with queued
 * changes, oldest first, then those changes are deleted. A closed church's
 * or a switched-off outbox is emptied without sending. A church with 每天一則
 * on is left alone until its hour ([sendDigests]); one that turned it off
 * with calendar changes still queued gets them with its roster changes as
 * one `digest.daily`.
 */
export async function sendQueued(deps: WebhookDeps) {
  let sent = 0;
  for (const [cid, queued] of await queuedByChurch(deps)) {
    const settings = await settingsRef(deps, cid).get();
    if (digestHourOf(settings) !== null) continue;
    const result = queued.calendar.length
      ? await sendDigest(deps, cid, queued)
      : await notify(deps, cid, 'roster.changed', rosterBody(rosterChangesOf(queued.roster)));
    if (result) sent++;
    await deleteAll(deps, [...queued.roster, ...queued.calendar]);
  }
  return sent;
}

/** One `digest.daily`: the calendar changes and roster changes, each if its group is on; null when there is nothing to say. */
async function sendDigest(deps: WebhookDeps, cid: string, queued: Queued) {
  const settings = await settingsRef(deps, cid).get();
  // Checked now, not when it was queued: a group unchecked since is left out.
  const calendar = settings.get('events.calendar') === true
    ? [...queued.calendar].filter((d) => isChecked(settings, (d.get('details') as Record<string, unknown>)?.groups, d.get('groupsBefore'))).sort(byTime)
    : [];
  const roster = settings.get('events.roster') === true ? rosterChangesOf(queued.roster) : [];
  if (!calendar.length && !roster.length) return null;
  const listed = calendar.map((d) => ({
    action: d.get('action'),
    at: (d.get('at') as Timestamp).toDate().toISOString(),
    ...(d.get('details') as Record<string, unknown>),
  }));
  return notify(deps, cid, 'digest.daily', {
    calendar: { count: listed.length, changes: listed.slice(0, MAX_LISTED), more: Math.max(0, listed.length - MAX_LISTED) },
    roster: rosterBody(roster),
  });
}

/**
 * Every hour: each church with 每天一則 at this hour on its clock gets what
 * changed since the last one as one `digest.daily`, then it is deleted.
 * Marked for the church's day (`digestSentOn`) before it goes, so a repeated
 * run sends nothing twice. Returns how many went.
 */
export async function sendDigests(deps: WebhookDeps) {
  let sent = 0;
  for (const [cid, queued] of await queuedByChurch(deps)) {
    try {
      const church = await deps.db.doc(`churches/${cid}`).get();
      const settings = await settingsRef(deps, cid).get();
      const hour = digestHourOf(settings);
      const timeZone = timeZoneOf(church);
      const now = deps.now();
      const today = dateKeyIn(timeZone, now);
      if (hour === null || wallClock(timeZone, now.getTime()).getUTCHours() !== hour || settings.get('digestSentOn') === today) continue;
      const claimed = await deps.db.runTransaction(async (tx) => {
        const current = await tx.get(settings.ref);
        if (!current.exists || current.get('digestSentOn') === today) return false;
        tx.update(settings.ref, { digestSentOn: today });
        return true;
      });
      if (!claimed) continue;
      if (await sendDigest(deps, cid, queued)) sent++;
      await deleteAll(deps, [...queued.roster, ...queued.calendar]);
    } catch (e) {
      console.error(`webhook digest for ${cid} failed`, loggable(e));
    }
  }
  return sent;
}
