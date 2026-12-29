import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { describe, test } from 'node:test';

import { browserLanguage, LANGUAGES, languageOf, words, type Language } from '../src/languages.js';

const json = (path: string) => JSON.parse(readFileSync(new URL(path, import.meta.url), 'utf8'));
/** The rows app/test/app/languages_test.dart runs too: both sides must agree. */
const shared = json('../../testdata/languages.json');
const ARBS = { 'zh-Hant': 'app_zh.arb', 'zh-Hans': 'app_zh_Hans.arb', en: 'app_en.arb', ja: 'app_ja.arb', ko: 'app_ko.arb', it: 'app_it.arb', de: 'app_de.arb', es: 'app_es.arb', 'pt-PT': 'app_pt.arb' } as const;

describe('which language', () => {
  test("a person's: the language their app shows; none, Traditional Chinese; one not known yet, English", () => {
    assert.equal(languageOf('en'), 'en');
    assert.equal(languageOf('zh-Hant'), 'zh-Hant');
    assert.equal(languageOf(undefined), 'zh-Hant', 'an app from before languages');
    assert.equal(languageOf(42), 'zh-Hant');
    assert.equal(languageOf('zh-Hans'), 'zh-Hans');
    assert.equal(languageOf('ja'), 'ja');
    assert.equal(languageOf('pt-PT'), 'pt-PT');
    assert.equal(languageOf('pt'), 'pt-PT', 'a tag without a region');
    assert.equal(languageOf('fr'), 'en', 'an app newer than these functions');
  });

  describe("a browser's: the first on its list the app speaks, else English, as the app picks", () => {
    for (const r of shared.preferred as { why: string; preferred: string[]; language: string }[]) {
      test(r.why, () => assert.equal(browserLanguage(r.preferred.join(',')), r.language));
    }
  });

  // The pages the browser shows without the app: before it starts, and after
  // connecting the calendar from the phone app.
  for (const page of ['index.html', 'calendar-done.html']) {
    describe(`app/web/${page}'s, as the app picks`, () => {
      const html = readFileSync(new URL(`../../app/web/${page}`, import.meta.url), 'utf8');
      const speaks = new Function(
        `${html.slice(html.indexOf('function speaks'), html.indexOf('var langs'))}; return speaks;`,
      )() as (tag: string) => string | null;
      for (const r of shared.preferred as { why: string; preferred: string[]; language: string }[]) {
        test(r.why, () => assert.equal(r.preferred.map(speaks).find((l) => l) ?? 'en', r.language));
      }
    });
  }

  test("app/web/calendar-done.html names the app as each language's app does", () => {
    const html = readFileSync(new URL('../../app/web/calendar-done.html', import.meta.url), 'utf8');
    for (const l of LANGUAGES) assert.ok(html.includes(words(l).appName), l);
  });

  test('a browser lists them by weight, not by place', () => {
    assert.equal(browserLanguage('zh-TW,zh;q=0.9,en-US;q=0.8,en;q=0.7'), 'zh-Hant');
    assert.equal(browserLanguage('fr,en;q=0.5,zh-CN;q=0.8'), 'zh-Hans');
    assert.equal(browserLanguage('zh;q=0,en'), 'en', 'q=0 is "not this"');
    assert.equal(browserLanguage('zh;Q=0,en'), 'en', 'Q as q');
    assert.equal(browserLanguage('zh;q=high,en'), 'en', 'a weight that is no number');
    assert.equal(browserLanguage('*'), 'en');
    assert.equal(browserLanguage(undefined), 'en');
  });
});

describe("words the app shows too", () => {
  test("are the app's, word for word", () => {
    assert.deepEqual(Object.keys(ARBS), LANGUAGES);
    for (const language of LANGUAGES) {
      const arb = json(`../../app/lib/l10n/${ARBS[language]}`);
      const w = words(language);
      assert.deepEqual(
        [w.appName, w.placeholder, w.inviteInvalid, w.inviteExpired],
        [arb.appName, arb.nobodyYet, arb.errInviteInvalid, arb.errInviteExpired],
        language,
      );
      // Pushes in ja and ko say what the sheet they open is titled, as in zh.
      if (['zh-Hant', 'zh-Hans', 'ja', 'ko'].includes(language)) {
        assert.deepEqual([w.attendanceTitle, w.offeringTitle], [arb.attendanceFill, arb.offeringFill], language);
      }
    }
  });
});

