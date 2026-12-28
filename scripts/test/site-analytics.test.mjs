// GA4 on the website (landing/analytics.js), which a deploy turns on with
// SITE_ANALYTICS=on (#299): what each page gets, what is counted and when,
// and which policies let it through.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, test } from 'node:test';
import { runInNewContext } from 'node:vm';

import { buildSite } from '../build-site.mjs';
import { scriptHash } from '../csp.mjs';
import { withRegion } from '../region-url.mjs';
import { withAnalytics } from '../site-analytics.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const ID = 'G-TEST123';
const IN_EFFECT = { announced: '2027-01-10', effective: '2027-01-20' };
const TAGS = 'https://www.googletagmanager.com';
const scratch = () => {
  const dir = mkdtempSync(join(tmpdir(), 'martha-site-ga-'));
  process.on('exit', () => rmSync(dir, { recursive: true, force: true }));
  return dir;
};
function build(options) {
  const out = scratch();
  // On prod only with the policy that says what is counted in effect.
  buildSite({ out, origin: 'https://marthasit.com', project: 'marthasit', heroLoop: false, privacyNext: IN_EFFECT, today: '2027-02-01', ...options });
  return (file) => readFileSync(join(out, file), 'utf8');
}
const on = build({ consent: 'on', analytics: 'on', measurementId: ID });
const off = build({ consent: 'on' });

const inline = (html) => [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((m) => m[1]);
const counter = (html) => inline(html).find((s) => s.includes('/*martha-site-analytics*/'));
const policy = (html) => /<meta http-equiv="Content-Security-Policy" content="script-src ([^"]*)">/.exec(html)?.[1] ?? '';
const PAGES = ['index.html', 'features.html', 'privacy.html', 'terms.html', 'delete-account.html', 'blog/index.html', 'blog/for-staff/index.html', 'de/index.html', 'pt-PT/privacy.html'];

describe('what a build puts in the pages', () => {
  test('on: every page counts, after the consent script and what keeps codes out of what is sent, all in its policy', () => {
    for (const file of PAGES) {
      const html = on(file);
      const at = (mark) => html.indexOf(mark);
      assert.ok(at('/*martha-ga*/') > 0 && at('/*martha-ga*/') < at('/*martha-consent*/') && at('/*martha-consent*/') < at('/*martha-site-analytics*/'), file);
      for (const script of inline(html)) assert.ok(policy(html).includes(scriptHash(script)), file);
      assert.ok(policy(html).split(' ').includes(TAGS), file);
    }
  });

  test('on: the support page (it takes payments) and the 404 page have none of it, nor may load it', () => {
    for (const file of ['support.html', 'de/support.html', '404.html']) assert.doesNotMatch(on(file), /martha-site-analytics|martha-ga|googletagmanager|G-TEST123/, file);
  });

  test('off (the default): nothing of it anywhere', () => {
    for (const file of [...PAGES, 'support.html', '404.html']) assert.doesNotMatch(off(file), /martha-site-analytics|martha-ga|googletagmanager/, file);
  });

  test('without the consent box, or an ID to count under, it does not build', () => {
    const attempt = (options) => () => buildSite({ out: scratch(), origin: 'https://marthasit.com', heroLoop: false, analytics: 'on', ...options });
    assert.throws(attempt({ measurementId: ID }), /consent/);
    assert.throws(attempt({ consent: 'on' }), /measurement/i);
    assert.throws(attempt({ consent: 'on', measurementId: "G-1';alert(1)//" }), /measurement/i);
    const cli = (...args) => spawnSync('node', [join(root, 'scripts/build-site.mjs'), scratch(), '--origin', 'https://marthasit.com', ...args], { encoding: 'utf8' });
    assert.notEqual(cli('--analytics', 'on', '--measurement-id', ID).status, 0);
    assert.notEqual(cli('--consent', 'on', '--analytics', 'yes', '--measurement-id', ID).status, 0);
    assert.equal(cli('--consent', 'on', '--analytics', 'on', '--measurement-id', ID).status, 0);
  });
});

