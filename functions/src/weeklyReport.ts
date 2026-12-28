import { Timestamp, type QueryDocumentSnapshot } from 'firebase-admin/firestore';

import { ACTIONS, readWeek, type Action } from './activity.js';
import { dateKeyUtc8, DAY_MS, type Deps } from './common.js';
import { HEARD_FROM } from './church.js';
import APP_USERS from './gaAppUsers.json' with { type: 'json' };
import { notificationsOf } from './notificationList.js';
import { duties, holders } from './rosters.js';
import { BY_THE_BACKEND } from './stats.js';

/**
 * 週報: the last full Monday–Sunday (Taipei) against the week before, as one
 * email to the operator. Firestore for churches and rosters; GA4 and Search
 * Console read as [Analytics.reader], a service account the runtime
 * impersonates, so no key file.
 */
export interface Analytics {
  /** A token of the runtime's own credentials, to impersonate [reader]. */
  accessToken: () => Promise<string>;
  reader: string;
  ga4Property: string;
  gscSite: string;
  /** Sent as x-goog-user-project: the project the API calls are billed to. */
  project: string;
}
export interface WeeklyReportDeps extends Deps {
  /** null where GA4 and Search Console are not read (tests, a preview of dev). */
  analytics: Analytics | null;
}
export interface Mail {
  subject: string;
  html: string;
  text: string;
}

// ---------------------------------------------------------------- weeks

const shift = (key: string, days: number) =>
  new Date(new Date(`${key}T00:00:00Z`).getTime() + days * DAY_MS).toISOString().slice(0, 10);
const at = (key: string) => new Date(`${key}T00:00:00+08:00`);
interface Week {
  from: string;
  to: string;
}
const inWeek = (key: string | undefined, w: Week) => !!key && key >= w.from && key <= w.to;
const dayOf = (t: unknown) => (t instanceof Timestamp ? dateKeyUtc8(t.toDate()) : undefined);
const sum = (xs: number[]) => xs.reduce((a, b) => a + b, 0);
const count = <T>(xs: T[], f: (x: T) => boolean) => xs.filter(f).length;

/** The Sunday (Taipei) of the last full week before [now]. */
export function lastSunday(now: Date) {
  const today = dateKeyUtc8(now);
  return shift(today, -(new Date(`${today}T00:00:00Z`).getUTCDay() || 7));
}

// ---------------------------------------------------------------- data

interface Church {
  name: string;
  members: number;
  edits: number;
  editsBefore: number;
  created?: string;
}
type Pair = [number, number];
interface Ga {
  active: Pair;
  platforms: { label: string; active: Pair; fresh: Pair }[];
  events: { label: string; count: Pair }[];
  countries: { name: string; n: number }[];
  sources: { name: string; n: number }[];
  /** Active users by phone language, this week and the last 4 weeks (each person once); most first. */
  languages: { name: string; supported: boolean; n: Pair }[];
  site: Site | null;
}
/** The website (SITE_ANALYTICS); null when it had no visitors, as before it is counted. */
interface Site {
  visitors: Cmp;
  sources: { name: string; n: number }[];
  /** Its download buttons, by store. */
  stores: { label: string; count: Cmp }[];
  openedWeb: Cmp;
}
interface Gsc {
  now: GscTotals;
  before: GscTotals;
  queries: { query: string; clicks: number; impressions: number; position: number }[];
}
interface GscTotals {
  clicks: number;
  impressions: number;
  ctr: number;
  position: number;
}
/** Churches where someone opened the app (GA4's church_id). */
interface Use {
  churches: Pair;
  team: Pair;
  solo: Pair;
  bySize: { label: string; churches: number; active: number; opened: number; members: number }[];
  /** Made the week before: how many someone opened this week. */
  secondWeek: { of: number; back: number };
  /** In use 4 weeks before: how many still are. */
  retained: { of: number; still: number };
  /** Of the members of churches with 2 or more, in use this week: how many opened. */
  members: { of: number; opened: number };
  top: { name: string; members: number; opened: number }[];
  stopped: { name: string; members: number; opened: number }[];
  stoppedSolo: number;
}
/** This week and last; last is undefined where there is nothing to compare with. */
type Cmp = [number, number | undefined];
/**
 * 本週有效使用的同工 (the north star): people who are on this week's roster
 * and opened the app, or who did one of ACTIONS this week. Each person once,
 * and only in churches still open. Reminders delivered are NOT in this number
 * (they are `reminded`, shown beside it): a push that arrived says nothing
 * about the person using the app. A reminder is counted in the week it was
 * sent, so one sent on a Sunday for Monday's service falls in the earlier week.
 */
interface Help {
  people: Cmp;
  /** Churches with at least one of them, and of those the ones with 2 or more members. */
  churches: Cmp;
  team: Cmp;
  solo: Cmp;
  /** On the roster, with a 服事提醒 in their list, not muted, and a phone to push to. */
  reminded: Cmp;
  /** On the roster and opened the app. */
  servedOpened: Cmp;
  acts: { action: Action; label: string; people: Cmp }[];
  /** The day records began, when last week is too early to be compared with. */
  since?: string;
}
/** Under the headline number, so a reader never has to ask what 有效使用 means. */
const DEFINITION = '有效使用：這週有排服事又打開 App，或在 App 裡回報聚會人數、填不能服事的日子、找人代或交換、把人加進小組、改服事表或建活動的人，每人只算一次。';
const ACTION_LABELS: Record<Action, string> = {
  report: '回報聚會人數的人', unavailable: '填不能服事日子的人', swap: '找人代或交換的人', joinGroup: '把人加進小組的人', edit: '改服事表或建活動的人',
};
const HEARD_FROM_LABELS: Record<(typeof HEARD_FROM)[number], string> = {
  friend: '朋友或其他教會介紹', chat_group: 'LINE 或 WhatsApp 群組', search: 'Google 搜尋', app_store: 'App Store 或 Google Play 搜尋',
  instagram: 'Instagram', facebook: 'Facebook', threads: 'Threads', youtube: 'YouTube', other: '其他',
};
interface Funding {
  month: string;
  target: number;
  received: number;
  payments: number;
}
export interface WeeklyReport {
  now: Week;
  before: Week;
  made: string;
  users: Pair;
  churches: Pair;
  openedApp: [number | undefined, number | undefined];
  help: Help;
  newUsers: Pair;
  newUsersByDay: number[];
  fresh: { count: number; before: number; invited: number; planned: number; tenPlus: number; biggest: Church[] };
  /** Active churches by where their maker heard of the app: of those made this week, and of all. Only the answers given. */
  heardFrom: { label: string; fresh: number; all: number }[];
  editing: Pair;
  busiest: Church[];
  quiet: Church[];
  paid: { count: number; amount: number };
  /** Users in no church. */
  noChurch: number;
  funding: Funding | null;
  use: Use | null;
  ga: Ga | null;
  gsc: Gsc | null;
}

