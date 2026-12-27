// Records the website's videos (landing/media/<language>/<clip>.mp4 and a
// .jpg of its first frame): short clips of the showcase demo, a church
// settled in, at iPhone size, each a few taps with a dot where the finger
// goes. A clip that calls still() also leaves <clip>-still.jpg, a
// screenshot of that moment, for the pages that show a picture instead;
// still(name) leaves <name>.jpg. A clip of pictures only (stills: true)
// makes no video.
//
//   cd app && flutter build web --wasm --dart-define=MARTHA_ENV=demo \
//     --dart-define=DEMO_SHOWCASE=true --dart-define=E2E=true \
//     --dart-define=DEMO_NO_REFRESH=true -o build/web-showcase
//   cd tools/e2e && node record.mjs ../../app/build/web-showcase ../../landing/media [--only=plan,swap] [--lang=en] [--stills] [--new-user=../../app/build/web-new]
//
// The clips of a church just made (newUser: true) need --new-user, a build
// with --dart-define=DEMO_NEW_USER=true instead of DEMO_SHOWCASE; they are
// left out without it. Build both with
// --dart-define=WEB_ORIGIN=https://marthasit.com, so the links shown are
// the website's.
//
// With --stills, only the stills are taken; the videos stay as they are.
// The browser's clock is at demo-today (a clip's `day`: that day of its
// month), so the pictures come out the same whichever day they are taken.
//
// Each clip finds what it taps by what the app says, in the language it
// records (the app's ARB files), and the demo church's own words by their
// place, so one script records every language.
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { chromium } from 'playwright';
import { DEMO_NOW } from './demo-today.mjs';

const [webdir, outdir, ...flags] = process.argv.slice(2);
const flag = (name) => flags.find((f) => f.startsWith(`--${name}=`))?.split('=')[1]?.split(',');
const arbDir = path.join(path.dirname(new URL(import.meta.url).pathname), '../../app/lib/l10n');

/** The website's languages: the browser's locale, the app's strings. */
const LANGUAGES = {
  'zh-Hant': { locale: 'zh-TW', arb: 'app_zh.arb' },
  'zh-Hans': { locale: 'zh-CN', arb: 'app_zh_Hans.arb' },
  en: { locale: 'en-US', arb: 'app_en.arb' },
  ja: { locale: 'ja-JP', arb: 'app_ja.arb' },
  ko: { locale: 'ko-KR', arb: 'app_ko.arb' },
};

const newUserDir = flag('new-user')?.[0];
const types = { '.js': 'text/javascript', '.mjs': 'text/javascript', '.html': 'text/html', '.json': 'application/json', '.wasm': 'application/wasm', '.css': 'text/css', '.png': 'image/png', '.otf': 'font/otf', '.ttf': 'font/ttf' };
/** Serves the web build in [dir], every path the app's own. */
async function serve(dir) {
  const server = http.createServer((req, res) => {
    let file = path.join(dir, decodeURIComponent(req.url.split('?')[0]));
    if (!fs.existsSync(file) || fs.statSync(file).isDirectory()) file = path.join(dir, 'index.html');
    res.writeHead(200, { 'content-type': types[path.extname(file)] ?? 'application/octet-stream' });
    fs.createReadStream(file).pipe(res);
  });
  await new Promise((r) => server.listen(0, r));
  return { server, base: `http://localhost:${server.address().port}` };
}
const servers = { showcase: await serve(webdir), ...(newUserDir && { newUser: await serve(newUserDir) }) };

// A dot where the finger touches, drawn over the app (which ignores it).
const FINGER = () => {
  addEventListener('DOMContentLoaded', () => {
    const dot = document.createElement('div');
    dot.id = 'finger';
    dot.style.cssText = 'position:fixed;z-index:99999;pointer-events:none;width:44px;height:44px;margin:-22px 0 0 -22px;border-radius:50%;background:rgba(120,120,128,.35);border:2px solid rgba(255,255,255,.9);box-shadow:0 1px 6px rgba(0,0,0,.25);opacity:0;transform:scale(.6);transition:opacity .15s,transform .15s';
    document.body.appendChild(dot);
  });
};

