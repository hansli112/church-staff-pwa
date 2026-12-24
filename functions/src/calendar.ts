import { createHash, randomBytes, randomUUID } from 'node:crypto';

import { FieldValue, Timestamp, type DocumentReference, type DocumentSnapshot, type Transaction } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';

import { churchAccess, isChurchOpen } from './access.js';
import { recordAction } from './activity.js';
import { addCopy, appCalendar, idOfRequest, isRequestId, keptAs, connectedIn, connectionOf, copiesOfSeries, copyLater, deleteCopy, keepCopy, MovedMeanwhile, ourEvent, whereIs, withOurs, withOursIfRead } from './appEvents.js';
import { fail, isDateKey, type Caller, type Deps } from './common.js';
import { eventGroupsOf, groupProperties, groupsFromProperties, groupsOf, isEventGroup, powersOf, type Powers } from './powers.js';
import { ministriesOf, tellEventAdded, tellEventCancelled } from './eventPushes.js';
import { adminUids, notifyMembers, type PushDeps } from './push.js';
import { cancelledRosterOf, cancelWithEvent, followEdit, inclusiveEnd, isEvent, restoreOnto, rosterGroups } from './eventRosters.js';
import { answering, leave, type Leaving } from './calendarKeep.js';
import { cancelSeriesRosters, followSeriesWrite, seeToCancelled } from './eventSync.js';
import { seal, unseal } from './sealing.js';
import { notifyCalendar, type WebhookDeps } from './webhook.js';
import { dateKeyIn, instantOf, instantOfTime, LOCAL_TIME, localIso, timeZoneOf, type ChurchTimeZone } from './timeZones.js';
import { loggable } from './redact.js';
import { nameKey } from './text.js';
import { eventActingAs, logEventWrite } from './usage.js';

/**
 * 行事曆: a church admin connects one Google Calendar. The backend keeps the
 * refresh token (sealed, in calendarTokens/{cid}, which no client can
 * read), reads through a 10-minute cache shared by everyone in
 * the church, and writes for admins and calendar-editors. A church with
 * none connected keeps its events with us (appEvents.ts), and those it has
 * are read along with Google's.
 *
 * Times go to the app on the church's clock, with its offset, so the app
 * shows them as they are; the app sends them on that clock without one
 * (older apps: with one), and they are read in the church's time zone.
 *
 * Scopes: calendar.events (read/write events), calendar.calendarlist.readonly
 * (let the admin pick which calendar). Sign-in with Google never asks for
 * these; only the admin who connects sees the consent screen, where each
 * can be ticked off: a grant without both is not kept.
 */
export const SCOPES = [
  'https://www.googleapis.com/auth/calendar.events',
  'https://www.googleapis.com/auth/calendar.calendarlist.readonly',
];
export const CACHE_MINUTES = 10;
const STATE_MINUTES = 15;
/** How long Google is asked, of one who consented, whether the calendar there was can be picked again, or edited; and whose Google account a grant is of. */
const STILL_THEIRS_MS = 8e3;

export interface OAuthConfig {
  clientId: string;
  clientSecret: string;
  /** The calendarCallback function URL. */
  redirectUri: string;
  /** Where the browser goes after connecting (the web app). */
  appUrl: string;
  /** 32-byte key, base64, that seals the refresh token. */
  tokenKey: string;
}

/** An event the App made (`added`) or gave a team, by its mark in Google. */
export type MarkedEvent = CalendarEvent & { id: string; added?: true };

/** Google's HTTP APIs, injectable for tests. */
export interface GoogleApi {
  /** [scopes]: what the consent granted, when Google says. */
  exchangeCode(code: string, config: OAuthConfig): Promise<{ refreshToken: string | null; scopes?: string[] }>;
  /** Throws GoogleAuthRevoked when the refresh token no longer works, or no longer grants SCOPES. */
  accessToken(refreshToken: string, config: OAuthConfig, grant?: { churchId: string; revision: string }): Promise<string>;
  calendars(accessToken: string): Promise<{ id: string; name: string; primary: boolean; timeZone?: string }[]>;
  /** Whether [accessToken]'s account may change [calendarId], and see all there is in it; one just shared with it need not be among its [calendars] yet. */
  canWrite(accessToken: string, calendarId: string): Promise<boolean>;
  events(accessToken: string, calendarId: string, from: Date, to: Date): Promise<CalendarEvent[]>;
  upsert(accessToken: string, calendarId: string, event: CalendarEvent): Promise<CalendarEvent>;
  /** One event, or null when it is gone. */
  get(accessToken: string, calendarId: string, eventId: string): Promise<CalendarEvent | null>;
  remove(accessToken: string, calendarId: string, eventId: string): Promise<void>;
  /**
   * Makes [event] under the id it has (one Google takes: appEvents.ts).
   * Null when that id is taken, by an event there or one deleted. Google
   * does not promise to notice at once: [look] first.
   */
  insert(accessToken: string, calendarId: string, event: CalendarEvent & { id: string }): Promise<CalendarEvent | null>;
  /** [get], with when it was last changed, as far as Google says (a deleted one may have only its id). */
  look(accessToken: string, calendarId: string, eventId: string): Promise<{ event: CalendarEvent; updated?: Date } | null>;
  /**
   * `ids`: of the events changed or deleted since [since] (null: of all
   * there are), a series by its main event and the days changed on their
   * own. `marked`: those of them, still there, that the App made or gave a
   * team, as the mark it left on them says; a series, which it never
   * makes, is not. Null when Google no longer says that far back.
   */
  changes(accessToken: string, calendarId: string, since: Date | null): Promise<{ ids: string[]; marked: MarkedEvent[] } | null>;
  /**
   * Changes a whole recurring series ([seriesId] is its main event) by
   * [patch]: its days that were not changed on their own follow it, the
   * ones that were keep what they have (重複活動的套用範圍, 所有活動).
   */
  patchSeries(accessToken: string, calendarId: string, seriesId: string, patch: SeriesPatch): Promise<void>;
  /**
   * Ends series [seriesId] before its day [from] (that day's original
   * start, as Google gives it): the days from it on are gone. The first
   * day of a series is [remove]d instead.
   */
  endSeries(accessToken: string, calendarId: string, seriesId: string, from: string, allDay: boolean): Promise<void>;
  /**
   * 這項活動和後續活動: ends series [seriesId] before day [day] (its
   * `originalStart` is the start it had in the series), starts a new one
   * from [day] as it is given, which repeats as the old one did, and
   * carries the later days changed on their own over. Answers [day] as a
   * day of the new series.
   */
  splitSeries(accessToken: string, calendarId: string, seriesId: string, day: CalendarEvent): Promise<CalendarEvent>;
  revoke(refreshToken: string): Promise<void>;
}

/** What a series is changed to, as a whole (GoogleApi.patchSeries): left out keeps it. */
export type SeriesPatch = Partial<Pick<CalendarEvent, 'title' | 'location' | 'description' | 'groups' | 'start' | 'end' | 'allDay'>>;

export class GoogleAuthRevoked extends Error {
  /** What Google said (error_description, at most 200 characters, never a token), when it said. */
  constructor(readonly reason?: string) {
    super(reason ?? 'revoked');
  }
}

/** Google answered a request with [status], none of success. */
export class GoogleRefused extends Error {
  /** [reason]: the word Google gives for it (`errors[0].reason`), when it gave one. */
  constructor(readonly status: number, message: string, readonly reason?: string) {
    super(message);
  }
}

/** Google took a request's access token no more (401): as a rule the grant was revoked since it was given. [access], asked again, finds out. */
export class GoogleTokenRefused extends GoogleRefused {
  constructor(message: string) {
    super(401, message);
  }
}

/**
 * The reasons of a 403 that say who connected may not do this with this
 * calendar. Any other (the API off, a quota, a rate) is ours to know of.
 */
const NOT_THEIRS = ['requiredAccessLevel', 'forbidden', 'forbiddenForNonOrganizer'];

/**
 * What [e] is, in a few words, when it is to be expected of a calendar that
 * is gone or no longer theirs to use (404, 410, a 403 [NOT_THEIRS], the
 * grant or its access token refused); else null. A 403 says its reason, one
 * of those words.
 */
export function expectedRefusal(e: unknown): string | null {
  if (e instanceof GoogleAuthRevoked) return 'GoogleAuthRevoked';
  if (e instanceof GoogleTokenRefused) return `GoogleTokenRefused ${e.status}`;
  if (e instanceof GoogleRefused && (e.status === 404 || e.status === 410 || (e.status === 403 && NOT_THEIRS.includes(e.reason ?? '')))) {
    return `GoogleRefused ${e.status}${e.status === 403 ? ` ${e.reason}` : ''}`;
  }
  return null;
}

/**
 * Logs [e], which came of asking Google, at [level]. An [expectedRefusal]
 * is one line at info, whatever [level] says: a stack, at any level, makes
 * Error Reporting take it for a new error and mail about it.
 */
export function logGoogleFailure(level: 'info' | 'warn' | 'error', what: string, e: unknown) {
  const expected = expectedRefusal(e);
  if (expected) console.info(`${what} (${expected})`);
  else console[level](what, loggable(e));
}

/**
 * What the App asks, at the callable's edge: an [expectedRefusal] is the
 * App's to be told of as any failure it has no word for, not an error of
 * ours (Functions logs one thrown as it is, with its stack). One [ours]
 * says is not to be expected of this asking is thrown as it is.
 */
async function askedByApp<T>(what: string, run: () => Promise<T>, ours: (e: unknown) => boolean = () => false) {
  try {
    return await run();
  } catch (e) {
    if (!expectedRefusal(e) || ours(e)) throw e;
    logGoogleFailure('info', what, e);
    fail('failed-precondition', 'unknown');
  }
}

/** What Google calls its refusal to revoke a grant (`invalid_token`: revoked already), when it gave a plain word. */
function revokeError(text: string) {
  try {
    const { error } = JSON.parse(text) as { error?: unknown };
    return typeof error === 'string' && /^[a-z_]{1,40}$/.test(error) ? error : undefined;
  } catch {
    return undefined;
  }
}

/** Google's `reason` of a refusal, from the whole of its answer; undefined when it gave none. */
function errorReason(text: string) {
  try {
    const r = (JSON.parse(text) as { error?: { errors?: { reason?: unknown }[] } }).error?.errors?.[0]?.reason;
    return typeof r === 'string' ? r : undefined;
  } catch {
    return undefined;
  }
}

/** Google's `error_description` of a refused token (400 or 401), cut short; undefined when it gave none. */
function refusalReason(text: string) {
  try {
    const d = (JSON.parse(text) as { error_description?: unknown }).error_description;
    return typeof d === 'string' && d ? d.slice(0, 200) : undefined;
  } catch {
    return undefined;
  }
}

/** Google refused to change one of its own events (googleOnly). */
export class GoogleOnlyEvent extends Error {}

/** Whether [e] says Google did not do what it was asked. Any other failure, or no answer, says nothing of that: it may have. */
const notDone = (e: unknown) => e instanceof GoogleOnlyEvent || (e instanceof GoogleRefused && e.status < 500 && e.status !== 408);

/**
 * Whether [e], thrown by a [GoogleApi], says that Google cannot be used now
 * (out of reach, failing, too many requests, not allowed in), so the next
 * request would fail too, rather than that it will not have this one.
 */
export function isGoogleDown(e: unknown) {
  if (e instanceof GoogleAuthRevoked) return true;
  if (e instanceof GoogleRefused) {
    // Of an event somebody else organizes, not of the calendar.
    if (e.status === 403) return e.reason !== 'forbiddenForNonOrganizer';
    return [401, 408, 429].includes(e.status) || e.status >= 500;
  }
  if (!(e instanceof Error)) return false;
  return e.name === 'AbortError' || e.name === 'TimeoutError' || /^(fetch failed|terminated|google unreachable)$/.test(e.message);
}

/** False when Google says what [scope] (space-separated) grants and it is not all of SCOPES. */
const grantsAll = (scope: unknown) => typeof scope !== 'string' || SCOPES.every((s) => scope.split(' ').includes(s));

/** The fields the app shows and edits. */
export interface CalendarEvent {
  id?: string;
  title: string;
  /** All-day: `YYYY-MM-DD`; timed: ISO instant (see [inZone]). */
  start: string;
  end: string;
  allDay: boolean;
  location?: string;
  description?: string;
  /** Google Calendar's page for the event (htmlLink); read only. */
  link?: string;
  /** Deleted (Google's status `cancelled`), as a get of it may still say. An upsert given false puts it on again. */
  cancelled?: boolean;
  /**
   * A recurring event itself, its main event: what is written to it, or
   * deleted, is so on all its days. Read only; the lists have its days.
   */
  repeats?: true;
  /** For one day of a recurring event: the series, and the start it had in it. */
  recurringEventId?: string;
  originalStart?: string;
  /**
   * For the day a series starts on (重複活動的套用範圍): true, so the app
   * does not offer 這項活動和後續活動, which Google 日曆 does not either.
   * Only the calendar read says it; left out when not known or not so.
   */
  firstOfSeries?: true;
  /**
   * Whose it is, the first of [groups] (powers.ts isEventGroup): '' or
   * missing the church's, else a group's. What apps from before an event
   * could be several groups' (#87) read.
   */
  group?: string;
  /**
   * Every group it is (#87), in the order given, the first one's color
   * being the event's (powers.ts eventGroupsOf): none or missing the
   * church's. An event cached before #87 has only [group]: use [groupsOf].
   */
  groups?: string[];
  /**
   * Google's color for it (its event colorId, '1'–'11'), which the app shows
   * as the nearest of its own. Missing: none of its own. Writing, null
   * clears it and leaving it out keeps what Google has.
   */
  colorId?: string | null;
  /**
   * One of Google's own (a birthday, an event Gmail made), with rules of
   * its own: changed only in Google Calendar. Read only.
   */
  googleOnly?: true;
}

