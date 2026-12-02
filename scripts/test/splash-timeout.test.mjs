import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const html = readFileSync(join(root, 'app/web/index.html'), 'utf8');
// The page's own script for it, as the browser runs it.
const script = /<script>\s*(\/\*martha-splash-timeout\*\/[\s\S]*?)<\/script>/.exec(html)?.[1];

/** Just enough of an element for the script. */
function element(className) {
  const el = {
    className, textContent: '', children: [], attributes: {}, listeners: {}, parent: null,
    appendChild(child) { child.parent = el; el.children.push(child); return child; },
    remove() { if (el.parent) el.parent.children = el.parent.children.filter((c) => c !== el); el.parent = null; },
    querySelector(selector) { return el.children.find((c) => `.${c.className}` === selector) ?? null; },
    setAttribute(name, value) { el.attributes[name] = value; },
    addEventListener(name, fn) { el.listeners[name] = fn; },
  };
  return el;
}

/** The loading screen as index.html has it, or as churchPage.ts puts it ([busy] false: no spinner). */
function page({ lang = 'zh-Hant', busy = true, hidden = false, boot = { id: 'a'.repeat(20) } } = {}) {
  const splash = element('splash');
  splash.appendChild(element('title'));
  if (busy) splash.appendChild(element('spin'));
  const note = splash.appendChild(element('note'));
  note.textContent = '載入中…';
  const timers = [];
  const listeners = {};
  const sent = [];
  let reloads = 0;
  let present = true;
  const document = {
    hidden,
    documentElement: { lang },
    getElementById: (id) => (id === 'splash' && present ? splash : null),
    createElement: (tag) => Object.assign(element(''), { tag }),
  };
  const window = {
    marthaBootRelease: boot,
    addEventListener(name, fn) { (listeners[name] ??= []).push(fn); },
    fetch(url, options) { sent.push({ url, options }); return Promise.resolve({ ok: true }); },
  };
  window.window = window;
  runInNewContext(script, {
    window, document,
    navigator: { userAgent: 'Mozilla/5.0 (iPhone) Safari/604.1' },
    location: { reload() { reloads++; } },
    fetch: window.fetch,
    setTimeout(fn, ms) { timers.push({ fn, ms, cleared: false }); return timers.length; },
    clearTimeout(id) { if (timers[id - 1]) timers[id - 1].cleared = true; },
    Error, JSON, String,
  });
  return {
    splash, note, sent, timers,
    get reloads() { return reloads; },
    fire(name, event = {}) { for (const fn of listeners[name] ?? []) fn(event); },
    /** Runs the timers due by then, as the browser would. */
    wait() { for (const t of timers.splice(0)) if (!t.cleared) t.fn(); },
    removeSplash() { present = false; },
    setHidden(value) { document.hidden = value; },
  };
}

test('a page that never draws stops its spinner after 20 s and offers to reload', () => {
  assert.ok(script, 'index.html has the script');
  const p = page();
  assert.equal(p.timers[0].ms, 20000, 'counted from the start, not from the first frame');
  p.wait();
  assert.equal(p.splash.querySelector('.spin'), null);
  assert.equal(p.note.textContent, '載入失敗');
  const button = p.splash.children.find((c) => c.tag === 'button');
  assert.equal(button.textContent, '重新整理');
  assert.equal(button.type, 'button');
  button.listeners.click();
  assert.equal(p.reloads, 1);
});

test('it says so in the language the page is in', () => {
  const expected = {
    'zh-Hant': ['載入失敗', '重新整理'],
    'zh-Hans': ['加载失败', '刷新'],
    en: ['Couldn’t load', 'Reload'],
    ja: ['読み込めませんでした', '再読み込み'],
    ko: ['불러오지 못했어요', '새로고침'],
  };
  for (const [lang, [note, reload]] of Object.entries(expected)) {
    const p = page({ lang });
    p.wait();
    assert.equal(p.note.textContent, note, lang);
    assert.equal(p.splash.children.find((c) => c.tag === 'button').textContent, reload, lang);
  }
});

test('the failure is reported through this site, with the first error the page had', () => {
  const p = page();
  p.fire('unhandledrejection', { reason: new TypeError('Failed to fetch dynamically imported module: https://www.gstatic.com/firebasejs/12.19.0/firebase-app.js') });
  p.fire('error', { message: 'a later one' });
  p.wait();
  assert.equal(p.sent.length, 1);
  const { url, options } = p.sent[0];
  assert.equal(url, '/client-error');
  assert.equal(options.method, 'POST');
  assert.equal(options.headers['Content-Type'], 'application/json');
  assert.equal(options.keepalive, true);
  const { data } = JSON.parse(options.body);
  assert.equal(data.message, 'The app did not start within 20 s');
  assert.equal(typeof data.stack, 'string');
  assert.equal(data.screen, 'splash');
  assert.match(data.during, /^Failed to fetch dynamically imported module: https:\/\/www\.gstatic\.com\//);
  assert.ok(data.during.length <= 200);
  assert.equal(data.fatal, true);
  assert.equal(data.version, 'a'.repeat(20));
  assert.match(data.agent, /iPhone/);
});

test('nothing changes once the app has drawn, or has taken the screen down', () => {
  const drawn = page();
  drawn.fire('flutter-first-frame');
  drawn.wait();
  assert.ok(drawn.splash.querySelector('.spin'));
  assert.equal(drawn.sent.length, 0);
  const gone = page();
  gone.removeSplash();
  gone.wait();
  assert.equal(gone.sent.length, 0);
});

test('a screen the server already stopped (no spinner) is left as it is', () => {
  const p = page({ busy: false });
  p.note.textContent = '邀請連結已失效';
  p.wait();
  assert.equal(p.note.textContent, '邀請連結已失效');
  assert.equal(p.sent.length, 0);
});

test('a tab in the background waits until it is looked at', () => {
  // Browsers slow a hidden tab down; it may still be starting.
  const p = page({ hidden: true });
  p.wait();
  assert.ok(p.splash.querySelector('.spin'));
  assert.equal(p.sent.length, 0);
  p.setHidden(false);
  p.wait();
  assert.equal(p.note.textContent, '載入失敗');
});

test('this site hands /client-error to logClientError, ahead of the app page', () => {
  const { hosting } = JSON.parse(readFileSync(join(root, 'firebase.json'), 'utf8'));
  const i = hosting.rewrites.findIndex((r) => r.source === '/client-error');
  assert.ok(i >= 0);
  assert.deepEqual(hosting.rewrites[i].function, { functionId: 'logClientError', region: 'asia-east1' });
  assert.ok(i < hosting.rewrites.findIndex((r) => r.source === '**'));
});