export async function collectWeeklyReport(d: WeeklyReportDeps, end = lastSunday(d.now())): Promise<WeeklyReport> {
  const { db } = d;
  const now: Week = { from: shift(end, -6), to: end };
  const before: Week = { from: shift(end, -13), to: shift(end, -7) };
  const days = Array.from({ length: 14 }, (_, i) => shift(before.from, i));

  const [statsNow, statsBefore, users, churches, members, rosters, rostersByDay, orders, funding, analytics] = await Promise.all([
    db.doc(`stats/${now.to}`).get(),
    db.doc(`stats/${before.to}`).get(),
    db.collection('users').select('createdAt', 'fcm').get(),
    db.collection('churches').select('name', 'status', 'createdAt', 'heardFrom').get(),
    db.collectionGroup('members').select('uid', 'notificationPrefs').get(),
    db.collectionGroup('rosters')
      .where('updatedAt', '>=', Timestamp.fromDate(at(before.from)))
      .where('updatedAt', '<', Timestamp.fromDate(at(shift(end, 1))))
      .select('via', 'updatedAt')
      .get(),
    db.collectionGroup('rosters')
      .where('dateKey', '>=', before.from)
      .where('dateKey', '<=', now.to)
      .select('dateKey', 'duties', 'noService', 'cancelledAt')
      .get(),
    db.collection('ecpayOrders').where('status', '==', 'paid').select('amount', 'paidAt').get(),
    readFunding(d),
    d.analytics ? readAnalytics(d, d.analytics, now, before) : Promise.resolve(null),
  ]);

  const stat = (field: string): [number | undefined, number | undefined] => [statsNow.get(field), statsBefore.get(field)];
  const userDays = users.docs.map((u) => dayOf(u.get('createdAt')));
  const newUsersByDay = days.map((k) => userDays.filter((u) => u === k).length);

  const byId = new Map<string, Church & { active: boolean; id: string }>();
  for (const c of churches.docs) {
    byId.set(c.id, { id: c.id, name: c.get('name') ?? c.id, active: c.get('status') === 'active', created: dayOf(c.get('createdAt')), members: 0, edits: 0, editsBefore: 0 });
  }
  for (const m of members.docs) {
    const c = byId.get(m.ref.parent.parent!.id);
    if (c) c.members++;
  }
  for (const r of rosters.docs) {
    if (BY_THE_BACKEND.has(r.get('via'))) continue;
    const c = byId.get(r.ref.parent.parent!.id);
    const day = dayOf(r.get('updatedAt'));
    if (!c || !day) continue;
    if (inWeek(day, now)) c.edits++;
    else c.editsBefore++;
  }
  const active = [...byId.values()].filter((c) => c.active);
  const fresh = active.filter((c) => inWeek(c.created, now));
  const paid = orders.docs.filter((o) => inWeek(dayOf(o.get('paidAt')), now));
  const plain = ({ name, members, edits, editsBefore }: Church): Church => ({ name, members, edits, editsBefore });
  const inChurch = new Set(members.docs.map((m) => m.id));

  const answers = churches.docs.flatMap((c) => {
    const church = byId.get(c.id)!;
    const answer = c.get('heardFrom.answer') as string | undefined;
    return answer && church.active && !(church.created && church.created > now.to) ? [{ answer, fresh: inWeek(church.created, now) }] : [];
  });
  const heardFrom = HEARD_FROM.map((code) => {
    const said = answers.filter((a) => a.answer === code);
    return { label: HEARD_FROM_LABELS[code], fresh: count(said, (a) => a.fresh), all: said.length };
  }).filter((h) => h.all > 0);

  return {
    now,
    before,
    made: dateKeyUtc8(d.now()),
    users: [count(userDays, (u) => !u || u <= now.to), count(userDays, (u) => !u || u <= before.to)],
    churches: [count(active, (c) => !c.created || c.created <= now.to), count(active, (c) => !c.created || c.created <= before.to)],
    openedApp: stat('users_active_7d'),
    help: await readHelp(d, now, before, byId, members.docs, users.docs, rostersByDay.docs),
    newUsers: [sum(newUsersByDay.slice(7)), sum(newUsersByDay.slice(0, 7))],
    newUsersByDay,
    fresh: {
      count: fresh.length,
      before: active.filter((c) => inWeek(c.created, before)).length,
      invited: fresh.filter((c) => c.members >= 2).length,
      planned: fresh.filter((c) => c.edits > 0).length,
      tenPlus: fresh.filter((c) => c.members >= 10).length,
      biggest: [...fresh].sort((a, b) => b.members - a.members).slice(0, 5).map(plain),
    },
    heardFrom,
    editing: [active.filter((c) => c.edits > 0).length, active.filter((c) => c.editsBefore > 0).length],
    busiest: active.filter((c) => c.edits > 0).sort((a, b) => b.edits - a.edits).slice(0, 10).map(plain),
    quiet: active.filter((c) => c.editsBefore > 0 && c.edits === 0).sort((a, b) => b.editsBefore - a.editsBefore).map(plain),
    paid: { count: paid.length, amount: sum(paid.map((o) => Number(o.get('amount') ?? 0))) },
    noChurch: count(users.docs, (u) => !inChurch.has(u.id)),
    funding,
    use: analytics ? churchUse(active, analytics.opens, now, before) : null,
    ga: analytics?.ga ?? null,
    gsc: analytics?.gsc ?? null,
  };
}

async function readHelp(
  d: Deps,
  now: Week,
  before: Week,
  byId: Map<string, Church & { active: boolean }>,
  members: QueryDocumentSnapshot[],
  users: QueryDocumentSnapshot[],
  rosters: QueryDocumentSnapshot[],
): Promise<Help> {
  const [actNow, actBefore] = await Promise.all([readWeek(d, now.from), readWeek(d, before.from)]);
  // Records began on `activity/started`; a week it only partly covers, or one
  // before it, is no basis for comparing: no comparison, not a drop to 0.
  const started = (await d.db.doc('activity/started').get()).get('on') as string | undefined;
  const compared = actBefore.size > 0 && started !== undefined && started <= before.from;
  const memberKeys = new Set(members.map((m) => `${m.ref.parent.parent!.id}/${m.id}`));
  const muted = new Set(members.filter((m) => (m.get('notificationPrefs.muted') as unknown[] | undefined)?.includes('reminder')).map((m) => `${m.ref.parent.parent!.id}/${m.id}`));
  const pushable = new Set(users.filter((u) => Object.keys(u.get('fcm') ?? {}).length > 0).map((u) => u.id));

  // cid/uid on a roster of the week, as q2 does: not cancelled, not 沒有聚會, a member, a name bound to an account.
  const serving = [new Set<string>(), new Set<string>()];
  for (const r of rosters) {
    const cid = r.ref.parent.parent!.id;
    if (!byId.get(cid)?.active || r.get('noService') === true || r.get('cancelledAt')) continue;
    const w = inWeek(r.get('dateKey'), now) ? 0 : inWeek(r.get('dateKey'), before) ? 1 : -1;
    if (w < 0) continue;
    for (const duty of duties(r.get('duties'))) {
      for (const { uid } of holders(duty)) if (memberKeys.has(`${cid}/${uid}`)) serving[w].add(`${cid}/${uid}`);
    }
  }

  const reached = [new Set<string>(), new Set<string>()];
  const uids = [...new Set([...serving[0], ...serving[1]].map((k) => k.split('/')[1]))].filter((u) => pushable.has(u));
  let next = 0;
  await Promise.all(Array.from({ length: Math.min(20, uids.length) }, async () => {
    while (next < uids.length) {
      const uid = uids[next++];
      const list = await notificationsOf(d.db, uid).where('kind', '==', 'reminder').select('cid', 'at').get();
      for (const n of list.docs) {
        const day = dayOf(n.get('at'));
        const w = inWeek(day, now) ? 0 : inWeek(day, before) ? 1 : -1;
        const key = `${n.get('cid')}/${uid}`;
        if (w >= 0 && serving[w].has(key) && !muted.has(key)) reached[w].add(uid);
      }
    }
  }));

  const week = (i: number, act: Awaited<ReturnType<typeof readWeek>>) => {
    const people = new Map<string, Set<string>>();
    const add = (uid: string, cid: string) => people.set(uid, (people.get(uid) ?? new Set()).add(cid));
    const servedOpened = new Set<string>();
    for (const k of serving[i]) {
      const [cid, uid] = k.split('/');
      if (!act.get(uid)?.opened) continue;
      servedOpened.add(uid);
      add(uid, cid);
    }
    for (const [uid, a] of act) {
      const cids = Object.values(a.acts).flat().filter((cid) => byId.get(cid)?.active);
      for (const cid of cids) add(uid, cid);
    }
    const churches = new Set([...people.values()].flatMap((s) => [...s]).filter((cid) => byId.get(cid)?.active));
    const team = count([...churches], (cid) => byId.get(cid)!.members >= 2);
    return {
      people: people.size,
      churches: churches.size,
      team,
      solo: churches.size - team,
      servedOpened: servedOpened.size,
      reminded: reached[i].size,
      acts: ACTIONS.map((action) => count([...act.values()], (a) => (a.acts[action] ?? []).some((cid) => byId.get(cid)?.active))),
    };
  };
  const a = week(0, actNow);
  const b = week(1, actBefore);
  const cmp = (f: (w: typeof a) => number): Cmp => [f(a), compared ? f(b) : undefined];
  return {
    people: cmp((w) => w.people),
    churches: cmp((w) => w.churches),
    team: cmp((w) => w.team),
    solo: cmp((w) => w.solo),
    reminded: [a.reminded, b.reminded],
    servedOpened: cmp((w) => w.servedOpened),
    acts: ACTIONS.map((action, i) => ({ action, label: ACTION_LABELS[action], people: cmp((w) => w.acts[i]) })),
    since: compared ? undefined : started,
  };
}

