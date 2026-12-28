// The cookie consent script (landing/consent.js), which the website's pages
// and the web app's page run before anything counts a visit (#306).
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, test } from 'node:test';
import { runInNewContext } from 'node:vm';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const script = () => readFileSync(join(root, 'landing/consent.js'), 'utf8');

const DAY = 86400e3;
const NOW = Date.parse('2027-01-12T03:00:00Z');
const chosen = (choice, daysAgo = 0, v = 1) => JSON.stringify({ v, choice, at: new Date(NOW - daysAgo * DAY).toISOString() });

class Element {
  constructor(tag) {
    this.tag = tag;
    this.attributes = {};
    this.children = [];
    this.listeners = {};
    this.properties = {};
    this.textContent = '';
    this.parent = null;
    this.offsetHeight = 180;
    this.style = { setProperty: (k, v) => { this.properties[k] = v; } };
    const classes = () => new Set((this.attributes.class ?? '').split(' ').filter(Boolean));
    this.classList = {
      add: (c) => { this.attributes.class = [...classes().add(c)].join(' '); },
      remove: (c) => { const all = classes(); all.delete(c); this.attributes.class = [...all].join(' '); },
      contains: (c) => classes().has(c),
    };
  }
  setAttribute(k, v) { this.attributes[k] = String(v); }
  getAttribute(k) { return this.attributes[k] ?? null; }
  appendChild(child) { child.parent = this; this.children.push(child); return child; }
  remove() { if (this.parent) this.parent.children = this.parent.children.filter((c) => c !== this); this.parent = null; }
  addEventListener(type, fn) { (this.listeners[type] ??= []).push(fn); }
  contains(other) { return this.all().includes(other); }
  querySelectorAll() { return this.all().filter((e) => e.tag === 'a' || e.tag === 'button'); }
  get isConnected() { return this.tag === 'body' || !!this.parent?.isConnected; }
  /** As in a browser: the document's focus moves, and focusin bubbles. */
  focus() {
    const page = this.page ?? this.ancestor('page');
    const from = page.activeElement;
    page.activeElement = this;
    for (let e = this; e; e = e.parent) for (const fn of e.listeners.focusin ?? []) fn({ target: this, relatedTarget: from === page.body ? null : from });
  }
  ancestor(key) { return this[key] ?? this.parent?.ancestor(key); }
  click() { for (const fn of this.listeners.click ?? []) fn({ preventDefault() {}, target: this }); }
  all() { return [this, ...this.children.flatMap((c) => c.all())]; }
  text() { return this.textContent + this.children.map((c) => c.text()).join(''); }
}

/**
 * A page with the script run. [region] is what /region.json answers: an
 * object, a string (a broken file), a status number, or an Error.
 */
