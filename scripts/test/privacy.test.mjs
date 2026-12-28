// The privacy policy's announced change (build-site.mjs's PRIVACY_NEXT): the
// notice, then the new text, in every language; neither before it has dates.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, mock, test } from 'node:test';

import { LANGUAGES, buildSite, privacyParts, sitePath } from '../build-site.mjs';

const TAGS = Object.keys(LANGUAGES);
const DATES = { announced: '2027-01-04', effective: '2027-01-12' };
const UNSET = { announced: null, effective: null };

/** A page ([path]; the policy) as built on [today] (by default the clock's), by language. */
function policies(privacyNext, today, path = '/privacy', payments = 'off') {
  const out = mkdtempSync(join(tmpdir(), 'martha-privacy-'));
  try {
    buildSite({ out, origin: 'https://marthasit.com', project: 'marthasit', heroLoop: false, payments, privacyNext, today });
    return Object.fromEntries(TAGS.map((tag) => [tag, readFileSync(join(out, `${sitePath(tag, path)}.html`), 'utf8')]));
  } finally {
    rmSync(out, { recursive: true, force: true });
  }
}

const NOTICE = /\n[^\n]*<h3 id="upcoming">[\s\S]*?<\/ul>\s*<p>[^\n]*<\/p>/;
const body = (html) => /<(main|article) class="legal">[\s\S]*<\/\1>/.exec(html)[0].replace(/\s+/g, ' ');
const fingerprint = (html) => createHash('sha256').update(body(html)).digest('hex').slice(0, 16);
const updated = (html) => /<p class="updated">[^\n]*datetime="([^"]*)"/.exec(html)[1];

const now = policies(UNSET, '2030-01-01');
const announced = policies(DATES, '2027-01-04');
const effective = policies(DATES, '2027-01-12');
// With 線上支持 on: section 3.14 and what section 5 says of ECPay.
const paying = { now: policies(UNSET, '2030-01-01', '/privacy', 'on'), effective: policies(DATES, '2027-01-12', '/privacy', 'on') };
// How to delete an account, which says what the policy's section 6 does.
const deletion = {
  now: policies(UNSET, '2030-01-01', '/delete-account'),
  announced: policies(DATES, '2027-01-04', '/delete-account'),
  effective: policies(DATES, '2027-01-12', '/delete-account'),
};

// The text in force since 2026-12-25 (how to delete an account: 2026-10-13), as
// fingerprint() gives it: the policy without and with 線上支持, and how to delete
// an account. The announced change must leave it alone, so new text outside its
// markers shows here. Change one only when the text in force itself changes.
const IN_FORCE = {
  'zh-Hant': { off: 'de11dd5757050e58', on: 'b30c10d5ee10024d', deletion: '791190eda0b9f119' },
  'zh-Hans': { off: 'f35bcc0b94793acc', on: '01aec45bd6e58813', deletion: '62f58d734b8a789e' },
  en: { off: 'bc82a0bfcd9b37da', on: 'ba364ed6631f6816', deletion: 'fc7d1207a2eed39e' },
  ja: { off: '5ae4dfd7235ae5cf', on: 'b318c610e184f273', deletion: '8a26dbbd3c0253c5' },
  ko: { off: '79ffb0e977a56df1', on: 'e7ff57189e599424', deletion: '654e8a8f899298f1' },
  it: { off: 'd33395ee5ff64125', on: '46fd7d8db7e426c6', deletion: '2ebf604a3f49ff8a' },
  de: { off: 'e8496837aff9d4cc', on: '7730e56e9b54da1f', deletion: 'e711101156daa594' },
  es: { off: '715267350ec8a918', on: 'ff12abaf8185f886', deletion: '75738ce49d0fe319' },
  'pt-PT': { off: '37728acd6a5c64cd', on: 'aacd30bf4db67dc4', deletion: '684dab2069c7fb78' },
};