async function readFunding({ db }: Deps): Promise<Funding | null> {
  const f = await db.doc('platform/funding').get();
  const month = f.get('month') as string | undefined;
  if (!month) return null;
  const payments = await db.collection('fundingPayments').where('month', '==', month).count().get();
  return { month, target: Number(f.get('target') ?? 0), received: Number(f.get('received') ?? 0), payments: payments.data().count };
}

const SIZES: [string, number, number][] = [['1 人', 0, 1], ['2 人', 2, 2], ['3–5 人', 3, 5], ['6–10 人', 6, 10], ['11–30 人', 11, 30], ['31 人以上', 31, Infinity]];

/** [opens]: church ID -> people who opened it [this week, last week, 4 weeks before]. */
function churchUse(churches: (Church & { id: string })[], opens: Map<string, number[]>, now: Week, before: Week): Use {
  const o = (c: { id: string; members: number }, w: number) => Math.min(opens.get(c.id)?.[w] ?? 0, Math.max(1, c.members));
  const made = (c: Church, by: string) => !c.created || c.created <= by;
  const pair = (f: (c: Church & { id: string }) => boolean): Pair =>
    [count(churches, (c) => made(c, now.to) && f(c) && o(c, 0) > 0), count(churches, (c) => made(c, before.to) && f(c) && o(c, 1) > 0)];
  const team = churches.filter((c) => c.members >= 2 && o(c, 0) > 0);
  const lastWeek = churches.filter((c) => inWeek(c.created, before));
  const fourBefore = churches.filter((c) => o(c, 2) > 0);
  const stopped = churches.filter((c) => o(c, 1) > 0 && o(c, 0) === 0);
  const named = (c: Church & { id: string }, w: number) => ({ name: c.name, members: c.members, opened: o(c, w) });
  return {
    churches: pair(() => true),
    team: pair((c) => c.members >= 2),
    solo: pair((c) => c.members < 2),
    bySize: SIZES.map(([label, lo, hi]) => {
      const g = churches.filter((c) => made(c, now.to) && c.members >= lo && c.members <= hi);
      const used = g.filter((c) => o(c, 0) > 0);
      return { label, churches: g.length, active: used.length, opened: sum(used.map((c) => o(c, 0))), members: sum(used.map((c) => c.members)) };
    }).filter((s) => s.churches > 0),
    secondWeek: { of: lastWeek.length, back: count(lastWeek, (c) => o(c, 0) > 0) },
    retained: { of: fourBefore.length, still: count(fourBefore, (c) => o(c, 0) > 0) },
    members: { of: sum(team.map((c) => c.members)), opened: sum(team.map((c) => o(c, 0))) },
    top: [...team].sort((a, b) => o(b, 0) - o(a, 0) || b.members - a.members).slice(0, 10).map((c) => named(c, 0)),
    stopped: stopped.filter((c) => c.members >= 2).sort((a, b) => b.members - a.members).map((c) => named(c, 1)),
    stoppedSolo: count(stopped, (c) => c.members < 2),
  };
}

// ---------------------------------------------------------------- GA4 and Search Console

/** What APP_USERS leaves out: the website's pages. */
const SITE_VISITORS = APP_USERS.notExpression;
const KEY_EVENTS: [string, string][] = [
  ['church_create', '建立教會'], ['join_group', '加入教會'], ['roster_edit', '改服事表'], ['roster_import', '匯入服事表'],
  ['roster_notify', '通知同工'], ['swap_ask', '找人代或交換'], ['attendance_report', '回報人數'], ['support_paid', '支持'],
];
const PLATFORMS: [string, string][] = [['iOS', 'iOS'], ['Android', 'Android'], ['web', '網頁']];
const SOURCES: [RegExp, string][] = [
  [/^\(direct\)$/, '直接開啟'], [/google-play/, 'Google Play'], [/facebook|^fb$/, 'Facebook'],
  [/instagram|^ig$/, 'Instagram'], [/threads/, 'Threads'], [/google/, 'Google 搜尋'], [/line/i, 'LINE'],
  [/youtube/, 'YouTube'], [/^\(not set\)$/, '其他'],
];
const SHORT_REGIONS: Record<string, string> = { HK: '香港', MO: '澳門', TW: '台灣', CN: '中國' };
/** Languages the app speaks, by the first part of the code. */
const APP_LANGUAGES = new Set(['zh', 'en', 'ja', 'ko', 'it', 'de', 'es', 'pt']);
const LANGUAGE_NAMES = new Intl.DisplayNames(['zh-Hant'], { type: 'language' });
/** zh-tw and zh-hant-hk are one language, en-us and en-gb another. */
function languageOf(code: string): { name: string; supported: boolean } | null {
  const c = code.toLowerCase();
  if (!c || c === '(not set)') return null;
  const base = c.split(/[-_]/)[0];
  // As the app reads it (AppLanguage.of): Simplified when it says so or comes
  // from China, Singapore or Malaysia without saying Traditional; else
  // Traditional, plain zh too.
  // Cantonese (yue) is read as Chinese, as AppLanguage.of does.
  if (base === 'zh' || base === 'yue') return { name: /hans/.test(c) || (!/hant/.test(c) && /-(cn|sg|my)\b/.test(c)) ? '簡體中文' : '繁體中文', supported: true };
  let name = base;
  try {
    name = LANGUAGE_NAMES.of(base) ?? base;
  } catch {
    // not a language code GA4 should send; show it as it is
  }
  return { name, supported: APP_LANGUAGES.has(base) };
}

