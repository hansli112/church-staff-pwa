// What a build with ANALYTICS_CONSENT=on puts in the website and the app's
// page, and that a build without it has none of it (#306).
import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, test } from 'node:test';

import { LANGUAGES, buildSite, sitePath } from '../build-site.mjs';
import { scriptHash } from '../csp.mjs';
import { withRegion } from '../region-url.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const appShell = readFileSync(join(root, 'app/web/index.html'), 'utf8');

function build(consent, regionUrl) {
  const out = mkdtempSync(join(tmpdir(), 'martha-consent-'));
  process.on('exit', () => rmSync(out, { recursive: true, force: true }));
  writeFileSync(join(out, 'app.html'), appShell);
  buildSite({ out, origin: 'https://marthasit.com', project: 'marthasit', heroLoop: false, consent, ...(regionUrl && { regionUrl }) });
  return (file) => readFileSync(join(out, file), 'utf8');
}
const on = build('on');
const off = build('off');

const inline = (html) => [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((m) => m[1]);
const consentScript = (html) => inline(html).find((s) => s.includes('/*martha-consent*/'));
const policy = (html) => /<meta http-equiv="Content-Security-Policy" content="script-src ([^"]*)">/.exec(html)?.[1] ?? '';

const PAGES = ['index.html', 'features.html', 'privacy.html', 'terms.html', 'delete-account.html', 'blog/index.html', 'blog/for-staff/index.html', 'de/index.html', 'pt-PT/privacy.html'];

describe('with consent on', () => {
  test("every page of the website runs the script, allowed by the page's own policy", () => {
    for (const file of PAGES) {
      const html = on(file);
      const script = consentScript(html);
      assert.ok(script, file);
      assert.ok(policy(html).includes(scriptHash(script)), file);
      assert.match(html, /<link rel="stylesheet" href="\/site\.css">/);
    }
    assert.match(on('site.css'), /\.ck \{/);
  });

  test('the support page (it takes payments) and the 404 page do not', () => {
    for (const file of ['support.html', 'de/support.html', '404.html']) assert.equal(consentScript(on(file)), undefined, file);
  });

  test('every page with a foot has Cookie settings there; the support page links to the privacy policy instead', () => {
    for (const tag of Object.keys(LANGUAGES)) {
      const privacy = `${sitePath(tag, '/privacy')}#analytics`;
      const prefix = tag === 'zh-Hant' ? '' : `${tag}/`;
      for (const file of ['index.html', 'privacy.html', 'terms.html']) {
        assert.ok(on(prefix + file).includes(`<a href="${privacy}" data-cookie-settings>`), prefix + file);
      }
      assert.ok(on(`${prefix}support.html`).includes(`<a href="${privacy}">`), prefix);
    }
    assert.ok(on('index.html').includes('data-cookie-settings>Cookie 設定</a>'));
    assert.ok(on('de/index.html').includes('data-cookie-settings>Cookie-Einstellungen</a>'));
  });

  test("the app's page gets the script and its styles, after the invite code's", () => {
    const html = on('app.html');
    assert.ok(consentScript(html));
    assert.ok(html.indexOf('/*martha-ga*/') < html.indexOf('/*martha-consent*/'));
    assert.match(html, /<style>[^<]*\.ck \{/);
    assert.doesNotMatch(html, /<!--analytics-consent-->/);
  });
});

describe('with consent off (the default)', () => {
  test('nothing of it is in the website or the app', () => {
    for (const file of [...PAGES, 'support.html', 'site.css']) assert.doesNotMatch(off(file), /martha-consent|data-cookie-settings|Cookie 設定|\.ck\b/, file);
    assert.equal(off('app.html'), appShell);
  });
});

test('「Cookie 設定」 reads the same on the box, at the foot of the website and in the app, in all nine languages', () => {
  const js = readFileSync(join(root, 'landing/consent.js'), 'utf8');
  const arb = { 'zh-Hant': 'zh', 'zh-Hans': 'zh_Hans', 'pt-PT': 'pt' };
  assert.equal(Object.keys(LANGUAGES).length, 9);
  for (const tag of Object.keys(LANGUAGES)) {
    const title = new RegExp(`^ *'?${tag}'?: \\['([^']*)'`, 'm').exec(js)?.[1];
    const app = JSON.parse(readFileSync(join(root, `app/lib/l10n/app_${arb[tag] ?? tag}.arb`), 'utf8')).cookieSettings;
    const foot = /data-cookie-settings>([^<]*)<\/a>/.exec(on(`${tag === 'zh-Hant' ? '' : `${tag}/`}index.html`))?.[1];
    assert.ok(title, tag);
    assert.deepEqual({ foot, app }, { foot: title, app: title }, tag);
  }
});

test("the box's text grows with the reader's font size, its buttons with it", () => {
  const css = readFileSync(join(root, 'landing/consent.css'), 'utf8');
  assert.doesNotMatch(css, /font-size: *[0-9.]+px/);
  const button = /\.ck-btns button \{([^}]*)\}/.exec(css)[1];
  assert.match(button, /(^|[ ;])min-height: 44px;/);
  assert.doesNotMatch(button, /(^|[ ;])height:|white-space: nowrap/);
});

test('German words in the footer break with hyphens, not anywhere, when consent is on', () => {
  const rule = /:lang\(de\) \.foot-links a \{[^}]*hyphens: auto;[^}]*overflow-wrap: normal;/;
  assert.match(on('site.css'), rule);
  assert.equal(off('site.css'), readFileSync(join(root, 'landing/site.css'), 'utf8'));
  assert.doesNotMatch(off('site.css'), rule);
});

describe('where the region file is fetched from (REGION_URL)', () => {
  const elsewhere = 'https://marthasit-region.web.app/region.json';
  const moved = build('on', elsewhere);

  test("the same address in the website's script and the app's; /region.json unless given", () => {
    for (const file of ['index.html', 'de/privacy.html', 'app.html']) {
      assert.ok(consentScript(moved(file)).includes(`var REGION_URL = '${elsewhere}';`), file);
      assert.ok(consentScript(on(file)).includes("var REGION_URL = '/region.json';"), file);
    }
  });

  test('anything but an https address or a path of this site fails the build', () => {
    for (const bad of ['http://example.com/region.json', "/a';alert(1)//", 'region.json', '//example.com/region.json']) {
      assert.throws(() => build('on', bad), /REGION_URL/, bad);
    }
  });

  test('its domain may be fetched from, by every page that may fetch', () => {
    const config = JSON.parse(readFileSync(join(root, 'firebase.json'), 'utf8'));
    const policies = (c) => c.hosting.headers.flatMap((r) => r.headers).filter((h) => h.key === 'Content-Security-Policy').map((h) => h.value);
    const connect = (policy) => /(?:^|; )connect-src ([^;]*)/.exec(policy)?.[1].split(' ');
    const changed = policies(withRegion(config, elsewhere));
    const before = policies(config);
    assert.ok(before.length >= 2);
    before.forEach((policy, i) => {
      if (!connect(policy)) return assert.equal(changed[i], policy);
      assert.deepEqual(connect(changed[i]), [...connect(policy), 'https://marthasit-region.web.app']);
      assert.equal(changed[i].replace(' https://marthasit-region.web.app', ''), policy);
    });
    assert.deepEqual(withRegion(config, '/region.json'), config);
  });
});