// 2027-01-12 as each language writes it.
const DAY = {
  'zh-Hant': '2027 年 1 月 12 日', 'zh-Hans': '2027 年 1 月 12 日', en: 'Jan 12, 2027', ja: '2027年1月12日', ko: '2027년 1월 12일',
  it: '12 gennaio 2027', de: '12. Januar 2027', es: '12 de enero de 2027', 'pt-PT': '12 de janeiro de 2027',
};
// The languages of policies.google.com.
const GOOGLE = { 'zh-Hant': 'zh-TW', 'zh-Hans': 'zh-CN', en: 'en', ja: 'ja', ko: 'ko', it: 'it', de: 'de', es: 'es', 'pt-PT': 'pt-PT' };

// How each language writes: a number of months, "language", "browser".
const MONTHS = /(\d+)\s?(?:個月|个月|か月|개월|months|mesi|Monate|meses)/g;
const LANGUAGE = { 'zh-Hant': '語言', 'zh-Hans': '语言', en: 'language', ja: '言語', ko: '언어', it: 'lingua', de: 'Sprache', es: 'idioma', 'pt-PT': 'idioma' };
const BROWSER = { 'zh-Hant': '瀏覽器', 'zh-Hans': '浏览器', en: 'browser', ja: 'ブラウザ', ko: '브라우저', it: 'browser', de: 'Browser', es: 'navegador', 'pt-PT': 'navegador' };

/** The text of each numbered section (2, 3.4, …), and of the introduction, by number. */
function sections(html) {
  const parts = body(html.replace(NOTICE, '')).replace(/ id="[^"]*"/g, '').split(/(?=<h2>\d+\. |<h3>\d+\.\d+ )/);
  return new Map(parts.map((part) => [/^<h\d>(\d+(?:\.\d+)?)/.exec(part)?.[1] ?? 'intro', part.replace(/<time[^>]*>[^<]*<\/time>/g, '')]));
}

