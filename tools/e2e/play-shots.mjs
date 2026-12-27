// Google Play's phone screenshots (store/screenshots/<locale>-<n>.png): the
// showcase demo the website's videos use (record.mjs has the build), 360×640
// at 3×, in each language, the same four pages as the App Store and the
// website's homepage.
//
//   cd tools/e2e && node play-shots.mjs ../../app/build/web-showcase ../../store/screenshots [ja-JP,ko-KR]
//
// The build needs --dart-define=DEMO_NO_REFRESH=true: the web's 重新整理
// is not in the Android app. The browser's clock is at demo-today. 首頁
// must show 近期活動 and no 重新整理, or the script fails (it needs macOS
// for the former, and the build's E2E=true for the latter).
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';
import { DEMO_NOW, NEXT_SUNDAY } from './demo-today.mjs';

const [webdir, outdir, only] = process.argv.slice(2);
if (!outdir) throw new Error('usage: node play-shots.mjs <webdir> <outdir> [locales]');
const types = { '.js': 'text/javascript', '.mjs': 'text/javascript', '.html': 'text/html', '.json': 'application/json', '.wasm': 'application/wasm', '.css': 'text/css', '.png': 'image/png', '.otf': 'font/otf', '.ttf': 'font/ttf' };
const server = http.createServer((req, res) => {
  let file = path.join(webdir, decodeURIComponent(req.url.split('?')[0]));
  if (!fs.existsSync(file) || fs.statSync(file).isDirectory()) file = path.join(webdir, 'index.html');
  res.writeHead(200, { 'content-type': types[path.extname(file)] ?? 'application/octet-stream' });
  fs.createReadStream(file).pipe(res);
});
await new Promise((r) => server.listen(0, r));
const base = `http://localhost:${server.address().port}`;

/** Play's locales, as store/<language>.json lists them. */
const LOCALES = only?.split(',') ?? ['zh-TW', 'zh-CN', 'en-US', 'ja-JP', 'ko-KR', 'de-DE', 'es-ES', 'it-IT', 'pt-PT'];
const OCR = fileURLToPath(new URL('./ocr-has.swift', import.meta.url));
const ARB = { 'zh-TW': 'zh', 'zh-CN': 'zh_Hans' };
/** The app's word for [key] in [locale]. */
const words = (locale, key) =>
  JSON.parse(fs.readFileSync(new URL(`../../app/lib/l10n/app_${ARB[locale] ?? locale.split('-')[0]}.arb`, import.meta.url), 'utf8'))[key];
/** 首頁, a 主日崇拜 serving schedule, 行事曆, 安排服事. */
const ROUTES = ['/home', `/rosters/sunday/${NEXT_SUNDAY}`, '/calendar', '/rosters/plan/sunday'];

const browser = await chromium.launch({ args: ['--enable-unsafe-swiftshader', '--use-angle=swiftshader'] });
fs.mkdirSync(outdir, { recursive: true });
for (const locale of LOCALES) {
  for (const [i, route] of ROUTES.entries()) {
    // A desktop browser's user agent: on a phone's, 首頁 asks to be added to the home screen.
    const context = await browser.newContext({ viewport: { width: 360, height: 640 }, deviceScaleFactor: 3, locale });
    // The church's logo is at WEB_ORIGIN when the build has one (record.mjs's
    // does), which sends no CORS header: the web build could not draw it.
    await context.route('**/demo-church-logo.png', (r) =>
      r.fulfill({ path: path.join(webdir, 'demo-church-logo.png'), headers: { 'access-control-allow-origin': '*' } }),
    );
    // The demo church keeps Taiwan's holidays (by its time zone): in other
    // languages its 開國紀念日 shows in English, or as 中华民国, so the
    // calendar's 國定假日 is off there.
    if (locale !== 'zh-TW') await context.addInitScript(() => localStorage.setItem('flutter.calendar_national_holidays', 'false'));
    await context.clock.setFixedTime(DEMO_NOW);
    const page = await context.newPage();
    page.on('pageerror', (e) => console.error(`${locale} ${route}: ${e.message}`));
    // Once to bring the fonts into the cache, then again for the picture,
    // each time until the loading screen (#splash) is gone and the church's
    // names have their fonts (asked for after the first page is drawn).
    for (const settle of [2000, 3000]) {
      await page.goto(base + route);
      await page.waitForSelector('#splash', { state: 'detached', timeout: 120000 });
      await page.waitForLoadState('networkidle', { timeout: 60000 }).catch(() => {});
      await page.waitForTimeout(settle);
    }
    const out = path.join(outdir, `${locale}-${i + 1}.png`);
    await page.screenshot({ path: out });
    console.log(out);
    if (route === '/home') {
      // Read off the picture itself (ocr-has.swift): a section's header is
      // not in the accessibility tree, and it has to be in view.
      try {
        execFileSync('swift', [OCR, out, words(locale, 'homeUpcomingEvents')], { stdio: 'pipe' });
      } catch (e) {
        throw new Error(
          `${out}: 首頁 shows no 「${words(locale, 'homeUpcomingEvents')}」 (no demo calendar event ahead of demo-today?). ` +
            `Read: ${e.stdout}${e.stderr}`,
        );
      }
      // Nothing to find would also be a build without E2E=true.
      if (!(await page.getByRole('button').count())) throw new Error('the build has no --dart-define=E2E=true');
    }
    if (await page.getByRole('button', { name: words(locale, 'refresh'), exact: true }).count()) {
      throw new Error(`${out}: 重新整理 is on the page; build with --dart-define=DEMO_NO_REFRESH=true.`);
    }
    await context.close();
  }
}
await browser.close();
server.close();