async function readAnalytics(d: Deps, a: Analytics, now: Week, before: Week): Promise<{ ga: Ga; gsc: Gsc; opens: Map<string, number[]> }> {
  const post = async <T>(url: string, token: string, body: unknown): Promise<T> => {
    const res = await d.fetch(url, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json', 'x-goog-user-project': a.project },
      body: JSON.stringify(body),
    });
    if (!res.ok) throw new Error(`${url}: ${res.status} ${await res.text()}`);
    return (await res.json()) as T;
  };
  const { accessToken } = await post<{ accessToken: string }>(
    `https://iamcredentials.googleapis.com/v1/projects/-/serviceAccounts/${a.reader}:generateAccessToken`,
    await a.accessToken(),
    { scope: ['https://www.googleapis.com/auth/analytics.readonly', 'https://www.googleapis.com/auth/webmasters.readonly'], lifetime: '600s' },
  );

  // The website shares the app's web stream: whatever counts the app's users
  // leaves its visitors out, by page address (docs/insights/scripts/ga.sh too).
  const appUsers = { dimensionFilter: APP_USERS };
  type GaRow = { dimensionValues?: { value: string }[]; metricValues: { value: string }[] };
  /** Per value of [dimension], each metric as [this week, last week]. */
  const ga = async (dimension: string | null, metrics: string[], extra: object = {}) => {
    const r = await post<{ rows?: GaRow[] }>(`https://analyticsdata.googleapis.com/v1beta/properties/${a.ga4Property}:runReport`, accessToken, {
      dateRanges: [{ startDate: now.from, endDate: now.to }, { startDate: before.from, endDate: before.to }],
      dimensions: dimension ? [{ name: dimension }] : [],
      metrics: metrics.map((name) => ({ name })),
      limit: 250,
      ...extra,
    });
    const out = new Map<string, Pair[]>();
    for (const row of r.rows ?? []) {
      const dims = (row.dimensionValues ?? []).map((v) => v.value);
      const key = dimension ? dims[0] : '';
      const w = dims[dims.length - 1] === 'date_range_1' ? 1 : 0;
      const v = out.get(key) ?? metrics.map((): Pair => [0, 0]);
      row.metricValues.forEach((m, i) => (v[i][w] = Number(m.value)));
      out.set(key, v);
    }
    return out;
  };
  /** Church ID -> active users [this week, last week, 4 weeks before]. */
  const churchOpens = async () => {
    const weeks = [now, before, { from: shift(now.from, -28), to: shift(now.to, -28) }];
    const r = await post<{ rows?: GaRow[] }>(`https://analyticsdata.googleapis.com/v1beta/properties/${a.ga4Property}:runReport`, accessToken, {
      dateRanges: weeks.map((w) => ({ startDate: w.from, endDate: w.to })),
      dimensions: [{ name: 'customUser:church_id' }],
      metrics: [{ name: 'activeUsers' }],
      limit: 100000,
      ...appUsers,
    });
    const out = new Map<string, number[]>();
    for (const row of r.rows ?? []) {
      const [id, range] = (row.dimensionValues ?? []).map((v) => v.value);
      if (!id || id === '(not set)') continue;
      const v = out.get(id) ?? [0, 0, 0];
      v[Number(range?.replace('date_range_', '')) || 0] = Number(row.metricValues[0].value);
      out.set(id, v);
    }
    return out;
  };
  /**
   * New users GA4's newUsers misses once the website counts its visitors too:
   * their first_visit was there, and only web_first_open says they are new to
   * the app. Per value of [dimension], those with any first time in the app
   * less those with GA4's own; a web app that sends both is in both. None
   * before web_first_open is first sent, so the number carries on from what it
   * was, and two weeks compare whichever side of that each is on.
   */
  const newAfterSite = async (dimension: string) => {
    const having = (values: string[]) =>
      ga(dimension, ['totalUsers'], { dimensionFilter: { andGroup: { expressions: [APP_USERS, { filter: { fieldName: 'eventName', inListFilter: { values } } }] } } });
    const [any, own] = await Promise.all([having(['first_open', 'first_visit', 'web_first_open']), having(['first_open', 'first_visit'])]);
    return new Map([...any].map(([key, [n]]): [string, Pair[]] => {
      const [m] = own.get(key) ?? [[0, 0]];
      return [key, [[Math.max(0, n[0] - m[0]), Math.max(0, n[1] - m[1])]]];
    }));
  };
  const top = (m: Map<string, number>, n: number) =>
    [...m].map(([name, v]) => ({ name, n: v })).filter((x) => x.n > 0).sort((x, y) => y.n - x.n).slice(0, n);
  /** This week's numbers per source, by the name people know it by. */
  const named = (rows: [string, Pair[]][]) => {
    const out = new Map<string, number>();
    for (const [src, [[n]]] of rows) {
      const name = SOURCES.find(([re]) => re.test(src))?.[1] ?? src;
      out.set(name, (out.get(name) ?? 0) + n);
    }
    return out;
  };
  const readSite = async (): Promise<Site | null> => {
    const visitors = (await ga(null, ['activeUsers'], { dimensionFilter: SITE_VISITORS })).get('')?.[0];
    if (!visitors?.[0]) return null;
    const pressed = (events: string[]) => ({
      dimensionFilter: { andGroup: { expressions: [SITE_VISITORS, { filter: { fieldName: 'eventName', inListFilter: { values: events } } }] } },
    });
    const [earlier, sources, events, stores] = await Promise.all([
      ga(null, ['activeUsers'], { dimensionFilter: SITE_VISITORS, dateRanges: [{ startDate: shift(before.from, -28), endDate: before.from }] }),
      ga('sessionSource', ['activeUsers'], { dimensionFilter: SITE_VISITORS }),
      ga('eventName', ['eventCount'], pressed(['get_app', 'use_web'])),
      // GA4 refuses a parameter nobody has registered as a custom dimension:
      // the buttons are then counted together, not the whole mail lost.
      ga('customEvent:store', ['eventCount'], pressed(['get_app'])).catch((e: Error) => {
        if (e.message.includes(':runReport: 400 ')) return null;
        throw e;
      }),
    ]);
    // Counted from the middle of last week, that week says too little.
    const compared = !!earlier.get('')?.[0][0];
    const cmp = (pair: Pair = [0, 0]): Cmp => [pair[0], compared ? pair[1] : undefined];
    return {
      visitors: cmp(visitors),
      sources: top(named([...sources]), 6),
      stores: stores
        ? [{ label: '按 App Store', count: cmp(stores.get('appStore')?.[0]) }, { label: '按 Google Play', count: cmp(stores.get('googlePlay')?.[0]) }]
        : [{ label: '按商店按鈕', count: cmp(events.get('get_app')?.[0]) }],
      openedWeb: cmp(events.get('use_web')?.[0]),
    };
  };
  type GscRow = { keys?: string[] } & GscTotals;
  const gsc = (w: Week, dimensions: string[] = [], rowLimit = 10) =>
    post<{ rows?: GscRow[] }>(`https://searchconsole.googleapis.com/webmasters/v3/sites/${encodeURIComponent(a.gscSite)}/searchAnalytics/query`, accessToken, {
      startDate: w.from, endDate: w.to, dimensions, rowLimit,
    }).then((r) => r.rows ?? []);

  const fourWeeks = { startDate: shift(now.to, -27), endDate: now.to };
  const [total, platform, events, country, source, language, opens, gNow, gBefore, queries] = await Promise.all([
    ga(null, ['activeUsers'], appUsers),
    ga('platform', ['activeUsers', 'newUsers'], appUsers),
    ga('eventName', ['eventCount'], { dimensionFilter: { filter: { fieldName: 'eventName', inListFilter: { values: KEY_EVENTS.map(([e]) => e) } } } }),
    ga('countryId', ['newUsers'], appUsers),
    // How they first came, to the website or straight to the app.
    ga('firstUserSource', ['newUsers'], appUsers),
    // [this week, the last 4 weeks] in place of [this week, last week]
    ga('languageCode', ['activeUsers'], { dateRanges: [{ startDate: now.from, endDate: now.to }, fourWeeks], ...appUsers }),
    churchOpens(),
    gsc(now),
    gsc(before),
    gsc(now, ['query'], 8),
  ]);
  // After those: GA4 answers 10 at a time.
  const [platformAfterSite, countryAfterSite, sourceAfterSite] = await Promise.all(['platform', 'countryId', 'firstUserSource'].map(newAfterSite));

  const site = await readSite();

  const regions = new Intl.DisplayNames(['zh-Hant'], { type: 'region' });
  const countries = new Map<string, number>();
  for (const [id, [[n]]] of [...country, ...countryAfterSite]) {
    const name = id && id !== '(not set)' ? (SHORT_REGIONS[id] ?? regions.of(id) ?? id) : '其他';
    countries.set(name, (countries.get(name) ?? 0) + n);
  }
  const languages = new Map<string, { name: string; supported: boolean; n: Pair }>();
  for (const [code, [[n, n4]]] of language) {
    const l = languageOf(code) ?? { name: '其他', supported: true };
    const e = languages.get(l.name) ?? { ...l, n: [0, 0] as Pair };
    e.n = [e.n[0] + n, e.n[1] + n4];
    languages.set(l.name, e);
  }
  const ranked = [...languages.values()].filter((l) => l.n[1] > 0 && l.name !== '其他').sort((x, y) => y.n[1] - x.n[1]);
  const rest = [...ranked.slice(8), ...(languages.has('其他') ? [languages.get('其他')!] : [])];
  const totals = (rows: GscRow[]): GscTotals => rows[0] ?? { clicks: 0, impressions: 0, ctr: 0, position: 0 };
  return {
    opens,
    ga: {
      active: total.get('')?.[0] ?? [0, 0],
      platforms: PLATFORMS.map(([key, label]) => {
        const v = platform.get(key) ?? [[0, 0], [0, 0]];
        const [more] = platformAfterSite.get(key) ?? [[0, 0]];
        return { label, active: v[0], fresh: [v[1][0] + more[0], v[1][1] + more[1]] };
      }),
      events: KEY_EVENTS.map(([e, label]) => ({ label, count: events.get(e)?.[0] ?? [0, 0] })),
      countries: top(countries, 8),
      sources: top(named([...source, ...sourceAfterSite]), 6),
      languages: [
        ...ranked.slice(0, 8),
        ...(rest.length ? [{ name: '其他', supported: true, n: [sum(rest.map((l) => l.n[0])), sum(rest.map((l) => l.n[1]))] as Pair }] : []),
      ],
      site,
    },
    gsc: {
      now: totals(gNow),
      before: totals(gBefore),
      queries: queries.map((q) => ({ query: q.keys![0], clicks: q.clicks, impressions: q.impressions, position: q.position })),
    },
  };
}

