import { GoogleAuthRevoked, GoogleOnlyEvent, GoogleRefused, SCOPES, type CalendarEvent, type GoogleApi } from './calendar.js';
import { isGoogleId } from './appEvents.js';
import { groupsOf } from './powers.js';

/** The groups [e] says to write (#87): its `groups`, or the one `group`; undefined says nothing, which keeps what the event has. */
const groupsToWrite = (e: Pick<CalendarEvent, 'group' | 'groups'>) => e.groups ?? (e.group !== undefined ? groupsOf(e) : undefined);

/** [e] given [groups] (#87), as Google's reading of them shows: `group` the first and `groups` all, neither for the church's. */
function setGroups(e: CalendarEvent, groups: string[]) {
  delete e.group;
  delete e.groups;
  if (groups.length > 0) Object.assign(e, { group: groups[0], groups });
}

/** [t], a date or a time as Google gives it, [ms] later: a time keeps its offset. */
export function shifted(t: string, ms: number): string {
  if (/^\d{4}-\d{2}-\d{2}$/.test(t)) return new Date(Date.parse(t) + ms).toISOString().slice(0, 10);
  const offset = /([+-])(\d{2}):(\d{2})$/.exec(t);
  const at = Date.parse(t) + ms;
  if (!offset) return new Date(at).toISOString();
  const minutes = (offset[1] === '-' ? -1 : 1) * (Number(offset[2]) * 60 + Number(offset[3]));
  return `${new Date(at + minutes * 60e3).toISOString().slice(0, 19)}${offset[0]}`;
}

/**
 * Google Calendar in memory, at the same seam as googleApi: one account's
 * calendars and their events. For the Functions' tests, and for the
 * emulator (the app's contract tests, and running locally), which never
 * reaches Google.
 *
 * - Consent: code `used` is refused, as Google refuses a code twice; any
 *   other is granted, with refresh token `refresh-<code>`, until revoked.
 *   Code `partial`: the admin ticked off reading events.
 *   signIn(): whose Google account a code is of, and what the calendar is
 *   shared with it for. Revoking one grant of an account revokes them all,
 *   as Google does. Others are of no account Google names.
 * - A new event gets ID `new-1`, `new-2`…, or what [newId] says. A deleted one stays, cancelled,
 *   as in Google's trash: a get still finds it. One `googleOnly` (a
 *   birthday) is neither changed nor deleted.
 * - goDown(): Google out of reach. revokeAll(): every grant revoked.
 *   unshare(): the calendar no longer shared with whoever connected it,
 *   so its events can be neither listed nor found. comeBack(): in reach again,
 *   and a new consent is good (the old one stays refused by us until then).
 * - An id given to a new event is refused when Google's rule for one is not
 *   met, and taken once used, a deleted one's too.
 *   edit(): a change made in Google Calendar itself. [now] is its clock,
 *   for when each was last changed.
 *
 * - A series is its days, each with its `recurringEventId`, and its main
 *   event only when one with that id is there, marked `repeats`, which is
 *   never listed.
 *
 * The emulator runs each function on its own: what one writes, another
 * does not see.
 */
