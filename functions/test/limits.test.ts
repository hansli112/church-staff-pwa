import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { describe, test } from 'node:test';

import { LIMITS, personName, RULES_SIZE_FACTOR, SUPPORT_AMOUNT, TEXT_LIMITS } from '../src/limits.js';
import { MAX_IMAGE_BYTES, MAX_IMAGES, MAX_OFFICE_BYTES, MAX_PDF_BYTES } from '../src/photo.js';

// The same limits live in three places: src/limits.ts (here),
// app/lib/domain/limits.dart and firestore.rules. This reads the other two
// as text and fails on any number that disagrees. The website's support
// page (landing/support.html) has the 線上支持 amounts.

const read = (path: string) => readFileSync(new URL(path, import.meta.url), 'utf8');
const dart = read('../../app/lib/domain/limits.dart');
const rules = read('../../firestore.rules');
const supportPage = read('../../landing/support.html');

/** `static const name = 123;` in `abstract final class [name]`; nothing else allowed there. */
function dartClass(name: string): Record<string, number> {
  const body = dart.match(new RegExp(`abstract final class ${name} \\{([\\s\\S]*?)\\n\\}`))?.[1];
  assert.ok(body, `class ${name} in limits.dart`);
  const consts = [...body.matchAll(/static const (\w+) = ([^;]+);/g)];
  const out: Record<string, number> = {};
  for (const [, key, value] of consts) {
    assert.match(value, /^\d+$/, `${name}.${key} must be a plain number`);
    out[key] = Number(value);
  }
  return out;
}

/** Which limit each `<field>.size() <= n` in firestore.rules guards. */
const RULES_FIELDS: Record<string, { text?: keyof typeof TEXT_LIMITS; other?: keyof typeof LIMITS; rulesOnly?: number }> = {
  'request.resource.data.homeName': { text: 'homeName' },
  'request.resource.data.name': { text: 'profileName' },
  'data.title': { text: 'linkTitle' },
  "data.get('body', '')": { text: 'linkBody' },
  'data.url': { other: 'url' },
  'data.services': { other: 'services' },
  'roster.title': { text: 'eventTitle' },
  // An event roster's groups, as many as the event has (MAX_EVENT_GROUPS, #87).
  'roster.groups': { rulesOnly: 10 },
  // rosters/{id}.dutyOrder: a service day's own order of its duties (#114c).
  'request.resource.data.dutyOrder': { rulesOnly: 100 },
  // attendance/{key}/days/{day}.note (#85).
  "request.resource.data.get('note', '')": { text: 'attendanceNote' },
  // rosters/{id}.noServiceReason: why a day has no meeting.
  "request.resource.data.get('noServiceReason', '')": { text: 'noServiceReason' },
  // attendance/{key}.pauses: a group's pauses, kept once over (#85);
  // offerings/{key}.pauses, a service's own 奉獻統計 off, as many.
  "request.resource.data.get('pauses', [])": { other: 'attendancePauses' },
  // attendance/{key}.moves: a 小組's, 其他聚會's or 事工's meetings moved (改到別天, #93).
  "request.resource.data.get('moves', {})": { other: 'attendanceMoves' },
  // attendance/{key}.fillers: who else fills them in (負責回報);
  // offerings/{key}.fillers, who fills in a service's 奉獻 (offeringFillers, as many).
  "request.resource.data.get('fillers', [])": { other: 'attendanceFillers' },
  "request.resource.data.get('fillerDuties', [])": { other: 'attendanceFillerDuties' },
  "request.resource.data.get('leadsOff', [])": { other: 'attendanceLeadsOff' },
  // A 聚會時間's weeks of the month (第 1、3 個週五): at most the first four.
  "request.resource.data.get('monthWeeks', [])": { other: 'monthWeeks' },
  // settings/offering: a church's types of 奉獻 and its 財務 (#135).
  // (Those taken away stay in it, so it holds more than the church counts: offeringCategories.)
  'data.categories': { other: 'offeringCategoriesKept' },
  "data.get('finance', [])": { other: 'offeringFinance' },
  // Where an event roster's event is, copied from Google: abuse guards only.
  "roster.get('calendarId', '')": { rulesOnly: 1024 },
  "roster.get('recurringEventId', '')": { rulesOnly: 1024 },
  "roster.get('originalStart', '')": { rulesOnly: 64 },
  // invites: the 牧區 an invite joins, at most every service.
  "request.resource.data.get('zoneTypes', [])": { other: 'services' },
  // settings/services and settings/ministries ids: lists only the rules bound.
  'data.ids': { rulesOnly: 100 },
  // settings/ministries: the 事工 (#82).
  'data.ministries': { rulesOnly: 50 },
  // members/{uid}.identities: a member's 身分 (#82).
  'data.identities': { rulesOnly: 20 },
  // members/{uid}.leadDuties: the duties a member leads, `<service>/<duty>`.
  'data.leadDuties': { rulesOnly: 100 },
  // shareSnapshots/{type}_{month}.duties: the duties of the last picture shared.
  'data.duties': { rulesOnly: 200 },
  // shareSnapshots: its days, a month's at most.
  'data.days': { rulesOnly: 31 },
  // users/{uid}.appLocale: the language the app shows, an AppLanguage tag.
  'request.resource.data.appLocale': { other: 'appLocale' },
  // users/{uid}.fcm: push tokens, one per install; the backend drops dead ones.
  'request.resource.data.fcm': { rulesOnly: 50 },
  // users/{uid}.notificationsSeenAt: how far each church's 通知列表 is seen (#89).
  'request.resource.data.notificationsSeenAt': { rulesOnly: 100 },
};

const rulesSizes = [...rules.matchAll(/((?:\.get\([^)]*\)|[\w.])+)\.size\(\) <= (\d+)/g)].map(([, field, n]) => ({
  field,
  n: Number(n),
}));

