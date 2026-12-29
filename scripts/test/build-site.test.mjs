import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, test } from 'node:test';

import { LANGUAGES, SOCIAL, appStoreCampaign, buildSite, checkDates, embedVideos, readPost, sitePath, speaks } from '../build-site.mjs';
import { rewrite } from './hosting.mjs';
import { scriptHash } from '../csp.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const read = (path) => readFileSync(join(root, path), 'utf8');
const TAGS = Object.keys(LANGUAGES);
const translations = TAGS.filter((tag) => tag !== 'zh-Hant');

const out = mkdtempSync(join(tmpdir(), 'martha-site-'));
const listed = buildSite({ out, origin: 'https://marthasit.com', project: 'marthasit', payments: 'on', heroLoop: false });
// As the live site is now: no payments on the website.
const outOff = mkdtempSync(join(tmpdir(), 'martha-site-off-'));
buildSite({ out: outOff, origin: 'https://marthasit.com', project: 'marthasit', payments: 'off', heroLoop: false });
process.on('exit', () => {
  rmSync(out, { recursive: true, force: true });
  rmSync(outOff, { recursive: true, force: true });
});
/** The built file a site path is served from (firebase.json's rewrites, else a folder's index.html). */
const fileOf = (path, dir = out) => join(dir, path.endsWith('/') ? `${path}index.html` : `${path === '/' ? '/index' : path}.html`);
const built = (path) => readFileSync(fileOf(path), 'utf8');
const builtOff = (path) => readFileSync(fileOf(path, outOff), 'utf8');

/** Every page, by its path in Traditional Chinese. */
const pages = listed.filter((path) => !TAGS.some((tag) => path.startsWith(`/${tag}/`)));
/** Pages built but asking search engines not to list them, so not in the sitemap. */
const unlisted = ['/delete-account'];
/** The languages [page] is built in. */
const languagesOf = (page) => TAGS.filter((tag) => existsSync(fileOf(sitePath(tag, page))));

describe('the languages', () => {
  test("are the app's", () => {
    const languages = /export const LANGUAGES: readonly Language\[\] = \[([^\]]*)\]/.exec(read('functions/src/languages.ts'))[1];
    assert.deepEqual(TAGS, [...languages.matchAll(/'([^']+)'/g)].map((m) => m[1]));
  });

  describe("a visitor's: the first on the browser's list the app speaks, else English, as the app picks", () => {
    for (const r of JSON.parse(read('testdata/languages.json')).preferred) {
      test(r.why, () => assert.equal(r.preferred.map(speaks).find((l) => l && LANGUAGES[l]) ?? 'en', r.language));
    }
  });
});

describe('every page in the languages it is in', () => {
  test('Traditional Chinese at the root and the others under /<language>/; no page only in a translation', () => {
    for (const tag of translations) {
      const own = listed.filter((path) => path.startsWith(`/${tag}/`));
      assert.deepEqual(own, pages.filter((page) => own.includes(sitePath(tag, page))).map((page) => sitePath(tag, page)), tag);
    }
  });

  test('every language has every page but a guide written first for Chinese readers', () => {
    const fromBlog = (dir) => readdirSync(join(root, dir, 'blog')).filter((f) => f.endsWith('.md')).map((f) => `/blog/${f.slice(0, -3)}/`);
    const inEnglish = fromBlog('landing/en');
    for (const page of [...pages, ...unlisted]) {
      const missing = TAGS.filter((tag) => !languagesOf(page).includes(tag));
      if (!page.startsWith('/blog/') || inEnglish.includes(page) || page === '/blog/') {
        assert.deepEqual(missing, [], page);
      } else {
        // In Traditional and Simplified Chinese, the others to come.
        assert.ok(languagesOf(page).includes('zh-Hant') && languagesOf(page).includes('zh-Hans'), page);
      }
    }
  });

  for (const page of [...pages, ...unlisted]) {
    test(page, () => {
      const here = languagesOf(page);
      for (const tag of here) {
        const html = built(sitePath(tag, page));
        assert.match(html, new RegExp(`<html lang="${tag}">`), `${tag}: says its language`);
        for (const other of TAGS) {
          const alternate = `<link rel="alternate" hreflang="${other}" href="https://marthasit.com${sitePath(other, page)}">`;
          const foot = `href="${sitePath(other, page)}" hreflang="${other}"`;
          if (here.includes(other)) {
            assert.ok(html.includes(alternate), `${tag}: lists ${other}`);
            assert.ok(html.includes(foot), `${tag}: links to ${other} at its foot`);
          } else {
            assert.ok(!html.includes(`hreflang="${other}"`), `${tag}: no ${other}, which this page is not in`);
          }
        }
        if (here.includes('pt-PT')) assert.ok(html.includes(`<link rel="alternate" hreflang="pt" href="https://marthasit.com${sitePath('pt-PT', page)}">`), `${tag}: lists plain pt, for Brazil`);
        // x-default: English, or Traditional Chinese for a page not in English.
        const fallback = here.includes('en') ? 'en' : 'zh-Hant';
        assert.ok(html.includes(`<link rel="alternate" hreflang="x-default" href="https://marthasit.com${sitePath(fallback, page)}">`), `${tag}: x-default`);
        assert.ok(!/__ORIGIN__|__FIREBASE_PROJECT__|<!-- site-|<!-- \/?payments:/.test(html), `${tag}: every marker filled`);
        // Its links to the site's pages stay in its language.
        // A link to another language picks it, or the page sends the visitor back.
        for (const [a] of html.matchAll(/<a [^>]*hreflang="[^"]*"[^>]*>/g)) {
          assert.match(a, /data-site-language="([^"]*)"/, `${tag}: ${a}`);
        }
        // A link that says its language (hreflang) is meant to go there.
        for (const [, href] of html.matchAll(/<a (?![^>]*hreflang)[^>]*href="(\/[^"#?]*)/g)) {
          const all = [...pages, ...unlisted];
          const other = TAGS.find((t) => t !== tag && all.some((p) => sitePath(t, p) === href) && !all.some((p) => sitePath(tag, p) === href));
          assert.equal(other, undefined, `${tag}: ${page} links to ${href}, in ${other}`);
        }
      }
    });
  }

  test("the shared foot links to 馬大別忙's Instagram, Threads, Facebook and YouTube", () => {
    for (const page of pages) {
      for (const tag of languagesOf(page)) {
        const html = built(sitePath(tag, page));
        // The legal pages have a foot of their own.
        if (!html.includes(`<a href="mailto:support@marthasit.com">${LANGUAGES[tag].contact}</a>`)) continue;
        for (const url of [
          'https://www.instagram.com/marthasitapp/',
          'https://www.threads.com/@marthasitapp',
          'https://www.facebook.com/marthasitapp',
          'https://www.youtube.com/@marthasitapp',
        ]) {
          assert.ok(html.includes(`<a href="${url}" rel="me">`), `${tag} ${page}: ${url}`);
        }
      }
    }
  });
});