// How each language refers to a section by its number.
const SECTION = /第 (\d+(?:\.\d+)?) [節节]|(\d+(?:\.\d+)?)절|(?:Section|Abschnitt|Sección|Sezione|Secção) (\d+(?:\.\d+)?)/g;
const references = (text) => [...text.matchAll(SECTION)].map((match) => match[1] ?? match[2] ?? match[3]);
// Not "1", which Japanese writes for "a" or "one", nor the 3 in Korean's "third party".
const numbers = (text) => (text.replace(/<[^>]*>|제3자/g, ' ').match(/\d+(?:\.\d+)?/g) ?? []).filter((number) => number !== '1').sort();
// "Plain text", which is how the policy in force says names stay on schedules.
const PLAIN = { 'zh-Hant': '純文字', 'zh-Hans': '纯文本', en: 'plain text', ja: 'テキストとして', ko: '일반 텍스트', it: 'semplice testo', de: 'einfacher Text', es: 'texto simple', 'pt-PT': 'texto simples' };
// Whom swaps.ts's leadsFor tells (a service's or role's leads, the pastors, the office, the admins), and "outcome".
const OVERSEERS = {
  'zh-Hant': ['負責人', '牧者', '行政', '管理員', '結果'], 'zh-Hans': ['负责人', '牧者', '行政', '管理员', '结果'], en: ['leads', 'pastors', 'office', 'admins', 'outcome'],
  ja: ['リーダー', '牧師', '事務', '管理者', '結果'], ko: ['리더', '목회자', '행정', '관리자', '결과'], it: ['responsabili', 'pastori', 'segreteria', 'amministratori', 'esito'],
  de: ['Leitungen', 'Pastoren', 'Gemeindebüro', 'Admins', 'Ergebnis'], es: ['responsables', 'pastores', 'secretaría', 'administradores', 'resultado'], 'pt-PT': ['responsáveis', 'pastores', 'secretaria', 'administradores', 'resultado'],
};
// Whom swaps.ts's sendRequest tells of a cover that asks nobody: the others serving that day.
const NOBODY_ASKED = {
  'zh-Hant': /沒有指定要問誰時，當天的其他服事同工/, 'zh-Hans': /没有指定要问谁时，当天的其他服事同工/, en: /doesn’t name anyone to ask, the others serving that day/,
  ja: /相手を指定しない場合は、当日のほかの奉仕者/, ko: /지정하지 않고 요청하면 그날 함께 봉사하는 다른 멤버/, it: /non indica a chi chiedere, anche gli altri di turno quel giorno/,
  de: /niemanden, der gefragt werden soll, werden auch die anderen, die an dem Tag dienen/, es: /no indica a quién preguntar, los demás que sirven ese día/, 'pt-PT': /não indicar a quem perguntar, os outros escalados desse dia/,
};
// The iOS and Android apps, as opposed to the web app.
const MOBILE = { 'zh-Hant': '手機 App', 'zh-Hans': '手机 App', en: 'mobile apps', ja: 'モバイルアプリ', ko: '모바일 앱', it: 'app mobili', de: 'mobilen Apps', es: 'apps móviles', 'pt-PT': 'apps móveis' };
// What the apps call the switch and the page it is on (app/lib/l10n).
const APP = Object.fromEntries(
  TAGS.map((tag) => [tag, JSON.parse(readFileSync(new URL(`../../app/lib/l10n/app_${{ 'zh-Hant': 'zh', 'zh-Hans': 'zh_Hans', 'pt-PT': 'pt' }[tag] ?? tag}.arb`, import.meta.url), 'utf8'))]),
);
const OFFLINE = { 'zh-Hant': '離線', 'zh-Hans': '离线', en: 'offline', ja: 'オフライン', ko: '오프라인', it: 'offline', de: 'offline', es: 'sin conexión', 'pt-PT': 'offline' };
// A refusal outside Europe holds for good (app_consent.dart), unlike the website's.
const NO_EXPIRY = {
  'zh-Hant': /不在歐洲的人關掉後不會失效/, 'zh-Hans': /不在欧洲的人关闭后不会失效/, en: /Outside Europe, turning it off doesn’t expire/, ja: /ヨーロッパ以外では、オフにした選択は失効しません/, ko: /유럽 밖에서는 꺼 둔 선택이 만료되지 않습니다/,
  it: /Fuori dall’Europa, la disattivazione non scade/, de: /Außerhalb Europas läuft das Ausschalten nicht ab/, es: /Fuera de Europa, la desactivación no caduca/, 'pt-PT': /Fora da Europa, a desativação não expira/,
};
// A new install first runs the store's version: an update by Shorebird waits for the next launch.
const FIRST_LAUNCH = {
  'zh-Hant': /剛安裝的 App，第一次打開時可能還是舊版/, 'zh-Hans': /刚安装的 App，第一次打开时可能还是旧版/, en: /newly installed app may still be an older version the first time you open it/, ja: /インストールしたばかりのアプリも、初めて開くときは古いバージョンの場合があり/, ko: /새로 설치한 앱도 처음 열 때는 이전 버전일 수 있습니다/,
  it: /app appena installata può essere ancora una versione precedente la prima volta che la apri/, de: /neu installierte App kann beim ersten Öffnen noch eine ältere Version sein/, es: /app recién instalada puede ser todavía una versión anterior la primera vez que la abres/, 'pt-PT': /app acabada de instalar pode ainda ser uma versão anterior na primeira vez que a abre/,
};

