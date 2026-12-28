// The script in app/web/index.html that keeps invite codes out of what goes
// to Google Analytics (#301). The requests are as gtag.js builds them.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const html = readFileSync(join(root, 'app/web/index.html'), 'utf8');
const script = /<script>\s*(\/\*martha-ga\*\/[\s\S]*?)<\/script>/.exec(html)?.[1];

const GA = 'https://www.google-analytics.com/g/collect?v=2&tid=G-TEST';
const APP = 'https://marthasit.com';

/** A page with the script run, and what then left the browser. */
function open({ elements = true } = {}) {
  assert.ok(script, 'index.html has the script');
  const sent = [];
  class XMLHttpRequest {
    open(method, url) { this.url = String(url); }
    send(body) { sent.push({ url: this.url, body }); }
  }
  const window = {
    fetch: (url, init) => { sent.push({ url: String(url), body: init?.body }); },
    navigator: { sendBeacon(url, body) { assert.equal(this, window.navigator); sent.push({ url: String(url), body }); return true; } },
    XMLHttpRequest,
  };
  // As in a browser, `src` is an accessor on the prototype that loads it.
  const element = () => class {
    set src(value) { this.loaded = value; sent.push({ url: String(value) }); }
    get src() { return this.loaded ?? ''; }
  };
  if (elements) {
    window.HTMLImageElement = element();
    window.HTMLScriptElement = element();
  }
  runInNewContext(script, { window, URL, location: new URL(`${APP}/home`) });
  return { window, sent };
}

/** The GA hit for a page at [dl], come from [dr]. */
const hit = (dl, dr) => `${GA}&${new URLSearchParams({ dl, ...(dr && { dr }) })}`;
const param = (url, name) => new URL(url).searchParams.get(name);

test('the invite code leaves neither the address nor the referrer; the rest stays', () => {
  const { window, sent } = open();
  window.fetch(
    hit(`${APP}/c/grace/join/SECRET1?utm_source=line&utm_medium=social`, 'https://line.me/c/x/join/SECRET2'),
    { method: 'POST' },
  );
  assert.equal(param(sent[0].url, 'dl'), `${APP}/c/grace/join/_code_?utm_source=line&utm_medium=social`);
  assert.equal(param(sent[0].url, 'dr'), 'https://line.me/c/x/join/_code_');
  assert.equal(param(sent[0].url, 'tid'), 'G-TEST');
});

test("the app's own requests keep the code: joining needs it", () => {
  const { window, sent } = open();
  const url = 'https://asia-east1-marthasit.cloudfunctions.net/joinChurch';
  const body = JSON.stringify({ link: `${APP}/c/grace/join/SECRET1` });
  const request = { url: `${APP}/c/grace/join/SECRET1` };
  window.fetch(url, { body });
  window.fetch(request);
  window.navigator.sendBeacon('/client-error', body);
  assert.deepEqual(sent[0], { url, body });
  assert.equal(sent[1].url, String(request));
  assert.deepEqual(sent[2], { url: '/client-error', body });
});

test('page changes and other fields: every line of a batch, sent any way, however often encoded', () => {
  const { window, sent } = open();
  // /login?from=%2Fc%2Fgrace%2Fjoin%2FSECRET1, and the older invite link.
  const login = `${APP}/login?from=${encodeURIComponent('/c/grace/join/SECRET1?utm_source=line')}`;
  const old = `${APP}/welcome/join/SECRET2`;
  const body = [
    new URLSearchParams({ en: 'page_view', dl: login, dr: old }),
    new URLSearchParams({ en: 'click', 'ep.link_url': `${APP}/get-app?from=${encodeURIComponent(login)}` }),
  ].join('\r\n');

  window.fetch(hit(login, old), { body });
  window.navigator.sendBeacon(hit(login, old), body);
  const request = new window.XMLHttpRequest();
  request.open('POST', hit(login, old));
  request.send(body);

  assert.equal(sent.length, 3);
  for (const s of sent) {
    const all = decodeURIComponent(decodeURIComponent(decodeURIComponent(s.url + s.body)));
    assert.doesNotMatch(all, /SECRET/);
    assert.equal(param(s.url, 'dl'), `${APP}/login?from=%2Fc%2Fgrace%2Fjoin%2F_code_%3Futm_source%3Dline`);
    assert.equal(param(s.url, 'dr'), `${APP}/welcome/join/_code_`);
    assert.equal(s.body.split('\r\n').length, 2);
  }
});

test('a calendar subscription token is not sent either', () => {
  const { window, sent } = open();
  window.fetch(hit(`${APP}/home`, `${APP}/ical/Ab_c-123XYZ.ics`));
  assert.equal(param(sent[0].url, 'dr'), `${APP}/ical/_code_.ics`);
});

test("screen names and the app's own pages are sent as they are", () => {
  const { window, sent } = open();
  const url = hit(`${APP}/me/invites`, `${APP}/c/grace`);
  const body = String(new URLSearchParams({ en: 'screen_view', 'ep.screen_name': '/c/:churchId/join/:code' }));
  window.fetch(url, { body });
  assert.deepEqual(sent[0], { url, body });
});

const DIAGNOSTIC = 'https://www.googletagmanager.com/td?id=G-TEST';
const diagnostic = (path) => `${DIAGNOSTIC}&${new URLSearchParams({ dl: `marthasit.com${path}` })}`;