describe('a guide says where its readers go next', () => {
  const guides = listed.filter((path) => path.includes('/blog/') && !path.endsWith('/blog/'));
  const parts = (path) => /^(?:\/([a-zA-Z-]+))?\/blog\/([a-z-]+)\/$/.exec(path).slice(1);
  const chinese = (path) => !/^\/(?!blog\/|zh-Hans\/)/.test(path);

  test("its Google Play links carry which guide they are in, for the console's and GA4's reports", () => {
    let seen = 0;
    for (const path of guides) {
      const [language = 'zh-Hant', slug] = parts(path);
      for (const [, href] of built(path).matchAll(/href="(https:\/\/play\.google\.com\/[^"]*)"/g)) {
        const url = new URL(href.replaceAll('&amp;', '&'));
        assert.equal(url.searchParams.get('id'), 'app.marthasit', path);
        assert.deepEqual(Object.fromEntries(new URLSearchParams(url.searchParams.get('referrer'))), {
          utm_source: 'marthasit.com', utm_medium: 'blog', utm_campaign: slug, utm_content: language,
        }, path);
        seen++;
      }
    }
    assert.ok(seen >= TAGS.length * 2, 'the install and getting-started guides, in every language');
  });

  test("its App Store links are campaign links naming the same guide and language, for App Store Connect's reports", () => {
    // Where "<guide>_<language>" would pass Apple's 30 characters.
    const short = { 'church-serving-schedule': 'serving-schedule', 'scheduling-tools-compared': 'tools-compared' };
    let seen = 0;
    for (const path of guides) {
      const [language = 'zh-Hant', slug] = parts(path);
      for (const [, href] of built(path).matchAll(/href="(https:\/\/apps\.apple\.com\/[^"]*)"/g)) {
        assert.equal(href, `https://apps.apple.com/app/apple-store/id6823826952?pt=129631762&amp;ct=${short[slug] ?? slug}_${language}&amp;mt=8`, path);
        seen++;
      }
    }
    assert.ok(seen >= TAGS.length * 2, 'the install and getting-started guides, in every language');
  });

  test('every guide in every language has its own campaign name, at most 30 characters', () => {
    const slugs = [...new Set(guides.map((path) => parts(path)[1]))];
    const names = slugs.flatMap((slug) => TAGS.map((language) => appStoreCampaign(slug, language)));
    for (const name of names) assert.match(name, /^[A-Za-z0-9_.-]{1,30}$/);
    assert.equal(new Set(names).size, names.length);
    // A guide added with a longer name stops the build until it gets a short one.
    assert.throws(() => appStoreCampaign('a-guide-with-a-very-long-name', 'zh-Hant'), /30/);
  });

  test("ends with 馬大別忙's own accounts in Chinese, the language they post in; the list and the other languages do not", () => {
    const follow = { 'zh-Hant': '追蹤我們', 'zh-Hans': '关注我们' };
    for (const path of listed) {
      const [, nav] = /<nav class="follow"[^>]*>([\s\S]*?)<\/nav>/.exec(built(path)) ?? [];
      if (!guides.includes(path) || !chinese(path)) {
        assert.equal(nav, undefined, path);
        continue;
      }
      assert.ok(nav.includes(`>${follow[parts(path)[0] ?? 'zh-Hant']}</h2>`), path);
      assert.deepEqual([...nav.matchAll(/<a href="([^"]*)" rel="me">.*?<span>([^<]*)<\/span><\/a>/g)].map((m) => [m[2], m[1]]), SOCIAL.map(([name, url]) => [name, url]), path);
    }
  });

  test("a template it offers (download:<name>) is the file of its language, saved under the template's own name", () => {
    const offered = {
      'church-serving-schedule': ['zh-Hant', 'zh-Hans', 'en'],
      'small-group-attendance': ['zh-Hant', 'zh-Hans'],
      'sunday-service-order': ['zh-Hant', 'zh-Hans'],
      'usher-checklist': ['zh-Hant', 'zh-Hans'],
    };
    const found = {};
    for (const path of guides) {
      const [language = 'zh-Hant', slug] = parts(path);
      assert.doesNotMatch(built(path), /href="download:/, path);
      for (const [, href, name] of built(path).matchAll(/<a class="btn btn-soft" href="(\/downloads\/[^"]*)" download="([^"]*)">/g)) {
        assert.equal(href, `/downloads/${language}/${slug}.xlsx`, path);
        assert.match(name, /.\.xlsx$/, path);
        // A zip, as every .xlsx is.
        assert.equal(readFileSync(join(out, href)).subarray(0, 2).toString(), 'PK', path);
        (found[slug] ??= []).push(language);
      }
    }
    assert.deepEqual(found, offered);
  });
});

describe("every page's head", () => {
  test('names its one address, for the copies ?lang= and ?from=app make', () => {
    for (const path of listed) {
      const canonical = [...built(path).matchAll(/<link rel="canonical" href="([^"]*)">/g)].map((m) => m[1]);
      assert.deepEqual(canonical, [`https://marthasit.com${path}`], path);
    }
  });

  test("has the picture a link to it shows, at an absolute address the site serves: a post's own first picture, else the app's icon", () => {
    for (const path of listed) {
      const html = built(path);
      const images = [...html.matchAll(/<meta property="og:image" content="https:\/\/marthasit\.com(\/[^"]*)">/g)].map((m) => m[1]);
      assert.equal(images.length, 1, path);
      const own = path.includes('/blog/') && !path.endsWith('/blog/') && /<article[\s\S]*?(?:poster|<img src)="(\/media\/[^"]+\.jpg)"/.exec(html)?.[1];
      assert.equal(images[0], own || '/og-image.png', path);
      assert.ok(existsSync(join(out, images[0])), `${path}: ${images[0]}`);
    }
    assert.match(built('/blog/share-to-line/'), /<meta property="og:image" content="https:\/\/marthasit\.com\/media\/zh-Hant\/share-still\.jpg">/);
  });

  test("has the browser's colors, light and dark, once", () => {
    for (const path of listed) {
      const colors = [...built(path).matchAll(/<meta name="theme-color" content="([^"]*)" media="\(prefers-color-scheme: (\w+)\)">/g)].map((m) => `${m[2]} ${m[1]}`);
      assert.deepEqual(colors, ['light #FFFFFF', 'dark #000000'], path);
    }
  });
});

test('no comment in landing/ reaches the built site, payments on or off', () => {
  for (const path of listed) {
    assert.doesNotMatch(built(path), /<!--/, `on: ${path}`);
    assert.doesNotMatch(builtOff(path), /<!--/, `off: ${path}`);
  }
});