describe('a member who left', () => {
  test('Korean: 님 after a name; the someone without one takes 이', () => {
    const ko = words('ko');
    assert.equal(ko.memberLeft('김민수'), '김민수 님이 교회를 나갔어요');
    assert.equal(ko.memberLeft(null), '멤버 한 명이 교회를 나갔어요');
  });

  test('Chinese: the name in quotes, no space beside it; nobody named, no space either', () => {
    assert.equal(words('zh-Hant').memberLeft('John'), '「John」退出了教會');
    assert.equal(words('zh-Hant').memberLeft(null), '有人退出了教會');
    assert.equal(words('zh-Hans').memberLeft('王小明'), '“王小明”退出了教会');
  });
});

describe('members who joined', () => {
  test('each by name; any without one, how many more', () => {
    assert.equal(words('zh-Hant').memberJoined(['王小明'], 1), '「王小明」加入了教會');
    assert.equal(words('zh-Hant').memberJoined(['王小明', '李大華', '陳美玲'], 3), '「王小明」、「李大華」、「陳美玲」加入了教會');
    assert.equal(words('zh-Hant').memberJoined(['王小明'], 3), '「王小明」等 3 人加入了教會');
    assert.equal(words('zh-Hant').memberJoined([], 2), '2 人加入了教會');
    assert.equal(words('zh-Hans').memberJoined(['王小明', '李大华'], 2), '“王小明”、“李大华”加入了教会');
    assert.equal(words('en').memberJoined(['Ann'], 1), 'Ann joined the church');
    assert.equal(words('en').memberJoined(['Ann', 'Ben'], 2), 'Ann and Ben joined the church');
    assert.equal(words('en').memberJoined(['Ann', 'Ben', 'Cy'], 3), 'Ann, Ben and Cy joined the church');
    assert.equal(words('en').memberJoined(['Ann'], 3), 'Ann and 2 others joined the church');
    assert.equal(words('ja').memberJoined(['田中', '鈴木'], 2), '田中、鈴木が教会に参加しました');
    assert.equal(words('ja').memberJoined(['田中'], 3), '田中ほか2人が教会に参加しました');
    assert.equal(words('ko').memberJoined(['김민수', '이지은'], 2), '김민수 님, 이지은 님이 교회에 들어왔어요');
    assert.equal(words('ko').memberJoined(['김민수'], 3), '김민수 님 외 2명이 교회에 들어왔어요');
    assert.equal(words('ko').memberJoined([], 1), '멤버 한 명이 교회에 들어왔어요');
    assert.equal(words('it').memberJoined(['Anna'], 1), 'Nuovo ingresso nella chiesa: Anna');
    assert.equal(words('de').memberJoined(['Anna', 'Ben'], 2), 'Anna und Ben sind der Gemeinde beigetreten');
    assert.equal(words('es').memberJoined(['Ana'], 3), 'Ana y 2 personas más se unieron a la iglesia');
    assert.equal(words('pt-PT').memberJoined([], 3), '3 pessoas entraram na igreja');
  });
});

describe('dates in pushes', () => {
  test('10/18（週日）, 10/18（周日）; English names the month: Oct 18 (Sun); Japanese and Korean as CLDR has them', () => {
    const zh = words('zh-Hant');
    const hans = words('zh-Hans');
    const en = words('en');
    assert.deepEqual([zh.shortDate('2026-10-18'), zh.dateWithWeekday('2026-10-18')], ['10/18', '10/18（週日）']);
    assert.deepEqual([hans.shortDate('2026-10-18'), hans.dateWithWeekday('2026-10-18')], ['10/18', '10/18（周日）']);
    assert.deepEqual([en.shortDate('2026-10-18'), en.dateWithWeekday('2026-10-18')], ['Oct 18', 'Oct 18 (Sun)']);
    assert.equal(en.dateWithWeekday('2027-01-04'), 'Jan 4 (Mon)');
    const ja = words('ja');
    const ko = words('ko');
    assert.deepEqual([ja.shortDate('2026-10-18'), ja.dateWithWeekday('2026-10-18')], ['10月18日', '10月18日(日)']);
    assert.deepEqual([ko.shortDate('2026-10-18'), ko.dateWithWeekday('2026-10-18')], ['10월 18일', '10월 18일 (일)']);
    for (const [language, short, weekday] of [
      ['it', '18 ott', 'dom 18 ott'],
      ['de', '18. Okt.', 'So., 18. Okt.'],
      ['es', '18 oct', 'dom, 18 oct'],
      ['pt-PT', '18/10', 'domingo, 18/10'],
    ] as const) {
      assert.deepEqual([words(language).shortDate('2026-10-18'), words(language).dateWithWeekday('2026-10-18')], [short, weekday], language);
    }
  });
});