for (const tag of TAGS) {
  describe(tag, () => {
    test('without dates: the policy in force, whatever the day, and no word of the change', () => {
      assert.doesNotMatch(now[tag], /id="upcoming"|partner-sites|<code>_ga|id="other-data"|id="usage-records"|privacy:|__PRIVACY/);
      assert.equal(updated(now[tag]), '2026-12-25');
      const built = { off: fingerprint(now[tag]), on: fingerprint(paying.now[tag]), deletion: fingerprint(deletion.now[tag]) };
      assert.deepEqual(built, IN_FORCE[tag], 'word for word the text in force');
    });

    test('announced: the notice with the day it takes effect, above the policy still in force', () => {
      const notice = NOTICE.exec(announced[tag])?.[0];
      assert.ok(notice, 'has the notice');
      assert.ok(notice.includes(`<time datetime="2027-01-12">${DAY[tag]}</time>`), notice.slice(0, 200));
      assert.equal(body(announced[tag].replace(NOTICE, '')), body(now[tag]), 'the rest is as before');
      assert.equal(updated(announced[tag]), '2026-12-25');
    });

    test('announced: up to the day before', () => {
      assert.match(policies(DATES, '2027-01-11')[tag], /id="upcoming"/);
    });

    test('before the day it is announced: not yet', () => {
      assert.equal(policies(DATES, '2027-01-03')[tag], now[tag]);
    });

    test('in effect: the new text, its date, and no notice', () => {
      const html = effective[tag];
      assert.doesNotMatch(html, /id="upcoming"|privacy:|__PRIVACY|[〔〕]/);
      assert.ok(html.includes(`<time datetime="2027-01-12">${DAY[tag]}</time>`));
      assert.match(html, /<h3 id="analytics">3\.6 /, "where the foot's Cookie settings leads");
      assert.match(html, /<code>_ga<\/code>/);
      assert.ok(html.includes(`href="https://policies.google.com/technologies/partner-sites?hl=${GOOGLE[tag]}"`), "Google's page on what it does with the data");
      assert.match(html, /<h3 id="europe">/);
      // Every place a link leads to on the page is there.
      for (const [, id] of html.matchAll(/href="#([^"]+)"/g)) assert.ok(html.includes(`id="${id}"`), id);
    });

    test('in effect: as many paragraphs and rows as in Traditional Chinese', () => {
      const shape = (html) => ['h2', 'h3', 'dt', 'li', 'code'].map((el) => body(html).split(`<${el}`).length);
      assert.deepEqual(shape(effective[tag]), shape(effective['zh-Hant']));
      const items = (html) => NOTICE.exec(html)[0].split('<li>').length;
      assert.equal(items(announced[tag]), items(announced['zh-Hant']));
    });

    test('the notice names the sections that change, and no others', () => {
      const [before, after] = [sections(now[tag]), sections(effective[tag])];
      const changed = [...after.keys()].filter((number) => number !== 'intro' && after.get(number) !== before.get(number));
      const [said] = /<\/ul>\s*<p>([^\n]*)<\/p>/.exec(NOTICE.exec(announced[tag])[0]).slice(1);
      // It names whole sections, some as a range ("1 to 8, and 10").
      const named = [...said.matchAll(/(\d+)(?:\D{1,5}(\d+))?/g)];
      const [[, from, to], [, last]] = named;
      assert.equal(named.length, 2, said);
      const all = Array.from({ length: to - from + 1 }, (_, i) => String(Number(from) + i));
      assert.deepEqual([...all, last], [...new Set(changed.map((number) => number.split('.')[0]))]);
    });

    test('in effect: what else is stored, and the records of use, each a section of its own', () => {
      assert.match(effective[tag], /<h3 id="other-data">3\.15 [\s\S]*<h3 id="usage-records">3\.16 [\s\S]*<h2 id="visibility">4\. /);
    });

    test('in effect: every section referred to is there, under the number the link says', () => {
      const html = body(effective[tag]);
      const there = new Set(sections(effective[tag]).keys());
      const referred = references(html);
      assert.ok(referred.length >= 15, `${referred.length} references`);
      // 3.14 is there only while the site takes payments.
      for (const number of referred) assert.ok(there.has(number) || number === '3.14', number);
      const paid = new Set(sections(paying.effective[tag]).keys());
      for (const number of references(body(paying.effective[tag]))) assert.ok(paid.has(number), `${number}, with payments on`);
      for (const [, id, text] of html.matchAll(/<a href="#([^"]+)">([^<]*)<\/a>/g)) {
        const [number] = references(text);
        assert.match(html, new RegExp(`<h\\d id="${id}">${number}\\.? `), text);
      }
    });

    test('in effect: each section gives the same numbers, and refers to the same sections, as in Traditional Chinese', () => {
      const [mine, zh] = [sections(effective[tag]), sections(effective['zh-Hant'])];
      for (const number of ['2', '3.3', '3.7', '3.10', '3.12', '3.13', '3.15', '3.16', '4', '5', '6']) {
        assert.deepEqual(numbers(mine.get(number)), numbers(zh.get(number)), number);
        assert.deepEqual(references(mine.get(number)).sort(), references(zh.get(number)).sort(), number);
      }
    });

    test('in effect, with payments on: 3.14 and ECPay, and the rest as without', () => {
      const [on, off] = [sections(paying.effective[tag]), sections(effective[tag])];
      const differ = [...on.keys()].filter((number) => on.get(number) !== off.get(number));
      assert.deepEqual(differ, ['3.14', '5']);
      const zh = sections(paying.effective['zh-Hant']);
      for (const number of differ) assert.deepEqual(numbers(on.get(number)), numbers(zh.get(number)), number);
    });

    test('in effect: how long a church’s records are kept is a list', () => {
      assert.equal(sections(effective[tag]).get('3.3').split('<li>').length - 1, 6);
    });

    test('in effect: leads, pastors, the office and admins may all hear how a cover or swap request ends', () => {
      const covers = sections(effective[tag]).get('3.15').split('<li>')[5];
      const said = covers.split(/(?<=[。；])|(?<=[.;]) /).find((sentence) => OVERSEERS[tag].every((who) => sentence.toLowerCase().includes(who.toLowerCase())));
      assert.ok(said, covers);
    });

    test('in effect: with nobody named to ask, the others serving that day hear who can’t', () => {
      assert.match(sections(effective[tag]).get('3.15').split('<li>')[5], NOBODY_ASKED[tag]);
    });

    test('in effect: the calendar’s requests are no longer logged', () => {
      assert.match(sections(now[tag]).get('3.13'), /Google Cloud Logging/);
      assert.doesNotMatch(sections(effective[tag]).get('3.13'), /Google Cloud Logging|30/);
    });

    test('in effect: where Shorebird and Resend process data, and what Resend relies on', () => {
      assert.match(sections(effective[tag]).get('2'), /Shorebird[^.。]*Resend[^.。]*[.。].*href="https:\/\/resend\.com\/legal\/dpa"/);
    });

    test('how to delete an account: says what the policy’s section 6 does', () => {
      const policy = sections(effective[tag]).get('6');
      const page = body(deletion.effective[tag]);
      const text = (html) => html.replace(/<[^>]*>/g, '').trim();
      const lists = (html) => [...html.matchAll(/<ul>(.*?)<\/ul>/g)].map(([, list]) => [...list.matchAll(/<li>(.*?)<\/li>/g)].map(([, item]) => item));
      const [gone, kept] = lists(page);
      // The list of what a church keeps, down to who hasn't been answered yet.
      const [, records] = /^(.*?)[.。]/.exec(text(kept[0].replace(/^<strong>.*?<\/strong>[:：]? ?/, '')));
      assert.ok(records.length > 60, records);
      assert.ok(text(policy).toLowerCase().includes(records.toLowerCase()), records);
      // The last two of what goes: the same, but for what the page adds in brackets.
      const plain = (item) => text(item).replace(/ ?[（(].*?[)）]/g, '');
      assert.deepEqual(gone.slice(-2).map(plain), lists(policy)[0].slice(-2).map(plain));
      // The church that goes with its last account: the last sentence under the steps in the app.
      const alone = /<\/ol>.*?<p>(.*?)<\/p>/.exec(page)[1].split(/(?<=。)|(?<=\.) /).filter(Boolean).at(-1);
      assert.match(alone, /30/);
      assert.ok(policy.includes(alone), alone);
    });

    test('how to delete an account: changes the day the policy does, and not before', () => {
      assert.doesNotMatch(deletion.now[tag], /privacy:|__PRIVACY|usage-records/);
      assert.equal(updated(deletion.now[tag]), '2026-10-13');
      assert.ok(deletion.now[tag].includes(PLAIN[tag]));
      assert.equal(deletion.announced[tag], deletion.now[tag]);
      const html = deletion.effective[tag];
      assert.doesNotMatch(html, /privacy:|__PRIVACY/);
      assert.equal(updated(html), '2027-01-12');
      assert.ok(html.includes(`>${DAY[tag]}</time>`));
      const link = /href="([^"]*)#usage-records"/.exec(html);
      assert.equal(link?.[1], sitePath(tag, '/privacy'));
      const shape = (page) => ['h2', 'li'].map((el) => body(page).split(`<${el}`).length);
      assert.deepEqual(shape(html), shape(deletion.effective['zh-Hant']));
      const said = (page) => numbers(body(page).replace(/<time[^>]*>[^<]*<\/time>/g, ''));
      assert.deepEqual(said(html), said(deletion.effective['zh-Hant']));
    });

    test('in effect: names stay on schedules with the account ID, which no page calls plain text', () => {
      assert.ok(!body(effective[tag]).includes(PLAIN[tag]));
      assert.ok(!body(deletion.effective[tag]).includes(PLAIN[tag]));
    });

    test('in effect: in Europe the mobile apps ask first too, on the strength of consent, without the church ID', () => {
      const html = effective[tag];
      const rows = [...sections(html).get('3.6').matchAll(/<div><dt>.*?<\/dt><dd>(.*?)<\/dd><\/div>/g)].map(([, dd]) => dd);
      assert.ok(rows[0].includes(MOBILE[tag]), 'who leaves out the church ID');
      assert.match(rows.at(-2), /iOS.*Android.*\bIP\b/, 'how the app tells where it is');
      assert.ok(sections(html).get('2').includes(MOBILE[tag]), 'section 2 says so too');
      const europe = /<h3 id="europe">[\s\S]*?(?=<h2)/.exec(html)[0];
      assert.equal(europe.split(MOBILE[tag]).length - 1, 2, 'how to withdraw, and the legal basis');
    });

    test('in effect: the mobile apps’ switch, by the name and on the page the app has it; who doesn’t see it can write', () => {
      const row = [...sections(effective[tag]).get('3.6').matchAll(/<dd>(.*?)<\/dd>/g)].at(-2)[1];
      const notice = NOTICE.exec(announced[tag])[0].split('\n').find((line) => /iOS.*Android/.test(line));
      for (const text of [row, notice]) {
        assert.ok(text.split(APP[tag].shareUsage).length > 2, 'where to change it, and who sees it');
        assert.ok(text.includes(APP[tag].about), APP[tag].about);
        assert.doesNotMatch(text, /<strong>/, 'not that there is none');
      }
      assert.match(row, NO_EXPIRY[tag]);
    });

    test('in effect: offline, neither the web nor the mobile apps ask or count', () => {
      const rows = [...sections(effective[tag]).get('3.6').matchAll(/<dd>(.*?)<\/dd>/g)].map(([, dd]) => dd);
      assert.ok(rows.at(-5).includes(OFFLINE[tag]), rows.at(-5));
      assert.ok(rows.at(-2).includes(OFFLINE[tag]), rows.at(-2));
    });

    test('in effect: the first launch after installing may count as older versions do', () => {
      assert.match(sections(effective[tag]).get('3.6'), FIRST_LAUNCH[tag]);
      assert.match(NOTICE.exec(announced[tag])[0], FIRST_LAUNCH[tag]);
    });

    test('in effect: cookies and choices last 6 months, analytics data 14', () => {
      const months = (text) => [...text.matchAll(MONTHS)].map(([, number]) => Number(number));
      assert.deepEqual(months(sections(effective[tag]).get('3.6')), [6, 6, 6, 14]);
      assert.deepEqual(months(NOTICE.exec(announced[tag])[0]), [6, 6, 6]);
    });

    test('in effect: the language and the browser are among what the app sends', () => {
      const app = /<dl>\s*<div>(.*?)<\/div>/.exec(sections(effective[tag]).get('3.6'))[1];
      assert.ok(app.includes(LANGUAGE[tag]), app);
      assert.ok(app.includes(BROWSER[tag]), app);
      const row = NOTICE.exec(announced[tag])[0].split('\n').find((line) => line.includes(LANGUAGE[tag]));
      assert.ok(row?.includes(BROWSER[tag]), 'the notice says so too');
    });

    test('in effect: support in the app says what goes to Google Analytics', () => {
      assert.match(sections(effective[tag]).get('3.11'), /Google Analytics.*href="#analytics"/);
      assert.doesNotMatch(sections(now[tag]).get('3.11'), /Google Analytics/);
    });
  });
}