test('while the website takes no payments, the support page has no button but shows what paying will be, for the payment provider to review', () => {
  // What the page says (its script mentions ECPay either way).
  const main = (html) => /<main[\s\S]*<\/main>/.exec(html)[0];
  for (const tag of TAGS) {
    const on = main(built(sitePath(tag, '/support')));
    const off = main(builtOff(sitePath(tag, '/support')));
    assert.match(on, /<form id="pay-form"/, `${tag}: on`);
    assert.match(on, /Apple Pay/, `${tag}: on`);
    assert.doesNotMatch(off, /<form|<button|id="pay"|data-soon/, `${tag}: no button`);
    // Priced in NT$, by card, with no provider named until one is chosen.
    assert.match(off, /Apple Pay/, `${tag}: ways to pay`);
    assert.match(off, /1[,.\s\u00a0]?000/, `${tag}: amounts`);
    assert.doesNotMatch(off, /Google Pay|ECPay|綠界|绿界/, `${tag}: no provider`);
    assert.equal(on.match(/id="refund-title"/g).length, 1, `${tag}: on`);
    assert.equal(off.match(/id="refund-title"/g).length, 1, `${tag}: off`);
    assert.ok(off.includes('mailto:support@marthasit.com'), `${tag}: refunds and where to write`);
  }
});

describe('store buttons say which page, or which social platform, a download came from', () => {
  const STORE = /href="(https:\/\/(?:apps\.apple\.com|play\.google\.com)\/[^"]*)"/g;
  const storeLinks = (html) => [...html.matchAll(STORE)].map((m) => m[1].replaceAll('&amp;', '&'));
  const referrerOf = (href) => Object.fromEntries(new URLSearchParams(new URL(href).searchParams.get('referrer')));

  test("the home and features pages' links name the page and language, as the guides' do", () => {
    for (const [page, name] of [['/', 'home'], ['/features', 'features']]) {
      for (const tag of TAGS) {
        const links = storeLinks(built(sitePath(tag, page)));
        assert.ok(links.length >= 2, `${tag}${page}: has store links`);
        for (const href of links) {
          const url = new URL(href);
          if (url.hostname === 'apps.apple.com') {
            assert.equal(href, `https://apps.apple.com/app/apple-store/id6823826952?pt=129631762&ct=${name}_${tag}&mt=8`, `${tag}${page}`);
          } else {
            assert.equal(url.searchParams.get('id'), 'app.marthasit', `${tag}${page}`);
            assert.ok(url.searchParams.get('hl'), `${tag}${page}: keeps the store's language`);
            assert.deepEqual(referrerOf(href), { utm_source: 'marthasit.com', utm_medium: 'site', utm_campaign: name, utm_content: tag }, `${tag}${page}`);
          }
        }
      }
    }
  });

  test('no page has a store link without a code', () => {
    for (const path of [...listed, ...TAGS.map((tag) => sitePath(tag, '/delete-account'))]) {
      for (const href of storeLinks(built(path))) {
        const url = new URL(href);
        if (url.hostname === 'apps.apple.com') assert.ok(url.searchParams.get('ct'), `${path}: ${href}`);
        else assert.equal(url.searchParams.getAll('referrer').length, 1, `${path}: ${href}`);
      }
    }
  });

  /** Runs [path]'s store-source script for a visitor at [search]; its store links before and after. */
  function arrive(path, search, dir = out) {
    const html = readFileSync(fileOf(path, dir), 'utf8');
    const script = /<script id="store-source">([\s\S]*?)<\/script>/.exec(html)[1];
    const before = storeLinks(html);
    // The page's links as a browser gives them, with some that are not to this app in a store.
    const others = ['https://marthasit.com/features', 'https://apps.apple.com/app/id1234567890', 'https://apps.apple.com/app/id68238269520'];
    const links = [...before, ...others].map((href) => ({ href }));
    const querySelectorAll = (selector) => {
      assert.equal(selector, 'a[href]', 'every link of the page');
      return links;
    };
    new Function('location', 'document', script)({ search }, { querySelectorAll });
    assert.deepEqual(links.slice(before.length).map((a) => a.href), others, 'other links are left alone');
    return { before, after: links.slice(0, before.length).map((a) => a.href) };
  }
  const withStores = ['/', '/features', '/blog/install/', '/en/', '/ja/features', '/de/blog/install/'];

  test('a visitor from a social platform gets its code on every store link of the page they land on', () => {
    for (const source of ['instagram', 'facebook', 'threads', 'youtube']) {
      for (const path of withStores) {
        const { before, after } = arrive(path, `?utm_source=${source}&utm_medium=anything`);
        assert.equal(after.length, before.length);
        after.forEach((href, i) => {
          const url = new URL(href);
          if (url.hostname === 'apps.apple.com') {
            assert.equal(href, `https://apps.apple.com/app/apple-store/id6823826952?pt=129631762&ct=${source}&mt=8`, path);
          } else {
            const was = new URL(before[i]);
            assert.equal(url.origin + url.pathname, 'https://play.google.com/store/apps/details', path);
            assert.equal(url.searchParams.get('id'), 'app.marthasit', path);
            assert.equal(url.searchParams.get('hl'), was.searchParams.get('hl'), path);
            assert.deepEqual(referrerOf(href), { utm_source: source, utm_medium: 'social' }, path);
          }
        });
      }
    }
  });

  test('the addresses the platforms write themselves: ig is Instagram, and fbclid or utm_content says nothing', () => {
    const arrived = (search) => {
      const { before, after } = arrive('/', search);
      const apple = after.find((href) => href.includes('apps.apple.com'));
      const play = after.find((href) => href.includes('play.google.com'));
      return { before, after, ct: new URL(apple).searchParams.get('ct'), referrer: referrerOf(play) };
    };
    // Instagram adds these to the link in a profile.
    const instagram = arrived('?utm_source=ig&utm_medium=social&utm_content=link_in_bio');
    assert.equal(instagram.ct, 'instagram');
    assert.deepEqual(instagram.referrer, { utm_source: 'instagram', utm_medium: 'social' });
    // Threads adds its own utm_content and an fbclid.
    const threads = arrived('?utm_source=threads&utm_content=link_in_bio&fbclid=PAZXh0bgNhZW0CMTEAAab');
    assert.equal(threads.ct, 'threads');
    assert.deepEqual(threads.referrer, { utm_source: 'threads', utm_medium: 'social' });
    // Facebook adds only fbclid, which other platforms add too: not guessed from.
    const facebook = arrived('?fbclid=IwZXh0bgNhZW0CMTEAAab');
    assert.deepEqual(facebook.after, facebook.before);
  });

  test("Play also keeps the visitor's campaign, when it is only letters, digits and hyphens and not long", () => {
    const campaign = (value) => {
      const { after } = arrive('/', `?utm_source=youtube&utm_campaign=${value}`);
      return referrerOf(after.find((href) => href.includes('play.google.com'))).utm_campaign;
    };
    assert.equal(campaign('Shorts-12'), 'Shorts-12');
    assert.equal(campaign('a'.repeat(40)), 'a'.repeat(40));
    for (const bad of ['a'.repeat(41), 'a%26id%3Devil', 'two+words', '%3Cscript%3E', 'a_b', '']) assert.equal(campaign(bad), undefined, bad);
    // Apple's stays the platform's, which needs five downloads to show.
    assert.ok(arrive('/', '?utm_source=youtube&utm_campaign=x').after.includes('https://apps.apple.com/app/apple-store/id6823826952?pt=129631762&ct=youtube&mt=8'));
  });

  test('anything else in the address keeps the links as built', () => {
    for (const search of [
      '', '?lang=en', '?utm_source=', '?utm_source=tiktok', '?utm_source=Instagram', '?utm_source=__proto__', '?utm_source=constructor',
      '?utm_source=instagram%22%3E%3Cimg%20src%3Dx%20onerror%3Dalert(1)%3E', '?utm_source=youtube%26pt%3D1', '?utm_source=//evil.example',
      '?xutm_source=instagram', '?utm_source=%E0%A4%A',
    ]) {
      for (const path of withStores) {
        const { before, after } = arrive(path, search);
        assert.deepEqual(after, before, `${path}${search}`);
      }
    }
  });

  test('the script comes after the links, only on pages that have them, and runs under the page\'s policy', () => {
    for (const path of listed) {
      const html = built(path);
      const scripts = [...html.matchAll(/<script id="store-source">([\s\S]*?)<\/script>/g)];
      assert.equal(scripts.length, storeLinks(html).length ? 1 : 0, path);
      if (!scripts.length) continue;
      // Not by a link's text: a guide writes its Play address otherwise than a hand-written page.
      const last = Math.max(-1, ...[...html.matchAll(STORE)].map((m) => m.index));
      assert.ok(last >= 0, `${path}: finds its store links`);
      assert.ok(scripts[0].index > last, `${path}: after the last of them`);
      assert.ok(html.includes(scriptHash(scripts[0][1])), `${path}: in its script-src`);
      assert.doesNotMatch(scripts[0][1], /cookie|Storage/, path);
    }
  });
});