/** One language's session: taps, waits and the app's words; still() is saved to [stillPath], still(name) beside it. */
function session(page, words, stillPath) {
  const t = (key) => {
    const s = words[key];
    if (typeof s !== 'string') throw new Error(`no string ${key}`);
    return s;
  };
  const finger = (x, y, down) =>
    page.evaluate(([x, y, down]) => {
      const dot = document.getElementById('finger');
      dot.style.left = `${x}px`;
      dot.style.top = `${y}px`;
      dot.style.opacity = down ? '1' : '0';
      dot.style.transform = down ? 'scale(1)' : 'scale(.6)';
    }, [x, y, down]);
  const center = async (locator) => {
    await locator.waitFor({ state: 'attached' });
    const box = await locator.boundingBox();
    if (!box) throw new Error(`not on screen: ${locator}`);
    return [box.x + box.width / 2, box.y + box.height / 2];
  };
  const wait = (ms) => page.waitForTimeout(ms);
  const escape = (text) => text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const named = (name, role) =>
    page.getByRole(role, { name: name.startsWith('^') ? new RegExp(`^${escape(name.slice(1))}`) : name, exact: true });
  const still = async (name) => {
    if (!stillPath) return;
    // Nothing hovered or pressed in the picture.
    await page.mouse.move(1, 1);
    await page.waitForTimeout(400);
    await page.screenshot({ path: name ? path.join(path.dirname(stillPath), `${name}.jpg`) : stillPath, type: 'jpeg', quality: 85 });
  };
  return {
    page,
    t,
    wait,
    still,
    /** Flutter's accessibility node named [name] (a prefix with `^`). */
    node: (name, role = 'button') => named(name, role).first(),
    nodes: (prefix, role = 'button') => named(`^${prefix}`, role),
    /** Taps [target], a node or [x, y]; [dy] moves it down (up when negative). */
    async tap(target, { hold = 120, dy = 0 } = {}) {
      const [x, y0] = Array.isArray(target) ? target : await center(target);
      const y = y0 + dy;
      await page.mouse.move(x, y);
      await finger(x, y, true);
      await wait(180);
      await page.mouse.down();
      await wait(hold);
      await page.mouse.up();
      await wait(120);
      await finger(x, y, false);
    },
    async drag(from, to, { hold = 600, steps = 24 } = {}) {
      const [x0, y0] = await center(from);
      const [x1, y1] = await center(to);
      await page.mouse.move(x0, y0);
      await finger(x0, y0, true);
      await page.mouse.down();
      await wait(hold);
      for (let i = 1; i <= steps; i++) {
        const x = x0 + ((x1 - x0) * i) / steps;
        const y = y0 + ((y1 - y0) * i) / steps;
        await page.mouse.move(x, y);
        await finger(x, y, true);
        await wait(25);
      }
      await wait(200);
      await page.mouse.up();
      await finger(x1, y1, false);
    },
    async type(text) {
      await page.keyboard.type(text, { delay: 90 });
    },
    /** What the accessibility tree has now, to write a clip with RECORD_DEBUG=1. */
    async dump() {
      const names = await page.evaluate(() => [...document.querySelectorAll('flt-semantics[role]')].filter((e) => !e.querySelector('flt-semantics')).map((e) => `${e.getAttribute('role')}|${e.textContent.replace(/\n/g, ' ')}`));
      console.log(names.join('\n'));
    },
    async scroll(dy, at = [196, 500], dx = 0) {
      await page.mouse.move(...at);
      await page.mouse.wheel(dx, dy);
      await wait(500);
    },
  };
}

/**
 * Records [page] at the phone's pixels (Playwright's own video is at CSS
 * pixels, too blurry for text) into JPEG frames in [dir]; stop() returns
 * an ffmpeg concat list, each frame shown until the next.
 */
