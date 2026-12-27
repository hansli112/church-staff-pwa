import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { mkdtempSync, readFileSync, readdirSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';

import { buildSite } from '../build-site.mjs';
import { APP_SCRIPTS, scriptPolicy } from '../csp.mjs';
import { directives, header } from './hosting.mjs';

const sha = (text) => `'sha256-${createHash('sha256').update(text).digest('base64')}'`;
/** What [html]'s own policy (a meta) lets run, and that it comes before any script. */
function allowed(html) {
  const meta = /<meta http-equiv="Content-Security-Policy" content="([^"]*)">/.exec(html);
  assert.ok(meta, 'has a policy');
  assert.ok(meta.index < html.indexOf('<script'), 'a policy says nothing about the scripts before it');
  return directives(meta[1])['script-src'];
}

test('a page runs its own inline scripts and no other', () => {
  const html = scriptPolicy('<html><head>\n<script>one()</script><script src="/a.js"></script><script type="application/json">{}</script></head><body><script id="x">\ntwo()\n</script></body></html>');
  assert.deepEqual(allowed(html), ["'self'", sha('one()'), sha('\ntwo()\n')]);
});

test("the app's page also runs Firebase's and Google's, and the scripts it is told of", () => {
  const html = scriptPolicy('<head></head><script>one()</script>', { sources: APP_SCRIPTS, hashes: [sha('later()')] });
  const sources = allowed(html);
  for (const s of ["'self'", 'https://www.gstatic.com', 'https://apis.google.com', 'https://www.googletagmanager.com', sha('one()'), sha('later()')]) assert.ok(sources.includes(s), s);
  assert.ok(!sources.includes("'unsafe-inline'"));
});

test("the app's page and its header allow scripts from the same places: a new one goes in both", () => {
  const inHeader = directives(header('/home', 'content-security-policy'))['script-src'].filter((s) => !["'self'", "'unsafe-inline'"].includes(s));
  assert.deepEqual([...APP_SCRIPTS].sort(), inHeader.sort(), "APP_SCRIPTS in scripts/csp.mjs, and the app's script-src in firebase.json");
});

test('a page with an event handler in its HTML is refused: no hash lets one run', () => {
  assert.throws(() => scriptPolicy('<head></head><button onclick="go()">'), /onclick/);
});

test("every page of the website has a policy that takes each of the page's inline scripts", (t) => {
  const out = mkdtempSync(join(tmpdir(), 'martha-csp-'));
  t.after(() => rmSync(out, { recursive: true, force: true }));
  buildSite({ out, origin: 'https://marthasit.com', project: 'marthasit', payments: 'on' });
  const pages = readdirSync(out, { recursive: true }).filter((f) => f.endsWith('.html'));
  assert.ok(pages.includes('404.html') && pages.length > 100);
  for (const page of pages) {
    const html = readFileSync(join(out, page), 'utf8');
    const sources = allowed(html);
    assert.ok(!sources.includes("'unsafe-inline'") && !sources.includes("'unsafe-eval'"), page);
    for (const [, attributes, text] of html.matchAll(/<script([^>]*)>([\s\S]*?)<\/script>/g)) {
      if (!/src=|application\//.test(attributes)) assert.ok(sources.includes(sha(text)), `${page}: ${text.slice(0, 60)}`);
    }
  }
});