describe('a translated page is its Traditional Chinese page, translated', () => {
  /** What a page's script and styles hang on, in order, and where the shared parts go. */
  const skeleton = (html) => [
    ...html.matchAll(/ (?:id|class|for|name|type|value|data-(?!site-language)[a-z-]+)="[^"]*"|<!-- \/?(?:site-[a-z]+|payments:o[nf]+) -->/g),
  ].map((m) => m[0]);
  // The pages and the blog's posts: not the translations' folders, nor node_modules.
  const sources = (dir) => readdirSync(join(root, dir), { recursive: true }).filter((f) => /^(?:blog\/)?[^/]+\.(?:html|md)$/.test(f));

  for (const file of sources('landing')) {
    test(file, () => {
      const zh = read(`landing/${file}`);
      for (const tag of translations) {
        // Not every page is in every language (the tests above say which).
        if (!existsSync(join(root, 'landing', tag, file))) continue;
        const translated = read(`landing/${tag}/${file}`);
        if (file.endsWith('.md')) {
          assert.equal(/^date: (.*)$/m.exec(translated)?.[1], /^date: (.*)$/m.exec(zh)[1], `${tag}: the same date`);
          continue;
        }
        assert.deepEqual(skeleton(translated), skeleton(zh), `${tag}/${file}`);
      }
    });
  }

  test('nothing else in a language folder', () => {
    for (const tag of translations) {
      const files = readdirSync(join(root, 'landing', tag), { recursive: true }).filter((f) => /\.(html|md)$/.test(f)).sort();
      assert.deepEqual(files.filter((f) => !sources('landing').includes(f)), [], tag);
    }
  });
});

test('the privacy policy and the terms name ECPay only while the site takes payments', () => {
  const off = mkdtempSync(join(tmpdir(), 'martha-site-off-'));
  try {
    buildSite({ out: off, origin: 'https://marthasit.com', project: 'marthasit', payments: 'off', heroLoop: false });
    for (const tag of TAGS) {
      for (const page of ['/privacy', '/terms']) {
        assert.match(built(sitePath(tag, page)), /ECPay/, `${tag}${page}: on`);
        const html = readFileSync(join(off, `${sitePath(tag, page)}.html`), 'utf8');
        assert.doesNotMatch(html, /ECPay|綠界|绿界/, `${tag}${page}: off`);
      }
    }
  } finally {
    rmSync(off, { recursive: true, force: true });
  }
});