describe('the dates', () => {
  test('one without the other stops the build', () => {
    assert.throws(() => policies({ announced: null, effective: '2027-01-12' }, '2027-01-12'), /PRIVACY_NEXT/);
    assert.throws(() => policies({ announced: '2027-01-04', effective: null }, '2027-01-04'), /PRIVACY_NEXT/);
  });

  test('a placeholder, or a day there is not, stops the build', () => {
    for (const effective of ['YYYY-MM-DD', '2027-1-12', '2027-02-30']) assert.throws(() => policies({ announced: '2027-01-04', effective }, '2027-01-04'), /PRIVACY_NEXT/, effective);
  });

  test('fewer than 7 whole days of notice, as section 10 promises, stops the build', () => {
    assert.throws(() => policies({ announced: '2027-01-04', effective: '2027-01-11' }, '2027-01-04'), /7/);
    assert.doesNotThrow(() => policies({ announced: '2027-02-25', effective: '2027-03-05' }, '2027-02-25'));
  });
});

describe('the day it is', () => {
  test("Taipei's, not UTC's", () => {
    // Taipei's January 4 starts at 16:00 UTC on the 3rd.
    for (const [clock, shown] of [['2027-01-03T15:59:00Z', false], ['2027-01-03T16:00:00Z', true]]) {
      mock.timers.enable({ apis: ['Date'], now: Date.parse(clock) });
      try {
        assert.equal(policies(DATES)['zh-Hant'].includes('id="upcoming"'), shown, clock);
      } finally {
        mock.timers.reset();
      }
    }
  });
});

