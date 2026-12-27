import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, test } from 'node:test';

import { LANGUAGES, sitePath } from '../build-site.mjs';
import { directives, header, hosting } from './hosting.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '../..');
const read = (path) => readFileSync(join(root, path), 'utf8');

const WEBSITE = Object.keys(LANGUAGES).flatMap((tag) =>
  ['/', '/features', '/support', '/privacy', '/terms', '/delete-account', '/blog/', '/blog/calendar/'].map((page) => sitePath(tag, page)));
const APP = ['/home', '/me/members', '/rosters/abc/2027-01-03', '/login', '/app.html', '/c/grace', '/c/grace/join/AB12', '/releases/0123456789abcdef0123/app.html', '/calendar-done.html'];

describe('security headers', () => {
  for (const path of [...WEBSITE, ...APP, '/no-such-page', '/firebase-messaging-sw.js', '/main.dart.0123456789.wasm']) {
    test(`on ${path}`, () => {
      assert.equal(header(path, 'x-content-type-options'), 'nosniff');
      assert.equal(header(path, 'x-frame-options'), 'DENY');
      assert.deepEqual(directives(header(path, 'content-security-policy'))['frame-ancestors'], ["'none'"], 'says the same as X-Frame-Options');
      assert.equal(header(path, 'referrer-policy'), 'strict-origin-when-cross-origin');
      // `same-origin` would cut the Google and Apple sign-in popup off from the app.
      assert.equal(header(path, 'cross-origin-opener-policy'), 'same-origin-allow-popups');
    });
  }

  test('no page may use the microphone, location or payment, and what the app uses is left alone', () => {
    const policy = header('/home', 'permissions-policy');
    for (const feature of ['microphone', 'geolocation', 'payment', 'usb']) assert.match(policy, new RegExp(`(?:^|, )${feature}=\\(\\)`));
    assert.doesNotMatch(policy, /camera|clipboard|share|fullscreen|autoplay|encrypted-media|picture-in-picture/);
  });
});

describe('Content-Security-Policy', () => {
  test("the app's lets through what it uses, and no other site", () => {
    for (const path of APP) {
      const csp = directives(header(path, 'content-security-policy'));
      assert.deepEqual(csp['default-src'], ["'self'"]);
      // The Firebase JS SDK, the sign-in popup's helper, GA4.
      for (const from of ['https://www.gstatic.com', 'https://apis.google.com', 'https://www.googletagmanager.com']) assert.ok(csp['script-src'].includes(from), from);
      // Firestore, Auth, Storage, Installations, FCM; the callables; the
      // SDK and fonts, fetched by the engine and the app's worker; GA4; picked photos.
      for (const to of ["'self'", 'https://*.googleapis.com', 'https://www.gstatic.com', 'https://fonts.gstatic.com', 'https://*.google-analytics.com', 'https://analytics.google.com', 'blob:']) assert.ok(csp['connect-src'].includes(to), to);
      for (const project of ['marthasit', 'marthasit-dev']) {
        assert.ok(csp['connect-src'].includes(`https://asia-east1-${project}.cloudfunctions.net`), project);
        assert.ok(csp['frame-src'].includes(`https://${project}.firebaseapp.com`), 'the Auth iframe (/__/auth/iframe)');
      }
      // Logos and 備註 pictures.
      assert.ok(csp['img-src'].includes('https://firebasestorage.googleapis.com'));
      assert.deepEqual(csp['object-src'], ["'none'"]);
      assert.deepEqual(csp['base-uri'], ["'self'"]);
      for (const [name, sources] of Object.entries(csp)) assert.ok(!sources.some((s) => ['*', 'https:', 'http:'].includes(s)), name);
    }
  });

  test("the website's has only the website's: videos, this month's support, ECPay", () => {
    const gateways = [...read('functions/src/fundingEcpay.ts').matchAll(/'(https:\/\/payment[^/']*)\//g)].map((m) => m[1]);
    assert.equal(gateways.length, 2);
    for (const path of WEBSITE) {
      const csp = directives(header(path, 'content-security-policy'));
      assert.deepEqual(csp['default-src'], ["'self'"], path);
      assert.deepEqual(csp['script-src'], ["'self'", "'unsafe-inline'"], path);
      assert.deepEqual(csp['style-src'], ["'self'"]);
      assert.deepEqual(csp['frame-src'], ['https://www.youtube-nocookie.com']);
      // A playing video's thumbnail, which Chrome loads from the page for its media controls.
      assert.deepEqual(csp['img-src'], ["'self'", 'data:', 'https://i.ytimg.com']);
      assert.deepEqual(csp['connect-src'], ["'self'", 'https://firestore.googleapis.com']);
      assert.deepEqual(csp['form-action'], ["'self'", ...gateways].sort());
      assert.deepEqual(csp['object-src'], ["'none'"]);
    }
  });
});

test('source maps and dot files stay off the site', () => {
  assert.ok(hosting.ignore.includes('**/*.map'));
  assert.ok(hosting.ignore.includes('**/.!(well-known)'));
});
