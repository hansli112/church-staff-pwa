// Writes /region.json, which says whether to ask this visitor for consent to
// analytics: firebase.json's `i18n` has Hosting serve i18n/ALL_<country>/'s
// copy to a visitor from that country, by IP address, and the one at the root
// ({"ask":true}) to anyone else. So the countries that are asked, and the
// ones Hosting cannot tell, have no folder.
//
// usage: node scripts/regions.mjs <web build>
import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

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

const [web] = process.argv.slice(2);
if (!web) throw new Error('usage: regions.mjs <web build>');
const answer = (dir, ask) => {
  mkdirSync(dir, { recursive: true });
  writeFileSync(join(dir, 'region.json'), JSON.stringify({ ask }));
};
rmSync(join(web, 'i18n'), { recursive: true, force: true });
answer(web, true);
for (const code of COUNTRIES) {
  if (!ASK.has(code)) answer(join(web, 'i18n', `ALL_${code.toLowerCase()}`), false);
}