describe('the markers', () => {
  const page = `<p>a</p>
    <!-- privacy:now -->
    <p>old</p>
    <!-- /privacy:now -->
    <!-- privacy:next -->
    <p>new</p>
    <!-- /privacy:next -->
    <p>b</p>
    <!-- privacy:now -->
    <p>old 2</p>
    <!-- /privacy:now -->
    <!-- privacy:next -->
    <p>new 2</p>
    <!-- /privacy:next -->
`;
  const PHASES = ['now', 'upcoming', 'next'];

  test('well paired: one text or the other', () => {
    assert.deepEqual(privacyParts(page, 'now').match(/<p>.*<\/p>/g), ['<p>a</p>', '<p>old</p>', '<p>b</p>', '<p>old 2</p>']);
    assert.deepEqual(privacyParts(page, 'next').match(/<p>.*<\/p>/g), ['<p>a</p>', '<p>new</p>', '<p>b</p>', '<p>new 2</p>']);
  });

  test('a word that ends in privacy: is no marker', () => {
    assert.equal(privacyParts('<p>La privacy: note</p>\n', 'now'), '<p>La privacy: note</p>\n');
  });

  // Every marker in turn, so the last of a kind (nothing after it to pair with) is among them.
  const markers = [...page.matchAll(/<!-- (\/?)privacy:(\w+) -->\n/g)];
  const broken = (marker, instead) => page.slice(0, marker.index) + instead + page.slice(marker.index + marker[0].length);

  test('a mistyped one stops the build', () => {
    for (const marker of markers) {
      for (const phase of PHASES) assert.throws(() => privacyParts(broken(marker, `<!-- ${marker[1]}privacy:nxt -->\n`), phase), /privacy:/, `${marker[0]} at ${marker.index}, ${phase}`);
    }
    for (const phase of PHASES) {
      assert.throws(() => privacyParts(page.replaceAll('privacy:next', 'privacy:nxt'), phase), /privacy:/, 'both of a pair');
      assert.throws(() => privacyParts(page.replaceAll('<!-- privacy:next', '<!--privacy:next'), phase), /privacy:/, 'without the space');
    }
  });

  test('a missing start or end stops the build', () => {
    for (const marker of markers) {
      for (const phase of PHASES) assert.throws(() => privacyParts(broken(marker, ''), phase), /privacy:/, `no ${marker[0]} at ${marker.index}, ${phase}`);
    }
  });
});
