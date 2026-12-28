import assert from 'node:assert/strict';
import { beforeEach, describe, test } from 'node:test';

import { Timestamp } from 'firebase-admin/firestore';

import { collectWeeklyReport, diffText, lastSunday, sendWeeklyReport, weeklyMail, type Analytics } from '../src/weeklyReport.js';
import { APP_URLS, keeps, pagePath, SITE_LANGUAGES, SITE_URLS } from './gaFilterFixtures.js';
import { clearFirestore, db, deps, fakeFetch, seedChurch, setNow, type SeenRequest } from './support.js';

const ts = (iso: string) => Timestamp.fromDate(new Date(iso));
const READER = 'reader@demo.iam.gserviceaccount.com';
const analytics: Analytics = {
  accessToken: async () => 'runtime-token',
  reader: READER,
  ga4Property: '42',
  gscSite: 'sc-domain:example.com',
  project: 'demo-martha',
};

// Monday 23 November: the week is 16–22 November, the one before 9–15.
beforeEach(async () => {
  await clearFirestore();
  setNow(new Date('2026-11-23T09:00:00+08:00'));
  for (const [uid, at] of Object.entries({
    old: '2026-10-01T10:00:00+08:00',
    lastWeek: '2026-11-10T10:00:00+08:00',
    mon: '2026-11-16T00:30:00+08:00',
    fri1: '2026-11-20T12:00:00+08:00',
    fri2: '2026-11-20T23:59:00+08:00',
    today: '2026-11-23T08:00:00+08:00', // after the week: not counted
  })) await db.doc(`users/${uid}`).set({ name: uid, createdAt: ts(at) });

  await seedChurch('new', { mon: 'admin', fri1: 'member' }, { name: '新的教會', createdAt: ts('2026-11-17T10:00:00+08:00') });
  await seedChurch('quiet', { old: 'admin' }, { name: '停下來的教會', createdAt: ts('2026-10-01T10:00:00+08:00') });
  await seedChurch('synced', { lastWeek: 'admin' }, { name: '只有同步', createdAt: ts('2026-10-01T10:00:00+08:00') });
  await seedChurch('later', { today: 'admin' }, { name: '這週一才建', createdAt: ts('2026-11-23T08:30:00+08:00') });
  await seedChurch('gone', { fri2: 'admin' }, { name: '刪掉的', status: 'deleted', createdAt: ts('2026-11-18T10:00:00+08:00') });
  const roster = (cid: string, id: string, at: string, via: string) =>
    db.doc(`churches/${cid}/rosters/${id}`).set({ updatedAt: ts(at), via });
  await roster('new', 'r1', '2026-11-18T10:00:00+08:00', 'app');
  await roster('new', 'r2', '2026-11-22T23:00:00+08:00', 'plan');
  await roster('quiet', 'r1', '2026-11-12T10:00:00+08:00', 'app');
  await roster('synced', 'r1', '2026-11-19T10:00:00+08:00', 'calendar');
  await roster('new', 'r3', '2026-11-23T08:00:00+08:00', 'app'); // after the week

  await db.doc('stats/2026-11-22').set({ date: '2026-11-22', users_active_7d: 5 });
  await db.doc('stats/2026-11-15').set({ date: '2026-11-15', users_active_7d: 2 });
  await db.doc('ecpayOrders/20261119aaaa').set({ status: 'paid', amount: 300, paidAt: ts('2026-11-19T10:00:00+08:00') });
  await db.doc('ecpayOrders/20261110bbbb').set({ status: 'paid', amount: 100, paidAt: ts('2026-11-10T10:00:00+08:00') });
  await db.doc('platform/funding').set({ month: '2026-11', target: 417, received: 409 });
  await db.doc('fundingPayments/apple_1').set({ store: 'apple', month: '2026-11', amountTwd: 300 });
  await db.doc('fundingPayments/google_2').set({ store: 'google', month: '2026-11', amountTwd: 109 });
  await db.doc('fundingPayments/ecpay_3').set({ store: 'ecpay', month: '2026-10', amountTwd: 24 });
  await db.doc('ecpayOrders/20261120cccc').set({ status: 'pending', amount: 500, createdAt: ts('2026-11-20T10:00:00+08:00') });
});

