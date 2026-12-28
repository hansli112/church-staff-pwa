// The site that says whether to ask this visitor for consent to analytics
// ({"ask":true|false} at /region.json, fetched by landing/consent.js), a
// Hosting site of its own in each project: Hosting's `i18n` picks the copy in
// i18n/ALL_<country>/ by IP address, and the one at the root ({"ask":true})
// for anyone else, so the countries that are asked, and the ones Hosting
// cannot tell, have no folder. Not on the main site: `i18n` there splits the
// CDN cache of every file by language and country.
//
//   node scripts/regions.mjs url <project>          where a page fetches it
//   node scripts/regions.mjs build <project> <dir>  its firebase.json and files
//                                 (scripts/deploy.sh <env> --only region does)
//   node scripts/regions.mjs check <project> <url>  fails unless the project's
//                                 pages may be given this REGION_URL
//   node scripts/regions.mjs mark <url> <app.html>  makes it part of the release
import { mkdirSync, readFileSync, realpathSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { regionOrigin } from './region-url.mjs';

/** Each project's Hosting site for it. */
const SITES = { 'marthasit-dev': 'marthasit-region-dev', marthasit: 'marthasit-region' };

// ISO 3166-1 alpha-2, every officially assigned code.
const COUNTRIES = `
  AD AE AF AG AI AL AM AO AQ AR AS AT AU AW AX AZ BA BB BD BE BF BG BH BI BJ
  BL BM BN BO BQ BR BS BT BV BW BY BZ CA CC CD CF CG CH CI CK CL CM CN CO CR
  CU CV CW CX CY CZ DE DJ DK DM DO DZ EC EE EG EH ER ES ET FI FJ FK FM FO FR
  GA GB GD GE GF GG GH GI GL GM GN GP GQ GR GS GT GU GW GY HK HM HN HR HT HU
  ID IE IL IM IN IO IQ IR IS IT JE JM JO JP KE KG KH KI KM KN KP KR KW KY KZ
  LA LB LC LI LK LR LS LT LU LV LY MA MC MD ME MF MG MH MK ML MM MN MO MP MQ
  MR MS MT MU MV MW MX MY MZ NA NC NE NF NG NI NL NO NP NR NU NZ OM PA PE PF
  PG PH PK PL PM PN PR PS PT PW PY QA RE RO RS RU RW SA SB SC SD SE SG SH SI
  SJ SK SL SM SN SO SR SS ST SV SX SY SZ TC TD TF TG TH TJ TK TL TM TN TO TR
  TT TV TW TZ UA UG UM US UY UZ VA VC VE VG VI VN VU WF WS YE YT ZA ZM ZW
`.trim().split(/\s+/);

// Who is asked: the EU; the rest of the EEA with Svalbard and Jan Mayen
// (Norway's FOR-2018-06-15-876 §1 applies the GDPR there), the United Kingdom
// and Switzerland; the parts of the EU with a code of their own (Åland and
// the outermost regions, TFEU art. 355); Gibraltar and the Crown Dependencies.
const ASK = new Set(`
  AT BE BG HR CY CZ DK EE FI FR DE GR HU IE IT LV LT LU MT NL PL PT RO SK SI
  ES SE
  IS LI NO SJ GB CH
  AX GF GP MQ MF RE YT
  GI JE GG IM
`.trim().split(/\s+/));

function siteOf(project) {
  if (!Object.hasOwn(SITES, project)) throw new Error(`no region site for ${project} (scripts/regions.mjs)`);
  return SITES[project];
}

export const regionUrl = (project) => `https://${siteOf(project)}.web.app/region.json`;

// A header is the same whoever asks, and the site is read from several
// domains (marthasit.com, www, web.app, firebaseapp.com), so any may: the
// answer is no secret, and nothing is sent with cookies.
const HEADERS = {
  'Cache-Control': 'no-store',
  'Access-Control-Allow-Origin': '*',
  'X-Robots-Tag': 'noindex',
  'X-Content-Type-Options': 'nosniff',
};

export function buildRegionSite(project, dir) {
  const config = {
    hosting: {
      site: siteOf(project),
      public: 'public',
      i18n: { root: '/i18n' },
      headers: [{ source: '**', headers: Object.entries(HEADERS).map(([key, value]) => ({ key, value })) }],
    },
  };
  const answer = (path, ask) => {
    mkdirSync(join(dir, 'public', path), { recursive: true });
    writeFileSync(join(dir, 'public', path, 'region.json'), JSON.stringify({ ask }));
  };
  rmSync(join(dir, 'public'), { recursive: true, force: true });
  answer('', true);
  for (const code of COUNTRIES) if (!ASK.has(code)) answer(`i18n/ALL_${code.toLowerCase()}`, false);
  writeFileSync(join(dir, 'firebase.json'), `${JSON.stringify(config, null, 2)}\n`);
}

/** Throws for a REGION_URL that is no address, or another project's site (one left in the environment). */
export function checkRegionUrl(project, url) {
  const origin = regionOrigin(url);
  if (!origin) return;
  // A site also answers on firebaseapp.com, and its previews on <site>--<channel>.
  const site = /^([a-z0-9-]+?)(?:--[a-z0-9-]+)?\.(?:web\.app|firebaseapp\.com)$/.exec(new URL(origin).hostname)?.[1];
  const owner = Object.keys(SITES).find((name) => SITES[name] === site);
  if (owner && owner !== project) throw new Error(`REGION_URL is the region site of another project (${owner}, not ${project}): ${url}`);
}

/**
 * Names [url]'s domain in the app's page, so a deploy that changes only that
 * (in the policy) is another release, and the app's worker fetches the page
 * and its headers again. release-web.mjs counts firebase.json's headers, not
 * the copy's deploy.sh deploys with; its own text counts too, so a change
 * there would make a new release of every deploy.
 */
export function markRegion(url, file) {
  const origin = regionOrigin(url);
  if (!origin) return;
  const html = readFileSync(file, 'utf8');
  const mark = `<meta name="martha-region" content="${origin}">`;
  if (html.includes(mark)) return;
  if (html.includes('name="martha-region"') || !html.includes('</head>')) throw new Error(`${file} cannot be marked with ${origin}: build it again`);
  writeFileSync(file, html.replace('</head>', () => `${mark}</head>`));
}

if (process.argv[1] && fileURLToPath(import.meta.url) === realpathSync(process.argv[1])) {
  const [command, ...args] = process.argv.slice(2);
  const commands = { url: [1, (project) => console.log(regionUrl(project))], build: [2, buildRegionSite], check: [2, checkRegionUrl], mark: [2, markRegion] };
  const [count, run] = commands[command] ?? [];
  if (!run || args.length !== count || args.includes('')) throw new Error('usage: regions.mjs url <project> | build <project> <dir> | check <project> <url> | mark <url> <app.html>');
  try {
    run(...args);
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