// ---------------------------------------------------------------- email
// Gmail keeps inline styles and tables, not SVG, flex or grid: every bar
// is a table cell or a div with a width, and every style is inline.

const C = {
  bg: '#f2f2f7', card: '#ffffff', label: '#000000', label2: '#5c5c62', label3: '#8a8a8f', sep: '#e5e5ea',
  fill: '#ececf0', accent: '#1f5fd1', accentSoft: '#e3ecfb', good: '#1e7b34', bad: '#c81e1e', muted: '#c7c7cc',
  series: ['#2a78d6', '#eb6834', '#1baf7a'],
};
const FONT = `-apple-system,BlinkMacSystemFont,'PingFang TC','Noto Sans TC','Microsoft JhengHei',Helvetica,Arial,sans-serif`;
const esc = (s: string) => s.replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]!);
const num = (n: number) => n.toLocaleString('en-US');
const md = (key: string) => `${Number(key.slice(5, 7))}月${Number(key.slice(8))}日`;
const pct = (a: number, b: number) => (b ? `${Math.round((a / b) * 100)}%` : '—');
const T = (style: string, inner: string) => `<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="border-collapse:collapse;${style}">${inner}</table>`;

export interface DiffOpts {
  lowerBetter?: boolean;
  fmt?: (n: number) => string;
  /** Both are rates (0–1): the difference is in percentage points. */
  ratio?: boolean;
  /** No percentage after the difference (ranks and the like). */
  plain?: boolean;
}
/** Last week's value must be at least this big for a percentage to say anything. */
const PCT_FROM = 20;
const MINUS = '−';
type Diff =
  | { kind: 'none' }
  | { kind: 'same' }
  | { kind: 'diff'; sign: string; abs: string; pct: string; good: boolean };
function diffOf(a: number | undefined, b: number | undefined, o: DiffOpts = {}): Diff {
  if (a == null || b == null) return { kind: 'none' };
  const f = o.ratio ? (n: number) => `${(n * 100).toFixed(1)} 個百分點` : (o.fmt ?? num);
  const d = a - b;
  const abs = f(Math.abs(d));
  if (d === 0 || /^0(\.0+)?(?![\d,.])/.test(abs)) return { kind: 'same' };
  const sign = d > 0 ? '+' : MINUS;
  const share = Math.round((Math.abs(d) / b) * 100);
  // Under 1% it says nothing the difference does not.
  const pct = !o.ratio && !o.plain && b >= PCT_FROM && share > 0 ? `${sign}${num(share)}%` : '';
  return { kind: 'diff', sign, abs, pct, good: o.lowerBetter ? d < 0 : d > 0 };
}
/** "+12（+8%）", "−2", "和上週一樣" or "上週沒有資料". */
export function diffText(a: number | undefined, b: number | undefined, o: DiffOpts = {}) {
  const d = diffOf(a, b, o);
  return d.kind === 'none' ? '上週沒有資料' : d.kind === 'same' ? '和上週一樣' : `${d.sign}${d.abs}${d.pct ? `（${d.pct}）` : ''}`;
}
const vs = (a: number | undefined, b: number | undefined, o: DiffOpts = {}) => {
  const t = diffText(a, b, o);
  return /^[+−]/.test(t) ? `比上週 ${t}` : t;
};
/** Under a tile or a title: "比上週 +12（+8%）", coloured good or bad. */
function delta(a: number | undefined, b: number | undefined, o: DiffOpts = {}, size = 13) {
  const d = diffOf(a, b, o);
  if (d.kind !== 'diff') return span(C.label3, diffText(a, b, o), size, true);
  return span(d.good ? C.good : C.bad, `比上週 ${d.sign}${d.abs}${d.pct ? `（${d.pct}）` : ''}`, size, true);
}
/** Width of a percentage at 13px, a bit generous: fullwidth brackets 13, digits 7.5, signs 8, comma 4, % 11. */
const pctWidth = (t: string) => Math.ceil(2 + [...`（${t}）`].reduce((w, c) => w + ('（）'.includes(c) ? 13 : /\d/.test(c) ? 7.5 : c === ',' ? 4 : c === '%' ? 11 : 8), 0));
/**
 * In a table: the difference and, when any row of the column has a percentage,
 * a slot for it as wide as the longest one (so nothing overflows) and the same
 * on every row, so the numbers and the percentages each line up.
 */
function deltaCells(pairs: [number | undefined, number | undefined][], o: DiffOpts = {}) {
  const ds = pairs.map(([a, b]) => diffOf(a, b, o));
  const widest = Math.max(0, ...ds.map((d) => (d.kind === 'diff' && d.pct ? pctWidth(d.pct) : 0)));
  const slot = (color: string, inner: string) =>
    widest ? `<span style="display:inline-block;min-width:${widest}px;text-align:right;color:${color};font-size:13px;white-space:nowrap">${inner}</span>` : '';
  return ds.map((d) => {
    if (d.kind !== 'diff') return `<span style="color:${C.label3};font-size:13px;white-space:nowrap">${d.kind === 'same' ? '0' : '—'}</span>${slot(C.label3, '')}`;
    const color = d.good ? C.good : C.bad;
    return `<span style="color:${color};font-size:13px;font-weight:500;white-space:nowrap">${d.sign}${d.abs}</span>${slot(color, d.pct ? `（${d.pct}）` : '')}`;
  });
}
const span = (color: string, text: string, size = 13, nowrap = false) => `<span style="color:${color};font-size:${size}px;font-weight:500${nowrap ? ';white-space:nowrap' : ''}">${text}</span>`;

function card(title: string, body: string, note = '') {
  const head = title
    ? `<div style="font-size:17px;font-weight:600;margin:0 0 16px"><span style="display:inline-block;margin-right:8px;white-space:nowrap">${title}</span>${note ? `<span style="display:inline-block;font-size:13px;font-weight:400;color:${C.label3};white-space:nowrap">${note}</span>` : ''}</div>`
    : '';
  return `<tr><td style="background:${C.card};border-radius:16px;padding:20px">${head}${body}</td></tr><tr><td height="16" style="font-size:0;line-height:0">&nbsp;</td></tr>`;
}
const group = (title: string) =>
  `<tr><td style="padding:24px 0 12px;font-size:22px;font-weight:700">${title}</td></tr>`;
const sub = (text: string, top = 20) => `<div style="font-size:13px;color:${C.label3};margin:${top}px 0 6px">${text}</div>`;
const empty = (text: string) => `<div style="font-size:15px;color:${C.label3}">${text}</div>`;

function bar(share: number, color = C.accent, track = C.fill) {
  const w = Math.max(0, Math.min(100, share * 100));
  return `<div style="background:${track};border-radius:4px;height:8px;line-height:8px;font-size:0">${w > 0 ? `<div style="width:${w.toFixed(1)}%;min-width:4px;background:${color};border-radius:4px;height:8px;line-height:8px;font-size:0">&nbsp;</div>` : '&nbsp;'}</div>`;
}