/** The page [file] open, its counting script run. [state]: what consent says so far. */
function visit(file = 'index.html', { state = null, search = '', hash = '', referrer = '', origin = 'https://marthasit.com', kept = true } = {}) {
  let changed;
  let click;
  let reloads = 0;
  const waiting = [];
  const scripts = [];
  const written = [];
  let address = null;
  const used = [];
  const window = {
    addEventListener: (type, fn) => { if (type === 'load') waiting.push(fn); },
    requestIdleCallback: (fn) => waiting.push(fn),
  };
  window.marthaConsent = {
    state,
    use: (id) => used.push(id),
    onChange: (fn) => { changed = fn; if (window.marthaConsent.state) fn(window.marthaConsent.state); },
  };
  const context = {
    window,
    document: {
      readyState: 'loading',
      referrer,
      createElement: () => ({}),
      head: { appendChild: (s) => scripts.push(s) },
      addEventListener: (type, fn) => { if (type === 'click') click = fn; },
    },
    location: { origin, pathname: '/', search, hash, reload: () => { reloads += 1; } },
    history: { state: null, replaceState: (state, title, url) => { address = url; } },
    sessionStorage: { getItem: () => null, setItem: (k) => written.push(k) },
    localStorage: { setItem: (k) => written.push(k),  getItem: () => { if (!kept) throw new Error('SecurityError'); return '{"choice":"denied"}'; } },
    URL,
    URLSearchParams,
    setTimeout: (fn) => waiting.push(fn),
  };
  runInNewContext(counter(on(file)), context);
  return {
    used, scripts, written,
    /** What the address was changed to, if it was. */
    get address() { return address; },
    get reloads() { return reloads; },
    decide: (next) => { window.marthaConsent.state = next; changed(next); },
    /** The page has loaded, and the browser is idle. */
    settle: () => { while (waiting.length) waiting.shift()(); },
    press: (href) => click({ target: { closest: (s) => (s === 'a[href]' && href ? { href } : null) } }),
    sent: () => [...(window.dataLayer ?? [])].map((a) => JSON.parse(JSON.stringify([...a]))).filter(([what]) => what !== 'js'),
  };
}

describe('when a visitor is counted', () => {
  test('not before it is decided, nor when asked or refused: nothing loads, clicks then are not kept', () => {
    for (const state of [null, 'ask', 'denied']) {
      const page = visit('index.html', { state });
      page.press('https://marthasit.com/home');
      page.settle();
      assert.deepEqual(page.scripts, [], String(state));
      assert.deepEqual(page.sent(), [], String(state));
      assert.equal(page.reloads, 0);
    }
  });

  test('once allowed: after the page has loaded, for 180 days, with nothing for ads', () => {
    const page = visit('index.html', { state: 'ask' });
    page.press('https://marthasit.com/home');
    page.decide('allowed');
    assert.deepEqual(page.scripts, []);
    page.settle();
    assert.deepEqual(page.scripts.map((s) => [s.src, s.async]), [[`${TAGS}/gtag/js?id=${ID}`, true]]);
    assert.deepEqual(page.sent(), [['config', ID, { cookie_expires: 180 * 86400, allow_google_signals: false, allow_ad_personalization_signals: false }]]);
    assert.deepEqual(page.used, [ID]);
    page.decide('allowed');
    page.settle();
    assert.equal(page.scripts.length, 1);
  });

  test('refused again: the page opens afresh, without what was loaded', () => {
    const page = visit('index.html', { state: 'allowed' });
    page.settle();
    page.decide('denied');
    assert.equal(page.reloads, 1);
  });

  test('refused where the browser keeps nothing: not opened afresh, which would forget it', () => {
    const page = visit('index.html', { state: 'allowed', kept: false });
    page.settle();
    page.decide('denied');
    assert.equal(page.reloads, 0);
    page.press('https://marthasit.com/home');
    assert.equal(page.sent().length, 1);
  });

  test('refused before it loaded: it never does', () => {
    const page = visit('index.html', { state: 'allowed' });
    page.decide('denied');
    page.settle();
    assert.deepEqual([page.scripts, page.sent(), page.reloads], [[], [], 0]);
  });

  test("only on the site's own address, not on a preview's", () => {
    const page = visit('index.html', { state: 'allowed', origin: 'https://marthasit--pr1.web.app' });
    page.settle();
    assert.deepEqual([page.scripts, page.used], [[], []]);
  });
});