async function screencast(page, dir) {
  fs.mkdirSync(dir, { recursive: true });
  const cdp = await page.context().newCDPSession(page);
  const frames = [];
  cdp.on('Page.screencastFrame', ({ data, metadata, sessionId }) => {
    const file = path.join(dir, `${String(frames.length).padStart(5, '0')}.jpg`);
    fs.writeFileSync(file, Buffer.from(data, 'base64'));
    frames.push({ file, at: metadata.timestamp });
    cdp.send('Page.screencastFrameAck', { sessionId }).catch(() => {});
  });
  await cdp.send('Page.startScreencast', { format: 'jpeg', quality: 92, maxWidth: 786, maxHeight: 1704 });
  return {
    async stop() {
      await page.waitForTimeout(300);
      const end = Date.now() / 1000;
      await cdp.send('Page.stopScreencast');
      const lines = frames.map((f, i) => `file '${f.file}'\nduration ${((frames[i + 1]?.at ?? end) - f.at).toFixed(3)}`);
      // The concat demuxer takes the last file's duration only if it is listed again.
      lines.push(`file '${frames.at(-1).file}'`);
      const list = path.join(dir, 'frames.txt');
      fs.writeFileSync(list, lines.join('\n'));
      return list;
    },
  };
}

/**
 * A 司會 for each week of the month not arranged yet: all after the first
 * two, with the clock at the 1st.
 */
async function fillWeeks(s, duties) {
  const cells = s.nodes(`${duties[0]}, `);
  // A fifth column is not built until the table is scrolled to it (English's
  // columns are wider).
  await s.scroll(0, [300, 500], 400);
  for (let week = 2; week < (await cells.count()); week++) {
    await s.tap(cells.nth(week));
    await s.wait(900);
    // The picker's buttons: the scrim, 關閉, 編輯 and 完成, then the people.
    await s.tap(s.nodes('').nth(4 + week));
    await s.wait(900);
  }
  await s.scroll(0, [300, 500], -400);
}

/** The nearest of my days on 首頁: the first row naming a service (人數統計's reminder and the church's link are buttons too). */
async function openNextServing(s, services) {
  await s.tap(s.nodes('').filter({ hasText: new RegExp(services.slice(0, 2).join('|')) }).first());
}

/** 安排服事's ⋯ (its name is Flutter's, not the app's: tapped where it is), then its [item]. */
async function openMenu(s, item) {
  await s.tap([317, 28]);
  await s.wait(900);
  await s.tap(s.page.getByRole('menuitem', { name: item }).first());
}