function tiles(items: { label: string; value: string; delta: string }[]) {
  const cell = (t: { label: string; value: string; delta: string }) =>
    `<td width="50%" valign="top" style="padding:4px 0 12px">
<div style="font-size:13px;color:${C.label2}">${t.label}</div>
<div style="font-size:30px;font-weight:700;line-height:1.25;margin:4px 0 2px;white-space:nowrap">${t.value}</div>${t.delta}</td>`;
  const rows: string[] = [];
  for (let i = 0; i < items.length; i += 2) rows.push(`<tr>${cell(items[i])}${items[i + 1] ? cell(items[i + 1]) : '<td></td>'}</tr>`);
  return T('', rows.join(''));
}

function dailyBars(r: WeeklyReport) {
  const max = Math.max(1, ...r.newUsersByDay);
  const peak = r.newUsersByDay.indexOf(max);
  const days = Array.from({ length: 14 }, (_, i) => shift(r.before.from, i));
  const cols = r.newUsersByDay.map((v, i) => {
    const h = v ? Math.max(4, Math.round((v / max) * 110)) : 0;
    const color = i >= 7 ? C.accent : C.muted;
    return `<td valign="bottom" align="center" style="height:130px;padding:0 2px" title="${md(days[i])} ${v} 位">
${i === peak ? `<div style="font-size:12px;font-weight:600;margin-bottom:4px">${num(v)}</div>` : ''}
${h ? `<div style="height:${h}px;line-height:${h}px;font-size:0;background:${color};border-radius:4px 4px 0 0">&nbsp;</div>` : ''}</td>`;
  });
  const labels = days.map((_, i) => `<td align="center" style="font-size:11px;color:${C.label3};padding-top:6px;border-top:1px solid ${C.sep}">${'一二三四五六日'[i % 7]}</td>`);
  const legend = (color: string, text: string) =>
    `<span style="display:inline-block;width:10px;height:10px;border-radius:3px;background:${color};margin-right:6px;vertical-align:-1px"></span><span style="margin-right:20px">${text}</span>`;
  return `${T('table-layout:fixed', `<tr>${cols.join('')}</tr><tr>${labels.join('')}</tr>`)}
<div style="font-size:13px;color:${C.label2};margin-top:10px">${legend(C.accent, '這週')}${legend(C.muted, '上週')}</div>`;
}

function meter(label: string, n: number, of: number) {
  return `<tr><td style="font-size:15px;padding:6px 12px 6px 0;white-space:nowrap" width="100">${label}</td>
<td style="padding:6px 0">${bar(of ? n / of : 0, C.accent, C.accentSoft)}</td>
<td align="right" style="padding:6px 0 6px 12px;white-space:nowrap" width="90"><b style="font-size:17px">${num(n)}</b> ${span(C.label3, pct(n, of))}</td></tr>`;
}

function rank<T extends { name: string }>(list: T[], value: (c: T) => number, note: (c: T) => string) {
  const max = Math.max(1, ...list.map(value));
  return T('', list.map((c, i) => `<tr>
<td style="padding:10px 0;${i ? `border-top:1px solid ${C.sep};` : ''}font-size:15px">
<span style="color:${C.label3};display:inline-block;width:22px">${i + 1}</span>${esc(c.name)}
<div style="font-size:13px;color:${C.label3};padding-left:22px">${note(c)}</div></td>
<td width="28%" style="padding:10px 12px;${i ? `border-top:1px solid ${C.sep};` : ''}">${bar(value(c) / max)}</td>
<td width="44" align="right" style="padding:10px 0;${i ? `border-top:1px solid ${C.sep};` : ''}font-weight:600;font-size:15px">${num(value(c))}</td></tr>`).join(''));
}

function hbars(list: { name: string; n: number }[]) {
  const max = Math.max(1, ...list.map((x) => x.n));
  return T('', list.map((x) => `<tr><td width="100" style="font-size:15px;padding:5px 12px 5px 0;white-space:nowrap">${esc(x.name)}</td>
<td style="padding:5px 0">${bar(x.n / max)}</td><td width="56" align="right" style="font-weight:600;font-size:15px;padding:5px 0">${num(x.n)}</td></tr>`).join(''));
}

function table(head: string[], rows: string[][]) {
  const th = head.map((h, i) => `<td ${i ? 'align="right"' : ''} style="font-size:13px;color:${C.label3};padding:0 0 6px ${i ? '12px' : '0'}">${h}</td>`).join('');
  const tr = rows.map((r) => `<tr>${r.map((c, i) => `<td ${i ? 'align="right"' : ''} valign="top" style="font-size:15px;padding:10px 0 10px ${i ? '12px' : '0'};${i ? 'white-space:nowrap;font-variant-numeric:tabular-nums;' : ''}border-top:1px solid ${C.sep};line-height:1.35">${c}</td>`).join('')}</tr>`).join('');
  return T('', `<tr>${th}</tr>${tr}`);
}

function platformCard(ga: Ga) {
  const sum0 = sum(ga.platforms.map((p) => p.active[0]));
  const parts = ga.platforms.map((p, i) => ({ ...p, color: C.series[i] })).filter((p) => p.active[0] > 0);
  const seg = parts.map((p) => {
    const share = p.active[0] / sum0;
    return `<td width="${(share * 100).toFixed(1)}%" style="background:${p.color};height:28px;border-radius:4px;color:#fff;font-size:13px;font-weight:600;padding-left:8px;white-space:nowrap">${share >= 0.12 ? `${Math.round(share * 100)}%` : ''}</td>`;
  }).join('<td width="2" style="font-size:0">&nbsp;</td>');
  const dot = (color: string) => `<span style="display:inline-block;width:8px;height:8px;border-radius:50%;background:${color};margin-right:8px"></span>`;
  const activeDelta = deltaCells(ga.platforms.map((p) => p.active));
  const freshDelta = deltaCells(ga.platforms.map((p) => p.fresh));
  const platformRows = ga.platforms.map((p, i) => [
    `${dot(C.series[i])}${p.label}`,
    `${num(p.active[0])}<br>${activeDelta[i]}`,
    `${num(p.fresh[0])}<br>${freshDelta[i]}`,
  ]);
  return card(`打開 App 的人 ${num(ga.active[0])}`, `${sum0 ? T('table-layout:fixed', `<tr>${seg}</tr>`) : ''}
<div style="height:12px"></div>${table(['', '打開的人', '新使用者'], platformRows)}`, delta(ga.active[0], ga.active[1]));
}
const eventsCard = (ga: Ga) => {
  const diffs = deltaCells(ga.events.map((e) => e.count));
  return card('各個動作的次數', table(['', '這週', '比上週'], ga.events.map((e, i) => [e.label, num(e.count[0]), diffs[i]])));
};
const originCard = (ga: Ga) => card('新使用者從哪來', `${sub('國家', 0)}${hbars(ga.countries)}${sub('來源')}${hbars(ga.sources)}`);
const languageCard = (ga: Ga) => (ga.languages.length ? card('使用者的裝置語言', languageRows(ga.languages)) : '');

function siteCard(site: Site) {
  const rows = [...site.stores, { label: '按「開啟網頁版」', count: site.openedWeb }];
  const diffs = deltaCells(rows.map((r) => r.count));
  return card(`官網訪客 ${num(site.visitors[0])}`, `${sub('來源', 0)}${hbars(site.sources)}<div style="height:12px"></div>${table(['', '這週', '比上週'], rows.map((r, i) => [r.label, num(r.count[0]), diffs[i]]))}`, delta(...site.visitors));
}