export function memoryGoogle(events: CalendarEvent[] = [], now: () => Date = () => new Date(), newId = (n: number) => `new-${n}`) {
  const calls = { tokens: 0, events: 0, get: 0, removed: [] as string[], revoked: [] as string[] };
  const revoked = new Set<string>();
  let down = false;
  let allRevoked: string | false = false;
  let unshared = false;
  let made = 0;
  // Days of a series changed on their own, which no longer follow it.
  const alone = new Set<string>();
  // Made by the App, as googleApi marks them.
  const added = new Set<string>();
  // When each was last changed, those that were.
  const updated = new Map<string, Date>();
  const touch = (id: string | undefined) => void (id !== undefined && updated.set(id, now()));
  const reach = () => {
    if (down) throw new Error('google unreachable');
  };
  const changeable = (id: string | undefined) => {
    if (events.some((e) => e.id === id && e.googleOnly)) throw new GoogleOnlyEvent(id);
  };
  const at = (t: string) => Date.parse(t);
  const accounts = new Map<string, { email: string; role: string; listed: boolean }>();
  /** Who [token] (`access:<code>`) is of, when [signIn] said. */
  const accountOf = (token: string) => accounts.get(token.replace(/^access:/, ''));
  const google: GoogleApi = {
    async exchangeCode(code) {
      reach();
      if (code === 'used') throw new GoogleRefused(400, 'google 400: invalid_grant');
      // Consent again grants anew.
      revoked.delete(`refresh-${code}`);
      return { refreshToken: `refresh-${code}`, scopes: code === 'partial' ? SCOPES.slice(1) : SCOPES };
    },
    async accessToken(refreshToken) {
      calls.tokens++;
      if (allRevoked !== false || revoked.has(refreshToken)) throw new GoogleAuthRevoked(allRevoked || undefined);
      reach();
      const code = refreshToken.replace(/^refresh-/, '');
      return accounts.has(code) ? `access:${code}` : 'access';
    },
    async calendars(token) {
      reach();
      const account = accountOf(token);
      return [
        ...(account ? [{ id: account.email, name: account.email, primary: true }] : []),
        ...(account && !(account.listed && ['writer', 'owner'].includes(account.role)) ? [] : [{ id: 'cal-1', name: '教會行事曆', primary: false }]),
      ];
    },
    async canWrite(token) {
      reach();
      return !unshared && ['writer', 'owner'].includes(accountOf(token)?.role ?? 'owner');
    },
    async events(_token, _calendarId, from, to) {
      calls.events++;
      reach();
      if (unshared) throw new GoogleRefused(404, 'google 404: calendar not found');
      return events.filter((e) => !e.cancelled && !e.repeats && at(e.start) < to.getTime() && at(e.end || e.start) > from.getTime());
    },
    async upsert(_token, _calendarId, e) {
      reach();
      changeable(e.id);
      const id = e.id ?? newId(++made);
      if (e.id) alone.add(id);
      else added.add(id);
      const i = events.findIndex((x) => x.id === id);
      const saved = { ...(i >= 0 ? events[i] : {}), ...e, id, link: `https://calendar.google.com/event?eid=${id}` };
      // Null takes its color off, as Google does.
      if (saved.colorId === null) delete saved.colorId;
      if (saved.cancelled === false) delete saved.cancelled;
      touch(id);
      const groups = groupsToWrite(e);
      if (groups !== undefined) setGroups(saved, groups);
      if (i >= 0) events[i] = saved;
      else events.push(saved);
      return saved;
    },
    async get(_token, _calendarId, id) {
      calls.get++;
      reach();
      return unshared ? null : (events.find((e) => e.id === id) ?? null);
    },
    async remove(_token, _calendarId, id) {
      reach();
      changeable(id);
      calls.removed.push(id);
      const e = events.find((x) => x.id === id);
      if (e) e.cancelled = true;
      touch(id);
      // A series goes with its days, the ones changed on their own too.
      for (const x of events) if (x.recurringEventId === id) x.cancelled = true;
    },
    async insert(_token, _calendarId, e) {
      reach();
      if (!isGoogleId(e.id)) throw new GoogleRefused(400, 'google 400: Invalid resource id value.');
      if (events.some((x) => x.id === e.id)) return null;
      const { id, ...rest } = e;
      const saved: CalendarEvent = { ...rest, id, link: `https://calendar.google.com/event?eid=${id}` };
      setGroups(saved, groupsOf(e));
      events.push(saved);
      added.add(id);
      touch(id);
      return { ...saved };
    },
    async look(_token, _calendarId, id) {
      reach();
      const event = unshared ? undefined : events.find((e) => e.id === id);
      return event ? { event: { ...event }, ...(updated.has(id) ? { updated: updated.get(id)! } : {}) } : null;
    },
    async changes(_token, _calendarId, since) {
      reach();
      if (unshared) throw new GoogleRefused(404, 'google 404: calendar not found');
      const ids = since ? [...updated].filter(([, t]) => t >= since).map(([id]) => id) : events.map((e) => e.id!);
      const marked = events.filter((e) =>
        ids.includes(e.id!) && !e.cancelled && !e.repeats && !e.googleOnly && (!e.recurringEventId || alone.has(e.id!)) && (groupsOf(e).length > 0 || added.has(e.id!)));
      return { ids, marked: marked.map((e) => ({ ...e, id: e.id!, ...(added.has(e.id!) ? { added: true as const } : {}) })) };
    },
    async patchSeries(_token, _calendarId, id, patch) {
      reach();
      touch(id);
      const master = events.find((e) => e.id === id);
      // The series and its days that were not changed on their own, which
      // in Google follow the series.
      const by = master && patch.start ? Date.parse(patch.start) - Date.parse(master.start) : 0;
      const length = patch.start && patch.end ? Date.parse(patch.end) - Date.parse(patch.start) : undefined;
      for (const e of events) {
        if (e.id !== id && (e.recurringEventId !== id || alone.has(e.id!))) continue;
        for (const k of ['title', 'location', 'description', 'allDay'] as const) if (patch[k] !== undefined) Object.assign(e, { [k]: patch[k] });
        if (patch.groups !== undefined) setGroups(e, patch.groups);
        if (patch.start !== undefined) {
          e.start = e.id === id ? patch.start : shifted(e.start, by);
          e.end = length === undefined ? e.end : e.id === id ? patch.end! : shifted(e.start, length);
          if (e.id !== id && e.originalStart) e.originalStart = shifted(e.originalStart, by);
        }
      }
    },
    async endSeries(_token, _calendarId, id, from) {
      reach();
      for (const e of events) {
        if (e.recurringEventId === id && at(e.originalStart ?? e.start) >= at(from)) e.cancelled = true;
      }
    },
    async splitSeries(_token, _calendarId, id, day) {
      reach();
      changeable(id);
      const cut = at(day.originalStart ?? day.start);
      const by = at(day.start) - cut;
      const length = at(day.end) - at(day.start);
      const series = `${id}_R${(day.originalStart ?? day.start).replace(/\D/g, '')}`;
      let answer: CalendarEvent | undefined;
      for (const e of [...events]) {
        if (e.recurringEventId !== id || e.cancelled || at(e.originalStart ?? e.start) < cut) continue;
        const own = alone.has(e.id!) && e.id !== day.id;
        const start = own ? e.start : shifted(e.start, by);
        const moved: CalendarEvent = {
          ...e,
          ...(own
            ? {}
            : { title: day.title, location: day.location, description: day.description, allDay: day.allDay, end: shifted(start, length) }),
          start,
          recurringEventId: series,
          originalStart: shifted(e.originalStart ?? e.start, by),
        };
        const groups = groupsToWrite(day);
        if (!own && groups !== undefined) setGroups(moved, groups);
        moved.id = `${series}_${moved.originalStart!.replace(/\D/g, '')}`;
        moved.link = `https://calendar.google.com/event?eid=${moved.id}`;
        if (own) alone.add(moved.id);
        e.cancelled = true;
        events.push(moved);
        if (e.id === day.id) answer = moved;
      }
      return answer ?? day;
    },
    async revoke(refreshToken) {
      calls.revoked.push(refreshToken);
      revoked.add(refreshToken);
      const account = accounts.get(refreshToken.replace(/^refresh-/, ''));
      for (const [code, a] of accounts) if (account && a.email === account.email) revoked.add(`refresh-${code}`);
    },
  };
  return {
    google,
    events,
    calls,
    signIn: (code: string, email: string, { role = 'writer', listed = true } = {}) => void accounts.set(code, { email, role, listed }),
    goDown: () => void (down = true),
    comeBack: () => {
      down = false;
      allRevoked = false;
    },
    edit: (id: string, patch: Partial<CalendarEvent>) => {
      Object.assign(events.find((e) => e.id === id)!, patch);
      touch(id);
    },
    revokeAll: (reason = '') => void (allRevoked = reason),
    unshare: () => void (unshared = true),
  };
}
