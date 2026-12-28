// REGION_URL: where the consent script asks whether to ask (landing/consent.js
// fetches {"ask":true|false}). One setting for the website and the web app,
// /region.json of the same site unless the deploy gives another. A file on
// another domain (a Hosting site of its own) also has to be allowed by the
// pages' connect-src, so deploy.sh deploys with a copy of firebase.json that
// does:
//
//   node scripts/region-url.mjs <url> <firebase.json> <copy.json>
import { readFileSync, realpathSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

export const DEFAULT_REGION_URL = '/region.json';

/** [url]'s origin, null for a path of this site; throws for anything else. It goes into a script and a header. */
export function regionOrigin(url) {
  if (/^\/[A-Za-z0-9._\/-]*$/.test(url) && !url.startsWith('//')) return null;
  if (/^https:\/\/[A-Za-z0-9.-]+(?::\d+)?\/[A-Za-z0-9._\/-]*$/.test(url)) return new URL(url).origin;
  throw new Error(`REGION_URL has to be a path or an https address: ${url}`);
}

/** firebase.json's [config], with [url]'s domain in every policy's connect-src. */
export function withRegion(config, url) {
  const origin = regionOrigin(url);
  if (!origin) return config;
  const allow = (value) => value.replace(/(^|; )(connect-src [^;]*)/, (_, start, directive) => `${start}${directive} ${origin}`);
  const headers = config.hosting.headers.map((rule) => ({
    ...rule,
    headers: rule.headers.map((h) => (h.key === 'Content-Security-Policy' ? { ...h, value: allow(h.value) } : h)),
  }));
  return { ...config, hosting: { ...config.hosting, headers } };
}

if (process.argv[1] && fileURLToPath(import.meta.url) === realpathSync(process.argv[1])) {
  const [url, from, to] = process.argv.slice(2);
  writeFileSync(to, `${JSON.stringify(withRegion(JSON.parse(readFileSync(from, 'utf8')), url), null, 2)}\n`);
}