test("what a 線上支持 payment is for fits ECPay's TradeDesc, without the # that splits ItemName", () => {
  for (const language of LANGUAGES) {
    const item = words(language).supportItem;
    assert.ok(item.length <= 200 && !item.includes('#'), language);
  }
});

describe("the app's name under its home-screen icon, in each language", () => {
  const read = (path: string) => readFileSync(new URL(`../../app/${path}`, import.meta.url), 'utf8');
  // Android's resource folders: Traditional for what Android counts as
  // written in it (zh-TW, zh-HK, zh-MO), Simplified likewise (zh-CN, zh-SG,
  // zh-MY); English for every language the app does not speak. Not plain
  // values-zh: Android takes it for Simplified, so a zh-TW phone skipped it.
  const android: Record<Language, string> = { 'zh-Hant': 'values-b+zh+Hant', 'zh-Hans': 'values-b+zh+Hans', en: 'values', ja: 'values-ja', ko: 'values-ko', it: 'values-it', de: 'values-de', es: 'values-es', 'pt-PT': 'values-pt' };
  const ios: Record<Language, string> = { 'zh-Hant': 'zh-Hant', 'zh-Hans': 'zh-Hans', en: 'en', ja: 'ja', ko: 'ko', it: 'it', de: 'de', es: 'es', 'pt-PT': 'pt-PT' };
  const project = read('ios/Runner.xcodeproj/project.pbxproj');
  const plist = read('ios/Runner/Info.plist');

  for (const language of LANGUAGES) {
    test(language, () => {
      const name = words(language).appName;
      const strings = read(`android/app/src/main/res/${android[language]}/strings.xml`);
      assert.match(strings, new RegExp(`<string name="app_name">${escapeXml(name)}</string>`), `Android, ${android[language]}`);

      const lproj = read(`ios/Runner/${ios[language]}.lproj/InfoPlist.strings`);
      assert.match(lproj, new RegExp(`^"CFBundleDisplayName" = "${name}";$`, 'm'), `iOS, ${ios[language]}.lproj`);
      assert.match(project, new RegExp(`/\\* ${ios[language]} \\*/ = \\{isa = PBXFileReference; lastKnownFileType = text.plist.strings; name = "?${ios[language]}"?; path = "?${ios[language]}.lproj/InfoPlist.strings"?;`), `${ios[language]}.lproj in the Xcode project`);
      assert.match(plist, new RegExp(`<key>CFBundleLocalizations</key>\\s*<array>[\\s\\S]*?<string>${ios[language]}</string>[\\s\\S]*?</array>`), `Info.plist lists ${ios[language]}`);

      const manifest = JSON.parse(read(`web/${language === 'zh-Hant' ? 'manifest.json' : `manifest-${language}.json`}`));
      assert.deepEqual([manifest.name, manifest.short_name, manifest.description, manifest.lang], [name, name, words(language).description, language], 'the web app');
    });
  }

  // iOS looks up pt-BR, then pt, never pt-PT: a Brazilian phone needs pt.lproj
  // for the permission texts and the per-app language list.
  test('a Brazilian iPhone finds the Portuguese name and texts', () => {
    assert.equal(read('ios/Runner/pt.lproj/InfoPlist.strings'), read('ios/Runner/pt-PT.lproj/InfoPlist.strings'));
    assert.match(project, /name = pt; path = pt\.lproj\/InfoPlist\.strings;/);
    assert.match(project, /knownRegions = \([\s\S]*?\bpt,/);
    assert.match(plist, /<string>pt<\/string>/);
  });

  // Images shared from another app (#222): what the phone itself says about them.
  test("the share sheet's words are in every language the app speaks", () => {
    const keys = (path: string) => [...read(path).matchAll(/^"([^"]+)" = "[^"]+";$/gm)].map((m) => m[1]);
    const extension = (lproj: string) => `ios/ShareExtension/${lproj}.lproj`;
    const english = keys(`${extension('en')}/Localizable.strings`);
    assert.ok(english.length > 0);
    for (const language of LANGUAGES) {
      const app = JSON.parse(read(`lib/l10n/${ARBS[language]}`)) as Record<string, string>;
      const phone = read(`android/app/src/main/res/${android[language]}/strings.xml`);
      const shown = read(`${extension(ios[language])}/Localizable.strings`);
      for (const key of ['share_unreadable', 'share_unsupported']) {
        assert.match(phone, new RegExp(`<string name="${key}">.+</string>`), `${language} ${key}`);
      }
      // Of a file (#270), what the app itself says of one.
      for (const [said, name] of [['fileUnreadable', 'file_unreadable'], ['filePdfTooLarge', 'pdf_too_large'], ['fileOfficeTooLarge', 'office_too_large']]) {
        assert.ok(phone.includes(`<string name="share_${name}">${app[said]}</string>`), `${language} ${name}`);
        assert.ok(shown.includes(`"${name}" = "${app[said]}";`), `${language} ${name}`);
      }
      assert.deepEqual(keys(`${extension(ios[language])}/Localizable.strings`), english, language);
      assert.match(read(`${extension(ios[language])}/InfoPlist.strings`), new RegExp(`^"CFBundleDisplayName" = "${words(language).appName}";$`, 'm'), language);
    }
    for (const file of ['Localizable.strings', 'InfoPlist.strings']) {
      assert.equal(read(`${extension('pt')}/${file}`), read(`${extension('pt-PT')}/${file}`), 'a Brazilian iPhone');
    }
  });

  // The home-screen widget (#318), where the app has not given it words.
  test("the home-screen widget's words are in every language the app speaks", () => {
    const strings = (path: string, line: RegExp) => Object.fromEntries([...read(path).matchAll(line)].map((m) => [m[1], m[2].replace(/\\'/g, "'")]));
    const phone = (language: Language) => strings(`ios/HomeWidget/${ios[language]}.lproj/Localizable.strings`, /^"([^"]+)" = "([^"]+)";$/gm);
    const english = Object.keys(phone('en'));
    assert.ok(english.length > 0);
    for (const language of LANGUAGES) {
      const words = phone(language);
      assert.deepEqual(Object.keys(words), english, language);
      assert.deepEqual(strings(`android/app/src/main/res/${android[language]}/strings.xml`, /<string name="widget_([^"]+)">(.+)<\/string>/g), words, language);
      const app = JSON.parse(read(`lib/l10n/${ARBS[language]}`)) as Record<string, string>;
      assert.equal(words.open_app, app.homeWidgetStale, language);
    }
    assert.equal(read('ios/HomeWidget/pt.lproj/Localizable.strings'), read('ios/HomeWidget/pt-PT.lproj/Localizable.strings'), 'a Brazilian iPhone');
  });

  test("Android's label and iOS's name come from them", () => {
    assert.match(read('android/app/src/main/AndroidManifest.xml'), /android:label="@string\/app_name"/);
    assert.match(plist, /<key>CFBundleDisplayName<\/key>\s*<string>Martha, sit<\/string>/, 'as English, the development language');
  });

  test("app/web/index.html's script points the web app at its language's manifest", () => {
    const html = read('web/index.html');
    assert.match(html, /<link rel="manifest" href="manifest.json">/);
    assert.ok(html.includes("'manifest-' + lang + '.json'"));
  });
});

function escapeXml(s: string) {
  return s.replace(/[&<>]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' })[c]!);
}

test('a 牧者 of the one kind is named 牧者 alone: there is no whole church’s besides (2026-12-22)', () => {
  const named: Record<string, string> = { 'zh-Hant': '牧者', 'zh-Hans': '牧者', en: 'Pastor', ja: '牧師', ko: '목회자', it: 'Pastore', de: 'Pastor', es: 'Pastor', 'pt-PT': 'Pastor' };
  for (const language of LANGUAGES) {
    const said = words(language).identityGiven([{ kind: 'pastor', of: null }]);
    assert.ok(said.includes(named[language]), `${language}: ${said}`);
    assert.doesNotMatch(said, /全教|Whole church|教会全体|교회 전체|chiesa|Gemeinde|iglesia|igreja/, `${language}: ${said}`);
  }
});