/** The clips: where each starts and what it does. */
const CLIPS = {
  // 同工: 首頁 lists what I serve next; one opens its day.
  home: {
    stills: true,
    route: '/home',
    async play(s, { services }) {
      await s.wait(1500);
      await s.still();
      await openNextServing(s, services);
      await s.wait(2500);
    },
  },
  // 安排服事: the weeks not arranged yet, a 司會 each, then 完成, which tells them.
  plan: {
    day: 1,
    route: '/rosters/plan/sunday',
    async play(s, { duties }) {
      await s.wait(1200);
      await fillWeeks(s, duties);
      await s.still();
      await s.tap(s.node(s.t('done')));
      await s.wait(2200);
    },
  },
  // 安排服事: a 司會 held and dropped on another week trades the two.
  swap: {
    route: '/rosters/plan/sunday',
    async play(s, { duties }) {
      await s.wait(1200);
      await s.drag(s.nodes(`${duties[0]}, `).nth(0), s.nodes(`${duties[0]}, `).nth(1));
      await s.wait(2200);
    },
  },
  // 小組長: a 小組's 同工, ticked on one list: its own at the top, then
  // its service's other 同工; 完成 adds those ticked.
  addStaff: {
    stills: true,
    route: '/me/groups/small/sg2',
    async play(s) {
      await s.wait(1200);
      await s.tap(s.nodes(`${s.t('groupStaff')} `).first());
      await s.wait(1200);
      // The sheet's buttons: the scrim, 關閉, 取消 and 完成, then its 同工
      // (three, ticked), then the service's others.
      for (const person of [8, 10]) {
        await s.tap(s.nodes('').nth(person));
        await s.wait(700);
      }
      await s.still();
      await s.tap(s.node(s.t('done')));
      await s.wait(1800);
    },
  },
  // 小組長: when the 小組 meets, so 人數統計 knows which days to ask about.
  meets: {
    stills: true,
    route: '/me/groups/small/sg2',
    async play(s) {
      await s.wait(1200);
      await s.tap(s.nodes(s.t('smallGroupMeets')).first());
      await s.wait(1000);
      // The sheet's buttons: the scrim, 關閉, 取消, 儲存, 每週, 隔週, 每月, then Monday to Sunday.
      await s.tap(s.nodes('').nth(10));
      await s.wait(600);
      await s.still();
      await s.tap(s.node(s.t('save')));
      await s.wait(1800);
    },
  },
  // 小組長: the last meeting's 人數, on the 小組's 人數 page (#95).
  attendance: {
    stills: true,
    route: '/me/groups/small/sg1/attendance',
    async play(s) {
      await s.wait(1200);
      await s.tap(s.nodes('').filter({ hasText: s.t('attendanceMissing') }).first());
      await s.wait(1000);
      await s.type('9');
      await s.wait(500);
      await s.tap(s.node(s.t('save')));
      await s.wait(1800);
      await s.still();
    },
  },
  // 管理員: an invite link for the 同工 group chat.
  invite: {
    stills: true,
    route: '/me/invites',
    async play(s) {
      await s.wait(1200);
      await s.tap(s.node(s.t('inviteCreate')));
      await s.wait(2500);
      await s.still();
    },
  },
  // 行事曆: the church's Google Calendar, its events in one month.
  calendar: {
    stills: true,
    route: '/calendar',
    async play(s) {
      await s.wait(2500);
      await s.still();
    },
  },
  // 管理員: the church moved from self-host. Any file reads as the demo's
  // preview (app/lib/data/memory/demo_data.dart); the uploader is picked
  // already, by their email.
  move: {
    route: '/welcome/move',
    async play(s, { otherChurch }) {
      await s.wait(1200);
      s.page.once('filechooser', (chooser) =>
        chooser.setFiles({ name: 'move.json', mimeType: 'application/json', buffer: Buffer.from('{"format":"church-staff-pwa-move"}') }),
      );
      await s.tap(s.node(s.t('movePickFile')));
      await s.wait(2000);
      await s.still();
      await s.tap(s.node(s.t('churchName'), 'textbox'));
      await s.wait(400);
      await s.type(otherChurch);
      await s.wait(600);
      await s.tap(s.node(s.t('moveCreate')));
      await s.wait(2500);
    },
  },
  // 管理員, a church just made: 開始使用 on 首頁, and the pages its steps
  // open, for the getting-started guide.
  start: {
    newUser: true,
    stills: true,
    route: '/',
    async play(s, { church, admin, typed, duties }) {
      const row = (title) => s.page.getByRole('button').filter({ hasText: title }).first();
      const before = (key) => s.t(key).split('{')[0];
      await s.wait(1000);
      // The demo's newcomer is asked first about a church moved from
      // self-host, until they say no on this browser.
      const decline = s.node(s.t('claimDecline'));
      if (await decline.count()) {
        await s.tap(decline);
        await s.wait(1000);
      }
      await s.tap(s.node(s.t('createChurch')));
      await s.wait(1000);
      await s.tap(s.node(s.t('churchName'), 'textbox'));
      await s.type(church);
      await s.tap(s.node(s.t('yourName'), 'textbox'));
      await s.page.keyboard.press('ControlOrMeta+a');
      await s.type(admin);
      await s.tap(s.node(s.t('create')));
      await s.wait(2500);
      await s.still('start-home');
      // 設定聚會, then its one service, as a church starts with it.
      await s.tap(row(s.t('gettingStartedServices')));
      await s.wait(1200);
      await s.tap(s.page.getByRole('button').nth(1));
      await s.wait(1200);
      // Its 服事項目, a page of their own (2026-11-23).
      await s.tap(row(s.t('templateDuties')));
      await s.wait(1200);
      await s.still('start-service');
      await s.page.goBack();
      await s.wait(1200);
      await s.page.goBack();
      await s.wait(1200);
      await s.tap(s.nodes(before('gettingStartedNext')).first());
      await s.wait(1500);
      // 安排服事表: someone not joined yet, typed in the picker.
      await s.tap(s.node(s.t('planWeeksAction')));
      await s.wait(1500);
      await s.tap(s.nodes(`${duties[0]}, `).first());
      await s.wait(1000);
      await s.tap(s.node(s.t('pickerSearchHint'), 'textbox'));
      await s.type(typed);
      await s.wait(800);
      await s.still('start-arrange');
      await s.tap(s.nodes(before('pickerAddStaff')).first());
      await s.wait(1000);
      await s.tap(s.node(s.t('done')));
      await s.wait(1500);
      // 首頁 is the tab bar's first; the tabs are not buttons to Flutter's accessibility tree.
      await s.tap([49, 820]);
      await s.wait(1500);
      await s.tap(row(s.t('inviteMembers')));
      await s.wait(1200);
      await s.tap(s.node(s.t('inviteCreate')));
      await s.wait(2500);
      await s.still('start-invite');
    },
  },
  // 通知: what to be told, from 設定.
  notifications: {
    stills: true,
    route: '/me',
    async play(s) {
      await s.wait(1000);
      await s.tap(s.node(s.t('notifications')));
      await s.wait(1300);
      // 哪一天提醒: 服事前 N 天, the row under 每週一, ticked too. Its
      // number is a text field, so the row is tapped at its right.
      const box = await s.node(`^${s.t('notifReminderWeekly')}`).boundingBox();
      await s.tap([box.x + box.width - 60, box.y + box.height * 1.5]);
      await s.wait(1800);
      await s.still();
    },
  },
  // 同工: a day I serve on, opened from 首頁, with 我不行 beside my duty.
  staffDay: {
    stills: true,
    route: '/home',
    async play(s, { services }) {
      await s.wait(1500);
      // Not today's, which may be over: demo-today is a Monday, with none.
      await openNextServing(s, services);
      await s.wait(2500);
      await s.still('staff-day');
    },
  },
  // 同工: 不能服事的日子, a day and a few more marked. None I serve on: tapping
  // one of those asks to find a cover instead of marking it.
  staffUnavailable: {
    stills: true,
    route: '/me/unavailable',
    async play(s) {
      await s.wait(1500);
      // The buttons: 返回, 上個月, 下個月, then this month's days from today.
      const day = (after) => s.nodes('').nth(3 + after);
      // A Sunday past the two weeks the demo has arranged, then next week's
      // Tuesday to Thursday, free (demo-today is a Monday).
      await s.tap(day(20));
      await s.wait(800);
      await s.drag(day(8), day(10), { hold: 150 });
      await s.wait(1500);
      await s.still('staff-unavailable');
    },
  },
  // 行事曆: an event that has not ended, opened, with 安排服事 on it. The
  // demo's events are on days of this month up to the 28th: the clock is
  // at the 20th, before the last.
  calendarEvent: {
    stills: true,
    day: 20,
    route: '/calendar',
    async play(s, { choirPractice }) {
      await s.wait(2500);
      // The list under the month; its day on the month bears the name too.
      await s.tap(s.page.getByRole('button').filter({ hasText: choirPractice }).last());
      await s.wait(1500);
      await s.still('calendar-event');
    },
  },
  // 身分: 新增身分 for someone with none, 管理員, 牧者 and 行政.
  rolesAdd: {
    stills: true,
    route: '/me/members/m132',
    async play(s) {
      await s.wait(1500);
      // 新增身分 is not in the web build's accessibility tree; it is the
      // first row, under 身分.
      await s.tap([196, 120]);
      await s.wait(1200);
      await s.still('roles-add');
    },
  },
  // 身分: a duty's page, its 負責人 assigned there (2026-11-23).
  rolesLead: {
    stills: true,
    route: ({ duties }) => `/me/groups/duty?service=sunday&name=${encodeURIComponent(duties[5])}`,
    async play(s) {
      await s.wait(1500);
      await s.still('roles-duty-lead');
    },
  },
  // 串接其他系統, for the webhook guide: the demo's, set up, its secret
  // shown, a test sent, 重設密鑰 asked; then stopped and set up again,
  // the URL typed.
  webhook: {
    stills: true,
    route: '/me/webhook',
    async play(s) {
      await s.wait(1500);
      await s.tap(s.node(s.t('webhookSecretShow')));
      await s.wait(1200);
      await s.still('webhook-secret');
      await s.tap(s.node(s.t('webhookSecretHide')));
      await s.wait(600);
      // Its row is behind the tab bar till scrolled up (tapped there, English
      // went to 行事曆).
      await s.scroll(300);
      await s.tap(s.node(`^${s.t('webhookTest')}`));
      await s.wait(900);
      await s.still('webhook-test');
      await s.wait(2500);
      // 重設密鑰 is not in the web build's accessibility tree; it is the
      // row under 簽章密鑰.
      const show = await s.node(s.t('webhookSecretShow')).boundingBox();
      await s.tap([120, show.y + show.height / 2 + 56]);
      await s.wait(1000);
      await s.still('webhook-rotate');
      await s.tap(s.node(s.t('cancel')));
      await s.wait(800);
      // At the foot of the page, out of sight until scrolled to.
      await s.scroll(3000);
      await s.tap(s.node(s.t('webhookOff')));
      await s.wait(1000);
      await s.tap(s.node(s.t('webhookOffAction')));
      await s.wait(1500);
      // Back on 設定; 串接其他系統 is near the foot of 教會資訊.
      await s.tap(s.node(`^${s.t('churchInfo')}`));
      await s.wait(1500);
      await s.scroll(1500);
      await s.wait(800);
      await s.still('webhook-row');
      await s.tap(s.node(`^${s.t('webhook')}`));
      await s.wait(1500);
      await s.tap(s.node(s.t('webhookUrl'), 'textbox'));
      await s.page.keyboard.press('ControlOrMeta+a');
      await s.type('https://n8n.example.org/webhook/martha');
      // Off the field, showing the URL from its start.
      await s.page.keyboard.press('Home');
      await s.wait(300);
      await s.tap([196, 700]);
      await s.wait(600);
      await s.still('webhook-setup');
    },
  },
  // 分享圖片, for the LINE group guide: a month shared once, two people
  // changed, then shared again, their names marked. The clock is at the
  // 1st, so the whole month is ahead.
  share: {
    stills: true,
    day: 1,
    route: '/rosters/plan/sunday',
    async play(s, { duties }) {
      await s.wait(1500);
      await fillWeeks(s, duties);
      await openMenu(s, s.t('shareRosterTitle'));
      await s.wait(2000);
      await s.tap(s.node(s.t('share')));
      await s.wait(2500);
      await s.tap(s.node(s.t('done')));
      await s.wait(1000);
      // 司會 of the first week and 鼓 of the second, someone else each.
      for (const [duty, week, person] of [[duties[0], 0, 6], [duties[3], 1, 6]]) {
        await s.tap(s.nodes(`${duty}, `).nth(week));
        await s.wait(900);
        await s.tap(s.nodes('').nth(person));
        await s.wait(900);
      }
      await openMenu(s, s.t('shareRosterTitle'));
      await s.wait(2500);
      await s.still();
    },
  },
  // 排了幾次, for the serving schedule guide.
  load: {
    stills: true,
    day: 1,
    route: '/rosters/plan/sunday',
    async play(s, { duties }) {
      await s.wait(1500);
      await fillWeeks(s, duties);
      await openMenu(s, s.t('serveCountsTitle'));
      await s.wait(1500);
      await s.still();
    },
  },
  // 照片匯入: a table pasted under 進階 (the demo reads no photo), its names to confirm, then one of them.
  importNames: {
    stills: true,
    route: '/rosters/import/sunday',
    async play(s, { duties, importNames }) {
      await s.wait(1500);
      await s.tap(s.node(s.t('importAdvanced')));
      await s.wait(1000);
      // A Sunday after the demo's arranged weeks.
      const day = new Date(DEMO_NOW);
      day.setDate(day.getDate() + 21 + ((7 - day.getDay()) % 7));
      const sunday = (week) => {
        const d = new Date(day.getFullYear(), day.getMonth(), day.getDate() + 7 * week);
        return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
      };
      // Two Sundays, the second duty empty on the first of them, to show 照片上空白的服事項目.
      const [close, ...unknown] = importNames;
      const table = [
        { date: sunday(0), duties: [{ role: duties[0], people: [close, unknown[0]] }, { role: duties[5], people: [] }] },
        { date: sunday(1), duties: [{ role: duties[0], people: [unknown[1]] }, { role: duties[5], people: [close] }] },
      ];
      await s.tap(s.page.getByRole('textbox').last());
      await s.page.keyboard.insertText(JSON.stringify(table));
      await s.wait(500);
      await s.tap(s.node(s.t('importPreview')));
      await s.wait(2000);
      if (process.env.RECORD_DEBUG) await s.dump();
      await s.still('import-names');
      // The row, at its name: the button on it (選林豪佳) would match him right away.
      const pick = await s.page.getByRole('button', { name: new RegExp(close) }).first().boundingBox();
      await s.tap([60, pick.y + pick.height / 2]);
      await s.wait(1200);
      await s.still('import-who');
    },
  },
};