describe('what is counted', () => {
  const events = (page) => page.sent().filter(([what]) => what === 'event').map(([, name, params]) => [name, params]);

  test('the store buttons and the ways to the web app, by page and language', () => {
    for (const [file, page, language] of [
      ['index.html', 'site_home', 'zh-Hant'],
      ['features.html', 'site_features', 'zh-Hant'],
      ['delete-account.html', 'site_delete_account', 'zh-Hant'],
      ['blog/index.html', 'site_blog', 'zh-Hant'],
      ['blog/for-staff/index.html', 'site_blog/for-staff', 'zh-Hant'],
      ['pt-PT/privacy.html', 'site_privacy', 'pt-PT'],
    ]) {
      const visited = visit(file, { state: 'allowed' });
      visited.press('https://apps.apple.com/app/apple-store/id6823826952?pt=1&ct=home');
      visited.press('https://play.google.com/store/apps/details?id=com.marthasit.app');
      visited.press('https://marthasit.com/home');
      const of = { page, app_language: language };
      assert.deepEqual(events(visited), [
        ['get_app', { store: 'appStore', ...of }],
        ['get_app', { store: 'googlePlay', ...of }],
        ['use_web', { via: 'site', ...of }],
      ], file);
    }
  });

  test('and which social account led to this page, of the four known', () => {
    for (const [search, network] of [['?utm_source=ig', 'instagram'], ['?utm_source=threads', 'threads'], ['?utm_source=alice%40example.com', undefined]]) {
      const page = visit('index.html', { state: 'allowed', search });
      page.press('https://marthasit.com/home');
      assert.equal(events(page)[0][1].network, network);
    }
  });

  test('no other link or press', () => {
    const page = visit('index.html', { state: 'allowed' });
    for (const href of [null, 'https://marthasit.com/features', 'https://marthasit.com/blog/home', 'https://line.me/home', 'mailto:support@marthasit.com']) page.press(href);
    assert.deepEqual(events(page), []);
  });
});

describe('a visitor sent on to their language keeps where they came from', () => {
  /** [file]'s language script in a browser that speaks German: where it sends them. */
  const chosen = (html, { referrer, search = '', hash = '' }) => {
    let sent = null;
    const script = inline(html).find((s) => s.includes('function speaks'));
    runInNewContext(script, {
      location: { origin: 'https://marthasit.com', search, hash, replace: (to) => { sent = to; } },
      navigator: { languages: ['de-DE'], userAgent: 'Mozilla/5.0' },
      // Kept nowhere: whether it may be is not known yet.
      localStorage: { getItem: () => null, setItem: () => assert.fail('kept') },
      sessionStorage: { getItem: () => null, setItem: () => assert.fail('kept') },
      document: { referrer, addEventListener() {} },
      URL,
    });
    return sent;
  };
  const config = (page) => page.sent().find(([what]) => what === 'config')[2];

  test('the site alone, without its path, in the address of the page they are sent to; nothing is kept', () => {
    assert.equal(chosen(on('index.html'), { referrer: 'https://www.google.com/search?q=alice', search: '?a=1' }), '/de/?a=1#martha-from=https%3A%2F%2Fwww.google.com%2F');
    assert.equal(chosen(on('index.html'), { referrer: 'android-app://com.google.android.gm/', hash: '#faq' }), '/de/#faq&martha-from=android-app%3A%2F%2Fcom.google.android.gm%2F');
  });

  test('not from a page of this site, nor from nowhere', () => {
    for (const referrer of ['', 'https://marthasit.com/join/SECRET', 'https://marthasit.com', 'about:blank']) assert.equal(chosen(on('index.html'), { referrer }), '/de/', referrer);
    assert.equal(chosen(on('index.html'), { referrer: 'https://marthasit.com.example/' }), '/de/#martha-from=https%3A%2F%2Fmarthasit.com.example%2F');
  });

  test('the support page, which counts nothing, is not told; nor is any page with it off', () => {
    for (const html of [on('support.html'), off('index.html')]) assert.doesNotMatch(chosen(html, { referrer: 'https://www.google.com/' }), /martha-from/);
  });

  test('there it is taken out of the address at once, and counted only when allowed', () => {
    const page = visit('de/index.html', { state: 'ask', search: '?a=1', hash: '#faq&martha-from=https%3A%2F%2Fwww.google.com%2F' });
    assert.equal(page.address, '/?a=1#faq');
    assert.deepEqual([page.sent(), page.written], [[], []]);
    page.decide('allowed');
    assert.equal(config(page).page_referrer, 'https://www.google.com/');
    assert.deepEqual(page.written, []);
  });

  test('an address with none of it, or something else in it, counts as any', () => {
    const plain = visit('index.html', { state: 'allowed', hash: '#faq' });
    assert.equal(plain.address, null);
    assert.equal('page_referrer' in config(plain), false);
    for (const value of ['javascript%3Aalert(1)', '%E0%A4%A', 'https%3A%2F%2Fmarthasit.com%2Fjoin%2FSECRET', 'https%3A%2F%2Fa.example%2Fpath']) {
      const page = visit('index.html', { state: 'allowed', hash: `#martha-from=${value}` });
      assert.equal(page.address, '/', value);
      assert.equal('page_referrer' in config(page), false, value);
    }
  });
});

