// The privacy policy's announced change (build-site.mjs's PRIVACY_NEXT): the
// notice, then the new text, in every language; neither before it has dates.
import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, test } from 'node:test';

import { LANGUAGES, buildSite, sitePath } from '../build-site.mjs';

const TAGS = Object.keys(LANGUAGES);
const DATES = { announced: '2027-01-04', effective: '2027-01-12' };
const UNSET = { announced: null, effective: null };

/** The policy as built on [today], by language. */
function policies(privacyNext, today) {
  const out = mkdtempSync(join(tmpdir(), 'martha-privacy-'));
  try {
    buildSite({ out, origin: 'https://marthasit.com', project: 'marthasit', heroLoop: false, privacyNext, today });
    return Object.fromEntries(TAGS.map((tag) => [tag, readFileSync(join(out, `${sitePath(tag, '/privacy')}.html`), 'utf8')]));
  } finally {
    rmSync(out, { recursive: true, force: true });
  }
}

const NOTICE = /\n[^\n]*<h3 id="upcoming">[\s\S]*?<\/ul>\s*<p>[^\n]*<\/p>/;
const body = (html) => /<main class="legal">[\s\S]*<\/main>/.exec(html)[0].replace(/\s+/g, ' ');
const updated = (html) => /<p class="updated">[^\n]*datetime="([^"]*)"/.exec(html)[1];

const now = policies(UNSET, '2030-01-01');
const announced = policies(DATES, '2027-01-04');
const effective = policies(DATES, '2027-01-12');

// 2027-01-12 as each language writes it.
const DAY = {
  'zh-Hant': '2027 年 1 月 12 日', 'zh-Hans': '2027 年 1 月 12 日', en: 'Jan 12, 2027', ja: '2027年1月12日', ko: '2027년 1월 12일',
  it: '12 gennaio 2027', de: '12. Januar 2027', es: '12 de enero de 2027', 'pt-PT': '12 de janeiro de 2027',
};
// The languages of policies.google.com.
const GOOGLE = { 'zh-Hant': 'zh-TW', 'zh-Hans': 'zh-CN', en: 'en', ja: 'ja', ko: 'ko', it: 'it', de: 'de', es: 'es', 'pt-PT': 'pt-PT' };

for (const tag of TAGS) {
  describe(tag, () => {
    test('without dates: the policy in force, whatever the day, and no word of the change', () => {
      assert.doesNotMatch(now[tag], /id="upcoming"|partner-sites|<code>_ga|privacy:|__PRIVACY/);
      assert.equal(updated(now[tag]), '2026-12-25');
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