const only = flag('only');
const stillsOnly = flags.includes('--stills');
const languages = flag('lang') ?? Object.keys(LANGUAGES);
// Headless Chromium sends its screencast at CSS pixels unless the scale is forced too.
const browser = await chromium.launch({ args: ['--enable-unsafe-swiftshader', '--use-angle=swiftshader', '--force-device-scale-factor=2'] });
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'martha-record-'));

/** The church a move makes, in each language: demo_data.dart's otherChurch, which the showcase does not have. */
const OTHER_CHURCH = { 'zh-Hant': '活水教會', 'zh-Hans': '活水教会', en: 'Living Water Church', ja: '生ける水教会', ko: '생수교회' };

/** The demo church's duties in each language (app/lib/data/memory/demo_data.dart), for finding cells. */
const DUTIES = {
  'zh-Hant': ['司會', '敬拜主領', '司琴', '鼓', '音控', '投影', '招待', '奉獻'],
  'zh-Hans': ['领会', '敬拜主领', '司琴', '鼓手', '音控', '投影', '招待', '奉献'],
  en: ['Host', 'Worship Leader', 'Piano', 'Drums', 'Sound', 'Slides', 'Usher', 'Offering'],
  ja: ['司会', '賛美リード', '奏楽', 'ドラム', '音響', 'スライド', '受付', '献金'],
  ko: ['사회', '찬양 인도', '반주', '드럼', '음향', '자막', '안내', '헌금'],
};