describe('opened from the iOS and Android apps (from=app), a page hides its ways to the payments', () => {
  /** Runs [path]'s from=app script; whether the page is the app's, and what the tab keeps. */
  function open(path, { search = '', kept = null } = {}) {
    const script = /<script id="from-app">([\s\S]*?)<\/script>/.exec(built(path))[1];
    const store = { fromApp: kept };
    const classes = new Set();
    new Function('location', 'sessionStorage', 'document', script)(
      { search },
      { getItem: (k) => store[k], setItem: (k, v) => (store[k] = v) },
      { documentElement: { classList: { add: (c) => classes.add(c) } } },
    );
    return { app: classes.has('from-app'), kept: store.fromApp };
  }

  test('the app asks with from=app, and the tab keeps it from page to page', () => {
    assert.deepEqual(open('/privacy', { search: '?lang=zh-Hant&from=app' }), { app: true, kept: '1' });
    assert.deepEqual(open('/en/terms', { kept: '1' }), { app: true, kept: '1' });
    assert.deepEqual(open('/privacy', { search: '?lang=zh-Hant' }), { app: false, kept: null });
  });

  test('what it hides: every way to the web app (which has the support page), and the terms on paying on the website', () => {
    const rule = /([^{}]*)\{\s*display:\s*none;?\s*\}/g;
    const hidden = [...read('landing/site.css').matchAll(rule)].flatMap((m) => m[1].split(',').map((s) => s.trim()));
    assert.ok(hidden.includes('.from-app a[href="/home"]') && hidden.includes('.from-app [data-from-app="hide"]'), 'site.css hides them');
    for (const tag of TAGS) {
      // What the app opens, and all they link to (no header nav, no site footer).
      for (const page of ['/privacy', '/terms', '/delete-account']) {
        // A link in a sentence goes with the words around it.
        for (const [line] of built(sitePath(tag, page)).matchAll(/^.*<(?:li|p)\b.*href="\/home".*$/gm)) {
          assert.match(line, /<span data-from-app="hide">[^<]*<a href="\/home">/, `${tag}${page}: ${line.trim()}`);
        }
      }
      const ecpay = [...built(sitePath(tag, '/terms')).matchAll(/<li[^>]*>[^\n]*ECPay[^\n]*/g)].map((m) => m[0]);
      assert.equal(ecpay.length, 1, tag);
      assert.match(ecpay[0], /^<li data-from-app="hide">/, tag);
    }
  });

  test('the guides lead there too, through every page: no way to the support page, and the web app only beside its sentence', () => {
    for (const path of listed) {
      if (/^(?:\/[a-zA-Z-]+)?\/support$/.test(path)) continue;
      for (const [line] of built(path).matchAll(/^.*href="(?:\/[a-zA-Z-]+)?\/support".*$/gm)) {
        assert.match(line, /data-from-app="hide"[^<]*(?:<a [^>]*)?href="(?:\/[a-zA-Z-]+)?\/support"|href="(?:\/[a-zA-Z-]+)?\/support"[^>]*data-from-app="hide"/, `${path}: ${line.trim()}`);
      }
      if (!path.includes('/blog/')) continue;
      for (const [line] of built(path).matchAll(/^<(?:li|p)\b.*href="\/home".*$/gm)) {
        // The stores' links may come first, inside the same span.
        assert.match(line, /<span data-from-app="hide">[^<]*(?:<(?!a href="\/)[^/][^>]*>[^<]*<\/[^>]+>[^<]*)*<a href="\/home"[ >]/, `${path}: ${line.trim()}`);
      }
    }
  });

  test("the terms' line on store refunds says it is for in-app payments only once the website takes payments", () => {
    const off = mkdtempSync(join(tmpdir(), 'martha-site-off-'));
    try {
      buildSite({ out: off, origin: 'https://marthasit.com', project: 'marthasit', payments: 'off', heroLoop: false });
      const store = (html) => /<li>([^<]*)Apple App Store/.exec(html)[1];
      assert.equal(store(built('/terms')), 'App 內的付款、續訂與取消訂閱由 ');
      assert.equal(store(readFileSync(join(off, 'terms.html'), 'utf8')), '付款、續訂與取消訂閱由 ');
    } finally {
      rmSync(off, { recursive: true, force: true });
    }
  });
});

test("firebase.json serves every page at its path", () => {
  const hosting = JSON.parse(read('firebase.json')).hosting;
  const rewrites = new Map(hosting.rewrites.filter((r) => r.destination).map((r) => [r.source, r.destination]));
  // An exact path: Hosting's "source": "/en" also takes /en/, and would send it to itself.
  const redirects = new Map(hosting.redirects.filter((r) => r.regex).map((r) => [r.regex, r.destination]));
  assert.ok(!hosting.redirects.some((r) => translations.some((tag) => r.source?.startsWith(`/${tag}`))), 'no glob redirects for a language');
  for (const path of listed.filter((p) => !p.endsWith('/'))) {
    assert.equal(rewrites.get(path), `${path}.html`, `${path}: a rewrite to its file`);
    assert.equal(rewrite(path).source, path, `${path}: before any other`);
  }
  for (const tag of translations) assert.equal(redirects.get(`^/${tag}$`), `/${tag}/`, `/${tag} to its front page`);
  assert.deepEqual(relative(out, fileOf('/en/')), 'en/index.html');
});

describe('a visitor goes to their language', () => {
  /** Runs [path]'s language script in a browser asking for [languages]; where it sends them, and what it keeps. */
  function visit(path, { languages = ['zh-TW'], picked = null, search = '', userAgent = 'Mozilla/5.0' } = {}) {
    const html = built(path);
    const script = /<script>\n\(function \(\) \{\n  function speaks[\s\S]*?<\/script>/.exec(html)[0].slice('<script>'.length, -'</script>'.length);
    const kept = { siteLanguage: picked };
    let sent = null;
    new Function('location', 'navigator', 'localStorage', 'document', script)(
      { search, hash: '', replace: (to) => (sent = to) },
      { languages, userAgent },
      { getItem: (k) => kept[k], setItem: (k, v) => (kept[k] = v) },
      { addEventListener() {} },
    );
    return { sent, kept: kept.siteLanguage };
  }

  test("by the browser's languages, as the app picks", () => {
    assert.equal(visit('/support', { languages: ['zh-CN'] }).sent, '/zh-Hans/support');
    assert.equal(visit('/zh-Hans/support', { languages: ['fr', 'sv'] }).sent, '/en/support', 'none it speaks: English');
    assert.equal(visit('/support', { languages: ['it-IT'] }).sent, '/it/support');
    assert.equal(visit('/support', { languages: ['de-AT'] }).sent, '/de/support');
    assert.equal(visit('/support', { languages: ['es-MX'] }).sent, '/es/support');
    assert.equal(visit('/support', { languages: ['pt-BR'] }).sent, '/pt-PT/support', 'Brazilian Portuguese gets European');
    assert.equal(visit('/support', { languages: ['pt-PT'] }).sent, '/pt-PT/support');
    assert.equal(visit('/support', { languages: ['zh-TW'] }).sent, null);
  });

  test('a language picked at the foot of a page wins', () => {
    assert.equal(visit('/en/', { languages: ['zh-TW'], picked: 'en' }).sent, null);
    assert.equal(visit('/en/', { languages: ['en'], picked: 'zh-Hant' }).sent, '/');
  });

  test('the app asks for its language with ?lang=, and the site keeps it', () => {
    assert.deepEqual(visit('/privacy', { languages: ['en-US'], search: '?lang=zh-Hant' }), { sent: null, kept: 'zh-Hant' });
    assert.deepEqual(visit('/privacy', { languages: ['zh-TW'], search: '?lang=en' }), { sent: '/en/privacy?lang=en', kept: 'en' });
  });

  test('search engines stay where they are', () => {
    assert.equal(visit('/support', { languages: ['en-US'], userAgent: 'Mozilla/5.0 (compatible; Googlebot/2.1)' }).sent, null);
  });
});

describe("what the guides and the features page quote is what the app says, so a renamed button shows which page to change", () => {
  /** The languages that quote what the app says (English puts it in bold, as it does headings), how, and the app's words (app/lib/l10n). */
  const ARBS = {
    'zh-Hant': ['app_zh.arb', /「([^」]+)」/g],
    'zh-Hans': ['app_zh_Hans.arb', /「([^」]+)」/g],
    ja: ['app_ja.arb', /「([^」]+)」/g],
    ko: ['app_ko.arb', /‘([^’]+)’/g],
    it: ['app_it.arb', /“([^”]+)”/g],
    de: ['app_de.arb', /„([^“]+)“/g],
    es: ['app_es.arb', /«([^»]+)»/g],
    'pt-PT': ['app_pt.arb', /«([^»]+)»/g],
  };
  /**
   * A string as a pattern: what it fills in ({name}, a plural) is anything.
   * Null when it is mostly filled in ({services}的{duties}), which would
   * take almost any words.
   */
  const pattern = (s) => {
    let t = s;
    while (/\{[^{}]*\}/.test(t)) t = t.replace(/\{[^{}]*\}/g, '\u0000');
    if (t.includes('\u0000') && (t.match(/[\p{L}\p{N}]/gu) ?? []).length < 2) return null;
    return new RegExp(`^${t.replace(/[.*+?^${}()|[\]\\]/g, '\\$&').replaceAll('\u0000', '.+')}$`);
  };
  for (const [tag, [arb, quoted]] of Object.entries(ARBS)) {
    test(tag, () => {
      const strings = Object.entries(JSON.parse(read(`app/lib/l10n/${arb}`)))
        .filter(([key, value]) => !key.startsWith('@') && typeof value === 'string')
        .map(([, value]) => value)
        // A plural's words for several too (通知 {count} 位同工 in the languages with plurals).
        .flatMap((s) => [s, ...[...s.matchAll(/other\{((?:[^{}]|\{[^{}]*\})*)\}/g)].map((m) => m[1])]);
      // Its strings, and what they quote: the phone's own buttons the app names (「加入主畫面」).
      const said = [...strings.map(pattern), ...strings.flatMap((s) => [...s.matchAll(quoted)].map((m) => pattern(m[1])))].filter(Boolean);
      // The home screen widget's name is the phone's to show, so it is in the native strings.
      const values = { 'zh-Hant': 'values-b+zh+Hant', 'zh-Hans': 'values-b+zh+Hans', 'pt-PT': 'values-pt' }[tag] ?? `values-${tag}`;
      said.push(pattern(read(`app/android/app/src/main/res/${values}/strings.xml`).match(/name="widget_name">([^<]+)</)[1]));
      const dir = tag === 'zh-Hant' ? 'landing' : `landing/${tag}`;
      const files = ['features.html', ...readdirSync(join(root, dir, 'blog')).map((f) => `blog/${f}`)];
      // Quoted, but not the app's: what a post suggests writing, and Google's sharing settings.
      const examples = ['主日崇拜 2027年2月', '以这张为准', '知道連結的任何人', '知道链接的任何人', '檢視者', '查看者', '不能來的日子', '不能来的日子'];
      // What the phone's browser sheet says once Google Calendar is connected: a
      // page of the app's own, its words not in the .arb.
      const words = read('app/web/calendar-done.html').match(/const words = (\{[\s\S]*?\n {2}\});/)[1];
      const donePage = new Function(`return ${words}`)()[tag].map(pattern);
      for (const file of files) {
        const shown = file === 'blog/calendar.md' ? [...said, ...donePage] : said;
        // Comments are notes for whoever edits, not on the site.
        for (const [quote, words] of read(`${dir}/${file}`).replace(/<!--[\s\S]*?-->/g, '').matchAll(quoted)) {
          if (examples.includes(words)) continue;
          assert.ok(shown.some((p) => p.test(words)), `${dir}/${file}: ${quote} is not in ${arb}`);
        }
      }
    });
  }
});

test("every clip and picture of the app a page shows is in landing/media, in the page's language", () => {
  for (const path of listed) {
    for (const [, src] of built(path).matchAll(/<(?:video|img) [^>]*src="(\/media\/[^"]+)"/g)) {
      assert.ok(existsSync(join(out, src)), `${path}: ${src}`);
      const tag = TAGS.find((t) => path.startsWith(`/${t}/`)) ?? 'zh-Hant';
      // A language whose clips are not recorded yet shows English's.
      const shown = existsSync(join(root, 'landing/media', tag)) ? tag : 'en';
      assert.ok(src.startsWith(`/media/${shown}/`), `${path}: ${src}`);
    }
  }
});

test("the getting-started guide shows 開始使用's steps as pictures, each language its own, at a phone's size", () => {
  for (const tag of TAGS) {
    const html = built(sitePath(tag, '/blog/getting-started/'));
    for (const name of ['start-home', 'start-service', 'start-arrange', 'start-invite']) {
      assert.match(html, new RegExp(`<figure class="clip"><img src="/media/${existsSync(join(root, 'landing/media', tag)) ? tag : 'en'}/${name}\\.jpg" alt="[^"]+" width="393" height="852" loading="lazy"></figure>`), `${tag}: ${name}`);
    }
  }
});

test("every guide the app opens (Guide, app/lib/features/common/site_pages.dart) is a post, in every language", () => {
  const guides = read('app/lib/features/common/site_pages.dart').match(/enum Guide \{([^;]*);/)[1];
  const slugs = [...guides.matchAll(/\w+\('([a-z-]+)'\)/g)].map((m) => m[1]);
  assert.ok(slugs.length > 0);
  for (const slug of slugs) {
    for (const tag of TAGS) assert.ok(listed.includes(sitePath(tag, `/blog/${slug}/`)), `${tag}: /blog/${slug}/`);
  }
});

test("a guide's link off the site (Cloud Shell, GitHub) or to the web app opens a new tab, so the guide stays open beside it", () => {
  const posts = listed.filter((path) => path.includes('/blog/') && !path.endsWith('/blog/'));
  const cloudShell = posts.filter((path) => built(path).includes('https://shell.cloud.google.com/'));
  assert.equal(cloudShell.length, TAGS.length, 'the move guide, in every language');
  assert.ok(posts.some((path) => built(path).includes('<a href="/home"')), 'a guide links to the web app');
  for (const path of posts) {
    const body = built(path).split('<article')[1]?.split('</article>')[0] ?? '';
    for (const [a] of body.matchAll(/<a href="(?:https?:\/\/|\/home")[^>]*>/g)) {
      assert.match(a, / target="_blank" rel="noopener"/, `${path}: ${a}`);
    }
    // Another guide opens in its place.
    for (const [a] of body.matchAll(/<a href="\/(?!home")[^>]*>/g)) assert.doesNotMatch(a, /_blank/, `${path}: ${a}`);
  }
});

test('search engines are asked not to list how to delete an account, nor the web app; the sitemap leaves them out', () => {
  for (const tag of TAGS) {
    assert.match(built(sitePath(tag, '/delete-account')), /<meta name="robots" content="noindex">/, tag);
    assert.ok(!listed.includes(sitePath(tag, '/delete-account')), tag);
  }
  for (const path of listed) assert.doesNotMatch(built(path), /name="robots"/, path);
  // The app's page, at /home and the other paths firebase.json rewrites to it.
  assert.match(read('app/web/index.html'), /<meta name="robots" content="noindex">/);
});

describe("a post's front matter", () => {
  const front = (lines) => {
    const dir = mkdtempSync(join(tmpdir(), 'martha-post-'));
    const file = join(dir, 'a-post.md');
    writeFileSync(file, `---\n${lines.join('\n')}\n---\nBody\n`);
    try {
      return readPost(file);
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  };

  test('drops the quotes around a value, double or single, in every field', () => {
    const post = front(['title: "A title"', "description: 'A description'", 'date: "2026-01-02"']);
    assert.equal(post.title, 'A title');
    assert.equal(post.description, 'A description');
    assert.equal(post.date, '2026-01-02');
  });

  test('keeps quotes and colons inside the value', () => {
    const post = front(['title: "How to plan: a “serving” schedule"', "description: 'Say \"hi\", then go'", 'date: 2026-01-02']);
    assert.equal(post.title, 'How to plan: a “serving” schedule');
    assert.equal(post.description, 'Say "hi", then go');
  });

  test('reads YAML escapes: \\" in double quotes, \'\' in single quotes', () => {
    const post = front(['title: "She said \\"hi\\" \\\\ bye"', "description: 'It''s fine'", 'date: 2026-01-02']);
    assert.equal(post.title, 'She said "hi" \\ bye');
    assert.equal(post.description, "It's fine");
  });

  test('leaves an unquoted value, and a value that only starts or ends with a quote, as it is', () => {
    const post = front(['title: Plain title', 'description: "Quoted" and more', 'date: 2026-01-02']);
    assert.equal(post.title, 'Plain title');
    assert.equal(post.description, '"Quoted" and more');
  });

  test('no built page shows the quotes of its title around it', () => {
    for (const path of listed.filter((p) => p.includes('/blog/') && !p.endsWith('/blog/'))) {
      const html = built(path);
      assert.doesNotMatch(html, /<title>(?:"|&quot;)/, path);
      assert.doesNotMatch(html, /<h1>(?:"|&quot;)/, path);
      assert.doesNotMatch(html, /og:title" content="(?:"|&quot;)/, path);
    }
  });
});

describe("the home page's first screen", () => {
  const outClip = mkdtempSync(join(tmpdir(), 'martha-site-clip-'));
  buildSite({ out: outClip, origin: 'https://marthasit.com', project: 'marthasit', payments: 'off', heroLoop: true });
  process.on('exit', () => rmSync(outClip, { recursive: true, force: true }));
  const home = (tag, dir = out) => readFileSync(fileOf(sitePath(tag, '/'), dir), 'utf8');

  test('has the loop as a muted video in the Traditional Chinese home page, its poster the clip\'s first frame', () => {
    const html = home('zh-Hant', outClip);
    const video = /<video [^>]*class="hero-loop"[\s\S]*?<\/video>/.exec(html)?.[0];
    assert.ok(video);
    assert.match(video, /poster="\/media\/hero-loop-poster\.jpg"/);
    assert.match(video, /width="720" height="1566"/);
    assert.match(video, /\bmuted\b/);
    assert.match(video, /\bloop\b/);
    assert.match(video, /\bplaysinline\b/);
    assert.match(video, /preload="metadata"/);
    assert.doesNotMatch(video, /\bautoplay\b/, 'started by the script, so no script means a picture');
    assert.match(video, /<source src="\/media\/hero-loop\.webm" type="video\/webm">/);
    assert.match(video, /<source src="\/media\/hero-loop\.mp4" type="video\/mp4">/);
  });

  test('keeps its own picture in the other languages, since the clip shows the Chinese app', () => {
    for (const tag of TAGS.filter((t) => t !== 'zh-Hant')) {
      const html = home(tag, outClip);
      assert.doesNotMatch(html, /<video/, tag);
      assert.match(html, /phone-home\.jpg/, tag);
    }
  });

  test('is only pictures when the clip is not there', () => {
    for (const tag of TAGS) {
      const html = home(tag);
      assert.doesNotMatch(html, /<video/, tag);
      assert.match(html, /phone-home\.jpg/, tag);
    }
  });

  test('has a "watch the full intro" button in every language, and loads nothing from YouTube before it is pressed', () => {
    for (const tag of TAGS) {
      for (const html of [home(tag), home(tag, outClip)]) {
        assert.match(html, /<button type="button" class="btn btn-soft intro-watch">[^<]+<\/button>/, tag);
        assert.match(html, /<script type="application\/json" id="intro-text">\{"close": "[^"]+", "pause": "[^"]+", "play": "[^"]+"\}<\/script>/, tag);
        assert.doesNotMatch(html, /<iframe|src="[^"]*youtu/, tag);
      }
    }
    assert.match(home('zh-Hant'), />看完整介紹</);
    assert.match(home('en'), />Watch the full intro</);
  });
});

describe('the guides of 排服事前 and 貼到 LINE 群組', () => {
  test('are in Traditional and Simplified Chinese, linked with each other and from 服事表怎麼排', () => {
    for (const tag of ['zh-Hant', 'zh-Hans']) {
      const at = (slug) => sitePath(tag, `/blog/${slug}/`);
      for (const slug of ['unavailable-dates', 'share-to-line']) assert.ok(listed.includes(at(slug)), at(slug));
      const serving = built(at('church-serving-schedule'));
      assert.ok(serving.includes(`href="${at('unavailable-dates')}"`), tag);
      assert.ok(serving.includes(`href="${at('share-to-line')}"`), tag);
      assert.ok(built(at('share-to-line')).includes(`href="${at('unavailable-dates')}"`), tag);
    }
  });
});

test("no page's title or description calls the home or the features page free", () => {
  const free = /免費|免费|\bfree\b|無料|무료|gratis|gratuit|kostenlos/i;
  for (const tag of TAGS) {
    for (const page of ['/', '/features']) {
      for (const [line] of built(sitePath(tag, page)).matchAll(/^.*(?:<title>|name="description"|og:title|og:description).*$/gm)) {
        assert.doesNotMatch(line, free, `${tag}${page}`);
      }
    }
  }
});

test('every guide is linked from another page than the list, in every language', () => {
  for (const tag of TAGS) {
    const posts = listed.filter((p) => p.startsWith(sitePath(tag, '/blog/')) && !p.endsWith('/blog/'));
    const inTag = listed.filter((p) => (tag === 'zh-Hant' ? pages.includes(p) : p.startsWith(`/${tag}/`)));
    for (const post of posts) {
      const from = inTag.filter((p) => p !== post && !p.endsWith('/blog/') && built(p).includes(`href="${post}"`));
      assert.ok(from.length > 0, `${tag}: nothing links to ${post}`);
    }
  }
});

test('the list of guides has 排服事 apart from using the app', () => {
  const html = built('/blog/');
  const sections = [...html.matchAll(/<h2 class="posts-title">([^<]*)<\/h2>\s*<ul class="posts">([\s\S]*?)<\/ul>/g)];
  assert.deepEqual(sections.map((m) => m[1]), ['排服事', '使用教學']);
  assert.match(sections[0][2], /href="\/blog\/share-to-line\/"/);
  assert.doesNotMatch(sections[0][2], /href="\/blog\/install\/"/);
  assert.match(sections[1][2], /href="\/blog\/install\/"/);
});

describe('what search engines read of a guide', () => {
  // Read from the posts, so setting the launch day changes no test.
  const post = (slug) => readPost(join(root, `landing/blog/${slug}.md`));
  const rewritten = post('church-serving-schedule').updated;
  const added = post('share-to-line').date;
  const data = (html) => [...html.matchAll(/<script type="application\/ld\+json">([\s\S]*?)<\/script>/g)].map((m) => JSON.parse(m[1]));

  test('is an article with its dates, picture and language; a post changed since says when', () => {
    const [article] = data(built('/zh-Hans/blog/church-serving-schedule/'));
    assert.equal(article['@type'], 'Article');
    assert.equal(article.headline, '教会服事表模板：Excel 和 Google 表格，附排法');
    assert.equal(article.datePublished, '2026-11-30');
    assert.equal(article.dateModified, rewritten);
    assert.equal(article.inLanguage, 'zh-Hans');
    assert.deepEqual(article.image, ['https://marthasit.com/media/zh-Hans/load-still.jpg']);
    assert.equal(article.mainEntityOfPage, 'https://marthasit.com/zh-Hans/blog/church-serving-schedule/');
    for (const path of listed.filter((p) => p.includes('/blog/') && !p.endsWith('/blog/'))) assert.equal(data(built(path))[0]['@type'], 'Article', path);
  });

  const words = '<script type="application/json" id="intro-text">{"close": "關閉"}</script>';

  test('has a video as a link to it and a VideoObject, loading nothing from YouTube until pressed, as the home page', () => {
    const { html, videos } = embedVideos('<p><img src="youtube:abc-DEF_123" alt="不能服事的日子" title="2027-01-06"></p>\n', words);
    // Without the script it is a link to the video; intro.js plays it here instead.
    assert.match(html, /<a class="btn btn-soft video-watch" href="https:\/\/www\.youtube\.com\/watch\?v=abc-DEF_123" data-video="abc-DEF_123" target="_blank" rel="noopener">不能服事的日子<\/a>/);
    assert.doesNotMatch(html, /<iframe|<img|src="[^"]*(?:youtu|ytimg)/);
    assert.ok(html.includes(words));
    assert.ok(html.includes('<script src="/intro.js" defer></script>'));
    assert.deepEqual(videos, [{ id: 'abc-DEF_123', name: '不能服事的日子', uploadDate: '2027-01-06' }]);
    assert.throws(() => embedVideos('<img src="youtube:abc" alt="x">', words), /date/);
    assert.throws(() => embedVideos('<img src="youtube:abc" alt="x" title="2027-01-13abc">', words), /date/);
  });

  test('adds no script to a post with no video', () => {
    assert.equal(embedVideos('<p>Body</p>\n', words).html, '<p>Body</p>\n');
  });

  /** Runs intro.js in a page with [links] to videos; what pressing them adds to it. */
  function intro(links) {
    const added = [];
    const element = (tag) => {
      const listeners = {};
      return {
        tag, children: [], dataset: {}, style: {}, listeners,
        setAttribute(k, v) { this[k] = v; },
        appendChild(c) { this.children.push(c); },
        addEventListener(type, f) { listeners[type] = f; },
        querySelector() { return this.children[0]; },
        contains: () => true,
        focus() {},
        remove() { added.splice(added.indexOf(this), 1); },
      };
    };
    const anchors = links.map((id) => Object.assign(element('a'), { dataset: { video: id }, textContent: '影片' }));
    const document = {
      body: { style: {}, appendChild: (c) => added.push(c) },
      querySelector: () => null,
      querySelectorAll: (q) => (q === 'a.video-watch' ? anchors : []),
      getElementById: () => ({ textContent: '{"close": "關閉", "pause": "暫停影片", "play": "播放影片"}' }),
      createElement: element,
      addEventListener() {},
      removeEventListener() {},
    };
    new Function('window', 'document', read('landing/intro.js'))({ matchMedia: () => ({ matches: false }) }, document);
    return { added, anchors };
  }
  const press = (a, keys = {}) => {
    let stayed = false;
    a.listeners.click({ button: 0, preventDefault: () => (stayed = true), ...keys });
    return stayed;
  };

  test('plays a pressed video here, in the home page’s lightbox, upright', () => {
    const { added, anchors } = intro(['abc-DEF_123']);
    assert.equal(added.length, 0, 'nothing before it is pressed');
    assert.ok(press(anchors[0]), 'the link is not followed');
    const [dialog] = added;
    assert.equal(dialog.className, 'lightbox vertical');
    const iframe = dialog.children[1].children[0];
    assert.equal(iframe.src, 'https://www.youtube-nocookie.com/embed/abc-DEF_123?autoplay=1&rel=0');
  });

  test('leaves a link opened in a new tab to the browser', () => {
    const { added, anchors } = intro(['abc']);
    assert.ok(!press(anchors[0], { metaKey: true }));
    assert.equal(added.length, 0);
  });

  test('the sitemap can say when each guide last changed, and the script prints it beside the path', () => {
    const dir = mkdtempSync(join(tmpdir(), 'martha-site-cli-'));
    try {
      const printed = execFileSync('node', [join(root, 'scripts/build-site.mjs'), dir, '--origin', 'https://marthasit.com'], { encoding: 'utf8' }).split('\n');
      assert.ok(printed.includes(`/blog/share-to-line/ ${added}`));
      assert.ok(printed.includes('/features'));
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
    assert.equal(listed.lastmod['/blog/church-serving-schedule/'], rewritten);
    assert.equal(listed.lastmod['/blog/share-to-line/'], added);
    // The list is as new as its newest guide.
    const guides = Object.keys(listed.lastmod).filter((path) => /^\/blog\/[^/]+\/$/.test(path));
    assert.ok(guides.length > 2);
    assert.equal(listed.lastmod['/blog/'], guides.map((path) => listed.lastmod[path]).sort().at(-1));
    assert.equal(listed.lastmod['/features'], undefined);
  });
});

test("the home page's links to guides carry the guides' titles", () => {
  for (const tag of TAGS) {
    for (const [, href, text] of built(sitePath(tag, '/')).matchAll(/<li><a href="((?:\/[a-zA-Z-]+)?\/blog\/(?:church-serving-schedule|small-group-attendance)\/)">([^<]*)<\/a><\/li>/g)) {
      const title = /<h1>([^<]*)<\/h1>/.exec(built(href))[1];
      assert.equal(text, title, tag);
    }
  }
});

test("a guide's list of others to read carries their titles", () => {
  const titled = ['church-serving-schedule', 'small-group-attendance', 'sunday-service-order', 'usher-checklist'];
  for (const path of listed.filter((p) => p.includes('/blog/') && !p.endsWith('/blog/'))) {
    for (const [, href, slug, text] of built(path).matchAll(/<li><a href="((?:\/[a-zA-Z-]+)?\/blog\/([a-z-]+)\/)">([^<]*)<\/a><\/li>/g)) {
      if (titled.includes(slug)) assert.equal(text, /<h1>([^<]*)<\/h1>/.exec(built(href))[1], path);
    }
  }
});

test('a guide declares its own section of the list, the same in every language', () => {
  for (const file of readdirSync(join(root, 'landing/blog'))) {
    const section = (tag) => readPost(join(root, 'landing', tag, 'blog', file)).section;
    for (const tag of translations) {
      if (existsSync(join(root, 'landing', tag, 'blog', file))) assert.equal(section(tag), section(''), `${tag}/${file}`);
    }
  }
});

describe('the production site is not built with a post dated in the future', () => {
  const posts = TAGS.flatMap((tag) => {
    const dir = join(root, 'landing', tag === 'zh-Hant' ? '' : tag, 'blog');
    return readdirSync(dir).map((f) => readPost(join(dir, f)));
  });
  const latest = posts.map((p) => p.updated ?? p.date).sort().at(-1);
  const dayBefore = new Date(Date.parse(latest) - 86400000).toISOString().slice(0, 10);

  test('names each file dated after today, by its date or its updated', () => {
    assert.throws(() => checkDates(dayBefore), (e) => e.message.includes(latest) && /blog\/[a-z-]+\.md/.test(e.message));
    assert.doesNotThrow(() => checkDates(latest));
  });

  test('the script checks with --check-dates', () => {
    const run = spawnSync('node', [join(root, 'scripts/build-site.mjs'), '--check-dates', '--today', dayBefore], { encoding: 'utf8' });
    assert.equal(run.status, 1);
    assert.match(run.stderr, /dated after/);
    assert.equal(spawnSync('node', [join(root, 'scripts/build-site.mjs'), '--check-dates', '--today', latest]).status, 0);
  });
});