/** [groups] as the fields an event shows them in (#87): `group` the first and `groups` all, none for the church's. */
const groupFieldsOf = (groups: string[]): Pick<CalendarEvent, 'group' | 'groups'> => (groups.length > 0 ? { group: groups[0], groups } : {});

/** Changes go out to the church's webhook, hence WebhookDeps. */
export type CalDeps = WebhookDeps & { google: GoogleApi; config: OAuthConfig } & Partial<Pick<PushDeps, 'messaging' | 'appUrl'>>;

/** A uid that can stand in a link. */
const UID = /^[A-Za-z0-9_-]{1,128}$/;

/** The OAuth state's first letter: where the browser goes back to. */
const startedIn = { app: 'a', web: 'w' } as const;

/**
 * Starts connecting: a Google consent URL bound to this admin and church.
 * `from: 'app'` when the phone app opens it in its own browser sheet, which
 * then ends on a page saying to go back rather than on the web app.
 * `takeOver`: this admin is to be the one it is connected by, the calendar
 * staying the same ([takenOver]); with none connected it is connecting, as
 * ever. `removing`: whose 同工 page that began on, which the web app goes
 * back to.
 */
export async function calendarAuthUrl(deps: CalDeps, caller: Caller | null, data: unknown) {
  const { cid: churchId, caller: c } = await churchAccess(deps, caller, data, 'admin');
  // Even when the state has expired by then, it says where to go back.
  const input = data as { from?: unknown; takeOver?: unknown; removing?: unknown };
  const from = input.from === 'app' ? startedIn.app : startedIn.web;
  const state = from + randomBytes(24).toString('base64url');
  const docs = await deps.db.getAll(...connectionOf(deps, churchId));
  const settings = docs[1];
  const refusedCalendarId = settings.get('needsReconnect') === true ? (settings.get('calendarId') as string | null | undefined) : null;
  const takeOver = input.takeOver === true && connectedIn(docs) !== null;
  await deps.db.doc(`calendarStates/${state}`).set({
    cid: churchId,
    uid: c.uid,
    // To get this one back, though another admin is done first ([stillTheirs]).
    ...(refusedCalendarId ? { refusedCalendarId } : {}),
    ...(takeOver ? { takeOver } : {}),
    ...(typeof input.removing === 'string' && UID.test(input.removing) ? { removing: input.removing } : {}),
    expiresAt: Timestamp.fromMillis(deps.now().getTime() + STATE_MINUTES * 60e3),
  });
  const params = new URLSearchParams({
    client_id: deps.config.clientId,
    redirect_uri: deps.config.redirectUri,
    response_type: 'code',
    scope: SCOPES.join(' '),
    access_type: 'offline',
    // select_account: Google asks which account even when the browser is
    // signed in to one, so reconnecting can switch to another.
    prompt: 'consent select_account',
    include_granted_scopes: 'false',
    state,
  });
  return { url: `https://accounts.google.com/o/oauth2/v2/auth?${params}` };
}

/** OAuth redirect: stores the refresh token and sends the browser back. */
export async function calendarCallback(deps: CalDeps, query: Record<string, unknown>) {
  const state = typeof query.state === 'string' ? query.state : '';
  let begun: { takeOver?: boolean; removing?: string } = {};
  const back = (result: string) => {
    // That page only says it is connected, or why not.
    if (state.startsWith(startedIn.app)) return `${deps.config.appUrl}/calendar-done.html?result=${result === 'takenOver' ? 'connected' : result}`;
    const { takeOver, removing } = begun;
    if (!takeOver || result === 'connected') return `${deps.config.appUrl}/me/calendar?result=${result}`;
    // Not taken over: to try again, or go back to where it began.
    if (result !== 'takenOver') return `${deps.config.appUrl}/me/calendar/take-over?result=${result}${removing ? `&removing=${removing}` : ''}`;
    return `${deps.config.appUrl}/me/${removing ? `members/${removing}` : 'calendar'}?result=${result}`;
  };
  const code = typeof query.code === 'string' ? query.code : '';
  if (!state || !/^[A-Za-z0-9_-]{16,64}$/.test(state)) return back('invalid');
  const ref = deps.db.doc(`calendarStates/${state}`);
  const grant = await deps.db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const expiresAt = snap.get('expiresAt') as Timestamp | undefined;
    // A repeated callback cannot exchange again or cancel the first callback.
    if (snap.get('exchanging') === true) return null;
    if (!snap.exists || !expiresAt || expiresAt.toMillis() < deps.now().getTime()) {
      // Too late, but it still says where it began.
      begun = { takeOver: snap.get('takeOver') === true, removing: snap.get('removing') as string | undefined };
      tx.delete(ref);
      return null;
    }
    const churchId = snap.get('cid') as string;
    const uid = snap.get('uid') as string;
    const [church, member] = await tx.getAll(
      deps.db.doc(`churches/${churchId}`), deps.db.doc(`churches/${churchId}/members/${uid}`),
    );
    const authorized = isChurchOpen(church) && member.get('role') === 'admin';
    // Reserve once, but keep it cancellable while the provider is pending.
    if (authorized && code) tx.update(ref, { exchanging: true });
    else tx.delete(ref);
    return {
      churchId, uid, authorized,
      refusedCalendarId: snap.get('refusedCalendarId') as string | undefined,
      takeOver: snap.get('takeOver') === true,
      removing: snap.get('removing') as string | undefined,
    };
  });
  if (!grant) return back('expired');
  begun = grant;
  if (!code || !grant.authorized) return back('denied');
  let refreshToken: string | null;
  let scopes: string[] | undefined;
  try {
    ({ refreshToken, scopes } = await deps.google.exchangeCode(code, deps.config));
  } catch (e) {
    await ref.delete();
    // A used or stale code (a reloaded page, a double tap): let them try again.
    console.warn('calendarCallback: code refused', loggable(e));
    return back('failed');
  }
  if (!refreshToken) {
    await ref.delete();
    return back('failed');
  }
  // A permission ticked off on Google's consent screen: the calendar would
  // connect and then fail to read (or list) anything.
  if (scopes && !grantsAll(scopes.join(' '))) {
    await ref.delete();
    await revokeUnused(deps, grant.churchId, grant.uid, refreshToken);
    return back('scopes');
  }
  const { churchId, uid } = grant;
  if (grant.takeOver) {
    const result = await takenOver(deps, ref, { churchId, uid, refreshToken });
    if (result) return back(result);
  }
  let installed = false;
  try {
    const same = await stillTheirs(deps, churchId, refreshToken, grant.refusedCalendarId);
    let leaving = await leave(deps, churchId);
    const install = (turn: number) => deps.db.runTransaction(async (tx) => {
      const [current, church, member, was] = await tx.getAll(
        ref, deps.db.doc(`churches/${churchId}`), deps.db.doc(`churches/${churchId}/members/${uid}`), deps.db.doc(`calendarTokens/${churchId}`),
      );
      // Another calendar picked meanwhile: what was in that is to be kept too.
      const calendarId = (was.get('calendarId') as string | null | undefined) ?? null;
      if (turn < 3 && calendarId !== null && calendarId !== leaving.calendarId) return 'another' as const;
      // The provider exchange can take time. These reads serialize the grant
      // installation with cancellation, demotion, removal or church closure.
      tx.delete(ref);
      if (!current.exists || !isChurchOpen(church) || member.get('role') !== 'admin') return false;
      const kept = same && same.id === calendarId ? same : null;
      putGrant(tx, deps, churchId, { uid, refreshToken, calendarId: kept?.id ?? null, calendarName: kept?.name ?? null });
      return true;
    });
    for (let turn = 0; ; turn++) {
      const done = await install(turn);
      if (done !== 'another') {
        installed = done;
        break;
      }
      leaving = await leave(deps, churchId);
    }
    if (installed) await leaving.again();
    return back(installed ? 'connected' : 'denied');
  } finally {
    if (!installed) {
      try {
        await ref.delete();
      } finally {
        await revokeUnused(deps, churchId, uid, refreshToken);
      }
    }
  }
}

/** The church's calendar is [uid]'s grant from now on. */
function putGrant(
  tx: Transaction, deps: CalDeps, churchId: string,
  o: { uid: string; refreshToken: string; calendarId: string | null; calendarName: string | null },
) {
  tx.set(deps.db.doc(`calendarTokens/${churchId}`), {
    token: seal(o.refreshToken, deps.config.tokenKey),
    connectedBy: o.uid,
    connectedAt: FieldValue.serverTimestamp(),
    calendarId: o.calendarId,
  });
  tx.set(deps.db.doc(`churches/${churchId}/settings/calendar`), {
    connected: true,
    needsReconnect: false,
    connectedBy: o.uid,
    calendarId: o.calendarId,
    calendarName: o.calendarName,
    updatedAt: FieldValue.serverTimestamp(),
  });
}

/**
 * [uid] consented to be the one the church's calendar is connected by
 * (交接), the calendar staying the same: their Google account must be able
 * to edit it, else everything is left as it is and goes on syncing. The
 * grant it takes the place of is revoked only once this one is in, and only
 * when it is another Google account's ([revokeUnused]). Null: the church
 * has no calendar picked any more, and they connect as for the first time.
 */
async function takenOver(
  deps: CalDeps, state: DocumentReference, { churchId, uid, refreshToken }: { churchId: string; uid: string; refreshToken: string },
): Promise<'takenOver' | 'readonly' | 'denied' | 'failed' | null> {
  // Of the grant not in use in the end: this one, until it is in.
  let unused: { uid?: string; refreshToken: string } | null = { uid, refreshToken };
  try {
    const google = answering(deps, deps.now().getTime() + STILL_THEIRS_MS);
    const access = await google.accessToken(refreshToken, deps.config);
    // Again for another calendar picked meanwhile.
    for (let turn = 0; turn < 3; turn++) {
      const docs = await deps.db.getAll(...connectionOf(deps, churchId));
      const calendarId = docs[0].get('calendarId') as string | null | undefined;
      if (!calendarId) {
        // Disconnected, this consent with it; or connected anew, none picked yet.
        if (!(await state.get()).exists) return 'denied';
        unused = null;
        return null;
      }
      const canWrite = await google.canWrite(access, calendarId);
      // Refused meanwhile, the church went by its own events: as when it is connected again.
      const leaving = canWrite && docs[1].get('needsReconnect') === true ? await leave(deps, churchId) : null;
      const done = await deps.db.runTransaction(async (tx) => {
        const [current, church, member, grant, settings] = await tx.getAll(
          state, deps.db.doc(`churches/${churchId}`), deps.db.doc(`churches/${churchId}/members/${uid}`), ...connectionOf(deps, churchId),
        );
        // Cancelled, demoted, removed, or the calendar disconnected, while Google was asked.
        if (!current.exists || !isChurchOpen(church) || member.get('role') !== 'admin') return 'denied' as const;
        if (grant.get('calendarId') !== calendarId) return 'another' as const;
        tx.delete(state);
        if (!canWrite) {
          // How the phone app hears of it, its consent page being another browser's.
          tx.set(settings.ref, { takeOver: { uid, result: 'readonly', at: Timestamp.fromDate(deps.now()) } }, { merge: true });
          return 'readonly' as const;
        }
        putGrant(tx, deps, churchId, { uid, refreshToken, calendarId, calendarName: (settings.get('calendarName') as string | undefined) ?? null });
        return grant;
      });
      if (done === 'another') continue;
      if (done === 'denied' || done === 'readonly') return done;
      unused = { uid: done.get('connectedBy') as string | undefined, refreshToken: unseal(done.get('token') as string, deps.config.tokenKey) };
      await leaving?.again();
      return 'takenOver';
    }
    return 'failed';
  } catch (e) {
    logGoogleFailure('warn', `calendarCallback ${churchId}: not taken over`, e);
    return 'failed';
  } finally {
    if (unused) {
      // First: a consent under way keeps a grant from being revoked.
      await state.delete().catch((e: unknown) => console.warn('calendarCallback: state kept', loggable(e)));
      await revokeUnused(deps, churchId, unused.uid, unused.refreshToken);
    }
  }
}

/**
 * Revokes a grant [uid] gave that church [churchId] does not use (any
 * more), unless that would end one in use: Google ends every grant its
 * account gave this app with it. So it is kept while [uid] has another
 * church's calendar connected, while the church's own is of the same Google
 * account or nobody can say, and while a consent of the church's is being
 * exchanged, which may be. A grant kept is harmless: it is stored nowhere.
 */
async function revokeUnused(deps: CalDeps, churchId: string, uid: string | undefined, refreshToken: string) {
  try {
    if (await connectedElsewhere(deps, uid, churchId)) return;
    const states = await deps.db.collection('calendarStates').where('cid', '==', churchId).get();
    const now = deps.now().getTime();
    if (states.docs.some((d) => d.get('exchanging') === true && (d.get('expiresAt') as Timestamp).toMillis() > now)) return;
    const [grant, settings] = await deps.db.getAll(...connectionOf(deps, churchId));
    if (grant.exists && settings.get('needsReconnect') !== true) {
      const google = answering(deps, now + STILL_THEIRS_MS);
      const [used, unused] = await Promise.all(
        [unseal(grant.get('token') as string, deps.config.tokenKey), refreshToken].map(async (t) => accountOf(google, await google.accessToken(t, deps.config))),
      );
      if (!used || !unused || used === unused) return;
    }
    await deps.google.revoke(refreshToken);
  } catch (e) {
    // Revoked already on Google's side (that is to be expected, so one line: [logGoogleFailure]),
    // or it is out of reach; it is forgotten here all the same.
    if (e instanceof GoogleRefused && e.reason === 'invalid_token') console.info(`calendar ${churchId}: unused grant revoked already (${e.message})`);
    else logGoogleFailure('warn', `calendar ${churchId}: unused grant not revoked`, e);
  }
}

/** Whose Google account [accessToken] is of: its primary calendar's id. Asked when needed, never stored. */
const accountOf = async (google: Pick<GoogleApi, 'calendars'>, accessToken: string) =>
  (await google.calendars(accessToken)).find((c) => c.primary)?.id;

