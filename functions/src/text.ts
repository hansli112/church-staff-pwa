// Church-name comparison and how characters are counted. Mirrors
// app/lib/domain/text.dart: the app uses its copy to warn early and this one
// decides. Both test suites run every row of testdata/text_rules.json.

import { hanFoldGroups } from './hanFoldData.js';

const graphemes = new Intl.Segmenter(undefined, { granularity: 'grapheme' });

/** [text] split into characters as a person counts them (grapheme clusters). */
export function characters(text: string): string[] {
  return Array.from(graphemes.segment(text), (s) => s.segment);
}

/** "🙏", "🇹🇼" and "é" written as e + accent are one character each. */
export function characterCount(text: string): number {
  return characters(text).length;
}

/** Full-width ASCII to half-width, ideographic space to space, lower case. */
export function foldWidthAndCase(input: string): string {
  let out = '';
  for (const ch of input) {
    const code = ch.codePointAt(0)!;
    if (code >= 0xff01 && code <= 0xff5e) out += String.fromCodePoint(code - 0xfee0);
    else if (code === 0x3000) out += ' ';
    else out += ch;
  }
  return out.toLowerCase();
}

/** "台北 靈糧堂", "台北靈糧堂" and "ＴＡＩＰＥＩ靈糧堂" vs "taipei靈糧堂" match. */
export function nameKey(name: string): string {
  return foldWidthAndCase(name).replace(/\s+/gu, '');
}

/** Each character of [hanFoldGroups] to the first character of its group; built once. */
const hanFold = new Map<string, string>();
for (const group of hanFoldGroups.split(' ')) {
  const chars = Array.from(group);
  if (chars.length < 2) continue;
  for (const c of chars) hanFold.set(c, chars[0]);
}

/**
 * The key a search compares by: [nameKey] with the Simplified, Traditional
 * and variant characters of one group (发 髮 發, 裏 裡 里, 臺 台) made one.
 * Only for searching: it never decides that two names are the same.
 */
export function searchKey(text: string): string {
  let out = '';
  for (const c of nameKey(text)) out += hanFold.get(c) ?? c;
  return out;
}

export function matchesSearch(name: string, query: string): boolean {
  const q = searchKey(query);
  return q === '' || searchKey(name).includes(q);
}

const HAN = /^\p{Script=Han}+$/u;

/** [name] folded, as one key in its words' order and reversed: 「忠秋 黃」 is 「忠秋黃」 and 「黃忠秋」. */
function nameForms(name: string): string[] {
  const words = foldWidthAndCase(name).trim().split(/\s+/u).filter((w) => w !== '');
  if (words.length < 2) return [words.join('')];
  return [words.join(''), [...words].reverse().join('')];
}

/**
 * Whether two people's names may be the same person's, for asking 「是你嗎？」
 * (never for merging on its own): the same name however written
 * ([nameKey]); the same words the other way round (「忠秋 黃」 and 「黃忠秋」,
 * "Lee Hans" and "Hans Lee"); or a Chinese given name of two characters or
 * more against the full name, a one- or two-character surname before it
 * (「琬婷」 and 「蘇琬婷」).
 */
export function namesAlike(a: string, b: string): boolean {
  const x = nameForms(a);
  const y = nameForms(b);
  if (x[0] === '' || y[0] === '') return false;
  if (x.some((f) => y.includes(f))) return true;
  const givenOf = (short: string[], long: string[]) =>
    short.length === 1 &&
    HAN.test(short[0]) &&
    characterCount(short[0]) >= 2 &&
    long.some((f) => HAN.test(f) && [1, 2].includes(characterCount(f) - characterCount(short[0])) && f.endsWith(short[0]));
  return givenOf(x, y) || givenOf(y, x);
}

/**
 * The one of [candidates] that is [name]'s by name: the only one with the
 * same name however written, or, with none, the only one [namesAlike]; none
 * when two are (the admin merges).
 */
export function oneByName<T>(candidates: T[], name: string, nameOf: (c: T) => string): T | null {
  if (nameKey(name) === '') return null;
  const same = candidates.filter((c) => nameKey(nameOf(c)) === nameKey(name));
  const pick = same.length ? same : candidates.filter((c) => namesAlike(nameOf(c), name));
  return pick.length === 1 ? pick[0] : null;
}