describe('on prod only once the privacy policy that says so is in effect', () => {
  const attempt = (options) => () => buildSite({ out: scratch(), origin: 'https://marthasit.com', project: 'marthasit', heroLoop: false, consent: 'on', analytics: 'on', measurementId: ID, ...options });

  test('not before it is announced, nor before its day', () => {
    assert.throws(attempt({ privacyNext: { announced: null, effective: null } }), /privacy policy/);
    assert.throws(attempt({ privacyNext: IN_EFFECT, today: '2027-01-19' }), /privacy policy/);
    assert.doesNotThrow(attempt({ privacyNext: IN_EFFECT, today: '2027-01-20' }));
  });

  test('dev is not held back, nor is prod with it off', () => {
    const now = { announced: null, effective: null };
    assert.doesNotThrow(attempt({ project: 'marthasit-dev', privacyNext: now }));
    assert.doesNotThrow(attempt({ analytics: 'off', privacyNext: now }));
  });
});

describe('the policies a deploy sends with it on', () => {
  const config = () => JSON.parse(readFileSync(join(root, 'firebase.json'), 'utf8'));
  /** The Content-Security-Policy of [path]: the last rule that names it. */
  const sent = ({ hosting }, path) => {
    let value;
    for (const rule of hosting.headers) {
      const csp = rule.headers.find((h) => h.key === 'Content-Security-Policy');
      if (csp && (rule.source === '**' || (rule.regex && new RegExp(rule.regex).test(path)))) value = csp.value;
    }
    return Object.fromEntries(value.split('; ').map((d) => [d.split(' ')[0], d.split(' ').slice(1)]));
  };

  test('the counted pages may reach GA4, and no longer what only the support page needs', () => {
    for (const path of ['/', '/features', '/privacy.html', '/blog/for-staff/', '/de/', '/pt-PT/terms']) {
      const csp = sent(withAnalytics(config()), path);
      assert.ok(csp['script-src'].includes(TAGS), path);
      for (const host of [TAGS, 'https://*.google-analytics.com']) assert.ok(csp['img-src'].includes(host) && csp['connect-src'].includes(host), path);
      assert.ok(!csp['connect-src'].includes('https://firestore.googleapis.com'), path);
      assert.deepEqual(csp['form-action'], ["'self'"], path);
      assert.deepEqual(csp['frame-src'], ['https://www.youtube-nocookie.com'], path);
    }
  });

  test('the support page and the app keep theirs, in every language', () => {
    for (const path of ['/support', '/support.html', '/de/support', '/pt-PT/support.html', '/home', '/c/abc']) {
      assert.deepEqual(sent(withAnalytics(config()), path), sent(config(), path), path);
    }
  });

  test('together with a region site, every page may ask it', () => {
    const both = withRegion(withAnalytics(config()), 'https://region.example/region.json');
    for (const path of ['/', '/support', '/home']) assert.ok(sent(both, path)['connect-src'].includes('https://region.example'), path);
  });
});

describe("the ID, from the app's config of the project deployed", () => {
  const id = (configs, project) => {
    const dir = scratch();
    mkdirSync(join(dir, 'config'));
    for (const [name, config] of Object.entries(configs)) writeFileSync(join(dir, 'config', `${name}.json`), JSON.stringify(config));
    return spawnSync('node', [join(root, 'scripts/site-analytics.mjs'), 'id', join(dir, 'config'), project], { encoding: 'utf8' });
  };
  const both = { dev: { FIREBASE_PROJECT_ID: 'marthasit-dev', FIREBASE_MEASUREMENT_ID: 'G-DEV' }, prod: { FIREBASE_PROJECT_ID: 'marthasit', FIREBASE_MEASUREMENT_ID: 'G-PROD' } };

  test('dev and prod each have their own', () => {
    assert.equal(id(both, 'marthasit').stdout.trim(), 'G-PROD');
    assert.equal(id(both, 'marthasit-dev').stdout.trim(), 'G-DEV');
  });

  test('none set: it says so and stops', () => {
    for (const configs of [{ dev: both.dev }, { prod: { FIREBASE_PROJECT_ID: 'marthasit', FIREBASE_MEASUREMENT_ID: '' } }]) {
      const result = id(configs, 'marthasit');
      assert.notEqual(result.status, 0);
      assert.match(result.stderr, /FIREBASE_MEASUREMENT_ID/);
    }
  });
});
