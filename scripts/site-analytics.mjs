// GA4 on the website (SITE_ANALYTICS=on, landing/analytics.js): the ID it
// counts under, and the policies that let it through.
//
//   node scripts/site-analytics.mjs id <app/config> <project>
//   node scripts/site-analytics.mjs config <firebase.json> <copy.json>
//
// firebase.json itself does not let the website's pages reach GA4: deploy.sh
// deploys a copy that does, only while it is on.
import { readFileSync, readdirSync, realpathSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const TAGS = 'https://www.googletagmanager.com';
const ANALYTICS = 'https://*.google-analytics.com';

/** The GA4 ID of [project], from the app's config of that project in [dir]. */
export function measurementId(dir, project) {
  const configs = readdirSync(dir).filter((f) => f.endsWith('.json') && f !== 'example.json').map((f) => JSON.parse(readFileSync(join(dir, f), 'utf8')));
  const id = configs.find((c) => c.FIREBASE_PROJECT_ID === project)?.FIREBASE_MEASUREMENT_ID;
  if (!id) throw new Error(`SITE_ANALYTICS=on needs FIREBASE_MEASUREMENT_ID of ${project} in ${dir}`);
  return id;
}

/**
 * firebase.json's [config], with a rule of their own for the website's pages
 * that count: they may reach GA4, and not what only the support page needs
 * (Firestore, ECPay). The support page and the app keep the policy they have.
 */
export function withAnalytics(config) {
  const { headers } = config.hosting;
  const csp = (rule) => rule.headers.find((h) => h.key === 'Content-Security-Policy');
  const at = headers.findIndex((rule) => rule.regex?.includes('support|') && csp(rule));
  if (at < 0) throw new Error("firebase.json has no policy for the website's pages");
  const site = headers[at];
  const directives = {
    'script-src': (now) => `${now} ${TAGS}`,
    'img-src': (now) => `${now} ${TAGS} ${ANALYTICS}`,
    'connect-src': () => `'self' ${TAGS} ${ANALYTICS} https://analytics.google.com https://*.analytics.google.com`,
    'form-action': () => "'self'",
  };
  const value = csp(site).value.split('; ').map((directive) => {
    const [name] = directive.split(' ', 1);
    return directives[name] ? `${name} ${directives[name](directive.slice(name.length + 1))}` : directive;
  }).join('; ');
  // Of the rules that name a page, Hosting sends the last one's.
  const counted = { regex: site.regex.replace('support|', ''), headers: [{ key: 'Content-Security-Policy', value }] };
  return { ...config, hosting: { ...config.hosting, headers: headers.toSpliced(at + 1, 0, counted) } };
}

if (process.argv[1] && fileURLToPath(import.meta.url) === realpathSync(process.argv[1])) {
  const [command, from, to] = process.argv.slice(2);
  try {
    if (command === 'id' && to) console.log(measurementId(from, to));
    else if (command === 'config' && to) writeFileSync(to, `${JSON.stringify(withAnalytics(JSON.parse(readFileSync(from, 'utf8'))), null, 2)}\n`);
    else throw new Error('usage: site-analytics.mjs id <app/config> <project> | config <firebase.json> <copy.json>');
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
