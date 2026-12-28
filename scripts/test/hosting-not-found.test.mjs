import assert from 'node:assert/strict';
import { existsSync, mkdtempSync, readFileSync, readdirSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, test } from 'node:test';

import { LANGUAGES, buildSite, sitePath } from '../build-site.mjs';
import { hosting, redirect, rewrite } from './hosting.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const read = (path) => readFileSync(join(root, path), 'utf8');
const app = (path) => rewrite(path)?.destination === '/app.html';

const out = mkdtempSync(join(tmpdir(), 'martha-404-'));
buildSite({ out, origin: 'https://marthasit.com', project: 'marthasit', payments: 'on' });
process.on('exit', () => rmSync(out, { recursive: true, force: true }));

describe("the app's addresses open the app", () => {
  // Everything the router has at the root; a page added there needs a
  // place in firebase.json's rewrites too.
  const router = read('app/lib/router.dart');
  const roots = [...new Set([...router.matchAll(/page\(\s*'(\/[a-z-]+)/g)].map((m) => m[1]))].filter((path) => path !== '/c');
  test('the router was read', () => assert.ok(roots.includes('/home') && roots.includes('/turn-on-notifications') && roots.length >= 15, roots.join(' ')));
  for (const path of roots) {
    test(path, () => {
      assert.ok(app(path), path);
      assert.ok(app(`${path}/a/b`), `a page under ${path}`);
    });
  }

  test('where notifications, reminders and Google Calendar lead', () => {
    const functions = readdirSync(join(root, 'functions/src')).map((file) => read(`functions/src/${file}`)).join('\n');
    const links = [...functions.matchAll(/(?:link: |Link = .*=> |\? |: |return |appUrl\})[`']?(\/[a-z]+(?:\/[^`'?\s]*)?)(?:\?[^`']*)?[`']/g)]
      .map((m) => m[1].replace(/\$\{[^}]*\}?/g, 'x'))
      .filter((path) => /^\/(?:home|me|rosters|calendar)(?:\/|$)/.test(path));
    for (const known of ['/home', '/me/members', '/me/unavailable', '/calendar', '/me/calendar', '/me/offering']) assert.ok(links.includes(known), known);
    for (const path of links) assert.ok(app(path), path);
  });

  test("links from before: invites outside /c/, and what the app's worker takes for its pages", () => {
    for (const path of ['/join/AB12', '/welcome/join/AB12', '/create', '/app']) assert.ok(app(path), path);
    const [, names] = /const appRoute = \(path\) => \/\^\\\/\(\?:([a-z|]+)\)/.exec(read('app/web/martha_app_sw.js'));
    for (const name of names.split('|')) assert.ok(app(`/${name}`), name);
  });

  test('churches, invites, phone calendars, payments and error reports still go to their functions', () => {
    const to = (path) => rewrite(path)?.function?.functionId;
    assert.equal(to('/c/grace'), 'churchPage');
    assert.equal(to('/c/grace/join/AB12'), 'churchPage');
    assert.equal(to('/c/grace/manifest.json'), 'churchPage');
    assert.equal(to('/ical/token.ics'), 'calendarFeed');
    assert.equal(to('/support/pay'), 'ecpayStart');
    assert.equal(to('/client-error'), 'logClientError');
  });
});

describe('the website', () => {
  /** Whether Hosting serves the built site at [path]: by a file, or a rewrite to one. */
  const served = (path) => existsSync(join(out, path.endsWith('/') ? `${path}index.html` : rewrite(path)?.destination ?? path));

  test('every page in every language is served, and with a slash too many goes to the page', () => {
    for (const tag of Object.keys(LANGUAGES)) {
      for (const page of ['/', '/blog/']) assert.ok(served(sitePath(tag, page)), sitePath(tag, page));
      for (const page of ['/features', '/support', '/privacy', '/terms', '/delete-account']) {
        const path = sitePath(tag, page);
        assert.ok(served(path), path);
        assert.equal(redirect(`${path}/`), path);
      }
      if (tag !== 'zh-Hant') assert.equal(redirect(`/${tag}`), `/${tag}/`);
    }
    assert.equal(redirect('/about'), '/');
  });
});

describe("the short addresses the social accounts' profiles show", () => {
  const short = { '/fb': 'facebook', '/yt': 'youtube' };

  test('go to the home page saying which platform, with or without a slash, and not for good', () => {
    for (const [path, source] of Object.entries(short)) {
      for (const from of [path, `${path}/`]) {
        assert.equal(redirect(from), `/?utm_source=${source}&utm_medium=social&utm_campaign=profile`, from);
        assert.equal(hosting.redirects.find((r) => new RegExp(r.regex ?? '(?!)').test(from)).type, 302, from);
      }
    }
  });

  test('take no other address: not a longer one, the app, an invite or a page', () => {
    for (const path of ['/fbx', '/ytx', '/fb/x', '/yt/x', '/a/fb', '/en/fb', '/c/fb', '/join', '/join/fb', '/features', '/']) assert.equal(redirect(path), undefined, path);
  });
});

describe('an address nobody has', () => {
  const nothing = ['/.env', '/.git/config', '/app.apk', '/wp-login.php', '/admin.php', '/homes', '/no-such-page', '/en/no-such-page', '/main.dart.ffffffffff.js', '/releases/0123456789abcdef0123/app.html', '/assets/x.png'];
  for (const path of nothing) test(`${path} is a 404`, () => assert.equal(rewrite(path), undefined));

  test('says so, in the visitor\'s language, with a way home', () => {
    const page = readFileSync(join(out, '404.html'), 'utf8');
    assert.match(page, /<title>找不到頁面｜馬大別忙<\/title>/);
    assert.match(page, /<h1[^>]*>找不到頁面<\/h1>/);
    assert.match(page, /<a [^>]*href="\/"[^>]*>回首頁<\/a>/);
    assert.match(page, /<meta name="robots" content="noindex">/);
    assert.match(page, /Page not found/);
    assert.ok(!page.includes('__ORIGIN__'));
  });
});