/**
 * The calendar a church whose grant is refused still has picked, when who
 * consented again, with [refreshToken], can write to it: it is picked again
 * without asking. That is all that is known of whether it is the same
 * Google account: we keep none, and one the calendar is shared with does as
 * well. So is it when the grant was refused, with [refusedCalendarId]
 * picked, as they began, and another admin has connected that again since.
 * Null otherwise, or when Google does not say: they pick one.
 */
async function stillTheirs(deps: CalDeps, churchId: string, refreshToken: string, refusedCalendarId: string | undefined) {
  const [grant, settings] = await deps.db.getAll(...connectionOf(deps, churchId));
  const id = grant.get('calendarId') as string | null | undefined;
  if (!id || (settings.get('needsReconnect') !== true && id !== refusedCalendarId)) return null;
  try {
    const google = answering(deps, deps.now().getTime() + STILL_THEIRS_MS);
    // Those listed are the ones they can write to.
    const found = (await google.calendars(await google.accessToken(refreshToken, deps.config))).find((c) => c.id === id);
    return found ? { id, name: found.name.slice(0, 100) } : null;
  } catch (e) {
    console.warn(`calendarCallback ${churchId}: calendars not listed`, loggable(e));
    return null;
  }
}

/**
 * The church's access token and calendar for a scheduled job. Null: it has
 * none connected, or its grant is refused, and it goes by what we have of
 * its events until it is connected again (appEvents.ts, connectedIn). With
 * a calendar that cannot be read for now (Google out of reach) `token` is
 * null, and `calendarId` still says which it is: its events are not to be
 * judged by our copies of them, and the job leaves them alone until they
 * can be read. Throws when even that cannot be found out.
 */
export async function calendarAccess(deps: CalDeps, churchId: string): Promise<{ token: string | null; calendarId: string | null } | null> {
  try {
    return await access(deps, churchId);
  } catch (e) {
    const detail = detailOf(e);
    // Most churches never connect a calendar: nothing to tell.
    if (detail === 'notConnected') return null;
    // A grant the church's admin revoked (already marked for reconnecting)
    // or a connection changed under us is expected: plain text, no stack,
    // so Error Reporting does not take it for a failure.
    if (detail === 'reconnect' || detail === 'calendarChanged') console.info(`calendar access ${churchId}: ${detail}`);
    else console.warn(`calendar access ${churchId}`, loggable(e));
    const docs = await deps.db.getAll(...connectionOf(deps, churchId));
    const [grant, settings] = docs;
    if (!grant.exists || settings.get('needsReconnect') === true) return null;
    return { token: null, calendarId: connectedIn(docs) };
  }
}

/** The `detail` a refusal of [access]'s has. */
const detailOf = (e: unknown) => (e instanceof HttpsError ? (e.details as { detail?: unknown } | undefined)?.detail : undefined);

/**
 * Whether [uid] has another church's calendar connected. Google revokes
 * every grant a person gave this app when one refresh token is revoked, so
 * a token is only revoked when it is their last one. (Connecting a
 * different Google account for each church cannot be told apart from
 * connecting one: the stored grant says who connected it, not which
 * Google account. The token is kept then, which is harmless.)
 */
async function connectedElsewhere(deps: CalDeps, uid: string | undefined, churchId: string) {
  if (!uid) return false;
  const snap = await deps.db.collection('calendarTokens').where('connectedBy', '==', uid).get();
  return snap.docs.some((d) => d.id !== churchId);
}

/** Tells the church's admins its calendar link broke and has to be connected again. */
const tellLinkBroken = async (deps: CalDeps, churchId: string) => tellAdmins(deps, churchId, 'calendarLinkBroken');

/** Tells the church's admins, but for [but], what became of its calendar (a push failing holds nothing up). */
async function tellAdmins(deps: CalDeps, churchId: string, what: 'calendarLinkBroken' | 'calendarReleased' | 'calendarWithdrawn', but?: string) {
  if (!deps.messaging || !deps.appUrl) return;
  try {
    const push = { ...deps, messaging: deps.messaging, appUrl: deps.appUrl };
    const uids = (await adminUids(deps.db, churchId)).filter((uid) => uid !== but);
    await notifyMembers(push, churchId, uids, 'calendar', (w) => ({
      ...w[what],
      link: '/me/calendar',
    }));
  } catch (e) {
    console.warn(`${what} push ${churchId}`, loggable(e));
  }
}

async function access(deps: CalDeps, churchId: string) {
  const [tokenDoc, settings] = await Promise.all([
    deps.db.doc(`calendarTokens/${churchId}`).get(),
    deps.db.doc(`churches/${churchId}/settings/calendar`).get(),
  ]);
  if (!tokenDoc.exists) fail('failed-precondition', 'unknown', 'notConnected');
  // Already refused: Google is asked again only after they reconnect.
  if (settings.get('needsReconnect') === true) fail('failed-precondition', 'unknown', 'reconnect');
  try {
    const revision = tokenDoc.updateTime!;
    const token = await deps.google.accessToken(
      unseal(tokenDoc.get('token') as string, deps.config.tokenKey), deps.config,
      { churchId, revision: `${revision.seconds}:${revision.nanoseconds}` },
    );
    const current = await tokenDoc.ref.get();
    if (!current.exists) fail('failed-precondition', 'unknown', 'notConnected');
    if (!current.updateTime?.isEqual(revision)) fail('aborted', 'unknown', 'calendarChanged');
    await sayConnectedBy(deps, churchId, tokenDoc, settings);
    return { token, calendarId: tokenDoc.get('calendarId') as string | null };
  } catch (e) {
    if (e instanceof GoogleAuthRevoked) {
      // Plain text, so Error Reporting does not take it for a failure.
      console.info(`calendar access ${churchId}: Google refused the grant (${e.reason ?? 'no reason given'})`);
      const settingsRef = deps.db.doc(`churches/${churchId}/settings/calendar`);
      // Whether this run is the one that found it broken: only then are the admins told.
      const marked = await deps.db.runTransaction(async (tx) => {
        const [current, before] = await Promise.all([tx.get(tokenDoc.ref), tx.get(settingsRef)]);
        if (!current.updateTime?.isEqual(tokenDoc.updateTime!)) return null;
        tx.set(settingsRef, {
          needsReconnect: true,
          reconnectReason: e.reason ?? null,
          reconnectAt: FieldValue.serverTimestamp(),
        }, { merge: true });
        return { first: before.get('needsReconnect') !== true };
      });
      if (!marked) fail('aborted', 'unknown', 'calendarChanged');
      if (marked.first) {
        // What was read with Google's; the church goes by what we have from now on.
        await clearCache(deps, churchId).catch((err: unknown) => console.warn(`calendar access ${churchId}: cache`, loggable(err)));
        await tellLinkBroken(deps, churchId);
      }
      fail('failed-precondition', 'unknown', 'reconnect');
    }
    throw e;
  }
}

/**
 * The settings say who connected the calendar since 2026-12: those of a
 * church connected before do from the first time it is used. It is put
 * nowhere else and nothing waits for it, so failing is only logged.
 */
async function sayConnectedBy(deps: CalDeps, churchId: string, grant: DocumentSnapshot, settings: DocumentSnapshot) {
  const connectedBy = grant.get('connectedBy') as string | undefined;
  if (!connectedBy || !settings.exists || settings.get('connectedBy') === connectedBy) return;
  try {
    await deps.db.runTransaction(async (tx) => {
      const [current, now] = await tx.getAll(grant.ref, settings.ref);
      if (now.exists && current.updateTime?.isEqual(grant.updateTime!)) tx.update(now.ref, { connectedBy });
    });
  } catch (e) {
    console.warn(`calendar access ${churchId}: connectedBy`, loggable(e));
  }
}

/**
 * The calendar connected, for reading or writing events; null when the
 * church has none, or one whose grant is refused, and goes by its own
 * events (appEvents.ts), which only an app that knows of them (`appEvents:
 * true`) is told: an older one hears that no calendar is connected or
 * picked, or that it is to be connected again, as it always has.
 */
async function connectedCalendar(deps: CalDeps, churchId: string, data: unknown) {
  const appEvents = (data as { appEvents?: unknown } | null | undefined)?.appEvents === true;
  // Before Google is asked: picking one is not done until it is picked.
  if (appEvents && !(await deps.db.doc(`calendarTokens/${churchId}`).get()).get('calendarId')) return null;
  const found = await access(deps, churchId).catch((e: unknown) => {
    if (appEvents && detailOf(e) === 'reconnect') return null;
    throw e;
  });
  if (!found) return null;
  const { token, calendarId } = found;
  if (!calendarId) fail('failed-precondition', 'unknown', 'noCalendar');
  return { token, calendarId };
}

export async function calendarList(deps: CalDeps, caller: Caller | null, data: unknown) {
  // A token refused is asked for again: a grant revoked since then says so.
  return askedByApp(`calendarList ${churchOf(data)}`, () => listCalendars(deps, caller, data).catch((e: unknown) => {
    if (!(e instanceof GoogleTokenRefused)) throw e;
    return listCalendars(deps, caller, data);
  }), notFound);
}

/** Of the account's calendars, none in particular, so not one gone: the address or the API is wrong. */
const notFound = (e: unknown) => e instanceof GoogleRefused && e.status === 404;

async function listCalendars(deps: CalDeps, caller: Caller | null, data: unknown) {
  const { cid: churchId, caller: c, powers } = await churchAccess(deps, caller, data, 'member');
  if (powers.admin) {
    const { token } = await access(deps, churchId);
    return { calendars: await deps.google.calendars(token) };
  }
  // Who connected it, no admin any more: which Google account of theirs it is, none of its calendars.
  await connectorOnly(deps, churchId, c.uid);
  const { token } = await access(deps, churchId);
  const own = (await deps.google.calendars(token)).filter((d) => d.primary);
  // Taken over by another meanwhile, it may be that one's.
  await connectorOnly(deps, churchId, c.uid);
  return { calendars: own };
}

/** Refuses anyone but who connected the church's calendar. */
async function connectorOnly(deps: CalDeps, churchId: string, uid: string) {
  if ((await deps.db.doc(`calendarTokens/${churchId}`).get()).get('connectedBy') !== uid) fail('permission-denied', 'permissionDenied');
}