test("gtag's diagnostics and fallback hits, sent as an image, a script or a fetch", () => {
  for (const url of [diagnostic('/c/grace/join/SECRET1'), diagnostic('/welcome/join/SECRET1'), hit(`${APP}/c/grace/join/SECRET1`)]) {
    const { window, sent } = open();
    const image = new window.HTMLImageElement();
    image.src = url;
    const tag = new window.HTMLScriptElement();
    // A TrustedScriptURL, as gtag.js may give: not a string.
    tag.src = { toString: () => url };
    window.fetch(url);

    assert.equal(sent.length, 3);
    for (const s of sent) assert.equal(s.url, url.replace('SECRET1', '_code_'));
    assert.equal(image.src, sent[0].url);
  }
});

test('other images and scripts are loaded as given', () => {
  const { window } = open();
  const given = [
    '/main.dart.js',
    `${APP}/c/grace/join/SECRET1`,
    'https://lh3.googleusercontent.com/a/join/avatar',
    { toString: () => 'https://apis.google.com/js/api.js?onload=x' },
    'https://www.googletagmanager.com/gtag/js?id=G-TEST&l=dataLayer',
  ];
  for (const src of given) {
    for (const type of [window.HTMLImageElement, window.HTMLScriptElement]) {
      const element = new type();
      element.src = src;
      assert.equal(element.loaded, src);
    }
  }
});

test('a browser without those element classes is left alone', () => {
  const { window, sent } = open({ elements: false });
  window.fetch(diagnostic('/c/grace/join/SECRET1'));
  assert.equal(sent[0].url, diagnostic('/c/grace/join/_code_'));
});

test('in Europe (#306, the consent script says so) the church in an address is not sent either', () => {
  const { window, sent } = open();
  const url = hit(`${APP}/c/grace/join/SECRET1`, `${APP}/login?from=${encodeURIComponent('/c/grace')}`);
  window.fetch(url);
  assert.equal(param(sent[0].url, 'dl'), `${APP}/c/grace/join/_code_`);
  window.marthaNoChurch = true;
  window.fetch(url);
  assert.equal(param(sent[1].url, 'dl'), `${APP}/c/_church_/join/_code_`);
  assert.equal(param(sent[1].url, 'dr'), `${APP}/login?from=%2Fc%2F_church_`);
});

test("in Europe, a church ID in the address's query (#307's /heard-from?church=) is masked too, however encoded", () => {
  const { window, sent } = open();
  window.marthaNoChurch = true;
  const heard = `${APP}/heard-from?church=Ab3_x-9&church_kind=new`;
  // As it is, inside /login's `from`, and both again in the fields of a hit.
  const login = `${APP}/login?from=${encodeURIComponent('/heard-from?x=1&church=Ab3_x-9&y=2')}`;
  window.fetch(hit(heard, login), { body: new URLSearchParams({ 'ep.link_url': login }).toString() });
  assert.equal(param(sent[0].url, 'dl'), `${APP}/heard-from?church=_church_&church_kind=new`);
  assert.equal(param(sent[0].url, 'dr'), `${APP}/login?from=${encodeURIComponent('/heard-from?x=1&church=_church_&y=2')}`);
  assert.equal(new URLSearchParams(sent[0].body).get('ep.link_url'), param(sent[0].url, 'dr'));
  window.marthaNoChurch = false;
  window.fetch(hit(heard));
  assert.equal(param(sent[1].url, 'dl'), heard);
});

test('a duty name in the address (#313, /me/groups/duty?name=) is not sent, wherever the visitor is', () => {
  // As the app builds it (service_settings.dart): what a person typed.
  const duty = `/me/groups/duty?${new URLSearchParams({ service: 'sunday', name: "王小明 & Mary's #1 = 50%" })}`;
  const masked = '/me/groups/duty?service=sunday&name=_name_';
  const login = `${APP}/login?from=${encodeURIComponent(duty)}`;
  const twice = `${APP}/get-app?from=${encodeURIComponent(login)}`;
  for (const europe of [false, true]) {
    const { window, sent } = open();
    window.marthaNoChurch = europe;
    const body = new URLSearchParams({ en: 'click', 'ep.link_url': twice, 'ep.name': 'kept' }).toString();
    window.fetch(hit(APP + duty, login), { body });
    assert.equal(param(sent[0].url, 'dl'), APP + masked);
    assert.equal(param(sent[0].url, 'dr'), `${APP}/login?from=${encodeURIComponent(masked)}`);
    assert.equal(param(sent[0].url, 'tid'), 'G-TEST');
    const fields = new URLSearchParams(sent[0].body);
    assert.equal(
      fields.get('ep.link_url'),
      `${APP}/get-app?from=${encodeURIComponent(`${APP}/login?from=${encodeURIComponent(masked)}`)}`,
    );
    assert.equal(fields.get('ep.name'), 'kept');
  }
});

test('what follows a masked name stays, at every depth, and the app\'s own request keeps the name', () => {
  const { window, sent } = open();
  const page = '/me/groups/duty?name=%E5%8F%B8%E7%90%B4&service=sunday#top';
  const masked = '/me/groups/duty?name=_name_&service=sunday#top';
  const login = (to) => `${APP}/login?from=${encodeURIComponent(to)}&utm_source=line`;
  window.fetch(hit(APP + page, login(page)));
  assert.equal(param(sent[0].url, 'dl'), APP + masked);
  assert.equal(param(sent[0].url, 'dr'), login(masked));
  window.fetch(APP + page);
  assert.equal(sent[1].url, APP + page);
});
