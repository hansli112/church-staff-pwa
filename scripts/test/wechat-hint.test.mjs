import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const html = readFileSync(join(root, 'app/web/index.html'), 'utf8');
const script = /<script>\s*(\/\*martha-wechat\*\/[\s\S]*?)<\/script>/.exec(html)?.[1];

const WECHAT = 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 MicroMessenger/8.0.50(0x18003237) NetType/WIFI Language/zh_CN';
const WECOM = 'Mozilla/5.0 (Linux; Android 13; Pixel 7 Build/TQ3A) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Mobile Safari/537.36 wxwork/4.1.0 MicroMessenger/7.0.1 NetType/WIFI Language/zh';
const SAFARI = 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1';
const CHROME = 'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';
const LINE = 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 Safari Line/13.5.0';

/** Just enough of an element for the script. */
function element(className = '') {
  const el = {
    className, textContent: '', children: [], hidden: true, parent: null,
    appendChild(c) { c.parent = el; el.children.push(c); return c; },
    remove() { if (el.parent) el.parent.children = el.parent.children.filter((c) => c !== el); el.parent = null; },
    querySelector(s) { return el.children.find((c) => `.${c.className}` === s) ?? null; },
    removeAttribute(n) { if (n === 'hidden') el.hidden = false; },
  };
  return el;
}

/** The page as index.html has it, opened in a browser with this agent and language. */
function open(userAgent, language = 'zh-TW') {
  const hint = element();
  hint.appendChild(element('title'));
  hint.appendChild(element('note'));
  const splash = element();
  const body = element();
  body.appendChild(splash);
  const document = {
    documentElement: { lang: 'zh-Hant' },
    getElementById: (id) => (id === 'wechat-open-hint' ? hint : id === 'splash' ? splash : null),
  };
  const window = {};
  runInNewContext(script, { window, document, navigator: { userAgent, language } });
  return { hint, splash, document, window, title: hint.querySelector('.title').textContent, note: hint.querySelector('.note').textContent };
}

test('WeChat and WeCom show the hint, and the app is told not to start', () => {
  assert.ok(script, 'index.html has the script');
  for (const ua of [WECHAT, WECOM]) {
    const p = open(ua);
    assert.equal(p.hint.hidden, false);
    assert.equal(p.splash.parent, null, 'the loading screen is gone');
    assert.equal(p.window.marthaWeChat, true);
  }
});

test('other browsers are left alone', () => {
  for (const ua of [SAFARI, CHROME, LINE]) {
    const p = open(ua);
    assert.equal(p.hint.hidden, true, ua);
    assert.notEqual(p.splash.parent, null);
    assert.notEqual(p.window.marthaWeChat, true);
  }
});

test('the words follow the browser language', () => {
  const t = open(WECHAT, 'zh-TW');
  assert.equal(t.title, '請用瀏覽器開啟');
  assert.equal(t.note, '點右上角 ⋯，選「使用預設瀏覽器開啟」');
  assert.equal(t.document.documentElement.lang, 'zh-Hant');
  for (const lang of ['zh-CN', 'zh-Hans', 'zh-SG']) {
    const s = open(WECHAT, lang);
    assert.equal(s.title, '请用浏览器打开', lang);
    assert.equal(s.note, '点右上角 ⋯，选择「使用默认浏览器打开」', lang);
    assert.equal(s.document.documentElement.lang, 'zh-Hans');
  }
  const e = open(WECHAT, 'en-US');
  assert.equal(e.title, 'Open in your browser');
  assert.equal(e.note, 'Tap ⋯ at the top right, then choose “Open in Default Browser”.');
  assert.equal(open(WECHAT, 'ja-JP').title, 'Open in your browser');
});

test('the page has the hint, hidden, and starts the app through a loader that skips WeChat', () => {
  assert.match(html, /<div id="wechat-open-hint"[^>]*\shidden/);
  assert.doesNotMatch(html, /<script src="flutter_bootstrap\.js"/);
  assert.match(html, /src="flutter_bootstrap\.js"/);
});

test('the 20 s report is not set up on a page that was told not to start', () => {
  const timeout = /<script>\s*(\/\*martha-splash-timeout\*\/[\s\S]*?)<\/script>/.exec(html)[1];
  const timers = [];
  runInNewContext(timeout, {
    window: { marthaWeChat: true, addEventListener() {} },
    document: { getElementById: () => null, documentElement: { lang: 'zh-Hant' } },
    navigator: { userAgent: WECHAT },
    setTimeout(fn, ms) { timers.push({ fn, ms }); return 1; },
    clearTimeout() {}, Error, JSON, String,
  });
  assert.equal(timers.length, 0);
});