export async function calendarSelect(deps: CalDeps, caller: Caller | null, data: unknown) {
  const { cid: churchId } = await churchAccess(deps, caller, data, 'admin');
  const input = data as { calendarId?: unknown; calendarName?: unknown };
  if (typeof input.calendarId !== 'string' || typeof input.calendarName !== 'string') fail('invalid-argument', 'unknown');
  const picked = input.calendarId;
  const name = input.calendarName.slice(0, 100);
  const token = deps.db.doc(`calendarTokens/${churchId}`);
  // Which was asked for last, while that takes its time (no id a consent's state has).
  const latest = deps.db.doc(`calendarStates/pick.${churchId}`);
  const save = (tx: Transaction) => {
    tx.update(token, { calendarId: picked });
    tx.set(deps.db.doc(`churches/${churchId}/settings/calendar`), {
      calendarId: picked, calendarName: name, updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
    tx.delete(latest);
  };
  // Leaving the one there is takes a while, in which another may be picked:
  // the last one asked for is it, whichever is done first.
  const picking = randomUUID();
  const from = await deps.db.runTransaction(async (tx) => {
    const grant = await tx.get(token);
    if (!grant.exists) fail('failed-precondition', 'unknown', 'notConnected');
    const was = grant.get('calendarId') as string | null | undefined;
    if (!was || was === picked) {
      save(tx);
      return null;
    }
    tx.set(latest, { cid: churchId, picking, expiresAt: Timestamp.fromMillis(deps.now().getTime() + STATE_MINUTES * 60e3) });
    return grant;
  });
  const leaving = from && (await leave(deps, churchId));
  if (from) {
    const saved = await deps.db.runTransaction(async (tx) => {
      const [grant, last] = await tx.getAll(token, latest);
      // Disconnected, or connected anew, maybe to an account without this calendar.
      if (grant.get('token') !== from.get('token')) fail('aborted', 'unknown', 'calendarChanged');
      if (last.get('picking') !== picking) return false;
      save(tx);
      return true;
    });
    if (!saved) return {};
  }
  await clearCache(deps, churchId);
  await leaving?.again();
  return {};
}

/** An admin disconnects it, or who connected it does, still in the church and no admin any more: the admins are told. */
export async function calendarDisconnect(deps: CalDeps, caller: Caller | null, data: unknown) {
  const { cid: churchId, caller: c, powers } = await churchAccess(deps, caller, data, 'member');
  if (powers.admin) {
    await letGo(deps, churchId);
    return {};
  }
  await connectorOnly(deps, churchId, c.uid);
  await release(deps, churchId, { uid: c.uid, gone: 'withdrew' });
  return {};
}

/** Why a calendar went with who connected it: they left the church, or disconnected it themselves, no admin any more. */
type ConnectorGone = 'left' | 'withdrew';

/** Whose grant is to go, and why. */
interface Connector { uid: string; gone: ConnectorGone }

/**
 * Whether [grant] is [connector]'s to go. Who left may be back by now
 * ([member] is there again) and have connected it anew: that one is not.
 * Told by when they joined, not by the time of the event of their leaving,
 * which has whole seconds only.
 */
const isToGo = (grant: DocumentSnapshot, member: DocumentSnapshot, { uid, gone }: Connector) =>
  grant.exists && grant.get('connectedBy') === uid
  && !(gone === 'left' && sinceJoining(member, (grant.get('connectedAt') as Timestamp | undefined)?.toMillis()));

/** Whether [at] is since who [member] is of joined; never for one who is no member. */
const sinceJoining = (member: DocumentSnapshot, at: number | undefined) =>
  member.exists && at !== undefined && at >= member.createTime!.toMillis();

/** The connection ends and the church stays: what is to stay of its events is kept first (calendarKeep.ts). */
async function letGo(deps: CalDeps, churchId: string, connector?: Connector) {
  for (let turn = 0; ; turn++) {
    const leaving = await leave(deps, churchId);
    // Another calendar picked meanwhile: what was in that is to be kept too.
    const done = await forgetGrant(deps, churchId, { connector, ...(turn < 3 ? { leaving } : {}) });
    if (done !== 'another') return done;
  }
}

/**
 * Revokes the church's Google grant and deletes the token, settings, cache
 * and any connecting still in progress. Used as it is when the church is
 * purged; [letGo] when an admin disconnects, and when the person who
 * connected it leaves the church (their Google account must not stay
 * reachable through it).
 */
export async function forgetCalendar(deps: CalDeps, churchId: string) {
  await forgetGrant(deps, churchId);
}

/**
 * [forgetCalendar], once what is to stay is kept ([leaving]). `another`:
 * not done, as the calendar connected is not the one that kept from. With
 * [connector], only a grant they connected goes; the settings then say so
 * (`connectorLeft`, and `connectorGone` why) rather than go too, until it is
 * connected again or an admin disconnects.
 *
 * Once unlinked, the grant is revoked whatever else fails: nothing else has
 * it any more, so no other try could. For the same reason what fails then is
 * only logged with [connector]: the admins are still to be told, and a try
 * after this one would find nothing of theirs.
 */
async function forgetGrant(
  deps: CalDeps, churchId: string, { connector, leaving }: { connector?: Connector; leaving?: Leaving } = {},
) {
  const tokenDoc = await deps.db.runTransaction(async (tx) => {
    const ref = deps.db.doc(`calendarTokens/${churchId}`);
    const current = await tx.get(ref);
    const member = connector && await tx.get(deps.db.doc(`churches/${churchId}/members/${connector.uid}`));
    if (connector && !isToGo(current, member!, connector)) return null;
    const calendarId = (current.get('calendarId') as string | null | undefined) ?? null;
    if (leaving && calendarId !== null && calendarId !== leaving.calendarId) return 'another' as const;
    // An admin is told why it is gone, but not of a church that goes too.
    const left = connector !== undefined && isChurchOpen(await tx.get(deps.db.doc(`churches/${churchId}`)));
    // Every consent under way ends with it, in one: one that was just in
    // time to take the calendar over did, and is the grant that goes or stays.
    // But one who left, is back and has begun to consent since goes on with it.
    const states = await tx.get(deps.db.collection('calendarStates').where('cid', '==', churchId));
    for (const d of states.docs) {
      if (!(connector?.gone === 'left' && d.get('uid') === connector.uid && begunSinceJoining(member!, d))) tx.delete(d.ref);
    }
    // Unlink before waiting on Google, and never unlink a newer connector's
    // grant because a delayed member trigger read an older token earlier.
    tx.delete(ref);
    const settings = deps.db.doc(`churches/${churchId}/settings/calendar`);
    if (left) tx.set(settings, { connected: false, connectorLeft: true, connectorGone: connector!.gone, updatedAt: FieldValue.serverTimestamp() });
    else tx.delete(settings);
    // Whatever was still going into it stops (calendarMove.ts).
    tx.delete(deps.db.doc(`calendarMoves/${churchId}`));
    return current;
  });
  if (!tokenDoc) return false;
  if (tokenDoc === 'another') return tokenDoc;
  try {
    await clearCache(deps, churchId);
    // While the token still works.
    if (tokenDoc.exists) await leaving?.again();
  } catch (e) {
    if (!connector) throw e;
    logGoogleFailure('error', `calendar ${churchId}: disconnected, not all tidied up`, e);
  } finally {
    if (tokenDoc.exists) {
      await revokeUnused(deps, churchId, tokenDoc.get('connectedBy') as string | undefined, unseal(tokenDoc.get('token') as string, deps.config.tokenKey));
    }
  }
  return tokenDoc.exists;
}

/**
 * [uid]'s unfinished consents go: they are no admin any more. A calendar
 * they connected stays. With [back], who they are in the church, one begun
 * since they joined stays too.
 */
export async function dropConsents(deps: CalDeps, churchId: string, uid: string, back?: DocumentSnapshot) {
  const states = await deps.db.collection('calendarStates').where('cid', '==', churchId).get();
  const stays = (d: DocumentSnapshot) => back !== undefined && begunSinceJoining(back, d);
  await Promise.all(states.docs.filter((d) => d.get('uid') === uid && !stays(d)).map((d) => d.ref.delete()));
}

/** Whether consent [state] was begun since who [member] is of joined. */
const begunSinceJoining = (member: DocumentSnapshot, state: DocumentSnapshot) =>
  sinceJoining(member, (state.get('expiresAt') as Timestamp).toMillis() - STATE_MINUTES * 60e3);

/**
 * [uid] left the church: their unfinished consents go, and so does a
 * grant they connected, at once. Failing, it is run again, maybe hours
 * later: by then another may have taken the calendar over, or they are back
 * and connected it anew. Neither is touched.
 */
export async function releaseCalendarIfConnector(deps: CalDeps, churchId: string, uid: string) {
  await dropConsents(deps, churchId, uid, await deps.db.doc(`churches/${churchId}/members/${uid}`).get());
  return release(deps, churchId, { uid, gone: 'left' });
}

/**
 * Lets go of a grant [connector] connected. The other admins hear of a calendar
 * that was in use, and why it went, once: only the run that let go of it
 * tells.
 */
async function release(deps: CalDeps, churchId: string, connector: Connector) {
  const [grant, church, member] = await deps.db.getAll(
    deps.db.doc(`calendarTokens/${churchId}`), deps.db.doc(`churches/${churchId}`), deps.db.doc(`churches/${churchId}/members/${connector.uid}`),
  );
  if (!isToGo(grant, member, connector)) return false;
  const released = await letGo(deps, churchId, connector);
  if (released && grant.get('calendarId') && isChurchOpen(church)) {
    await tellAdmins(deps, churchId, connector.gone === 'left' ? 'calendarReleased' : 'calendarWithdrawn', connector.uid);
  }
  return released;
}

/** Drops the church's cached [months], or every cached month. */
export async function clearCache(deps: Deps, churchId: string, months?: Iterable<string>) {
  if (months) {
    await Promise.all([...months].map((m) => deps.db.doc(`calendarCache/${churchId}_${m}`).delete()));
    return;
  }
  const snap = await deps.db.collection('calendarCache').where('cid', '==', churchId).get();
  await Promise.all(snap.docs.map((d) => d.ref.delete()));
}

function monthRange(month: string, timeZone: ChurchTimeZone) {
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(month)) fail('invalid-argument', 'unknown');
  const [y, m] = month.split('-').map(Number);
  const next = m === 12 ? `${y + 1}-01` : `${y}-${String(m + 1).padStart(2, '0')}`;
  // The church's month. Google returns every event that overlaps it (ends
  // after `from`, starts before `to`), so one event can be in the cache of
  // several months: see monthsOf.
  return { from: new Date(instantOf(timeZone, `${month}-01`)), to: new Date(instantOf(timeZone, `${next}-01`)) };
}

/** [e] with its times on [timeZone]'s clock, with the offset: what the app and the webhook get. */
export function inZone(e: CalendarEvent, timeZone: ChurchTimeZone): CalendarEvent {
  if (e.allDay) return e;
  const local = (t: string) => (Number.isNaN(Date.parse(t)) ? t : localIso(timeZone, Date.parse(t)));
  return { ...e, start: local(e.start), end: local(e.end) };
}

/** A timed event's start or end from the app: on the church's clock, or (older apps) an instant. */
function fromApp(t: string, allDay: boolean, timeZone: ChurchTimeZone) {
  if (allDay || !LOCAL_TIME.test(t)) return t;
  const at = instantOf(timeZone, t);
  if (Number.isNaN(at)) fail('invalid-argument', 'unknown');
  return new Date(at).toISOString();
}

/**
 * Events of one month: Google's, and the church's own (appEvents.ts).
 * Everyone in the church shares a 10-minute cached copy of what is read with
 * Google's; simultaneous cold misses can still make separate Google calls.
 */
export async function calendarEvents(deps: CalDeps, caller: Caller | null, data: unknown) {
  return askedByApp(`calendarEvents ${churchOf(data)}`, () => readMonth(deps, caller, data).catch((e: unknown) => {
    if (!(e instanceof GoogleTokenRefused)) throw e;
    return readMonth(deps, caller, data);
  }));
}

/** The church [data] says it is for, to name it in a log once Google was asked, which is after [churchAccess]. */
const churchOf = (data: unknown) => String((data as { churchId?: unknown } | null | undefined)?.churchId);

async function readMonth(deps: CalDeps, caller: Caller | null, data: unknown) {
  const { cid: churchId, church } = await churchAccess(deps, caller, data, 'member');
  const timeZone = timeZoneOf(church);
  const month = String((data as { month?: unknown })?.month ?? '');
  const { from, to } = monthRange(month, timeZone);
  const cacheRef = deps.db.doc(`calendarCache/${churchId}_${month}`);
  const cached = await cacheRef.get();
  const fetchedAt = cached.get('fetchedAt') as Timestamp | undefined;
  // One kept before the church's time zone changed (or before there were
  // any) has other times and another month.
  if (fetchedAt && deps.now().getTime() - fetchedAt.toMillis() < CACHE_MINUTES * 60e3 && cached.get('timeZone') === timeZone) {
    return { events: cached.get('events') as CalendarEvent[], cached: true };
  }
  const connected = await connectedCalendar(deps, churchId, data);
  if (!connected) {
    // Kept in no cache: an older app would be answered from it.
    const ours = await withOurs(deps, churchId, [], null, { timeZone, from, to });
    return { events: ours.map((e) => inZone(e, timeZone)), cached: false };
  }
  const { token, calendarId } = connected;
  // Google leaves out what an event does not have; Firestore refuses undefined.
  const asked = deps.now();
  const read = await deps.google.events(token, calendarId, from, to);
  // The first day of each series (one read of its main event; one that
  // cannot be read says nothing, and the app asks as for any other day).
  const firsts = new Map<string, CalendarEvent | null>();
  await Promise.all(
    [...new Set(read.filter((e) => e.recurringEventId && !e.googleOnly && !e.cancelled).map((e) => e.recurringEventId!))].map(async (series) => {
      firsts.set(series, await deps.google.get(token, calendarId, series).catch(() => null));
    }),
  );
  const both = await withOursIfRead(deps, churchId, read, calendarId, { timeZone, from, to, asked });
  const seenTo = await seeToCancelled(deps, churchId, timeZone, connected, both.events);
  const events = both.events.map((e) => {
    const whole = e.recurringEventId ? firsts.get(e.recurringEventId) : null;
    const first = whole && !whole.cancelled && startsSeries(e, whole, timeZone);
    return Object.fromEntries(
      Object.entries({ ...inZone(e, timeZone), ...(first ? { firstOfSeries: true } : {}) }).filter(([, v]) => v !== undefined),
    ) as unknown as CalendarEvent;
  });
  // Without the church's own it is not the month: the next read asks again,
  // as when a roster in the way of arranging one of these is still there.
  if (both.whole && seenTo) {
    // Only a copy to spare Google: a month too big for a document (1 MiB) is read every time.
    await cacheRef.set({ cid: churchId, month, timeZone, events, fetchedAt: Timestamp.fromDate(deps.now()) })
      .catch((e: unknown) => console.warn(`calendarEvents ${churchId}: month not cached`, loggable(e)));
  }
  return { events, cached: false };
}

/** The start of this month last year, on the church's clock. */
function pastFrom(timeZone: ChurchTimeZone, now: Date) {
  const today = dateKeyIn(timeZone, now);
  return new Date(instantOf(timeZone, `${Number(today.slice(0, 4)) - 1}${today.slice(4, 7)}-01`));
}

/**
 * Those of [events] a new one can start from: the ones over, since
 * [pastFrom], one of each name, the latest first. Google's own (a birthday)
 * are none. The app's memory backend goes by the same rows
 * (testdata/past_events.json).
 */
export function pastEventsOf(events: CalendarEvent[], timeZone: ChurchTimeZone, now: Date) {
  const from = pastFrom(timeZone, now).getTime();
  const at = (t: string) => instantOfTime(timeZone, t);
  const names = new Set<string>();
  return events
    .filter((e) => !e.googleOnly && !e.cancelled && at(e.end) <= now.getTime() && at(e.end) > from)
    .sort((a, b) => at(b.start) - at(a.start))
    .filter((e) => {
      const name = nameKey(e.title);
      if (!name || names.has(name)) return false;
      names.add(name);
      return true;
    });
}

/**
 * What a new event can start from: the events over, since the start of this
 * month last year, one of each name, the latest, with only what the editor
 * takes of them. For those who make events.
 */
export async function calendarPast(deps: CalDeps, caller: Caller | null, data: unknown) {
  return askedByApp(`calendarPast ${churchOf(data)}`, () => readPast(deps, caller, data).catch((e: unknown) => {
    if (!(e instanceof GoogleTokenRefused)) throw e;
    return readPast(deps, caller, data);
  }));
}

async function readPast(deps: CalDeps, caller: Caller | null, data: unknown) {
  const { cid: churchId, church, powers } = await churchAccess(deps, caller, data, 'member');
  if (!powers.makesEvents) fail('permission-denied', 'permissionDenied');
  const timeZone = timeZoneOf(church);
  const to = deps.now();
  const from = pastFrom(timeZone, to);
  const on = { timeZone, from, to };
  // Only apps that know of the church's own events ask this.
  const connected = await connectedCalendar(deps, churchId, { appEvents: true });
  const events = connected
    ? (await withOursIfRead(deps, churchId, await deps.google.events(connected.token, connected.calendarId, from, to), connected.calendarId, on)).events
    : await withOurs(deps, churchId, [], null, on);
  const past = pastEventsOf(events, timeZone, to)
    .map((e) => {
      const { title, start, end, allDay, location, description, group, groups } = inZone(e, timeZone);
      return Object.fromEntries(
        Object.entries({ title, start, end, allDay, location, description, group, groups }).filter(([, v]) => v !== undefined),
      ) as unknown as CalendarEvent;
    });
  return { events: past };
}

/** An event's start and end as the app sends them (CalendarEvent's). */
interface Span {
  start: string;
  end?: string;
}

const span = (v: unknown): Span | null => {
  const o = v as { start?: unknown; end?: unknown } | null | undefined;
  if (typeof o?.start !== 'string') return null;
  return { start: o.start, end: typeof o.end === 'string' ? o.end : undefined };
};

/** An event as the app sends it to be saved, read: what Google is given, apart from the church's clock. */
export interface EventWrite {
  title: string;
  /** As the app sent them, still to be put on the church's clock (fromApp). */
  start: string;
  end: string;
  allDay: boolean;
  location?: string;
  description?: string;
  /**
   * The groups it is (#87), none the church's. Left out (undefined): an
   * edit keeps whose it is, a new event is the church's.
   */
  groups?: string[];
  /**
   * The app said only `group` (one from before an event could be several
   * groups'), which is [groups]' only one: an edit that gives the event's
   * first group back keeps all it has, so such an app does not take the
   * others away.
   */
  legacyGroup?: true;
  /** null clears Google's color; left out keeps what it has. */
  colorId?: string | null;
}

/** A time on the church's clock, or, from an older app, an instant with its offset. */
const TIMED = /^\d{4}-\d{2}-\d{2}T([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?(Z|[+-]\d{2}:\d{2})?$|^\d{4}-\d{2}-\d{2}T([01]\d|2[0-3]):[0-5]\d:[0-5]\d\.\d+(Z|[+-]\d{2}:\d{2})$/;

/**
 * Whether [t] can be a start or end: the date and time (HH:MM) on a day
 * there is, or for an all-day event the date alone (one with a time has
 * always been taken too: testdata/event_writes.json).
 */
const isEventTime = (t: string, allDay: boolean) =>
  (TIMED.test(t) && isDateKey(t.slice(0, 10))) || (allDay && isDateKey(t));

/**
 * [e] as an event to save, or null when it is not one: a title (cut to 200
 * once trimmed) and a start and an end, `groups` (eventGroupsOf) or, from
 * an app that knows only one, a `group` that is '' or a group's key, a color of one or two digits. Location and description are cut to 300
 * and 4000, and dropped when not text. The same rows run in the app's
 * memory backend (testdata/event_writes.json, eventWrite).
 */
export function eventWriteOf(e: Partial<CalendarEvent> | null | undefined): EventWrite | null {
  if (!e || typeof e.title !== 'string' || !e.title.trim() || typeof e.start !== 'string' || typeof e.end !== 'string') return null;
  if (!isEventTime(e.start, e.allDay === true) || !isEventTime(e.end, e.allDay === true)) return null;
  // `groups` wins over `group`, which the app sends along as the first.
  let groups: string[] | undefined;
  if (e.groups !== undefined) {
    groups = eventGroupsOf(e.groups) ?? undefined;
    if (!groups) return null;
  } else if (e.group !== undefined) {
    if (!isEventGroup(e.group)) return null;
    groups = e.group ? [e.group] : [];
  }
  if (e.colorId !== undefined && e.colorId !== null && (typeof e.colorId !== 'string' || !/^[0-9]{1,2}$/.test(e.colorId))) return null;
  return {
    title: e.title.trim().slice(0, 200),
    start: e.start,
    end: e.end,
    allDay: e.allDay === true,
    location: typeof e.location === 'string' ? e.location.slice(0, 300) : undefined,
    description: typeof e.description === 'string' ? e.description.slice(0, 4000) : undefined,
    ...(groups !== undefined ? { groups } : {}),
    ...(groups !== undefined && e.groups === undefined ? { legacyGroup: true as const } : {}),
    ...(e.colorId !== undefined ? { colorId: e.colorId } : {}),
  };
}

/** Which days of a recurring event a write reaches (重複活動的套用範圍): this day, it and the ones after, or all. */
export type RecurScope = 'this' | 'following' | 'all';

/** What the app asked ([v]); none, or anything else, is the day alone, as before scopes. */
export const recurScopeOf = (v: unknown): RecurScope => (v === 'following' || v === 'all' ? v : 'this');

/**
 * The scope a write gets (testdata/event_writes.json, recurScope):
 * [requested] when [powers] may write the series as Google has it,
 * [seriesGroups] (null: not read, or cancelled), and as it would be,
 * [after] (null: deleted); else only the day.
 */
export function recurScope(
  powers: Pick<Powers, 'mayWriteEvent'>,
  requested: RecurScope,
  seriesGroups: string[] | null,
  after: string[] | null,
): RecurScope {
  return requested === 'this' || seriesGroups === null || !powers.mayWriteEvent(seriesGroups, after) ? 'this' : requested;
}

/** Whether [day] of a recurring event is the first of its series [whole] (its main event). */
const startsSeries = (day: CalendarEvent, whole: CalendarEvent, timeZone: ChurchTimeZone) =>
  instantOfTime(timeZone, day.originalStart ?? day.start) === instantOfTime(timeZone, whole.start);

/** The church's day (`YYYY-MM-DD`) of a start or end as Google gives it. */
const dayKeyOf = (t: string, timeZone: ChurchTimeZone) => dateKeyIn(timeZone, new Date(instantOfTime(timeZone, t)));

/**
 * What a whole series is given of the times [fields] says for one of its
 * days: the time of day and the length (not the date, so it keeps the days
 * it repeats on), put on [main]'s own first day.
 */
export function seriesTimes(
  main: CalendarEvent,
  fields: { start: string; end: string; allDay: boolean },
  timeZone: ChurchTimeZone,
): { start: string; end: string; allDay: boolean } {
  const first = dayKeyOf(main.start, timeZone);
  const days = (a: string, b: string) => Math.round((Date.parse(`${b}T00:00:00Z`) - Date.parse(`${a}T00:00:00Z`)) / 86400e3);
  const plus = (day: string, n: number) => new Date(Date.parse(`${day}T00:00:00Z`) + n * 86400e3).toISOString().slice(0, 10);
  if (fields.allDay) {
    const length = Math.max(1, days(dayKeyOf(fields.start, timeZone), dayKeyOf(fields.end, timeZone)));
    return { start: first, end: plus(first, length), allDay: true };
  }
  const at = instantOfTime(timeZone, fields.start);
  const clock = localIso(timeZone, at).slice(10, 19);
  const start = instantOf(timeZone, `${first}${clock}`);
  return {
    start: new Date(start).toISOString(),
    end: new Date(start + (instantOfTime(timeZone, fields.end) - at)).toISOString(),
    allDay: false,
  };
}

/** Whether [day] already is what [fields] says: nothing to write on it. */
function alike(
  day: CalendarEvent,
  fields: { title: string; start: string; end: string; allDay: boolean; location?: string; description?: string; groups?: string[] },
  timeZone: ChurchTimeZone,
) {
  const at = (t: string) => instantOfTime(timeZone, t);
  return day.title === fields.title && day.allDay === fields.allDay && at(day.start) === at(fields.start) && at(day.end) === at(fields.end)
    && (day.location ?? '') === (fields.location ?? '') && (day.description ?? '') === (fields.description ?? '')
    && (fields.groups === undefined || groupsOf(day).join('\n') === fields.groups.join('\n'));
}

/**
 * The day of series [series] that was [id], after the whole series was
 * changed: under that id still, or (its time changed) under another, the
 * one of the series on the day [start] says.
 */
async function dayOfSeries(deps: CalDeps, token: string, calendarId: string, timeZone: ChurchTimeZone, series: string, id: string, start: string) {
  const same = await deps.google.get(token, calendarId, id).catch(() => null);
  if (same && !same.cancelled) return same;
  const day = dayKeyOf(start, timeZone);
  const from = instantOf(timeZone, day);
  const days = await deps.google.events(token, calendarId, new Date(from - 864e5), new Date(from + 2 * 864e5));
  return days.find((e) => !e.cancelled && e.recurringEventId === series && dayKeyOf(e.start, timeZone) === day) ?? null;
}

/** More months than this and a write drops the church's whole cache instead. */
const MAX_CLEARED_MONTHS = 12;

/**
 * Event [id], added by a request that can be made again, is about to be
 * told of though it has no copy here, by which the next try would know: so
 * that one does not tell of it again. Gone with that, or the connection.
 */
const noteTold = (deps: CalDeps, churchId: string, id: string) =>
  deps.db.doc(`calendarStates/told.${id}`).set({ cid: churchId, expiresAt: Timestamp.fromMillis(deps.now().getTime() + STATE_MINUTES * 60e3) });
/** Whether [noteTold] noted event [id]; the note goes, as its copy now says so. */
async function takeToldNote(deps: CalDeps, id: string) {
  const note = deps.db.doc(`calendarStates/told.${id}`);
  const { exists } = await note.get();
  if (exists) await note.delete();
  return exists;
}

/**
 * Create, update or delete one event, in Google or, one of the church's
 * own, here (appEvents.ts): admins and calendar-editors (行政)
 * any, a group's 負責人 that group's (powers.ts, mayWriteEvent).
 *
 * `{ churchId, op: 'upsert', event, previous?: { start, end },
 * restoreRosterOf? }`, where `previous` is where an edited event was before
 * (older web clients send `previousStart` instead), or `{ churchId, op:
 * 'delete', eventId, event: { start, end } }`. Every cached month the event
 * was or is in is dropped, so everyone sees the change on their next read.
 *
 * The event's roster (活動的服事表), if it has one, goes with it, written
 * here because a calendar editor may not hold roster rights: an edit copies
 * the title and days, a delete cancels it (kept for undo), and an upsert
 * with `restoreRosterOf` (undoing a delete, which makes the event again
 * under a new id) moves the cancelled roster onto the new event.
 *
 * An event added with a `requestId` is added once, however often that is
 * sent (an answer lost, a retry): the later times answer the event as it is
 * now with `existed: true`, whatever they say it should be, and whoever is to
 * hear of a new event hears of it once.
 * One deleted since is not found.
 */
export async function calendarWrite(deps: CalDeps, caller: Caller | null, data: unknown) {
  // Only a word we know goes in the log: the rest is whatever was sent.
  const op = (data as { op?: unknown } | null | undefined)?.op;
  const what = op === 'upsert' || op === 'delete' ? ` ${op}` : '';
  return askedByApp(`calendarWrite ${churchOf(data)}${what}`, () => writeAgain(deps, caller, data));
}

/** [writeEvent], gone through again where that is safe. */
async function writeAgain(deps: CalDeps, caller: Caller | null, data: unknown) {
  for (let turn = 0; ; turn++) {
    try {
      return await writeEvent(deps, caller, data);
    } catch (e) {
      // Looked for again, where it is now. Nothing was done yet, but maybe
      // some of a write to a series, which is not done over here (writeEvent).
      if (!(e instanceof MovedMeanwhile) && !(e instanceof GoogleTokenRefused && (await grantRefused(deps, data)))) throw e;
      if (turn >= 3) fail('aborted', 'unknown', 'calendarChanged');
    }
  }
}

/** Whether the grant of the church [data] is for is refused, as Google says when asked now. */
const grantRefused = (deps: CalDeps, data: unknown) =>
  access(deps, churchOf(data)).then(() => false, (e: unknown) => detailOf(e) === 'reconnect');

async function writeEvent(deps: CalDeps, caller: Caller | null, data: unknown) {
  const me = await churchAccess(deps, caller, data, 'member');
  // Admins and 行政 write any event; a 負責人 only their groups'. Anyone
  // else is refused before the calendar is asked anything.
  const editor = me.powers.writesAnyEvent;
  if (!me.powers.makesEvents) fail('permission-denied', 'permissionDenied');
  const churchId = me.cid;
  const timeZone = timeZoneOf(me.church);
  let input = data as {
    op?: unknown;
    event?: Partial<CalendarEvent>;
    eventId?: unknown;
    previous?: unknown;
    previousStart?: unknown;
    restoreRosterOf?: unknown;
    scope?: unknown;
    requestId?: unknown;
  };
  // The id a new event gets from the request it is added by, if that says one.
  const adding = input.op === 'upsert' && typeof input.event?.id !== 'string';
  if (adding && input.requestId !== undefined && !isRequestId(input.requestId)) fail('invalid-argument', 'unknown');
  const newEventId = adding && input.requestId !== undefined ? idOfRequest(churchId, me.caller.uid, input.requestId as string) : undefined;
  // Which days of a recurring event it reaches (recurScope): none says the day alone.
  const requested = recurScopeOf(input.scope);
  const connected = await connectedCalendar(deps, churchId, data);
  const { token, calendarId } = connected ?? { token: '', calendarId: '' };
  // Where the event is, or a new one goes.
  const asked = input.op === 'delete' ? input.eventId : input.event?.id;
  const where = await whereIs(deps, churchId, asked, connected ? calendarId : null);
  if (where.at === 'gone') fail('not-found', 'notFound');
  // From a screen opened before it became another of Google's (calendarMove.ts).
  if (where.id !== asked) {
    input = input.op === 'delete' ? { ...input, eventId: where.id } : { ...input, event: { ...input.event, id: where.id as string } };
  }
  // What we have is single days, so a series is Google's to write: this one
  // day alone would look like all of them done.
  const ofSeries = requested !== 'this' && where.series !== undefined;
  if (ofSeries && !where.there) fail('aborted', 'unknown', 'calendarChanged');
  const own = where.at === 'here' && !ofSeries;
  const hasCopy = where.copy || ofSeries;
  const calendar = own ? appCalendar(deps, churchId, connected ? calendarId : null) : deps.google;
  // Our copies of what is changed in Google, if any: a failure is made up
  // for within the hour (calendarMove.ts).
  const copy = (id: string, e: CalendarEvent) => rosterStep(`copy ${churchId}/${id}`, async () => void (await keepCopy(deps, churchId, calendarId, id, e, deps.now())));
  const copyDeleted = (id: string) => rosterStep(`copy ${churchId}/${id}`, () => deleteCopy(deps, churchId, calendarId, id));
  const copySeries = (series: string, o: { deleted?: true } = {}) => rosterStep(`copies of ${churchId}/${series}`, async () => {
    for (const id of await copiesOfSeries(deps, churchId, series)) {
      const at = deps.now();
      const there = await deps.google.get(token, calendarId, id);
      if (o.deleted && (!there || there.cancelled)) await copyDeleted(id);
      else await keepCopy(deps, churchId, calendarId, id, there && !there.cancelled ? there : null, at);
    }
  });
  let result: CalendarEvent | null = null;
  // It was added by this same request before, whose answer got lost; and
  // then whether that try came as far as to tell of it.
  let existed = false;
  let told = false;
  let cancelled: DocumentSnapshot | null = null;
  let notice: { action: 'created' | 'updated' | 'deleted'; event: Partial<CalendarEvent>; before?: Partial<CalendarEvent> } | null = null;
  const spans: (Span | null)[] = [span(input.previous), span({ start: input.previousStart })];
  const may = (before: string[] | null, after: string[] | null) => {
    if (!me.powers.mayWriteEvent(before, after)) fail('permission-denied', 'permissionDenied');
  };
  // One of Google's own (googleOnly) is changed in Google Calendar only.
  const inGoogle = <T>(write: Promise<T>) =>
    write.catch((e: unknown): never => {
      if (e instanceof GoogleOnlyEvent) fail('failed-precondition', 'unknown', 'googleOnly');
      throw e;
    });
  // Whose an event is now, as Google has it: an edit or a delete is
  // judged by that, not by what the app says it was.
  const groupNow = async (id: string) => {
    const found = await calendar.get(token, calendarId, id);
    if (!found || found.cancelled) fail('not-found', 'notFound');
    return { found, groups: groupsOf(found) };
  };
  // The event an earlier try of this request added, as it is now, wherever
  // it went since; null when there is none we know of. Not found when it
  // was deleted: a retry does not bring it back.
  const addedBefore = async (id: string) => {
    const now = await keptAs(deps, churchId, id);
    if (!now) return null;
    if (now.deleted) fail('not-found', 'notFound');
    const there = await whereIs(deps, churchId, now.id, connected ? calendarId : null);
    const found = there.at === 'google'
      ? await deps.google.get(token, calendarId, there.id as string)
      : await ourEvent(deps, churchId, there.id, connected ? calendarId : null);
    if (!found || found.cancelled) fail('not-found', 'notFound');
    return found;
  };
  // The series a day is of and whose it is as Google has it, for a scope
  // wider than the day (null: not read, or cancelled), then the scope it gets.
  const scopeOf = async (day: CalendarEvent | null, after: (seriesGroups: string[] | null) => string[] | null) => {
    const series = day?.recurringEventId;
    if (requested === 'this' || !day || !series) return { scope: 'this' as RecurScope, series, whole: null };
    // The day is judged already: not finding out whose the series is leaves it.
    const whole = await deps.google.get(token, calendarId, series).catch((err: unknown) => {
      console.error(`event ${churchId}/${series}: series not read, only the day written`, loggable(err));
      return null;
    });
    const seriesGroups = whole && !whole.cancelled ? groupsOf(whole) : null;
    let scope = recurScope(me.powers, requested, seriesGroups, after(seriesGroups));
    // Its first day is the whole series: nothing before it to keep.
    if (scope === 'following' && whole && startsSeries(day, whole, timeZone)) scope = 'all';
    return { scope, series, whole };
  };
  // Made a series in Google since the screen was opened, which had it as one
  // event: written by its id, every day of it would be.
  const oneEvent = async (e: CalendarEvent | null) => {
    if (!e?.repeats) return;
    await clearCache(deps, churchId);
    fail('aborted', 'unknown', 'calendarChanged');
  };
  // More than a month changes, and a day may be found under another id.
  let wide = false;
  if (input.op === 'delete') {
    if (typeof input.eventId !== 'string') fail('invalid-argument', 'unknown');
    const eventId = input.eventId;
    // What it was, for the webhook: Google's DELETE returns nothing.
    // One of the church's own not there is refused: a roster may be of an
    // event Google had, on a calendar no longer connected, and stays.
    const found = editor && !own
      ? await calendar.get(token, calendarId, eventId).catch(() => null)
      : (await groupNow(eventId)).found;
    if (!editor) may(groupsOf(found), null);
    await oneEvent(found);
    const before = found && inZone(found, timeZone);
    const { scope, series } = await scopeOf(found, () => null);
    // Whose it was serving, for those told it is cancelled (eventPushes.ts).
    cancelled = await deps.db.doc(`churches/${churchId}/rosters/ev_${eventId}`).get().catch(() => null);
    if (scope === 'this' || !series || !found) {
      await inGoogle(calendar.remove(token, calendarId, eventId));
      if (hasCopy) await copyDeleted(eventId);
    } else {
      wide = true;
      const from = found.originalStart ?? found.start;
      if (scope === 'all') await inGoogle(deps.google.remove(token, calendarId, series));
      else await inGoogle(deps.google.endSeries(token, calendarId, series, from, found.allDay));
      await copySeries(series, { deleted: true });
      await rosterStep(`cancel series ${churchId}/${series}`, () =>
        cancelSeriesRosters(deps, { churchId, timeZone, calendarId, series, ...(scope === 'following' ? { from: dayKeyOf(from, timeZone) } : {}) }));
    }
    await rosterStep(`cancel ${churchId}/ev_${eventId}`, () => cancelWithEvent(deps, churchId, eventId, connected?.calendarId));
    spans.push(span(input.event), span(before));
    notice = { action: 'deleted', event: before ?? { ...input.event, id: eventId } };
  } else if (input.op === 'upsert') {
    const write = eventWriteOf(input.event);
    if (!write) fail('invalid-argument', 'unknown');
    const e = input.event as Partial<CalendarEvent>;
    const allDay = write.allDay;
    // Left out (an older app, which knows no groups), an edit keeps whose
    // it is and a new event is the church's.
    const before = typeof e.id === 'string' && (!editor || write.groups !== undefined || requested !== 'this') ? await groupNow(e.id) : null;
    // An app that knows one group gives the first back as it was: the
    // event keeps the others it has (#87).
    const groups = write.groups && write.legacyGroup && before && (before.groups[0] ?? '') === (write.groups[0] ?? '')
      ? before.groups
      : write.groups;
    if (!editor) may(before?.groups ?? null, groups ?? before?.groups ?? []);
    await oneEvent(before?.found ?? null);
    // Undoing a delete takes the cancelled roster along: only one of an
    // event the caller could have deleted. The delete went to the event it
    // had become, if any, and so does this.
    const restore = typeof input.restoreRosterOf === 'string'
      ? (await whereIs(deps, churchId, input.restoreRosterOf, connected ? calendarId : null)).id as string
      : undefined;
    if (!editor && restore !== undefined && /^[A-Za-z0-9_-]{1,1024}$/.test(restore)) {
      const r = await (await cancelledRosterOf(deps, churchId, restore)).get();
      if (r.exists) may(rosterGroups(r), null);
    }
    const { scope, series, whole } = await scopeOf(before?.found ?? null, (seriesGroups) => groups ?? seriesGroups);
    const fields = {
      title: write.title,
      start: fromApp(write.start, allDay, timeZone),
      end: fromApp(write.end, allDay, timeZone),
      allDay,
      location: write.location,
      description: write.description,
      ...(groups !== undefined ? { groups } : {}),
    };
    // As Google gives it back; the app and the webhook get it on the church's clock.
    let saved: CalendarEvent;
    if (newEventId !== undefined) {
      const was = await addedBefore(newEventId);
      const made = was ? null : await calendar.insert(token, calendarId, { ...fields, id: newEventId, ...(write.colorId !== undefined ? { colorId: write.colorId } : {}) });
      existed = told = !made;
      // Google has it and we do not, or both tries were at it at once.
      saved = was ?? made ?? (await groupNow(newEventId)).found;
    } else if (scope === 'this' || !series || !whole || !before) {
      saved = await inGoogle(calendar.upsert(token, calendarId, {
        id: typeof e.id === 'string' ? e.id : undefined,
        ...fields,
        ...(write.colorId !== undefined ? { colorId: write.colorId } : {}),
      }));
    } else if (scope === 'all') {
      wide = true;
      await inGoogle(deps.google.patchSeries(token, calendarId, series, { ...fields, ...seriesTimes(whole, fields, timeZone) }));
      // The day, as Google has it now (a time changed gives it another id).
      // One changed on its own was left as it was: it is written too.
      const day = await dayOfSeries(deps, token, calendarId, timeZone, series, before.found.id!, fields.start);
      saved = day && alike(day, fields, timeZone)
        ? day
        : await inGoogle(deps.google.upsert(token, calendarId, { id: day?.id ?? before.found.id, ...fields }));
    } else {
      wide = true;
      saved = await inGoogle(deps.google.splitSeries(token, calendarId, series, {
        ...fields,
        id: before.found.id,
        originalStart: before.found.originalStart ?? before.found.start,
        groups: groups ?? before.groups,
      }));
    }
    if (scope !== 'this' && series) await copySeries(series);
    else if (hasCopy) await copy(where.id as string, saved);
    // Added in the App, it is the church's, whatever becomes of the calendar.
    else if (connected && !own && typeof e.id !== 'string' && saved.id) {
      const added = { ...saved, id: saved.id };
      await rosterStep(`copy ${churchId}/${saved.id}`, async () => {
        try {
          // No copy yet: the earlier try broke off before it told anybody, unless it noted that only the copy failed.
          if ((await addCopy(deps, churchId, calendarId, added, deps.now())) && existed) told = await takeToldNote(deps, added.id);
        } catch (err) {
          if (newEventId !== undefined && !told) {
            await noteTold(deps, churchId, newEventId).catch((e: unknown) => console.warn(`copy ${churchId}/${newEventId}: not noted`, loggable(e)));
          }
          await copyLater(deps, churchId, calendarId);
          throw err;
        }
      });
    }
    result = inZone(saved, timeZone);
    spans.push(span(e));
    if (scope === 'this' && typeof e.id === 'string') {
      await rosterStep(`follow ${churchId}/ev_${e.id}`, () => followEdit(deps, churchId, timeZone, saved, me.caller.uid));
    }
    // The rosters of the series' days, now rather than at the next sync:
    // until then the old title, days and group would stay on them, and the
    // group it went from would still arrange them.
    if (scope !== 'this' && series && before) {
      const from = scope === 'following' ? dayKeyOf(before.found.originalStart ?? before.found.start, timeZone) : undefined;
      await rosterStep(`follow series ${churchId}/${series}`, () =>
        followSeriesWrite(deps, {
          token, calendarId, timeZone, churchId, series, by: me.caller.uid, ...(from ? { from } : {}),
          ...(saved.recurringEventId && saved.recurringEventId !== series ? { also: saved.recurringEventId } : {}),
        }));
    }
    if (restore !== undefined) {
      await rosterStep(`restore ${churchId}/ev_${restore}`, () => restoreOnto(deps, churchId, timeZone, restore, saved, connected?.calendarId));
    }
    if (!told) notice = {
      action: typeof e.id === 'string' ? 'updated' : 'created',
      event: result,
      ...(typeof e.id === 'string' && before ? { before: { groups: before.groups } } : {}),
    };
  } else {
    fail('invalid-argument', 'unknown');
  }
  const months = new Set(spans.flatMap((s) => (s ? monthsOf(s.start, s.end, timeZone) : [])));
  await clearCache(deps, churchId, wide || months.size > MAX_CLEARED_MONTHS ? undefined : months);
  if (notice) {
    const groups = groupsOf(notice.event);
    const group = groups[0] ?? '';
    logEventWrite(churchId, me.caller.uid, notice.action, group, eventActingAs(me.powers, group));
    await recordAction(deps, me.caller.uid, churchId, 'edit');
    // After Google has it. A webhook failure is recorded, never thrown.
    await notifyCalendar(deps, me.church, notice.action, eventDetails(notice.event, {
      actorUid: me.caller.uid,
      actorName: (me.member.get('name') as string | undefined) || null,
    }), notice.event, notice.before);
    // 活動推播: a ministry's new or cancelled event. A failure is recorded, never thrown.
    const push = deps.messaging && deps.appUrl ? { ...deps, messaging: deps.messaging, appUrl: deps.appUrl } : null;
    if (push && ministriesOf(notice.event).length > 0) {
      if (notice.action === 'created') {
        await rosterStep(`tell added ${churchId}`, async () => void (await tellEventAdded(push, me.church, notice!.event, me.caller.uid)));
      } else if (notice.action === 'deleted') {
        await rosterStep(`tell cancelled ${churchId}`, async () => void (await tellEventCancelled(push, me.church, notice!.event, cancelled, me.caller.uid)));
      }
    }
  }
  return { event: result, ...(existed ? { existed } : {}) };
}

/**
 * An event's roster just made in the app by [by] (#84). The rules let a
 * group's 負責人 make one for their group's events by the group it says,
 * which only the backend can check against the event in Google: one made
 * by someone who may not write every event, saying a group its event does
 * not have (or of an event deleted), is removed.
 */
export async function checkEventRosterGroup(deps: CalDeps, churchId: string, r: DocumentSnapshot, by: string | undefined) {
  const claimed = rosterGroups(r);
  if (!by || !isEvent(r) || claimed.length === 0) return;
  const member = await deps.db.doc(`churches/${churchId}/members/${by}`).get();
  if (powersOf(member.data() ?? {}, []).writesAnyEvent) return;
  // A calendar no longer connected, or to reconnect, has nothing to check
  // an event against but what we have, which of an event of the calendar to
  // reconnect may be from before it got its group; its trigger is retried,
  // so that is no failure.
  const a = await access(deps, churchId).catch((e: unknown) => {
    if (e instanceof HttpsError && e.code === 'failed-precondition') return null;
    throw e;
  });
  const id = r.get('eventId') as string;
  const calendarId = a ? a.calendarId : (((await deps.db.doc(`calendarTokens/${churchId}`).get()).get('calendarId') as string | null | undefined) ?? null);
  let e: CalendarEvent | null | undefined = await ourEvent(deps, churchId, id, calendarId);
  if (!e && a?.token && a.calendarId) {
    try {
      // A token refused is asked for anew: a grant revoked is found so.
      e = await deps.google.get(a.token, a.calendarId, id).catch(async (err: unknown) => {
        if (!(err instanceof GoogleTokenRefused)) throw err;
        return deps.google.get((await access(deps, churchId)).token, a.calendarId!, id);
      });
    } catch (err) {
      // Refused as expected, or found to be reconnected: as with none to
      // ask. Anything else may pass, and the trigger is tried again.
      if (!expectedRefusal(err) && detailOf(err) !== 'reconnect') throw err;
      if (expectedRefusal(err)) logGoogleFailure('info', `event roster ${churchId}/${r.id}: group not checked`, err);
      return;
    }
  }
  // Not found, it is left to the sync (eventSync.ts), which can tell an
  // event that went from one it cannot see.
  // Each group it says is one its event has (an app from before #87 says only the first).
  if (!e || (!e.cancelled && claimed.every((g) => groupsOf(e).includes(g)))) return;
  console.warn(`event roster ${churchId}/${r.id}: says ${claimed.join(' ')}, its event does not; removed`);
  await deps.db.runTransaction(async (tx) => {
    const now = await tx.get(r.ref);
    if (now.exists && now.createTime?.isEqual(r.createTime!)) tx.delete(r.ref);
  });
}

/**
 * Runs a step on an event's roster after Google has the change. A failure
 * is logged, never thrown: the event changed, so the call must not look
 * failed (an undo retried would make the event twice).
 */
async function rosterStep(what: string, step: () => Promise<void>) {
  try {
    await step();
  } catch (e) {
    logGoogleFailure('error', `event roster: ${what} failed`, e);
  }
}

/**
 * What a calendar notice says about the event (webhook.ts adds the church
 * and the action), in the self-host version's shape so existing n8n flows
 * keep working: every key always present, an all-day event's end the last
 * day it covers (Google's is the day after).
 */
export function eventDetails(e: Partial<CalendarEvent>, who: { actorUid: string; actorName: string | null }) {
  const allDay = e.allDay === true;
  return {
    id: e.id ?? null,
    title: e.title ?? null,
    allDay,
    start: e.start ?? null,
    end: allDay ? inclusiveEnd(e.end) : (e.end ?? null),
    location: e.location ?? '',
    description: e.description ?? '',
    link: e.link ?? null,
    actorUid: who.actorUid,
    actorName: who.actorName,
  };
}

/** The instant of a date or time as Google gives it (a date is its UTC midnight: only compared with others). */
const instantOfGoogle = (t: string | { date?: string; dateTime?: string } | undefined): number =>
  typeof t === 'string' ? Date.parse(t) : Date.parse(t?.dateTime ?? t?.date ?? '');

/** RRULE [rule] ending at [until] (`YYYYMMDD`, or `YYYYMMDDTHHMMSSZ`), whatever it ended by before. */
export const untilRule = (rule: string, until: string) =>
  `${rule.split(';').filter((p) => !/^(UNTIL|COUNT)=/.test(p)).join(';')};UNTIL=${until}`;

/** RRULE [rule] for the days after the [done] it has had: a COUNT is what is left, an UNTIL stays. */
export const continuedRule = (rule: string, done: number) =>
  rule.split(';').map((p) => (/^COUNT=\d+$/.test(p) ? `COUNT=${Math.max(1, Number(p.slice(6)) - done)}` : p)).join(';');

/** The private property of an event added in the App, whose team may be none. */
const ADDED = { marthaAdded: '1' };

/** The real Google APIs over fetch. */
export function googleApi(options: Partial<Pick<Deps, 'fetch' | 'now'>> = {}): GoogleApi {
  const fetch = options.fetch ?? globalThis.fetch;
  const now = options.now ?? (() => new Date());
  const tokens = new Map<string, { token: string; expiresAt: number }>();
  const refreshes = new Map<string, { pending: Promise<string>; until: number }>();
  const grantHash = (refreshToken: string) => createHash('sha256').update(refreshToken).digest('hex');
  const api = 'https://www.googleapis.com/calendar/v3';
  const json = async (res: Response, token?: string) => {
    if (res.status === 401 && token) {
      for (const [key, cached] of tokens) if (cached.token === token) tokens.delete(key);
    }
    if (!res.ok) {
      const text = await res.text();
      if (res.status === 400 && text.includes('eventTypeRestriction')) throw new GoogleOnlyEvent(text.slice(0, 300));
      const message = `google ${res.status}: ${text.slice(0, 300)}`;
      throw res.status === 401 ? new GoogleTokenRefused(message) : new GoogleRefused(res.status, message, errorReason(text));
    }
    return res.status === 204 ? {} : res.json();
  };
  // Its groups as written (#87): `groups`, or the one `group` of an event made by older code.
  const groupsToWrite = (e: Pick<CalendarEvent, 'group' | 'groups'>) => e.groups ?? (e.group !== undefined ? groupsOf(e) : undefined);
  const toGoogle = (e: CalendarEvent, { added = !e.id } = {}) => ({
    summary: e.title,
    location: e.location,
    description: e.description,
    // Whose it is, kept with the event so an edit in Google keeps it; left
    // out, a PATCH keeps what it had.
    // A new one says it was added in the App, which Google keeps too.
    ...(groupsToWrite(e) !== undefined || added
      ? { extendedProperties: { private: { ...(groupsToWrite(e) ? groupProperties(groupsToWrite(e)!) : {}), ...(added ? ADDED : {}) } } }
      : {}),
    // Its color: null takes Google's off (a new one has none to take off);
    // left out, a PATCH keeps it.
    ...(e.colorId !== undefined && (e.colorId !== null || e.id) ? { colorId: e.colorId } : {}),
    ...(e.cancelled === false ? { status: 'confirmed' } : {}),
    // PATCH merges nested objects: clear the opposite type explicitly.
    // New events have no previous date type, so POST keeps the normal shape.
    start: e.allDay ? { date: e.start, ...(e.id ? { dateTime: null } : {}) } : { dateTime: e.start, ...(e.id ? { date: null } : {}) },
    end: e.allDay ? { date: e.end, ...(e.id ? { dateTime: null } : {}) } : { dateTime: e.end, ...(e.id ? { date: null } : {}) },
  });
  const fromGoogle = (g: {
    id: string;
    status?: string;
    summary?: string;
    location?: string;
    description?: string;
    htmlLink?: string;
    start?: { date?: string; dateTime?: string };
    end?: { date?: string; dateTime?: string };
    recurringEventId?: string;
    originalStartTime?: { date?: string; dateTime?: string };
    extendedProperties?: { private?: { marthaGroup?: string; marthaGroups?: string; marthaAdded?: string } };
    eventType?: string;
    colorId?: string;
    recurrence?: string[];
  }): CalendarEvent => ({
    id: g.id,
    title: g.summary ?? '',
    start: g.start?.date ?? g.start?.dateTime ?? '',
    end: g.end?.date ?? g.end?.dateTime ?? '',
    allDay: !!g.start?.date,
    location: g.location,
    description: g.description,
    link: g.htmlLink,
    ...(g.status === 'cancelled' ? { cancelled: true } : {}),
    ...(g.recurrence?.length ? { repeats: true as const } : {}),
    recurringEventId: g.recurringEventId,
    originalStart: g.originalStartTime?.date ?? g.originalStartTime?.dateTime,
    ...groupFieldsOf(groupsFromProperties(g.extendedProperties?.private)),
    ...(g.eventType && g.eventType !== 'default' ? { googleOnly: true as const } : {}),
    ...(g.colorId ? { colorId: g.colorId } : {}),
  });
  const eventUrl = (calendarId: string, eventId: string) =>
    `${api}/calendars/${encodeURIComponent(calendarId)}/events/${encodeURIComponent(eventId)}`;
  type Raw = Parameters<typeof fromGoogle>[0] & { start?: { date?: string; dateTime?: string; timeZone?: string } };
  const rawEvent = async (token: string, calendarId: string, eventId: string) =>
    (await json(await fetch(eventUrl(calendarId, eventId), { headers: { authorization: `Bearer ${token}` } }), token)) as Raw;
  /** The days of series [seriesId] changed on their own or cancelled, as Google keeps them (not its repeats). */
  const listSeries = async (token: string, calendarId: string, seriesId: string) => {
    const params = new URLSearchParams({ showDeleted: 'true', singleEvents: 'false', maxResults: '2500' });
    const body = (await json(
      await fetch(`${api}/calendars/${encodeURIComponent(calendarId)}/events?${params}`, { headers: { authorization: `Bearer ${token}` } }),
      token,
    )) as { items?: Raw[] };
    return (body.items ?? []).filter((e) => e.recurringEventId === seriesId);
  };
  /** Every day of series [seriesId] from [from] on, as its repeats. */
  const listInstances = async (token: string, calendarId: string, seriesId: string, from: string) => {
    const params = new URLSearchParams({ showDeleted: 'true', maxResults: '2500', timeMin: new Date(instantOfGoogle(from) - 864e5).toISOString() });
    const body = (await json(
      await fetch(`${eventUrl(calendarId, seriesId)}/instances?${params}`, { headers: { authorization: `Bearer ${token}` } }),
      token,
    )) as { items?: Raw[] };
    return body.items ?? [];
  };
  /** How many days series [seriesId] has had before [from]: what a COUNT has used. */
  const countBefore = async (token: string, calendarId: string, seriesId: string, from: string) => {
    const params = new URLSearchParams({ showDeleted: 'true', maxResults: '2500', timeMax: new Date(instantOfGoogle(from)).toISOString() });
    const body = (await json(
      await fetch(`${eventUrl(calendarId, seriesId)}/instances?${params}`, { headers: { authorization: `Bearer ${token}` } }),
      token,
    )) as { items?: unknown[] };
    return body.items?.length ?? 0;
  };
  /** The UNTIL of a series that ends before its day [from]. */
  const untilBefore = (from: string, allDay: boolean) =>
    allDay
      ? new Date(instantOfGoogle(from) - 864e5).toISOString().slice(0, 10).replace(/-/g, '')
      : new Date(instantOfGoogle(from) - 1000).toISOString().replace(/[-:]|\.\d{3}/g, '');
  /** Series [seriesId] ends before [from]: its RRULEs run to the moment before and no further. */
  const endRecurrence = async (token: string, calendarId: string, seriesId: string, recurrence: string[], from: string, allDay: boolean) => {
    const until = untilBefore(from, allDay);
    const res = await fetch(eventUrl(calendarId, seriesId), {
      method: 'PATCH',
      headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
      body: JSON.stringify({ recurrence: recurrence.map((r) => (r.startsWith('RRULE:') ? untilRule(r, until) : r)) }),
    });
    await json(res, token);
  };
  /** Whether series [seriesId], which had [recurrence], ends at [until] now; null when Google does not say, or it is neither as it was nor that. */
  const hasEnded = async (token: string, calendarId: string, seriesId: string, recurrence: string[], until: string) => {
    try {
      const now = await rawEvent(token, calendarId, seriesId);
      const rules = now.recurrence ?? [];
      if (now.status === 'cancelled') return null;
      if (rules.some((r) => r.startsWith('RRULE:') && r.split(';').includes(`UNTIL=${until}`))) return true;
      return rules.length === recurrence.length && rules.every((r, i) => r === recurrence[i]) ? false : null;
    } catch {
      return null;
    }
  };
  /** The new series [id] of a split that did not happen goes; failing, it is logged, as its days are there twice. */
  const takeBack = async (token: string, calendarId: string, id: string) => {
    try {
      const res = await fetch(eventUrl(calendarId, id), { method: 'DELETE', headers: { authorization: `Bearer ${token}` } });
      if (res.status !== 404 && res.status !== 410) await json(res, token);
    } catch (e) {
      console.warn('a series half split, the new one left', loggable(e));
    }
  };
  return {
    async exchangeCode(code, config) {
      const res = await fetch('https://oauth2.googleapis.com/token', {
        method: 'POST',
        headers: { 'content-type': 'application/x-www-form-urlencoded' },
        body: new URLSearchParams({
          code,
          client_id: config.clientId,
          client_secret: config.clientSecret,
          redirect_uri: config.redirectUri,
          grant_type: 'authorization_code',
        }),
      });
      const body = (await json(res)) as { refresh_token?: string; scope?: string };
      return {
        refreshToken: body.refresh_token ?? null,
        ...(typeof body.scope === 'string' ? { scopes: body.scope.split(' ').filter(Boolean) } : {}),
      };
    },
    async accessToken(refreshToken, config, grant) {
      // Unscoped callers never reuse a grant belonging to another church.
      const key = grant && `${grantHash(refreshToken)}:${createHash('sha256').update(JSON.stringify([grant, config])).digest('hex')}`;
      const cached = key ? tokens.get(key) : undefined;
      if (cached && cached.expiresAt > now().getTime()) return cached.token;
      for (const [k, value] of tokens) if (value.expiresAt <= now().getTime()) tokens.delete(k);
      for (const [k, flight] of refreshes) if (flight.until <= now().getTime()) refreshes.delete(k);
      const inProgress = key ? refreshes.get(key) : undefined;
      if (inProgress) return inProgress.pending;
      const refresh = async () => {
        const startedAt = now().getTime();
        const res = await fetch('https://oauth2.googleapis.com/token', {
          method: 'POST',
          headers: { 'content-type': 'application/x-www-form-urlencoded' },
          body: new URLSearchParams({
            refresh_token: refreshToken,
            client_id: config.clientId,
            client_secret: config.clientSecret,
            grant_type: 'refresh_token',
          }),
        });
        if (res.status === 400 || res.status === 401) {
          const text = await res.text();
          if (text.includes('invalid_grant')) throw new GoogleAuthRevoked(refusalReason(text));
          throw new GoogleRefused(res.status, `token ${res.status}: ${text.slice(0, 200)}`);
        }
        const body = (await json(res)) as { access_token?: string; expires_in?: number; scope?: string };
        if (typeof body.access_token !== 'string' || !body.access_token) throw new Error('Google returned no access token');
        // Connected before the callback checked what was ticked: it cannot
        // read the calendar, so it is reconnected like a revoked one.
        if (!grantsAll(body.scope)) throw new GoogleAuthRevoked('scopes missing');
        const expiresAt = typeof body.expires_in === 'number' ? startedAt + body.expires_in * 1000 - 60_000 : NaN;
        if (key && refreshes.get(key)?.pending === pending && Number.isFinite(expiresAt) && expiresAt > now().getTime()) {
          if (tokens.size >= 128) tokens.delete(tokens.keys().next().value!);
          tokens.set(key, { token: body.access_token, expiresAt });
        }
        return body.access_token;
      };
      const pending = refresh();
      if (key) refreshes.set(key, { pending, until: now().getTime() + 60_000 });
      try {
        return await pending;
      } finally {
        if (key && refreshes.get(key)?.pending === pending) refreshes.delete(key);
      }
    },
    async calendars(token) {
      const res = await fetch(`${api}/users/me/calendarList?minAccessRole=writer`, {
        headers: { authorization: `Bearer ${token}` },
      });
      const body = (await json(res, token)) as { items?: { id: string; summary: string; primary?: boolean; timeZone?: string }[] };
      return (body.items ?? []).map((c) => ({ id: c.id, name: c.summary, primary: c.primary === true, timeZone: c.timeZone }));
    },
    async canWrite(token, calendarId) {
      const params = new URLSearchParams({ maxResults: '1', fields: 'accessRole' });
      const res = await fetch(`${api}/calendars/${encodeURIComponent(calendarId)}/events?${params}`, {
        headers: { authorization: `Bearer ${token}` },
      });
      try {
        const { accessRole } = (await json(res, token)) as { accessRole?: string };
        return accessRole === 'writer' || accessRole === 'owner';
      } catch (e) {
        // Not too many requests, nor the API turned off: those are 403 too, and no answer.
        if (e instanceof GoogleRefused && (e.status === 404 || (e.status === 403 && NOT_THEIRS.includes(e.reason ?? '')))) return false;
        throw e;
      }
    },
    async events(token, calendarId, from, to) {
      const items: Parameters<typeof fromGoogle>[0][] = [];
      let page: string | undefined;
      do {
        const params = new URLSearchParams({
          timeMin: from.toISOString(),
          timeMax: to.toISOString(),
          singleEvents: 'true',
          orderBy: 'startTime',
          maxResults: '2500',
          ...(page ? { pageToken: page } : {}),
        });
        const res = await fetch(`${api}/calendars/${encodeURIComponent(calendarId)}/events?${params}`, {
          headers: { authorization: `Bearer ${token}` },
        });
        const body = (await json(res, token)) as { items?: Parameters<typeof fromGoogle>[0][]; nextPageToken?: string };
        items.push(...(body.items ?? []));
        page = body.nextPageToken;
      } while (page);
      return items.map(fromGoogle);
    },
    async upsert(token, calendarId, event) {
      const base = `${api}/calendars/${encodeURIComponent(calendarId)}/events`;
      const res = await fetch(event.id ? `${base}/${encodeURIComponent(event.id)}` : base, {
        method: event.id ? 'PATCH' : 'POST',
        headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
        body: JSON.stringify(toGoogle(event)),
      });
      return fromGoogle((await json(res, token)) as Parameters<typeof fromGoogle>[0]);
    },
    async get(token, calendarId, eventId) {
      const res = await fetch(
        `${api}/calendars/${encodeURIComponent(calendarId)}/events/${encodeURIComponent(eventId)}`,
        { headers: { authorization: `Bearer ${token}` } },
      );
      if (res.status === 404 || res.status === 410) return null;
      return fromGoogle((await json(res, token)) as Parameters<typeof fromGoogle>[0]);
    },
    async remove(token, calendarId, eventId) {
      const res = await fetch(
        `${api}/calendars/${encodeURIComponent(calendarId)}/events/${encodeURIComponent(eventId)}`,
        { method: 'DELETE', headers: { authorization: `Bearer ${token}` } },
      );
      if (res.status !== 404 && res.status !== 410) await json(res, token);
    },
    async insert(token, calendarId, event) {
      const res = await fetch(`${api}/calendars/${encodeURIComponent(calendarId)}/events`, {
        method: 'POST',
        headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
        body: JSON.stringify({ ...toGoogle({ ...event, id: undefined }), id: event.id }),
      });
      if (res.status === 409) return null;
      return fromGoogle((await json(res, token)) as Raw);
    },
    async look(token, calendarId, eventId) {
      const res = await fetch(eventUrl(calendarId, eventId), { headers: { authorization: `Bearer ${token}` } });
      if (res.status === 404 || res.status === 410) return null;
      const g = (await json(res, token)) as Raw & { updated?: string };
      const updated = Date.parse(g.updated ?? '');
      return { event: fromGoogle(g), ...(Number.isNaN(updated) ? {} : { updated: new Date(updated) }) };
    },
    async changes(token, calendarId, since) {
      const ids: string[] = [];
      const marked: MarkedEvent[] = [];
      let page: string | undefined;
      do {
        const params = new URLSearchParams({
          ...(since ? { updatedMin: since.toISOString(), showDeleted: 'true' } : {}), singleEvents: 'false', maxResults: '2500',
          fields: 'items(id,status,summary,location,description,start,end,recurrence,recurringEventId,originalStartTime,extendedProperties/private,eventType),nextPageToken',
          ...(page ? { pageToken: page } : {}),
        });
        const res = await fetch(`${api}/calendars/${encodeURIComponent(calendarId)}/events?${params}`, {
          headers: { authorization: `Bearer ${token}` },
        });
        if (res.status === 410) return null;
        const body = (await json(res, token)) as { items?: Raw[]; nextPageToken?: string };
        for (const g of body.items ?? []) {
          ids.push(g.id);
          const e = fromGoogle(g);
          if (e.cancelled || e.repeats || e.googleOnly) continue;
          const added = g.extendedProperties?.private?.marthaAdded === ADDED.marthaAdded;
          if (added || groupsOf(e).length > 0) marked.push({ ...e, id: g.id, ...(added ? { added } : {}) });
        }
        page = body.nextPageToken;
      } while (page);
      return { ids, marked };
    },
    async patchSeries(token, calendarId, seriesId, patch) {
      // The series' main event: its days that follow it change with it.
      const res = await fetch(eventUrl(calendarId, seriesId), {
        method: 'PATCH',
        headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
        body: JSON.stringify({
          ...(patch.title !== undefined ? { summary: patch.title } : {}),
          ...(patch.location !== undefined ? { location: patch.location } : {}),
          ...(patch.description !== undefined ? { description: patch.description } : {}),
          ...(patch.groups !== undefined ? { extendedProperties: { private: groupProperties(patch.groups) } } : {}),
          ...(patch.start !== undefined && patch.end !== undefined && patch.allDay !== undefined
            ? {
                start: patch.allDay ? { date: patch.start, dateTime: null } : { dateTime: patch.start, date: null },
                end: patch.allDay ? { date: patch.end, dateTime: null } : { dateTime: patch.end, date: null },
              }
            : {}),
        }),
      });
      await json(res, token);
    },
    async endSeries(token, calendarId, seriesId, from, allDay) {
      const main = await rawEvent(token, calendarId, seriesId);
      await endRecurrence(token, calendarId, seriesId, main.recurrence ?? [], from, allDay);
    },
    async splitSeries(token, calendarId, seriesId, day) {
      const main = await rawEvent(token, calendarId, seriesId);
      const from = day.originalStart ?? day.start;
      const rules = (main.recurrence ?? []).filter((r) => r.startsWith('RRULE:'));
      // The days from here on, changed on their own or cancelled, read before the old series ends.
      const later = (await listSeries(token, calendarId, seriesId)).filter(
        (e) => e.id !== day.id && e.originalStartTime !== undefined && instantOfGoogle(e.originalStartTime) >= instantOfGoogle(from),
      );
      const done = await countBefore(token, calendarId, seriesId, from);
      const zone = main.start?.timeZone;
      // Not marked as added in the App: each of its days changed on its own would be.
      const body = toGoogle({ ...day, id: undefined }, { added: false });
      const res = await fetch(`${api}/calendars/${encodeURIComponent(calendarId)}/events`, {
        method: 'POST',
        headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
        body: JSON.stringify({
          ...body,
          ...(zone && !day.allDay ? { start: { ...body.start, timeZone: zone }, end: { ...body.end, timeZone: zone } } : {}),
          recurrence: [...rules.map((r) => continuedRule(r, done)), ...(main.recurrence ?? []).filter((r) => !r.startsWith('RRULE:'))],
        }),
      });
      const made = fromGoogle((await json(res, token)) as Parameters<typeof fromGoogle>[0]);
      // After the new one is there: failing in between, no day is lost.
      const was = main.recurrence ?? [];
      try {
        await endRecurrence(token, calendarId, seriesId, was, from, day.allDay);
      } catch (e) {
        const ended = notDone(e) ? false : await hasEnded(token, calendarId, seriesId, was, untilBefore(from, day.allDay));
        // Deleting the new one when the old did end would lose every later day; both there, they can be seen and put right.
        if (ended === null) console.warn('a series half split, not known whether the old one ended: both left', loggable(e));
        if (ended === false) await takeBack(token, calendarId, made.id!);
        if (!ended) throw e;
      }
      // The old one has ended and the new one stays: from here on, gone is not
      // to be expected of any of it, and leaves it half split, so the stack is kept.
      try {
        // Its days, by the start they have in the new series.
        const days = await listInstances(token, calendarId, made.id!, day.start);
        const by = instantOfGoogle(day.start) - instantOfGoogle(from);
        let answer: CalendarEvent = made;
        for (const x of days) {
          if (instantOfGoogle(x.originalStartTime) === instantOfGoogle(day.start)) answer = fromGoogle(x);
        }
        for (const old of later) {
          const target = days.find((x) => instantOfGoogle(x.originalStartTime) === instantOfGoogle(old.originalStartTime) + by);
          if (!target) continue;
          const patch = old.status === 'cancelled'
            ? { status: 'cancelled' }
            : {
                summary: old.summary, location: old.location, description: old.description, start: old.start, end: old.end,
                ...(old.extendedProperties ? { extendedProperties: old.extendedProperties } : {}),
              };
          await json(
            await fetch(eventUrl(calendarId, target.id), {
              method: 'PATCH',
              headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
              body: JSON.stringify(patch),
            }),
            token,
          );
          // Moved: it is no day of the old series.
          const gone = await fetch(eventUrl(calendarId, old.id), { method: 'DELETE', headers: { authorization: `Bearer ${token}` } });
          if (gone.status !== 404 && gone.status !== 410) await json(gone, token);
        }
        return answer;
      } catch (e) {
        if (e instanceof GoogleRefused && (e.status === 404 || e.status === 410)) console.error('a series half split', loggable(e));
        throw e;
      }
    },
    async revoke(refreshToken) {
      const prefix = `${grantHash(refreshToken)}:`;
      const clearGrant = () => {
        for (const key of tokens.keys()) if (key.startsWith(prefix)) tokens.delete(key);
        for (const key of refreshes.keys()) if (key.startsWith(prefix)) refreshes.delete(key);
      };
      clearGrant();
      try {
        const res = await fetch(`https://oauth2.googleapis.com/revoke?token=${encodeURIComponent(refreshToken)}`, { method: 'POST' });
        // Its word for it alone is told, never the rest of the answer or the address: that has the token.
        if (!res.ok) {
          const word = revokeError(await res.text().catch(() => ''));
          throw new GoogleRefused(res.status, `google ${res.status}${word ? `: ${word}` : ''}`, word);
        }
      } finally {
        // A refresh started while revoke was waiting must not refill the grant.
        clearGrant();
      }
    },
  };
}

/** `YYYY-MM` of an event start in the church's time zone, like the cache months. */
export function monthOf(start: string, timeZone: ChurchTimeZone): string {
  const t = instantOfTime(timeZone, start);
  return Number.isNaN(t) ? start.slice(0, 7) : dateKeyIn(timeZone, new Date(t)).slice(0, 7);
}

/**
 * Every cache month (the church's `YYYY-MM`) an event from [start] to
 * [end] overlaps, the way Google matches it to a month: the end is
 * exclusive, so an all-day event ending on the 1st, or a timed one ending
 * at midnight, is not in that month. Without a usable end, the start's
 * month.
 */
export function monthsOf(start: string, end: string | undefined, timeZone: ChurchTimeZone): string[] {
  const first = monthOf(start, timeZone);
  if (!/^\d{4}-\d{2}$/.test(first)) return [first];
  const t = end === undefined ? NaN : instantOfTime(timeZone, end);
  const last = Number.isNaN(t) ? first : dateKeyIn(timeZone, new Date(t - 1)).slice(0, 7);
  const months = [first];
  let [y, m] = first.split('-').map(Number);
  for (;;) {
    [y, m] = m === 12 ? [y + 1, 1] : [y, m + 1];
    const next = `${y}-${String(m).padStart(2, '0')}`;
    if (next > last) return months;
    months.push(next);
  }
}