describe('limits', () => {
  test("an invite's longest life is firestore.rules'", () => {
    assert.ok(rules.includes(`request.time + duration.value(${LIMITS.inviteDays}, 'd')`));
  });

  test('limits.dart has the text limits of limits.ts', () => {
    assert.deepEqual(dartClass('TextLimits'), { ...TEXT_LIMITS });
  });

  test('limits.dart has the other limits of limits.ts', () => {
    assert.deepEqual(dartClass('Limits'), { ...LIMITS });
  });

  test("firestore.rules caps a meeting's 人數 at the limit", () => {
    assert.ok(rules.includes(`request.resource.data.count <= ${LIMITS.attendanceCount}`));
  });

  test("firestore.rules caps a 其他聚會's place at the limit", () => {
    assert.ok(rules.includes(`request.resource.data.get('order', 0) < ${LIMITS.ordered}`));
  });

  test('limits.dart has the same rules factor', () => {
    assert.equal(Number(dart.match(/^const rulesSizeFactor = (\d+);$/m)?.[1]), RULES_SIZE_FACTOR);
  });

  test('every size() bound in firestore.rules is a known limit', () => {
    assert.ok(rulesSizes.length > 0, 'found the size() bounds');
    for (const { field } of rulesSizes) assert.ok(RULES_FIELDS[field], `unknown size() bound on ${field}`);
    assert.doesNotMatch(rules, /\.size\(\) <(?!=)/, 'bounds are written as size() <= n');
  });

  // One rules expression bounds both lists, so their limits are one number.
  test("offerings/{key}.fillers is bounded as attendance's is", () => {
    assert.equal(LIMITS.offeringFillers, LIMITS.attendanceFillers);
  });

  test('firestore.rules allows text limit × 4 UTF-16 units and other limits as they are', () => {
    for (const [field, of] of Object.entries(RULES_FIELDS)) {
      const found = rulesSizes.filter((s) => s.field === field);
      assert.ok(found.length > 0, `firestore.rules bounds ${field}`);
      const want = of.text ? TEXT_LIMITS[of.text] * RULES_SIZE_FACTOR : of.other ? LIMITS[of.other] : of.rulesOnly;
      for (const { n } of found) assert.equal(n, want, `${field}.size() <= ${n} in firestore.rules`);
    }
  });

  test('the support page takes the amounts the Functions take', () => {
    const field = supportPage.match(/<input[^>]*id="pay-custom"[^>]*>/)?.[0];
    assert.ok(field, 'the custom amount field in support.html');
    assert.equal(Number(field.match(/\bmin="(\d+)"/)?.[1]), SUPPORT_AMOUNT.min);
    assert.equal(Number(field.match(/\bmax="(\d+)"/)?.[1]), SUPPORT_AMOUNT.max);
    const presets = [...supportPage.matchAll(/name="amount" value="(\d+)"/g)].map(([, v]) => Number(v));
    assert.ok(presets.length > 0, 'preset amounts in support.html');
    for (const p of presets) assert.ok(p >= SUPPORT_AMOUNT.min && p <= SUPPORT_AMOUNT.max, `preset ${p}`);
  });

  test('a name from elsewhere is trimmed and cut to whole characters', () => {
    assert.equal(personName(`  ${'👨‍👩‍👧'.repeat(41)} `), '👨‍👩‍👧'.repeat(40));
    assert.equal(personName(' 王小明 '), '王小明');
    assert.equal(personName(undefined), '');
  });
});

// Images shared from another app (#222) are cut down on the phone to what a
// recognition takes: by the app, and before it by each phone's own code.
describe('images shared to the app: as many and as large as a recognition takes', () => {
  const number = (source: string, pattern: RegExp) => {
    const found = source.match(pattern)?.[1];
    assert.ok(found, `not found: ${pattern}`);
    return Number(found.replaceAll('_', ''));
  };
  const phones: [string, string, RegExp, RegExp][] = [
    ['iPhone', '../../app/ios/Shared/SharedImages.swift', /static let most = ([\d_]+)/, /static let bytes = ([\d_]+)/],
    [
      'Android',
      '../../app/android/app/src/main/kotlin/app/marthasit/SharedImages.kt',
      /const val MOST = ([\d_]+)/,
      /const val BYTES = ([\d_]+)/,
    ],
  ];
  for (const [name, path, most, bytes] of phones) {
    test(name, () => {
      assert.equal(number(read(path), most), MAX_IMAGES);
      assert.equal(number(read(path), bytes), MAX_IMAGE_BYTES);
    });
  }

  // A PDF, Word or Excel file (#270) is not made smaller, but refused.
  for (const [name, path, pdf, office] of [
    ['iPhone', '../../app/ios/Shared/SharedFileKind.swift', /static let pdfBytes = ([\d_]+)/, /static let officeBytes = ([\d_]+)/],
    [
      'Android',
      '../../app/android/app/src/main/kotlin/app/marthasit/SharedFileKind.kt',
      /const val PDF_BYTES = ([\d_]+)/,
      /const val OFFICE_BYTES = ([\d_]+)/,
    ],
  ] as [string, string, RegExp, RegExp][]) {
    test(`${name}, a file`, () => {
      assert.equal(number(read(path), pdf), MAX_PDF_BYTES);
      assert.equal(number(read(path), office), MAX_OFFICE_BYTES);
    });
  }

  test('the app', () => {
    assert.equal(number(read('../../app/lib/state/shared_import.dart'), /const sharedImagesMost = (\d+);/), MAX_IMAGES);
    assert.equal(number(dart, /static const photoBytes = (\d+);/), MAX_IMAGE_BYTES);
  });
});