function languageRows(list: Ga['languages']) {
  const max = Math.max(1, ...list.map((l) => l.n[1]));
  const tag = `<span style="font-size:11px;color:${C.label2};background:${C.fill};border-radius:4px;padding:1px 5px;margin-left:6px;vertical-align:1px">尚未支援</span>`;
  const head = `<tr><td></td><td></td><td align="right" style="font-size:13px;color:${C.label3};padding:0 0 6px 12px;white-space:nowrap">這週</td><td align="right" style="font-size:13px;color:${C.label3};padding:0 0 6px 12px;white-space:nowrap">近 4 週</td></tr>`;
  return T('', head + list.map((l) => `<tr><td style="font-size:15px;padding:5px 12px 5px 0;white-space:nowrap">${esc(l.name)}${l.supported ? '' : tag}</td>
<td width="30%" style="padding:5px 0">${bar(l.n[1] / max)}</td>
<td width="56" align="right" style="font-weight:600;font-size:15px;padding:5px 0 5px 8px;white-space:nowrap">${num(l.n[0])}</td>
<td width="60" align="right" style="font-size:15px;color:${C.label2};padding:5px 0">${num(l.n[1])}</td></tr>`).join(''));
}

function gscSection(g: Gsc) {
  const pct1 = (n: number) => `${(n * 100).toFixed(1)}%`;
  const pos = (n: number) => n.toFixed(1);
  const queries = g.queries.length
    ? table(['搜尋字詞', '點擊', '曝光', '排名'], g.queries.map((q) => [esc(q.query), num(q.clicks), `<span style="color:${C.label3}">${num(q.impressions)}</span>`, `<span style="color:${C.label3}">${pos(q.position)}</span>`]))
    : empty('沒有搜尋字詞');
  return group('Google 搜尋') + card('', `${tiles([
    { label: '點擊', value: num(g.now.clicks), delta: delta(g.now.clicks, g.before.clicks) },
    { label: '曝光', value: num(g.now.impressions), delta: delta(g.now.impressions, g.before.impressions) },
    { label: '點閱率', value: pct1(g.now.ctr), delta: g.before.impressions ? delta(g.now.ctr, g.before.ctr, { ratio: true }) : delta(1, undefined) },
    { label: '平均排名', value: pos(g.now.position), delta: g.before.impressions ? delta(g.now.position, g.before.position, { fmt: pos, lowerBetter: true, plain: true }) : delta(1, undefined) },
  ])}<div style="height:8px"></div>${queries}`);
}