function open({ region = { ask: true }, stored, cookies = [], online = true, lang = 'zh-Hant', host = 'marthasit.com', app = false, storage = true } = {}) {
  const local = new Map(stored ? [['analyticsConsent', stored]] : []);
  const jar = new Set(cookies);
  const written = [];
  const listeners = {};
  const body = new Element('body');
  const html = new Element('html');
  html.lang = lang;
  const clicks = [];
  const documentListeners = {};
  let now = NOW;
  // As in a browser, the title is an accessor of the prototype.
  class Document {
    #title = '竹林教會';
    get title() { return this.#title; }
    set title(value) { this.#title = value; }
    shown() { return this.#title; }
  }
  const document = Object.assign(new Document(), {
    activeElement: body,
    body,
    documentElement: html,
    createElement: (tag) => new Element(tag),
    createElementNS: (_, tag) => new Element(tag),
    visibilityState: 'visible',
    addEventListener: (type, fn) => { if (type === 'click') clicks.push(fn); (documentListeners[type] ??= []).push(fn); },
    querySelector: (s) => (app && s === 'script[type="martha/boot"]' ? {} : null),
  });
  Object.defineProperty(document, 'cookie', {
    get() { return [...jar].map((n) => `${n}=1`).join('; '); },
    set(value) {
      written.push(value);
      if (/Max-Age=0/.test(value)) jar.delete(value.split('=')[0]);
    },
  });
  body.page = document;
  const blocked = () => { throw new Error('SecurityError'); };
  const window = {
    Document,
    addEventListener: (type, fn) => { (listeners[type] ??= []).push(fn); },
  };
  const navigator = { onLine: online };
  const fetched = [];
  const timers = [];
  const context = {
    window,
    document,
    navigator,
    location: { hostname: host },
    localStorage: storage
      ? { getItem: (k) => local.get(k) ?? null, setItem: (k, v) => local.set(k, String(v)) }
      : { getItem: blocked, setItem: blocked },
    fetch: async (url, init) => {
      fetched.push([url, init?.credentials]);
      if (context.region === 'never') return new Promise(() => {});
      const answer = context.region;
      if (answer instanceof Error) throw answer;
      // The headers come, the rest never does.
      if (answer === 'stalled') return { ok: true, json: () => new Promise(() => {}) };
      if (typeof answer === 'number') return { ok: false, json: async () => ({}) };
      return { ok: true, json: async () => (typeof answer === 'string' ? JSON.parse(answer) : answer) };
    },
    region,
    setTimeout: (fn, ms) => timers.push([fn, ms]),
    clearTimeout: (id) => { if (id) timers[id - 1] = [() => {}, 0]; },
    Date: class extends Date {
      constructor(...a) { super(...(a.length ? a : [now])); }
      static now() { return now; }
    },
  };
  runInNewContext(script(), context);
  const consent = window.marthaConsent;
  const changes = [];
  const pressed = [];
  consent.onChange((state, europe, byPress) => {
    changes.push([state, europe]);
    pressed.push([state, byPress]);
  });
  const box = () => body.children.find((c) => c.classList.contains('ck'));
  const buttons = () => box().all().filter((e) => e.tag === 'button' && e.getAttribute('data-choice'));
  return {
    consent, window, context, navigator, document, body,
    /** A key pressed where the focus is (or on [target]): what became of it. */
    key: (key, { shift = false, type = 'keydown' } = {}) => {
      const event = { key, shiftKey: shift, type, target: document.activeElement, prevented: false, kept: false,
        preventDefault() { this.prevented = true; }, stopImmediatePropagation() { this.kept = true; } };
      for (const fn of listeners[type] ?? []) fn(event);
      return event;
    },
    /** Something else on the page with the focus: the app, or a text field. */
    focused: (tag) => { const element = body.appendChild(new Element(tag)); element.tagName = tag.toUpperCase(); element.focus(); return element; }, jar, written, local, fetched, timers, changes, pressed, box, buttons, html, clicks,
    later: (days) => { now += days * DAY; },
    /** The tab hidden, or back in front. */
    turn: (visibility) => {
      document.visibilityState = visibility;
      for (const fn of documentListeners.visibilitychange ?? []) fn();
    },
    button: (choice) => buttons().find((b) => b.getAttribute('data-choice') === choice),
    stored: () => JSON.parse(local.get('analyticsConsent') ?? 'null'),
    fire: (type, event = {}) => { for (const fn of listeners[type] ?? []) fn(event); },
  };
}
const settled = () => new Promise((r) => setImmediate(r));
async function load(options) {
  const page = open(options);
  await settled();
  return page;
}

describe("the page's title, which GA4 reads and a church's page has the church's name in (#299)", () => {
  test('in Europe, once counted, it reads as the app; the tab shows what the page gives it', async () => {
    const page = await load({ app: true, stored: chosen('granted') });
    assert.equal(page.document.title, '馬大別忙');
    assert.equal(page.document.shown(), '竹林教會');
    page.document.title = '林邊教會';
    assert.deepEqual([page.document.title, page.document.shown()], ['馬大別忙', '林邊教會']);
  });

  test('until it is counted, and outside Europe, it reads as it is', async () => {
    for (const options of [{}, { stored: chosen('denied') }, { region: { ask: false } }]) {
      assert.equal((await load({ app: true, ...options })).document.title, '竹林教會');
    }
  });

  test("and so do the website's pages, which name no church", async () => {
    assert.equal((await load({ stored: chosen('granted') })).document.title, '竹林教會');
  });
});

describe('back on a page the browser had put away (the back button)', () => {
  const back = (page, persisted = true) => page.fire('pageshow', { persisted });

  test('taken back on another page since: this one stops too', async () => {
    for (const options of [{ stored: chosen('granted', 1) }, { region: { ask: false } }]) {
      const page = await load({ cookies: ['_ga'], ...options });
      page.consent.use('G-1');
      assert.equal(page.consent.state, 'allowed');
      page.local.set('analyticsConsent', chosen('denied'));
      back(page);
      assert.equal(page.consent.state, 'denied');
      assert.equal(page.window['ga-disable-G-1'], true);
      assert.equal(page.changes.at(-1)[0], 'denied');
      assert.deepEqual([...page.jar], []);
    }
  });

  test('agreed on another page since: counted here too, and no longer asked', async () => {
    const page = await load();
    assert.ok(page.box());
    page.local.set('analyticsConsent', chosen('granted'));
    back(page);
    assert.equal(page.consent.state, 'allowed');
    assert.equal(page.box(), undefined);
  });

  test('nothing changed, or a page opened as any: nothing happens', async () => {
    const page = await load({ stored: chosen('granted', 1) });
    const before = page.changes.length;
    back(page);
    page.local.set('analyticsConsent', chosen('denied'));
    back(page, false);
    assert.equal(page.changes.length, before);
  });

  test('a refusal only this page knows of (storage blocked) stands', async () => {
    const page = await load({ storage: false });
    page.consent.set('denied');
    back(page);
    assert.equal(page.consent.state, 'denied');
  });
});

describe('who is asked', () => {
  test('in Europe with no choice: asked, nothing ticked, and cookies left from before are gone', async () => {
    const page = await load({ cookies: ['_ga', '_ga_ABC', 'other'] });
    assert.equal(page.consent.state, 'ask');
    assert.equal(await page.consent.ready, 'ask');
    assert.equal(page.consent.europe, true);
    assert.deepEqual(page.buttons().map((b) => b.text()), ['不同意', '同意']);
    assert.deepEqual(page.buttons().map((b) => b.getAttribute('aria-pressed')), [null, null]);
    assert.equal(page.box().all().some((e) => e.classList.contains('ck-x')), false);
    assert.deepEqual([...page.jar], ['other']);
  });

  test('outside Europe: counted, without a box', async () => {
    const page = await load({ region: { ask: false } });
    assert.equal(await page.consent.ready, 'allowed');
    assert.equal(page.consent.europe, false);
    assert.equal(page.window.marthaNoChurch, false);
    assert.equal(page.box(), undefined);
    assert.equal(page.stored(), null);
  });

  for (const [why, region] of [['no file', 404], ['a failed request', new Error('net')], ['broken JSON', '<html>'], ['another shape', { ask: 'no' }]]) {
    test(`${why}: asked`, async () => {
      const page = await load({ region });
      assert.equal(page.consent.state, 'ask');
      assert.ok(page.box());
    });
  }

  test('the file is this site\'s /region.json, asked for without cookies', async () => {
    assert.deepEqual((await load()).fetched, [['/region.json', 'omit']]);
  });

  for (const [why, region] of [['no answer in time', 'never'], ['an answer that stops halfway', 'stalled']]) {
    test(`${why}: asked`, async () => {
      const page = await load({ region });
      assert.equal(page.consent.state, null);
      for (const [fn, ms] of page.timers) if (ms >= 1000) fn();
      await settled();
      assert.equal(page.consent.state, 'ask');
      assert.ok(page.box());
    });
  }

  test('offline: neither counted nor asked until the connection is back', async () => {
    const page = await load({ region: new Error('offline'), online: false });
    assert.equal(page.consent.state, null);
    assert.equal(page.box(), undefined);
    page.navigator.onLine = true;
    page.context.region = { ask: false };
    page.fire('online');
    await settled();
    assert.equal(page.consent.state, 'allowed');
  });
});

describe('a choice', () => {
  test('is followed anywhere, and Europe still keeps the church out', async () => {
    const granted = await load({ stored: chosen('granted') });
    assert.deepEqual(granted.changes, [['allowed', true]]);
    assert.equal(granted.window.marthaNoChurch, true);
    assert.equal(granted.box(), undefined);
    const denied = await load({ stored: chosen('denied'), cookies: ['_ga'] });
    assert.deepEqual(denied.changes, [['denied', true]]);
    assert.deepEqual([...denied.jar], []);
  });

  for (const [why, stored] of [['after 180 days', chosen('granted', 180)], ['of an older version', chosen('granted', 0, 0)], ['unreadable', '{']]) {
    test(`${why} is none: asked again`, async () => {
      assert.equal((await load({ stored })).consent.state, 'ask');
    });
  }

  test('lasts 179 days, for a refusal as for a yes', async () => {
    assert.equal((await load({ stored: chosen('denied', 179) })).consent.state, 'denied');
  });

  test('pressed in the box: kept, the box gone', async () => {
    const page = await load();
    page.button('granted').click();
    assert.deepEqual(page.stored(), { v: 1, choice: 'granted', at: new Date(NOW).toISOString() });
    assert.equal(page.consent.state, 'allowed');
    assert.deepEqual(page.changes.at(-1), ['allowed', true]);
    assert.equal(page.box(), undefined);
  });

  test('with storage blocked it holds for this page', async () => {
    const page = await load({ storage: false });
    assert.equal(page.consent.state, 'ask');
    page.button('denied').click();
    assert.equal(page.consent.state, 'denied');
  });

  test('taken back: analytics is switched off and its cookies deleted, on the domain and without', async () => {
    const page = await load({ stored: chosen('granted') });
    page.consent.use('G-TEST');
    assert.equal(page.window['ga-disable-G-TEST'], false);
    page.jar.add('_ga').add('_ga_TEST').add('_gallery');
    page.consent.set('denied');
    assert.equal(page.window['ga-disable-G-TEST'], true);
    assert.deepEqual([...page.jar], ['_gallery']);
    assert.ok(page.written.includes('_ga=; Max-Age=0; path=/'));
    assert.ok(page.written.includes('_ga=; Max-Age=0; path=/; domain=.marthasit.com'));
    assert.equal(page.stored().choice, 'denied');
  });

  test('made in another tab is followed', async () => {
    const page = await load();
    page.local.set('analyticsConsent', chosen('denied'));
    page.fire('storage', { key: 'analyticsConsent' });
    assert.equal(page.consent.state, 'denied');
    assert.equal(page.box(), undefined);
  });

  test('a refusal kept asks for no region file; agreeing later does', async () => {
    const page = await load({ stored: chosen('denied'), region: { ask: false } });
    assert.equal(page.consent.state, 'denied');
    assert.deepEqual(page.fetched, []);
    page.consent.set('granted');
    await settled();
    assert.equal(page.fetched.length, 1);
    assert.equal(page.consent.state, 'allowed');
    assert.equal(page.consent.europe, false);
    assert.deepEqual(page.changes.at(-1), ['allowed', false]);
  });

  test('says whether it was just pressed: what came before a press is not to be counted', async () => {
    const early = await load({ region: 'never' });
    early.consent.set('granted');
    assert.deepEqual(early.pressed, [['allowed', true]]);
    assert.equal(early.fetched.length, 1);
    assert.deepEqual((await load({ stored: chosen('granted') })).pressed, [['allowed', false]]);
    assert.deepEqual((await load({ region: { ask: false } })).pressed, [['allowed', false]]);
    const tab = await load({ region: 'never' });
    tab.local.set('analyticsConsent', chosen('granted'));
    tab.fire('storage', { key: 'analyticsConsent' });
    assert.deepEqual(tab.pressed, [['allowed', true]]);
  });

  describe('that runs out while the tab stays open', () => {
    test('counting stops when the tab is back in front, and Europe is asked again', async () => {
      const page = await load({ stored: chosen('granted', 179), cookies: ['_ga'] });
      page.consent.use('G-TEST');
      page.turn('hidden');
      page.later(2);
      page.turn('visible');
      assert.equal(page.consent.state, 'ask');
      assert.equal(page.window['ga-disable-G-TEST'], true);
      assert.deepEqual([...page.jar], []);
      await settled();
      assert.ok(page.box());
      assert.equal(page.consent.state, 'ask');
    });

    test('outside Europe it is judged again: counted, nothing asked', async () => {
      const page = await load({ stored: chosen('granted', 179), region: { ask: false }, cookies: ['_ga'] });
      page.later(2);
      page.turn('visible');
      await settled();
      assert.equal(page.consent.state, 'allowed');
      assert.equal(page.box(), undefined);
      assert.deepEqual([...page.jar], ['_ga']);
    });

    test('one that still holds, or a tab only hidden, changes nothing', async () => {
      const page = await load({ stored: chosen('granted', 178) });
      page.later(1);
      page.turn('visible');
      page.later(30);
      page.turn('hidden');
      assert.equal(page.consent.state, 'allowed');
      assert.equal(page.changes.length, 1);
    });
  });
});

describe('opened again (Cookie 設定)', () => {
  const pressed = (page) => page.buttons().map((b) => [b.getAttribute('aria-pressed'), b.children.some((c) => c.tag === 'svg')]);

  test('the choice is ticked, with a title and a close button that changes nothing', async () => {
    const page = await load({ stored: chosen('denied') });
    page.consent.open();
    assert.deepEqual(pressed(page), [['true', true], ['false', false]]);
    assert.match(page.box().text(), /^Cookie 設定/);
    const close = page.box().all().find((e) => e.classList.contains('ck-x'));
    assert.equal(close.getAttribute('aria-label'), '關閉');
    close.click();
    assert.equal(page.box(), undefined);
    assert.equal(page.stored().choice, 'denied');
  });

  test('outside Europe with no choice, 同意 is ticked', async () => {
    const page = await load({ region: { ask: false } });
    page.consent.open();
    assert.deepEqual(pressed(page), [['false', false], ['true', true]]);
  });

  test('in Europe with no choice yet, neither is', async () => {
    const page = await load();
    page.consent.open();
    assert.deepEqual(pressed(page), [['false', false], ['false', false]]);
  });

  test('from the link at the foot of a page', async () => {
    const page = await load({ region: { ask: false } });
    let prevented = false;
    const link = { closest: (s) => (s === '[data-cookie-settings]' ? link : null) };
    for (const fn of page.clicks) fn({ target: link, preventDefault: () => { prevented = true; } });
    assert.ok(prevented);
    assert.ok(page.box());
  });
});

describe('the box', () => {
  test("is in the page's language, with the privacy policy in it", async () => {
    const page = await load({ lang: 'de' });
    assert.equal(
      page.box().all().find((e) => e.tag === 'p').text(),
      'Du kannst Cookies zustimmen, die die Nutzung messen und uns helfen, Website und Web-App zu verbessern. Du kannst das jederzeit unter „Cookie-Einstellungen“ ändern. Datenschutzerklärung',
    );
    assert.deepEqual(page.buttons().map((b) => b.text()), ['Ablehnen', 'Zustimmen']);
    const link = page.box().all().find((e) => e.tag === 'a');
    assert.equal(link.getAttribute('href'), '/de/privacy');
    assert.equal(link.getAttribute('target'), null);
  });

  test('Traditional Chinese as decided, not naming Google Analytics', async () => {
    const page = await load();
    assert.equal(page.box().all().find((e) => e.tag === 'p').text(), '你可以同意用 Cookie 統計使用狀況，協助我們改善網站和網頁版 App。之後可以在「Cookie 設定」更改。 隱私權政策');
    assert.doesNotMatch(script(), /Google Analytics/);
  });

  test('has words in all nine languages', async () => {
    const seen = new Set();
    for (const lang of ['zh-Hant', 'zh-Hans', 'en', 'ja', 'ko', 'it', 'de', 'es', 'pt-PT']) {
      const page = await load({ lang });
      assert.equal(page.box().getAttribute('lang'), lang);
      seen.add(page.box().text());
    }
    assert.equal(seen.size, 9);
  });

  test("in the app, takes the app's language and opens the policy in a new tab", async () => {
    const page = await load({ app: true, lang: 'en' });
    page.consent.speak('ja');
    assert.equal(page.box().getAttribute('lang'), 'ja');
    const link = page.box().all().find((e) => e.tag === 'a');
    assert.equal(link.getAttribute('href'), '/ja/privacy?lang=ja');
    assert.equal(link.getAttribute('target'), '_blank');
  });

  test('says how much room the first ask takes, not the reopened one, and can be lifted above a tab bar', async () => {
    const page = await load();
    const heights = [];
    page.consent.onBox((h) => heights.push(h));
    assert.deepEqual(heights, [192]);
    assert.ok(page.html.classList.contains('ck-open'));
    page.consent.place(80);
    assert.equal(page.box().properties['--ck-lift'], '80px');
    page.button('denied').click();
    assert.equal(heights.at(-1), 0);
    assert.equal(page.html.classList.contains('ck-open'), false);
    page.consent.open();
    assert.equal(heights.at(-1), 0);
    assert.equal(page.box().properties['--ck-lift'], '80px');
  });

  test('is not put over the WeChat page', async () => {
    const page = open();
    page.window.marthaWeChat = true;
    await settled();
    assert.equal(page.box(), undefined);
  });
});

describe('with a keyboard', () => {
  const inBox = (page) => !!page.box()?.contains(page.document.activeElement);
  const label = (page) => page.document.activeElement.text();

  test('Cookie 設定 takes the focus, Escape closes it and gives the focus back, choosing nothing', async () => {
    const page = await load({ app: true, stored: chosen('denied') });
    const app = page.focused('flutter-view');
    page.consent.open();
    assert.ok(inBox(page));
    assert.equal(page.box().getAttribute('role'), 'dialog');
    // Not on a button: the Enter or Space that opened it must not press one.
    assert.equal(page.document.activeElement, page.box());
    const escape = page.key('Escape');
    assert.ok(escape.prevented && escape.kept);
    assert.equal(page.box(), undefined);
    assert.equal(page.document.activeElement, app);
    assert.equal(page.stored().choice, 'denied');
  });

  test('a click in the app takes the focus back right after: the box takes it again', async () => {
    const page = await load({ app: true, stored: chosen('denied') });
    const app = page.focused('flutter-view');
    page.consent.open();
    app.focus();
    for (const [fn, ms] of page.timers) if (ms < 1000) fn();
    assert.equal(page.document.activeElement, page.box());
    assert.ok(page.key('Escape').kept);
    assert.equal(page.document.activeElement, app);
  });

  test('Tab goes back into a reopened box however often the app has the focus', async () => {
    const page = await load({ app: true, stored: chosen('denied') });
    page.consent.open();
    for (let i = 0; i < 2; i++) {
      page.focused('flutter-view');
      assert.ok(page.key('Tab').prevented);
      assert.ok(inBox(page));
    }
  });

  test('Escape does nothing to the first ask: neither yes nor no', async () => {
    const page = await load({ app: true });
    const escape = page.key('Escape');
    assert.equal(escape.prevented, false);
    assert.ok(page.box());
    assert.equal(page.consent.state, 'ask');
  });

  test("in the app, the first ask takes no focus; Tab goes into it, once, unless someone is typing", async () => {
    const page = await load({ app: true });
    assert.equal(inBox(page), false);
    const field = page.focused('input');
    assert.equal(page.key('Tab').prevented, false);
    assert.equal(page.document.activeElement, field);
    const app = page.focused('flutter-view');
    const tab = page.key('Tab');
    assert.ok(tab.prevented && tab.kept);
    assert.equal(label(page), '隱私權政策');
    // Within the box the browser moves the focus, and the app hears no key.
    for (const key of ['Tab', 'Enter', ' ']) {
      const event = page.key(key);
      assert.deepEqual([event.prevented, event.kept], [false, true], key);
      assert.equal(page.key(key, { type: 'keyup' }).kept, true);
    }
    // Tab past the last button: back to the app, which has its Tab again.
    page.button('granted').focus();
    assert.ok(page.key('Tab').prevented);
    assert.equal(page.document.activeElement, app);
    assert.equal(page.key('Tab').kept, false);
  });

  test('choosing gives the focus back to where it was', async () => {
    const page = await load({ app: true });
    const app = page.focused('flutter-view');
    page.key('Tab');
    page.button('denied').focus();
    page.button('denied').click();
    assert.equal(page.document.activeElement, app);
  });

  test("on the website Tab is the browser's", async () => {
    const page = await load();
    page.focused('a');
    const tab = page.key('Tab');
    assert.deepEqual([tab.prevented, tab.kept], [false, false]);
  });
});