/** The demo church's services in each language (demo_data.dart), for finding my days. */
const SERVICES = {
  'zh-Hant': ['主日崇拜', '青年崇拜'],
  'zh-Hans': ['主日崇拜', '青年崇拜'],
  en: ['Sunday Service', 'Youth Service'],
  ja: ['主日礼拝', '青年礼拝'],
  ko: ['주일예배', '청년예배'],
};

/** A church just made, in each language: its name, the admin's, and someone typed in before joining. */
const START = {
  'zh-Hant': { church: '以琳教會', admin: '林思恩', typed: '王以撒' },
  'zh-Hans': { church: '以琳教会', admin: '林思恩', typed: '王以撒' },
  en: { church: 'Elim Church', admin: 'Grace Lin', typed: 'Isaac Wang' },
  ja: { church: 'エリム教会', admin: '林 恵', typed: '王 イサク' },
  ko: { church: '엘림교회', admin: '임은혜', typed: '왕이삭' },
};

/** The demo's last calendar event, which has not ended (demo_data.dart's calendar). */
const CHOIR = { 'zh-Hant': '詩班練唱', 'zh-Hans': '诗班练唱', en: 'Choir Practice', ja: '聖歌隊練習', ko: '찬양 연습' };

/** Names on a pasted table: m1's name (demo_data.dart) one character off, then two nobody has. */
const IMPORT_NAMES = { 'zh-Hant': ['林豪嘉', '小芳', 'Amy'], 'zh-Hans': ['林豪嘉', '小芳', 'Amy'], en: ['Daniel Chan', 'Becky', 'Tom'], ja: ['鈴木 大介', 'みき', 'Amy'], ko: ['이서영', '민지', 'Amy'] };