/** GA4 rows: [dimension values..., date range] -> metric values. */
function gaRows(rows: [string[], number[]][]) {
  return { rows: rows.map(([dims, values]) => ({ dimensionValues: dims.map((value) => ({ value })), metricValues: values.map((v) => ({ value: String(v) })) })) };
}
/** Which first times a query is about: with web_first_open ('any') or GA4's own alone; undefined when it is about something else. */
const firsts = (query: { dimensionFilter?: object }) => {
  const filter = JSON.stringify(query.dimensionFilter ?? {});
  return filter.includes('web_first_open') ? 'any' : filter.includes('first_visit') ? 'own' : undefined;
};
/** Whether a query is about the website. */
const ofSite = (query: { dimensionFilter: Parameters<typeof keeps>[0] }) => keeps(query.dimensionFilter, { platform: 'web', pagePath: '/', eventName: 'get_app' });
function googleRoutes() {
  return {
    [`https://iamcredentials.googleapis.com/v1/projects/-/serviceAccounts/${READER}:generateAccessToken`]: { body: { accessToken: 'reader-token' } },
    'https://analyticsdata.googleapis.com/v1beta/properties/42:runReport': (req: SeenRequest) => {
      const dim = JSON.parse(req.body).dimensions[0]?.name;
      if (ofSite(JSON.parse(req.body))) return { body: {} }; // not counted yet
      if (!dim) return { body: gaRows([[['date_range_0'], [120]], [['date_range_1'], [40]]]) };
      const first = firsts(JSON.parse(req.body));
      if (first) {
        // GA4's users of those events run a little over its new users. This week 4 of the web's were on the website first.
        const more = first === 'any' ? 4 : 0;
        if (dim === 'platform') return { body: gaRows([[['iOS', 'date_range_0'], [33]], [['web', 'date_range_0'], [22 + more]], [['iOS', 'date_range_1'], [6]]]) };
        if (dim === 'countryId') return { body: gaRows([[['TW', 'date_range_0'], [31 + more]], [['HK', 'date_range_0'], [12]]]) };
        return { body: gaRows([[['(direct)', 'date_range_0'], [41]], ...(more ? [[['instagram', 'date_range_0'], [more]] as [string[], number[]]] : [])]) };
      }
      if (dim === 'platform') return { body: gaRows([[['iOS', 'date_range_0'], [70, 30]], [['web', 'date_range_0'], [50, 20]], [['iOS', 'date_range_1'], [30, 5]]]) };
      if (dim === 'eventName') return { body: gaRows([[['church_create', 'date_range_0'], [9]], [['church_create', 'date_range_1'], [2]]]) };
      if (dim === 'customUser:church_id') {
        assert.deepEqual(JSON.parse(req.body).dateRanges.map((r: { startDate: string }) => r.startDate), ['2026-11-16', '2026-11-09', '2026-10-19'], 'this week, last week, 4 weeks before');
        return { body: gaRows([
          [['new', 'date_range_0'], [2]], [['quiet', 'date_range_1'], [1]],
          [['synced', 'date_range_0'], [1]], [['synced', 'date_range_2'], [1]], [['(not set)', 'date_range_0'], [40]],
        ]) };
      }
      if (dim === 'languageCode') {
        assert.deepEqual(JSON.parse(req.body).dateRanges[1], { startDate: '2026-10-26', endDate: '2026-11-22' }, 'the last 4 weeks');
        assert.deepEqual(JSON.parse(req.body).metrics, [{ name: 'activeUsers' }], 'everyone who used it, not only the new');
        return { body: gaRows([
          [['zh-tw', 'date_range_0'], [20]], [['zh-hant-hk', 'date_range_0'], [5]], [['zh-tw', 'date_range_1'], [60]],
          [['zh-cn', 'date_range_1'], [30]], [['en-us', 'date_range_0'], [3]], [['en-gb', 'date_range_1'], [8]],
          [['fr-fr', 'date_range_0'], [1]], [['fr-fr', 'date_range_1'], [4]], [['ja-jp', 'date_range_1'], [2]],
          [['yue-hant-hk', 'date_range_0'], [7]], [['yue-hans-cn', 'date_range_1'], [2]],
          [['(not set)', 'date_range_1'], [1]],
        ]) };
      }
      if (dim === 'countryId') return { body: gaRows([[['TW', 'date_range_0'], [30]], [['HK', 'date_range_0'], [12]], [['(not set)', 'date_range_0'], [1]]]) };
      return { body: gaRows([[['(direct)', 'date_range_0'], [40]], [['m.facebook.com', 'date_range_0'], [3]], [['facebook.com', 'date_range_0'], [2]]]) };
    },
    'https://searchconsole.googleapis.com/webmasters/v3/sites/sc-domain%3Aexample.com/searchAnalytics/query': (req: SeenRequest) => {
      const q = JSON.parse(req.body);
      if (q.dimensions.length) return { body: { rows: [{ keys: ['馬大別忙'], clicks: 20, impressions: 25, ctr: 0.8, position: 1.2 }] } };
      return { body: { rows: [q.startDate === '2026-11-16' ? { clicks: 80, impressions: 130, ctr: 0.62, position: 2.9 } : { clicks: 1, impressions: 10, ctr: 0.1, position: 13 }] } };
    },
  };
}