export function weeklyMail(r: WeeklyReport): Mail {
  const sameMonth = r.now.from.slice(5, 7) === r.now.to.slice(5, 7);
  const range = `${md(r.now.from)} – ${sameMonth ? `${Number(r.now.to.slice(8))}日` : md(r.now.to)}`;
  const u = r.use;
  const opened = r.openedApp[0];
  const h = r.help;
  const hero = `${num(h.people[0])}<span style="font-size:20px;font-weight:600;letter-spacing:0;margin-left:8px">位本週有效使用的同工</span>`;
  const seg = (text: string) => span(C.label3, text, 15, true);
  const heroNote = `${delta(h.people[0], h.people[1], {}, 15)}<div style="margin-top:2px">${seg(`來自 ${num(h.churches[0])} 間教會：2 人以上的 ${num(h.team[0])} 間、只有 1 人的 ${num(h.solo[0])} 間`)}</div>
<div style="margin-top:8px;font-size:13px;line-height:1.6;color:${C.label3}">${DEFINITION}只打開 App 看看、沒有服事的人不算。</div>`;
  // Under 10 a share says more than it knows: the count instead.
  const share = (a: number, b: number, note: string) =>
    b >= 10 ? { value: pct(a, b), delta: span(C.label3, note) }
    : b ? { value: `${num(a)}<span style="font-size:20px;color:${C.label3}">／${num(b)}</span>`, delta: span(C.label3, '數量太少，不算百分比') }
    : { value: '—', delta: span(C.label3, '還沒有資料') };
  const kpis = u
    ? [
        { label: '新教會', value: num(r.fresh.count), delta: delta(r.fresh.count, r.fresh.before) },
        { label: '上週新建的教會，這週還有人打開', ...share(u.secondWeek.back, u.secondWeek.of, `上週新建的 ${num(u.secondWeek.of)} 間裡 ${num(u.secondWeek.back)} 間`) },
        { label: '打開 App 的同工比例', ...share(u.members.opened, u.members.of, `有人打開的 2 人以上教會：${num(u.members.opened)}／${num(u.members.of)} 人`) },
        { label: '4 週前有人打開的教會，這週也有', ...share(u.retained.still, u.retained.of, `${num(u.retained.of)} 間裡 ${num(u.retained.still)} 間`) },
      ]
    : [
        { label: '全部使用者', value: num(r.users[0]), delta: delta(r.users[0], r.users[1]) },
        { label: '全部教會（不含停用）', value: num(r.churches[0]), delta: delta(r.churches[0], r.churches[1]) },
        { label: '近 7 天打開過 App 的人', value: opened == null ? '—' : num(opened), delta: opened == null ? span(C.label3, '還沒有資料') : delta(opened, r.openedApp[1]) },
        { label: '新教會', value: num(r.fresh.count), delta: delta(r.fresh.count, r.fresh.before) },
      ];
  const row = (cells: string[], i: number) =>
    `<tr>${cells.map((c, j) => `<td ${j ? 'align="right"' : ''} style="padding:10px 0 10px ${j ? '12px' : '0'};${j ? `white-space:nowrap;color:${C.label3};font-size:13px;` : 'font-size:15px;'}${i ? `border-top:1px solid ${C.sep};` : ''}">${c}</td>`).join('')}</tr>`;
  const churchSection = u
    ? [
        card('依教會人數：有人打開 App 的教會（GA4）', table(['', '有人打開／全部', '同工打開的比例'], u.bySize.map((b) => [b.label, `<b>${num(b.active)}</b> <span style="color:${C.label3}">／${num(b.churches)}</span>`, b.members ? pct(b.opened, b.members) : '—']))),
        card('最多同工打開 App 的教會', u.top.length ? rank(u.top, (c) => c.opened, (c) => `共 ${num(c.members)} 人`) : empty('沒有')),
        card('上週有人打開 App、這週沒有', (u.stopped.length
          ? T('', u.stopped.slice(0, 15).map((c, i) => row([esc(c.name), `上週 ${c.opened} 人打開・共 ${c.members} 人`], i)).join(''))
            + (u.stopped.length > 15 ? sub(`還有 ${u.stopped.length - 15} 間`, 8) : '')
          : empty('2 人以上的教會這週都有人打開'))
          + (u.stoppedSolo ? sub(`只有 1 人的教會另有 ${num(u.stoppedSolo)} 間`, 12) : '')),
      ]
    : [
        card('上週改過服事表、這週沒改', r.quiet.length
          ? T('', r.quiet.map((c, i) => row([esc(c.name), `上週改了 ${c.editsBefore} 份・共 ${c.members} 人`], i)).join(''))
          : empty('沒有')),
      ];
  const support = r.funding
    ? `<b style="font-size:28px">NT$${num(r.funding.received)}</b><span style="font-size:15px;color:${C.label2};margin-left:8px">／雲端費用 NT$${num(r.funding.target)}</span>
<div style="margin:12px 0 8px">${bar(r.funding.target ? r.funding.received / r.funding.target : 0, C.accent, C.accentSoft)}</div>${span(C.label3, `共 ${num(r.funding.payments)} 筆，App 和網站都算`)}`
    : r.paid.count
      ? `<b style="font-size:28px;margin-right:10px">NT$${num(r.paid.amount)}</b>${span(C.label3, `${r.paid.count} 筆`)}`
      : empty('沒有');
  const body = [
    `<tr><td style="padding:0 0 24px">
<div style="font-size:13px;font-weight:600;color:${C.accent}">馬大別忙週報</div>
<div style="font-size:28px;font-weight:700;line-height:1.2;margin-top:4px">${range}</div>
<div style="margin-top:28px;font-size:56px;font-weight:700;line-height:1;letter-spacing:-1px">${hero}</div>
<div style="margin-top:10px">${heroNote}</div></td></tr>`,
    card('', tiles(kpis)),
    card('有效使用的細項', tiles([
      { label: '有人有效使用的教會', value: num(h.churches[0]), delta: delta(...h.churches) },
      { label: '其中 2 人以上的教會', value: num(h.team[0]), delta: delta(...h.team) },
      { label: '其中只有 1 人的教會', value: num(h.solo[0]), delta: delta(...h.solo) },
      { label: '有服事、也打開 App 的人', value: num(h.servedOpened[0]), delta: delta(...h.servedOpened) },
      { label: '收到服事提醒的人', value: num(h.reminded[0]), delta: delta(...h.reminded) },
      ...h.acts.map((x) => ({ label: x.label, value: num(x.people[0]), delta: delta(...x.people) })),
      ...(u ? [{ label: '有人打開 App 的教會（GA4）', value: num(u.churches[0]), delta: delta(u.churches[0], u.churches[1]) }] : []),
    ])),
    group('教會'),
    ...churchSection,
    group('新使用者和新教會'),
    card(`新使用者 ${num(r.newUsers[0])} 位`, `${dailyBars(r)}${sub(`全部 ${num(r.users[0])} 位，其中 ${num(r.noChurch)} 位還沒加入教會`, 16)}`, delta(r.newUsers[0], r.newUsers[1])),
    card(`新教會 ${num(r.fresh.count)} 間`, r.fresh.count
      ? `${T('', meter('有第二個人加入', r.fresh.invited, r.fresh.count) + meter('排了服事表', r.fresh.planned, r.fresh.count) + meter('10 人以上', r.fresh.tenPlus, r.fresh.count))}
${sub('人數最多的新教會')}${rank(r.fresh.biggest, (c) => c.members, (c) => `這週改了 ${c.edits} 份服事表`)}`
      : empty('沒有新教會'), r.fresh.before ? delta(r.fresh.count, r.fresh.before) : ''),
    r.heardFrom.length
      ? card('從哪裡知道我們', table(['', '這週新教會', '全部教會'], r.heardFrom.map((h) => [h.label, num(h.fresh), num(h.all)])))
      : '',
    r.ga ? originCard(r.ga) : '',
    group('大家怎麼用'),
    r.ga ? eventsCard(r.ga) : '',
    card('這週改最多服事表的教會', r.busiest.length
      ? rank(r.busiest.slice(0, 5), (c) => c.edits, (c) => `共 ${c.members} 人${c.editsBefore ? `<div>${delta(c.edits, c.editsBefore)}</div>` : ''}`)
      : empty('這週沒有人改服事表')),
    r.ga ? platformCard(r.ga) : '',
    card(r.funding ? `${Number(r.funding.month.slice(5))}月的支持` : '網站線上支持', support),
    r.ga || r.gsc ? group('其他參考') : '',
    r.ga ? languageCard(r.ga) : '',
    r.ga?.site ? siteCard(r.ga.site) : '',
    r.gsc ? gscSection(r.gsc) : '',
    `<tr><td style="font-size:12px;color:${C.label3};line-height:1.7;padding-top:8px">
收到服事提醒的人：這週有服事、收到服事提醒、沒關掉提醒，手機也收得到推播的人。只收到提醒不算有效使用。${h.people[1] === undefined ? (h.since ? `${md(h.since)}起才有紀錄，上週的資料不完整，所以不和上週比。` : '上週還沒有紀錄，所以不和上週比。') : ''}<br>
${u || r.ga ? 'GA4 是 Google Analytics，記錄誰打開 App；拒絕追蹤的人不算。App 的人數包含網頁版，不含官網。' : ''}${u ? '有人打開 App 的教會照 GA4 的紀錄算，一個人在好幾間教會時只算其中一間。' : ''}改服事表只算有人動手改的；跟著 Google 日曆同步、改時區、復原刪除和從舊版搬過來的都不算。${r.gsc ? 'Google 搜尋的資料晚兩三天，最後幾天可能還沒算進來；曝光是出現在搜尋結果的次數。' : ''}<br>
資料到 ${md(r.now.to)}，${md(r.made)}產生</td></tr>`,
  ].join('\n');

  const html = `<!doctype html>
<html lang="zh-Hant"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light"><meta name="supported-color-schemes" content="light"><title>馬大別忙週報 ${range}</title></head>
<body style="margin:0;padding:0;background:${C.bg};color:${C.label};font-family:${FONT};-webkit-font-smoothing:antialiased">
${T(`background:${C.bg}`, `<tr><td align="center" style="padding:32px 12px 48px">
<table role="presentation" width="600" cellpadding="0" cellspacing="0" border="0" style="border-collapse:collapse;width:100%;max-width:600px;font-family:${FONT};color:${C.label}">
${body}
</table></td></tr>`)}
</body></html>`;

  const text = [
    `馬大別忙週報 ${range}`,
    '',
    `本週有效使用的同工 ${num(h.people[0])} 位，${vs(...h.people)}`,
    `${DEFINITION}只打開 App 看看、沒有服事的人不算。`,
    `有人有效使用的教會 ${num(h.churches[0])} 間，${vs(...h.churches)}；其中 2 人以上的 ${num(h.team[0])} 間，${vs(...h.team)}；只有 1 人的 ${num(h.solo[0])} 間，${vs(...h.solo)}`,
    `有服事、也打開 App 的人 ${num(h.servedOpened[0])} 位，${vs(...h.servedOpened)}；收到服事提醒的人 ${num(h.reminded[0])} 位，${vs(...h.reminded)}`,
    ...h.acts.map((x) => `${x.label}：${num(x.people[0])} 位，${vs(...x.people)}`),
    u ? `有人打開 App 的教會（GA4）${num(u.churches[0])} 間，${vs(u.churches[0], u.churches[1])}` : '',
    `新使用者 ${num(r.newUsers[0])}，${vs(r.newUsers[0], r.newUsers[1])}，還沒加入教會 ${num(r.noChurch)}`,
    `全部使用者 ${num(r.users[0])}、全部教會（不含停用）${num(r.churches[0])}、這週改過服事表的教會 ${num(r.editing[0])}`,
    `新教會 ${num(r.fresh.count)} 間：有第二個人加入 ${r.fresh.invited}、排了服事表 ${r.fresh.planned}、10 人以上 ${r.fresh.tenPlus}`,
    r.heardFrom.length ? `從哪裡知道我們（這週／全部）：${r.heardFrom.map((h) => `${h.label} ${num(h.fresh)}／${num(h.all)}`).join('、')}` : '',
    r.ga ? `打開 App 的人 ${num(r.ga.active[0])}，${vs(r.ga.active[0], r.ga.active[1])}` : '',
    r.ga?.site ? `官網訪客 ${num(r.ga.site.visitors[0])}，${vs(...r.ga.site.visitors)}` : '',
    r.gsc ? `Google 搜尋：點擊 ${num(r.gsc.now.clicks)}、曝光 ${num(r.gsc.now.impressions)}` : '',
    u?.stopped.length ? `上週有人打開 App、這週沒有：${u.stopped.map((c) => c.name).join('、')}` : '',
    !u && r.quiet.length ? `上週改過服事表、這週沒改：${r.quiet.map((c) => c.name).join('、')}` : '',
    r.funding ? `${Number(r.funding.month.slice(5))}月的支持 NT$${num(r.funding.received)}／雲端費用 NT$${num(r.funding.target)}` : '',
  ].filter((l) => l !== '').join('\n');

  return { subject: `馬大別忙週報 ${range}：本週有效使用的同工 ${num(h.people[0])} 位`, html, text };
}

// ---------------------------------------------------------------- send

export interface Resend {
  apiKey: string;
  from: string;
  to: string;
}

export async function sendWeeklyReport(d: WeeklyReportDeps & { resend: Resend }) {
  const mail = weeklyMail(await collectWeeklyReport(d));
  const res = await d.fetch('https://api.resend.com/emails', {
    method: 'POST',
    headers: { Authorization: `Bearer ${d.resend.apiKey}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ from: d.resend.from, to: [d.resend.to], subject: mail.subject, html: mail.html, text: mail.text }),
  });
  if (!res.ok) throw new Error(`Resend: ${res.status} ${await res.text()}`);
  return mail;
}
