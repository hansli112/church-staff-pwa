// A page's own Content-Security-Policy for scripts: its inline scripts by
// their hashes, so an injected one does not run.
//
// firebase.json's header has the rest of the policy (what may be fetched,
// framed, posted to) and has to say 'unsafe-inline': a header is the same
// for every page and release, and each page's inline scripts are its own (a
// release's shell names the release, a website page its translations). The
// browser enforces both, so what runs is what this one allows.
//
//   node scripts/csp.mjs <page.html>…   (a page that has one is left alone)
import { createHash } from 'node:crypto';
import { readFileSync, realpathSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

/**
 * Where the app's page gets scripts besides this site: the Firebase JS SDK,
 * Google's helper for the sign-in popup, GA4. 'unsafe-eval' is for Safari
 * 15, which Flutter still supports: before 16 it knows no
 * 'wasm-unsafe-eval' and refuses CanvasKit without this; dart2js's output
 * makes functions from strings too (unless built with --csp).
 */
export const APP_SCRIPTS = ["'unsafe-eval'", 'https://www.gstatic.com', 'https://apis.google.com', 'https://www.googletagmanager.com'];

/** [text] of an inline script, as a policy names it. */
export const scriptHash = (text) => `'sha256-${createHash('sha256').update(text).digest('base64')}'`;

const SCRIPT = /<script\b([^>]*)>([\s\S]*?)<\/script>/g;

/** The hashes of [html]'s inline scripts; not of data (JSON, structured data), which never runs. */
function inlineHashes(html) {
  return [...html.matchAll(SCRIPT)]
    .filter(([, attributes]) => !/\ssrc=/.test(attributes) && /^(?:|module|text\/javascript)$/.test(/\stype="([^"]*)"/.exec(attributes)?.[1] ?? ''))
    .map(([, , text]) => scriptHash(text));
}

/** [html] with a policy, ahead of its scripts, that runs this site's, [sources]', its own inline ones and those of [hashes]. */
export function scriptPolicy(html, { sources = [], hashes = [] } = {}) {
  const handler = /<[a-z][^>]*\s(on[a-z]+)=/i.exec(html.replace(SCRIPT, ''));
  if (handler) throw new Error(`${handler[1]}= in a page's HTML never runs under its policy: use addEventListener`);
  const allowed = [...new Set(["'self'", ...sources, ...inlineHashes(html), ...hashes])];
  const out = html.replace('<head>', () => `<head><meta http-equiv="Content-Security-Policy" content="script-src ${allowed.join(' ')}">`);
  if (out === html) throw new Error('no <head> to put the policy in');
  return out;
}

if (process.argv[1] && fileURLToPath(import.meta.url) === realpathSync(process.argv[1])) {
  for (const path of process.argv.slice(2)) {
    const html = readFileSync(path, 'utf8');
    if (!html.includes('http-equiv="Content-Security-Policy"')) writeFileSync(path, scriptPolicy(html));
  }
}