let failed = false;
for (const language of languages) {
  const words = JSON.parse(fs.readFileSync(path.join(arbDir, LANGUAGES[language].arb), 'utf8'));
  for (const [name, clip] of Object.entries(CLIPS)) {
    if (only && !only.includes(name)) continue;
    const served = clip.newUser ? servers.newUser : servers.showcase;
    if (!served) {
      console.log(`${language}/${name}: left out, no --new-user`);
      continue;
    }
    const base = served.base;
    const given = { services: SERVICES[language], duties: DUTIES[language], otherChurch: OTHER_CHURCH[language], choirPractice: CHOIR[language], importNames: IMPORT_NAMES[language], ...START[language] };
    const context = await browser.newContext({
      viewport: { width: 393, height: 852 },
      deviceScaleFactor: 2,
      locale: LANGUAGES[language].locale,
      // 建立邀請連結 copies the link where there is no share sheet.
      permissions: ['clipboard-read', 'clipboard-write'],
    });
    await context.addInitScript(FINGER);
    // The demo church keeps Taiwan's holidays (by its time zone): in other
    // languages its 開國紀念日 shows in English, or as 中华民国, so the
    // calendar's 國定假日 is off there.
    const holidaysOff = () => localStorage.setItem('flutter.calendar_national_holidays', 'false');
    if (language !== 'zh-Hant') await context.addInitScript(holidaysOff);
    // The church's logo is at WEB_ORIGIN, which sends no CORS header: the web
    // build could not draw it (as play-shots.mjs has it).
    await context.route('**/demo-church-logo.png', (r) =>
      r.fulfill({ path: path.join(webdir, 'demo-church-logo.png'), headers: { 'access-control-allow-origin': '*' } }),
    );
    const page = await context.newPage();
    const at = new Date(DEMO_NOW);
    if (clip.day) at.setDate(clip.day);
    await page.clock.setFixedTime(at);
    page.on('pageerror', (e) => console.error(`${language}/${name} pageerror: ${e.message}`));
    // A font file asked for while recording: a character showed as a box
    // until it came.
    let recording = false;
    const lateFonts = [];
    page.on('request', (r) => {
      if (recording && r.url().includes('fonts.gstatic.com')) lateFonts.push(r.url());
    });
    // Played once first, unrecorded, so the font files (Google Fonts) are
    // in the browser's cache for the reload, which the app warms up from
    // before the recording starts. The demo starts afresh on the reload.
    await page.goto(`${base}${typeof clip.route === 'function' ? clip.route(given) : clip.route}`);
    await page.waitForTimeout(4000);
    await clip.play(session(page, words), given).catch(() => {});
    // What the first play left on the device (a claim said no to, a step seen).
    await page.evaluate(() => localStorage.clear());
    await page.goto(`${base}${typeof clip.route === 'function' ? clip.route(given) : clip.route}`);
    await page.waitForTimeout(4000);
    const dir = path.join(outdir, language);
    fs.mkdirSync(dir, { recursive: true });
    const frames = stillsOnly || clip.stills ? null : await screencast(page, path.join(tmp, `${language}-${name}`));
    recording = true;
    try {
      await clip.play(session(page, words, path.join(dir, `${name}-still.jpg`)), given);
      // A picture is taken once the page has settled; only a video shows a box before its font.
      if (lateFonts.length && frames) throw new Error(`fonts fetched while recording: ${lateFonts.join(', ')}`);
    } catch (e) {
      failed = true;
      console.error(`${language}/${name}: ${e.message}`);
      await page.screenshot({ path: path.join(tmp, `${language}-${name}-failed.png`) });
    }
    if (!frames) {
      await context.close();
      continue;
    }
    const list = await frames.stop();
    await context.close();
    const mp4 = path.join(dir, `${name}.mp4`);
    // H.264 for every browser; small enough to play on a phone at once.
    execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', list, '-an', '-vf', 'fps=30,scale=trunc(iw/2)*2:trunc(ih/2)*2', '-c:v', 'libx264', '-preset', 'slow', '-crf', '26', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', mp4]);
    execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-i', mp4, '-frames:v', '1', '-q:v', '4', mp4.replace(/\.mp4$/, '.jpg')]);
    console.log(`${mp4} ${(fs.statSync(mp4).size / 1024).toFixed(0)} KB`);
  }
}
await browser.close();
for (const { server } of Object.values(servers)) server.close();
if (failed) {
  console.error(`failed: screenshots in ${tmp}`);
  process.exit(1);
}