describe('週報', () => {
  test('a change is the difference, with a percentage once last week is big enough', () => {
    assert.equal(diffText(15, 12), '+3', 'small base: no percentage');
    assert.equal(diffText(3, 5), '−2', 'minus is U+2212');
    assert.equal(diffText(19, 20), '−1（−5%）', '20 is big enough');
    assert.equal(diffText(31, 19), '+12', 'under 20 last week: no percentage');
    assert.equal(diffText(112, 100), '+12（+12%）');
    assert.equal(diffText(1190, 1234), '−44（−4%）');
    assert.equal(diffText(1234, 1190), '+44（+4%）');
    assert.equal(diffText(5, 0), '+5', 'last week 0: the difference only');
    assert.equal(diffText(4, 4), '和上週一樣');
    assert.equal(diffText(4, undefined), '上週沒有資料');
    assert.equal(diffText(undefined, 4), '上週沒有資料');
    assert.equal(diffText(0.0494, 0.0396, { ratio: true }), '+1.0 個百分點', 'a rate: percentage points, no percentage');
    assert.equal(diffText(0.5, 0.5, { ratio: true }), '和上週一樣');
    assert.equal(diffText(3.4, 3.9, { fmt: (n) => n.toFixed(1), plain: true }), '−0.5');
    assert.equal(diffText(3.41, 3.4, { fmt: (n) => n.toFixed(1), plain: true }), '和上週一樣', 'the same once rounded');
  });

  test('a percentage that rounds to nothing is left out', () => {
    assert.equal(diffText(1001, 1000), '+1');
    assert.equal(diffText(999, 1000), '−1');
    assert.equal(diffText(1004, 1000), '+4');
    assert.equal(diffText(1010, 1000), '+10（+1%）');
  });

  const sample = (events: [number, number][], active: [number, number][] = [[1234, 1190]]) => ({
    now: { from: '2026-11-30', to: '2026-12-06' }, before: { from: '2026-11-23', to: '2026-11-29' }, made: '2026-12-07',
    users: [1234, 1190], churches: [120, 99], openedApp: [1234, 1190], newUsers: [1234, 1190],
    help: { people: [9, 7], churches: [4, 3], team: [3, 2], solo: [1, 1], reminded: [5, 4], servedOpened: [6, 5], acts: [] },
    newUsersByDay: Array(14).fill(1),
    fresh: { count: 0, before: 0, invited: 0, planned: 0, tenPlus: 0, biggest: [] },
    heardFrom: [], editing: [1234, 1190], busiest: [], quiet: [], paid: { count: 0, amount: 0 }, noChurch: 77, funding: null, use: null, gsc: null,
    ga: {
      active: [1234, 1190],
      platforms: active.map((a, i) => ({ label: `平台${i}`, active: a, fresh: [5, 3] })),
      events: events.map((count, i) => ({ label: `動作${i}`, count })),
      countries: [], sources: [], languages: [], site: null,
    },
  }) as unknown as Parameters<typeof weeklyMail>[0];
  const eventsCard = (html: string) => html.slice(html.indexOf('各個動作的次數'), html.indexOf('</table>', html.indexOf('各個動作的次數')));
  const slots = (html: string) => [...html.matchAll(/display:inline-block;min-width:(\d+)px;text-align:right/g)].map((m) => Number(m[1]));

  test('a column with a percentage gives every row the same slot, wide enough for the longest', () => {
    const card = eventsCard(weeklyMail(sample([[1234, 1190], [3, 5], [30, 30], [4, 0]])).html);
    const w = slots(card);
    assert.equal(w.length, 4, 'every row has the slot, also those without a percentage');
    assert.equal(new Set(w).size, 1);
    assert.match(card, /\+44<\/span>[^]*（\+4%）/);
    const wide = slots(eventsCard(weeklyMail(sample([[13000, 1000], [3, 5]])).html));
    assert.match(eventsCard(weeklyMail(sample([[13000, 1000], [3, 5]])).html), /（\+1,200%）/);
    assert.ok(wide[0] >= 80, `+1,200% needs more than the usual slot, got ${wide[0]}`);
    assert.equal(new Set(wide).size, 1);
    assert.ok(wide[0] > w[0]);
  });

  test('a column without any percentage has no slot', () => {
    const card = eventsCard(weeklyMail(sample([[3, 5], [4, 4]])).html);
    assert.deepEqual(slots(card), []);
    assert.match(card, />−2<\/span>/);
    assert.match(card, />0<\/span>/);
  });

  test('the mail names the difference, in html and in plain text', () => {
    const mail = weeklyMail(sample([[1234, 1190]]));
    assert.match(mail.html, /比上週 \+44（\+4%）/);
    assert.match(mail.text, /新使用者 1,234，比上週 \+44（\+4%），還沒加入教會 77/);
    assert.match(mail.text, /打開 App 的人 1,234，比上週 \+44（\+4%）/);
    assert.match(mail.html, />打開 App 的人 1,234</);
    assert.match(mail.html, /記錄誰打開 App；拒絕追蹤的人不算。App 的人數包含網頁版，不含官網。/);
    assert.doesNotMatch(mail.html + mail.text, /App 或網站/, 'the website is not in these numbers');
    assert.doesNotMatch(mail.html, /活躍/, '活躍 is easily read as 有效使用');
    assert.doesNotMatch(mail.text, /上週 1,190/);
    const same = weeklyMail({ ...sample([]), newUsers: [5, 5] } as never);
    assert.match(same.text, /新使用者 5，和上週一樣，/);
  });

  test('a lower number is the good one where lower is better', () => {
    const r = sample([]) as never as { gsc: unknown };
    r.gsc = {
      now: { clicks: 10, impressions: 100, ctr: 0.1, position: 3.4 },
      before: { clicks: 10, impressions: 100, ctr: 0.1, position: 3.9 },
      queries: [],
    };
    const html = weeklyMail(r as never).html;
    assert.match(html, /color:#1e7b34;font-size:13px;font-weight:500;white-space:nowrap">比上週 −0\.5</);
  });

  test('the week is the last full Monday to Sunday in Taipei', () => {
    assert.equal(lastSunday(new Date('2026-11-23T09:00:00+08:00')), '2026-11-22');
    assert.equal(lastSunday(new Date('2026-11-22T23:00:00+08:00')), '2026-11-15'); // Sunday itself is not over
    assert.equal(lastSunday(new Date('2026-11-25T12:00:00+08:00')), '2026-11-22');
  });

  test('counts the week from Firestore against the week before', async () => {
    const r = await collectWeeklyReport({ ...deps, analytics: null });
    assert.deepEqual(r.now, { from: '2026-11-16', to: '2026-11-22' });
    assert.deepEqual(r.newUsers, [3, 1]);
    assert.deepEqual(r.newUsersByDay.slice(7), [1, 0, 0, 0, 2, 0, 0]);
    assert.deepEqual(r.users, [5, 2]);
    assert.deepEqual(r.churches, [3, 2], 'active churches by the end of each week; not the deleted one or one made after');
    assert.deepEqual(r.openedApp, [5, 2]);
    assert.deepEqual(r.editing, [1, 1], 'the calendar following Google does not count');
    assert.equal(r.fresh.count, 1);
    assert.deepEqual([r.fresh.invited, r.fresh.planned, r.fresh.tenPlus], [1, 1, 0]);
    assert.deepEqual(r.busiest, [{ name: '新的教會', members: 2, edits: 2, editsBefore: 0 }]);
    assert.deepEqual(r.quiet.map((c) => c.name), ['停下來的教會']);
    assert.deepEqual(r.paid, { count: 1, amount: 300 });
    assert.deepEqual(r.funding, { month: '2026-11', target: 417, received: 409, payments: 2 });
    assert.equal(r.noChurch, 0);
    assert.equal(r.use, null);
    assert.equal(r.ga, null);
    assert.equal(r.gsc, null);
  });

  test('reads GA4 and Search Console as the reader, with a token of its own', async () => {
    const f = fakeFetch(googleRoutes());
    const r = await collectWeeklyReport({ ...deps, fetch: f.fetch, analytics });
    const iam = f.requests.find((q) => q.url.includes('generateAccessToken'))!;
    assert.equal(iam.headers.authorization, 'Bearer runtime-token');
    assert.deepEqual(JSON.parse(iam.body).scope, ['https://www.googleapis.com/auth/analytics.readonly', 'https://www.googleapis.com/auth/webmasters.readonly']);
    for (const q of f.requests.filter((q) => !q.url.includes('generateAccessToken'))) {
      assert.equal(q.headers.authorization, 'Bearer reader-token');
      assert.equal(q.headers['x-goog-user-project'], 'demo-martha');
    }
    assert.deepEqual(r.ga!.active, [120, 40]);
    assert.deepEqual(r.ga!.platforms, [
      { label: 'iOS', active: [70, 30], fresh: [30, 5] },
      { label: 'Android', active: [0, 0], fresh: [0, 0] },
      { label: '網頁', active: [50, 0], fresh: [24, 0] },
    ], 'the web: 20, and the 4 who were on the website first');
    assert.deepEqual(r.ga!.events[0], { label: '建立教會', count: [9, 2] });
    assert.deepEqual(r.ga!.countries, [{ name: '台灣', n: 34 }, { name: '香港', n: 12 }, { name: '其他', n: 1 }]);
    assert.deepEqual(r.ga!.sources, [{ name: '直接開啟', n: 40 }, { name: 'Facebook', n: 5 }, { name: 'Instagram', n: 4 }]);
    assert.deepEqual(r.ga!.languages, [
      { name: '繁體中文', supported: true, n: [32, 60] },
      { name: '簡體中文', supported: true, n: [0, 32] },
      { name: '英文', supported: true, n: [3, 8] },
      { name: '法文', supported: false, n: [1, 4] },
      { name: '日文', supported: true, n: [0, 2] },
      { name: '其他', supported: true, n: [0, 1] },
    ]);
    assert.match(weeklyMail(r).html, /法文<span[^>]*>尚未支援/);
    const u = r.use!;
    assert.deepEqual([u.churches, u.team, u.solo], [[2, 1], [1, 0], [1, 1]], 'a church made after last week is not in last week');
    assert.deepEqual(u.bySize, [
      { label: '1 人', churches: 2, active: 1, opened: 1, members: 1 },
      { label: '2 人', churches: 1, active: 1, opened: 2, members: 2 },
    ]);
    assert.deepEqual(u.secondWeek, { of: 0, back: 0 });
    assert.deepEqual(u.retained, { of: 1, still: 1 });
    assert.deepEqual(u.members, { of: 2, opened: 2 });
    assert.deepEqual(u.top, [{ name: '新的教會', members: 2, opened: 2 }]);
    assert.deepEqual([u.stopped, u.stoppedSolo], [[], 1]);
    const mail = weeklyMail(r);
    assert.equal(mail.subject, '馬大別忙週報 11月16日 – 22日：本週有效使用的同工 0 位');
    assert.match(mail.html, /只有 1 人的教會另有 1 間/);
    assert.match(mail.html, /NT\$409/);
    assert.deepEqual(r.gsc!.now, { clicks: 80, impressions: 130, ctr: 0.62, position: 2.9 });
    assert.equal(r.gsc!.before.clicks, 1);
    assert.deepEqual(r.gsc!.queries, [{ query: '馬大別忙', clicks: 20, impressions: 25, position: 1.2 }]);
  });

  /** The GA4 queries of a report: '<firsts> <dimension>'. */
  async function gaQueries() {
    const f = fakeFetch(googleRoutes());
    await collectWeeklyReport({ ...deps, fetch: f.fetch, analytics });
    return new Map(f.requests.filter((q) => q.url.endsWith(':runReport')).map((q) => {
      const body = JSON.parse(q.body);
      return [`${ofSite(body) ? 'site' : firsts(body) ?? 'all'} ${body.dimensions[0]?.name ?? 'total'}`, body];
    }));
  }
  const FIRSTS = ['platform', 'countryId', 'firstUserSource'];

  test('every GA4 count of app users leaves out visitors of the website, by page address', async () => {
    const queries = await gaQueries();
    assert.equal(SITE_LANGUAGES.length, 9, 'landing/ was read');
    // The key events: the website sends none of them.
    assert.equal(queries.get('all eventName').dimensionFilter.filter.fieldName, 'eventName');
    for (const name of ['all total', 'all platform', 'all countryId', 'all firstUserSource', 'all languageCode', 'all customUser:church_id', ...FIRSTS.flatMap((d) => [`any ${d}`, `own ${d}`])]) {
      const filter = queries.get(name)?.dimensionFilter;
      assert.ok(filter, `${name} has a filter`);
      const eventName = 'first_visit';
      for (const url of SITE_URLS) {
        assert.equal(keeps(filter, { platform: 'web', pagePath: pagePath(url), eventName }), false, `${name}: ${url} is the website`);
      }
      for (const url of APP_URLS) {
        assert.equal(keeps(filter, { platform: 'web', pagePath: pagePath(url), eventName }), true, `${name}: ${url} is the app`);
      }
      assert.equal(keeps(filter, { platform: 'web', pagePath: '', eventName }), true, `${name}: a web event without an address is the app's`);
      // A phone has no web address, whatever GA4 puts there.
      for (const platform of ['iOS', 'Android']) {
        for (const path of ['', '(not set)', '/']) assert.equal(keeps(filter, { platform, pagePath: path, eventName: 'first_open' }), true, `${name}: ${platform} ${path}`);
      }
    }
  });

  test('new users who saw the website first are found by web_first_open, and not counted twice', async () => {
    const queries = await gaQueries();
    for (const dim of FIRSTS) {
      const counted = (name: string, eventName: string) => keeps(queries.get(`${name} ${dim}`).dimensionFilter, { eventName, platform: 'web', pagePath: '/home' });
      for (const name of ['any', 'own']) {
        assert.deepEqual(queries.get(`${name} ${dim}`).metrics, [{ name: 'totalUsers' }], 'people, not events');
        assert.ok(!counted(name, 'page_view'));
      }
      assert.ok(counted('any', 'web_first_open'));
      assert.ok(!counted('own', 'web_first_open'));
    }
  });

  test('while no one has sent web_first_open, new users are as GA4 counts them', async () => {
    const routes = googleRoutes();
    const url = 'https://analyticsdata.googleapis.com/v1beta/properties/42:runReport';
    const run = routes[url] as (req: SeenRequest) => { body: object };
    // Asked with or without it, the same people.
    const f = fakeFetch({ ...routes, [url]: (req: SeenRequest) => run({ ...req, body: req.body.replace('"web_first_open"', '"first_visit"') }) });
    const { ga } = await collectWeeklyReport({ ...deps, fetch: f.fetch, analytics });
    assert.deepEqual(ga!.platforms.map((p) => p.fresh), [[30, 5], [0, 0], [20, 0]]);
    assert.deepEqual(ga!.countries[0], { name: '台灣', n: 30 });
    assert.deepEqual(ga!.sources, [{ name: '直接開啟', n: 40 }, { name: 'Facebook', n: 5 }]);
  });

  describe('the 官網 card', () => {
    const GA_URL = 'https://analyticsdata.googleapis.com/v1beta/properties/42:runReport';
    /** The routes with the website counted [since] a day, and what is asked about it. */
    function siteRoutes({ since = '2026-11-01', storeRegistered = true } = {}) {
      const routes = googleRoutes();
      const app = routes[GA_URL] as (req: SeenRequest) => { body: object };
      const asked: { dimensionFilter: Parameters<typeof keeps>[0]; dimensions: { name: string }[] }[] = [];
      const answer = (req: SeenRequest) => {
        const q = JSON.parse(req.body);
        if (!ofSite(q)) return app(req);
        asked.push(q);
        const dim = q.dimensions[0]?.name;
        if (!dim && q.dateRanges.length === 1) return { body: q.dateRanges[0].endDate >= since ? gaRows([[[], [7]]]) : {} };
        if (!dim) return { body: gaRows([[['date_range_0'], [300]], [['date_range_1'], [250]]]) };
        if (dim === 'sessionSource') return { body: gaRows([[['google', 'date_range_0'], [120]], [['ig', 'date_range_0'], [40]], [['l.instagram.com', 'date_range_0'], [10]], [['google', 'date_range_1'], [90]]]) };
        if (dim === 'eventName') return { body: gaRows([[['get_app', 'date_range_0'], [31]], [['get_app', 'date_range_1'], [20]], [['use_web', 'date_range_0'], [12]]]) };
        if (!storeRegistered) return { status: 400, body: { error: { message: 'Field customEvent:store is not a valid dimension.' } } };
        assert.equal(dim, 'customEvent:store');
        return { body: gaRows([[['appStore', 'date_range_0'], [20]], [['googlePlay', 'date_range_0'], [11]], [['appStore', 'date_range_1'], [20]]]) };
      };
      return { asked, fetch: fakeFetch({ ...routes, [GA_URL]: answer }).fetch };
    }

    test('counts visitors, where from, store buttons and the web app opened, on the website only', async () => {
      const { asked, fetch } = siteRoutes();
      const r = await collectWeeklyReport({ ...deps, fetch, analytics });
      assert.deepEqual(r.ga!.site, {
        visitors: [300, 250],
        sources: [{ name: 'Google 搜尋', n: 120 }, { name: 'Instagram', n: 50 }],
        stores: [{ label: '按 App Store', count: [20, 20] }, { label: '按 Google Play', count: [11, 0] }],
        openedWeb: [12, 0],
      });
      assert.ok(asked.length >= 5);
      for (const { dimensionFilter, dimensions } of asked) {
        for (const url of SITE_URLS) assert.ok(keeps(dimensionFilter, { platform: 'web', pagePath: pagePath(url), eventName: 'get_app' }), `${dimensions[0]?.name}: ${url}`);
        for (const url of APP_URLS) assert.ok(!keeps(dimensionFilter, { platform: 'web', pagePath: pagePath(url), eventName: 'get_app' }), `${dimensions[0]?.name}: ${url}`);
        assert.ok(!keeps(dimensionFilter, { platform: 'iOS', pagePath: '/', eventName: 'get_app' }));
      }
      const mail = weeklyMail(r);
      assert.match(mail.html, />官網訪客 300</);
      assert.match(mail.html, /按 App Store/);
      assert.match(mail.html, /按「開啟網頁版」/);
      assert.match(mail.text, /官網訪客 300，比上週 \+50（\+20%）/);
      assert.deepEqual(r.ga!.active, [120, 40], 'not among the users of the app');
    });

    test('a last week the website was not counted for all of is not compared with', async () => {
      const r = await collectWeeklyReport({ ...deps, fetch: siteRoutes({ since: '2026-11-11' }).fetch, analytics });
      assert.deepEqual(r.ga!.site!.visitors, [300, undefined]);
      assert.deepEqual(r.ga!.site!.openedWeb, [12, undefined]);
      assert.deepEqual(r.ga!.site!.stores.map((s) => s.count[1]), [undefined, undefined]);
      assert.match(weeklyMail(r).text, /官網訪客 300，上週沒有資料/);
    });

    test('until GA4 has the store as a dimension, the buttons are counted together', async () => {
      const r = await collectWeeklyReport({ ...deps, fetch: siteRoutes({ storeRegistered: false }).fetch, analytics });
      assert.deepEqual(r.ga!.site!.stores, [{ label: '按商店按鈕', count: [31, 20] }]);
    });

    test('no visitors, as before the website is counted: no card', async () => {
      const r = await collectWeeklyReport({ ...deps, fetch: fakeFetch(googleRoutes()).fetch, analytics });
      assert.equal(r.ga!.site, null);
      assert.doesNotMatch(weeklyMail(r).html, /官網訪客/);
    });
  });

  test('the mail keeps names escaped', async () => {
    await db.doc('churches/new').update({ name: '<b>新的</b>教會' });
    const mail = weeklyMail(await collectWeeklyReport({ ...deps, analytics: null }));
    assert.equal(mail.subject, '馬大別忙週報 11月16日 – 22日：本週有效使用的同工 0 位');
    assert.match(mail.html, /&lt;b&gt;新的&lt;\/b&gt;教會/);
    assert.doesNotMatch(mail.html, /<svg|display:\s*(flex|grid)/, 'Gmail shows neither');
    assert.doesNotMatch(mail.html, /Google 搜尋|App 與網站/, 'no GA4 or Search Console where they are not read');
    assert.match(mail.text, /停下來的教會/);
  });

  test('counts where churches heard of the app, this week’s new ones and all of them', async () => {
    const said = (cid: string, answer: string) => db.doc(`churches/${cid}`).update({ heardFrom: { answer, at: ts('2026-11-18T10:00:00+08:00') } });
    await said('new', 'chat_group');
    await said('quiet', 'friend');
    await said('synced', 'chat_group');
    await said('gone', 'youtube'); // deleted: not counted
    await said('later', 'other'); // made after the week
    const r = await collectWeeklyReport({ ...deps, analytics: null });
    assert.deepEqual(r.heardFrom, [
      { label: '朋友或其他教會介紹', fresh: 0, all: 1 },
      { label: 'LINE 或 WhatsApp 群組', fresh: 1, all: 2 },
    ]);
    const mail = weeklyMail(r);
    assert.match(mail.html, /從哪裡知道我們/);
    assert.match(mail.html, /LINE 或 WhatsApp 群組/);
    assert.match(mail.text, /從哪裡知道我們（這週／全部）：朋友或其他教會介紹 0／1、LINE 或 WhatsApp 群組 1／2/);
  });

  test('no answers, no card about where they heard', async () => {
    const mail = weeklyMail(await collectWeeklyReport({ ...deps, analytics: null }));
    assert.doesNotMatch(mail.html + mail.text, /從哪裡知道我們/);
  });

  describe('本週有效使用的同工', () => {
    const duty = (role: string, uid: string) => ({ role, people: [uid], uids: { [uid]: uid } });
    const token = { t1: { at: ts('2026-11-01T00:00:00+08:00') } };
    async function seedHelp({ lastWeekRecorded = true, startedOn = '2026-11-01' } = {}) {
      await db.doc('activity/started').set({ on: startedOn });
      await db.doc('users/mon').update({ fcm: token });
      await db.doc('users/fri1').update({ fcm: token });
      await db.doc('churches/new/members/fri1').update({ notificationPrefs: { muted: ['reminder'] } });
      const roster = (cid: string, id: string, dateKey: string, extra: Record<string, unknown>) =>
        db.doc(`churches/${cid}/rosters/${id}`).set({ dateKey, updatedAt: ts('2026-11-01T00:00:00+08:00'), via: 'app', ...extra });
      // this week: mon and fri1 are on the roster; old is on a cancelled one, lastWeek on a 沒有聚會 one
      await roster('new', '2026-11-22_a', '2026-11-22', { duties: [duty('司琴', 'mon'), duty('招待', 'fri1')] });
      await roster('quiet', '2026-11-21_a', '2026-11-21', { duties: [duty('司琴', 'old')], cancelledAt: ts('2026-11-19T00:00:00+08:00') });
      await roster('synced', '2026-11-21_a', '2026-11-21', { duties: [duty('司琴', 'lastWeek')], noService: true });
      // the week before
      await roster('new', '2026-11-15_a', '2026-11-15', { duties: [duty('司琴', 'mon')] });
      const note = (uid: string, at: string) => db.doc(`users/${uid}/notifications/n1`).set({ cid: 'new', kind: 'reminder', at: ts(at) });
      await note('mon', '2026-11-20T10:00:00+08:00');
      await note('fri1', '2026-11-20T10:00:00+08:00'); // muted
      await db.doc('activity/2026-11-16/people/mon').set({ opened: ['2026-11-18'], acts: {} });
      await db.doc('activity/2026-11-16/people/fri1').set({ opened: [], acts: {} }); // serving, never opened
      await db.doc('activity/2026-11-16/people/old').set({ opened: [], acts: { unavailable: ['quiet'] } });
      await db.doc('activity/2026-11-16/people/lastWeek').set({ opened: [], acts: { report: ['synced'], edit: ['synced'] } });
      await db.doc('activity/2026-11-16/people/fri2').set({ opened: [], acts: { swap: ['gone'] } });
      if (lastWeekRecorded) {
        await db.doc('activity/2026-11-09/people/mon').set({ opened: ['2026-11-10'], acts: {} });
        await db.doc('activity/2026-11-09/people/old').set({ opened: [], acts: { edit: ['quiet'] } });
      }
    }

    test('counts people who served and opened, and people who did something', async () => {
      await seedHelp();
      const h = (await collectWeeklyReport({ ...deps, analytics: null })).help;
      assert.deepEqual(h.people, [3, 2], 'mon (served and opened), old, lastWeek; not fri1, who never opened, nor fri2, who acted only in a deleted church');
      assert.deepEqual(h.servedOpened, [1, 1], 'a cancelled or 沒有聚會 roster is no serving');
      assert.deepEqual([h.churches, h.team, h.solo], [[3, 2], [1, 1], [2, 1]], 'churches in use; a deleted one is left out');
      assert.deepEqual(h.reminded, [1, 0], 'fri1 muted reminders; the week before had no reminder');
      assert.deepEqual(
        Object.fromEntries(h.acts.map((a) => [a.action, a.people])),
        { report: [1, 0], unavailable: [1, 0], swap: [0, 0], joinGroup: [0, 0], edit: [1, 1] },
      );
    });

    test('a week before the records began is 沒有資料, never zero', async () => {
      await seedHelp({ lastWeekRecorded: false });
      const r = await collectWeeklyReport({ ...deps, analytics: null });
      assert.equal(r.help.people[0], 3);
      assert.equal(r.help.people[1], undefined);
      assert.equal(r.help.churches[1], undefined);
      assert.equal(r.help.servedOpened[1], undefined);
      assert.equal(r.help.acts[0].people[1], undefined);
      const mail = weeklyMail(r);
      assert.match(mail.html, /上週沒有資料/);
      assert.doesNotMatch(mail.html, /−100%/);
      assert.match(mail.text, /上週沒有資料/);
      assert.match(mail.text, /有人有效使用的教會 3 間，上週沒有資料；其中 2 人以上的 1 間，上週沒有資料/);
    });

    test('a week the records began in the middle of is not a week to compare with', async () => {
      await seedHelp({ startedOn: '2026-11-12' });
      const r = await collectWeeklyReport({ ...deps, analytics: null });
      assert.equal(r.help.people[0], 3);
      assert.equal(r.help.people[1], undefined, 'records began Thursday of last week');
      assert.equal(r.help.reminded[1], 0, 'reminders do not depend on the records');
      await db.doc('activity/started').set({ on: '2026-11-09' });
      assert.equal((await collectWeeklyReport({ ...deps, analytics: null })).help.people[1], 2, 'began Monday: a whole week');
    });

    test('a week the records began in the middle of says so, and reminders are not in the number', async () => {
      await seedHelp({ startedOn: '2026-11-18' });
      const mail = weeklyMail(await collectWeeklyReport({ ...deps, analytics: null }));
      assert.match(mail.html, /11月18日起才有紀錄/);
      assert.match(mail.html, /只收到提醒不算有效使用/);
    });

    test('a person who only did something in a deleted church is not counted', async () => {
      await seedHelp();
      const h = (await collectWeeklyReport({ ...deps, analytics: null })).help;
      assert.equal(h.people[0], 3);
    });

    test('the mail leads with the people the app helped', async () => {
      await seedHelp();
      const mail = weeklyMail(await collectWeeklyReport({ ...deps, analytics: null }));
      assert.equal(mail.subject, '馬大別忙週報 11月16日 – 22日：本週有效使用的同工 3 位');
      assert.match(mail.html, /3<span[^>]*>位本週有效使用的同工/);
      assert.match(mail.html, />有效使用的細項</);
      assert.doesNotMatch(mail.html, /有效使用人數/);
      const definition = '有效使用：這週有排服事又打開 App，或在 App 裡回報聚會人數、填不能服事的日子、找人代或交換、把人加進小組、改服事表或建活動的人，每人只算一次。';
      const at = mail.html.indexOf(definition);
      assert.ok(at > 0 && at < mail.html.indexOf('有效使用的細項'), 'the definition sits under the number, not in the footnote');
      assert.ok(mail.text.includes(definition));
      assert.match(mail.html, /來自 3 間教會：2 人以上的 1 間、只有 1 人的 2 間/);
      assert.doesNotMatch(mail.html, /有同工的|一個人的/, '有同工 reads as every church with people in it');
      assert.match(mail.text, /本週有效使用的同工 3 位，比上週 \+1/);
      assert.match(mail.html, /收到服事提醒的人/);
      assert.match(mail.html, /回報聚會人數的人/);
      assert.match(mail.text, /有人有效使用的教會 3 間，比上週 \+1；其中 2 人以上的 1 間，和上週一樣；只有 1 人的 2 間，比上週 \+1/);
      assert.match(mail.text, /回報聚會人數的人：1 位，/);
    });
  });

  test('sends one mail through Resend', async () => {
    let sent: SeenRequest | undefined;
    const f = fakeFetch({
      'https://api.resend.com/emails': (req) => {
        sent = req;
        return { body: { id: 'm1' } };
      },
    });
    await sendWeeklyReport({ ...deps, fetch: f.fetch, analytics: null, resend: { apiKey: 'k', from: 'r@example.com', to: 'me@example.com' } });
    assert.equal(sent!.headers.authorization, 'Bearer k');
    const body = JSON.parse(sent!.body);
    assert.deepEqual(body.to, ['me@example.com']);
    assert.equal(body.subject, '馬大別忙週報 11月16日 – 22日：本週有效使用的同工 0 位');
    assert.match(body.html, /新教會 1 間/);
  });

  test('a mail Resend refuses fails the run', async () => {
    const f = fakeFetch({ 'https://api.resend.com/emails': { status: 403, body: { message: 'domain not verified' } } });
    await assert.rejects(
      sendWeeklyReport({ ...deps, fetch: f.fetch, analytics: null, resend: { apiKey: 'k', from: 'r@example.com', to: 'me@example.com' } }),
      /Resend: 403/,
    );
  });
});
