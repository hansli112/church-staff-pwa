// Length limits. The app keeps the same numbers in
// app/lib/domain/limits.dart and firestore.rules guards some of them;
// test/limits.test.ts reads all three and fails when they disagree. Keep
// every value a plain number so it can.

import { characterCount, characters } from './text.js';

/**
 * Text limits, in characters as a person counts them (grapheme clusters,
 * characterCount): "🙏" and "👨‍👩‍👧" are one each. Not every one is checked
 * here; the app's text fields hold all of them.
 */
export const TEXT_LIMITS = {
  churchName: 60,
  homeName: 8,
  linkTitle: 30,
  linkBody: 120,
  costName: 40,
  profileName: 40,
  /** An event's title as its roster keeps it, cut from the calendar's. */
  eventTitle: 200,
  /** The note with a meeting's 人數 (回報人數, #85). */
  attendanceNote: 500,
  /** What someone asking to join tells the admin (申請加入, #88). */
  joinNote: 100,
  /** What a member says about days they cannot serve (不能服事的日子, #91). */
  unavailableNote: 30,
  /** A day's 備註 on its roster. */
  rosterNote: 500,
  /** Why a day has no meeting (沒有聚會的原因, roster `noServiceReason`). */
  noServiceReason: 30,
  /** A day's 主題, kept as an uncoloured event tag on its roster. */
  dayTheme: 30,
  /** A duty a 事工's 負責人 adds to a day (#115). */
  ledDutyName: 40,
  /** A type of 奉獻 (奉獻統計, #135). */
  offeringCategoryName: 20,
  /** Who counted a meeting's 奉獻 with them (確認的人). */
  offeringConfirmedBy: 40,
} as const;

/** URLs in UTF-16 code units, services as a count. */
export const LIMITS = {
  url: 500,
  /** 哪些活動: how many groups a webhook may list. */
  webhookCalendarGroups: 500,
  services: 20,
  /** users/{uid}.appLocale, the language tag the app shows. */
  appLocale: 16,
  /** An invite expires sooner than this many days (firestore.rules). */
  inviteDays: 31,
  /** Photos read into rosters, per church per month. */
  photosPerMonth: 30,
  /** The most a photo read into a roster can be, in bytes (2 MB). */
  photoBytes: 2097152,
  /** The most a meeting's 人數 can be (回報人數, #85). */
  attendanceCount: 100000,
  /** A group's pauses, kept once over (回報人數, #85). */
  attendancePauses: 50,
  /** A group's meetings moved to another day (改到別天, #93), the last weeks' only. */
  attendanceMoves: 50,
  /** The other 小組 one met with (聯合小組, #93). */
  attendanceTogether: 20,
  /** Who else fills in a group's 人數 (負責回報). */
  attendanceFillers: 20,
  /** The most an amount of 奉獻 can be, in minor units (奉獻統計, #135). */
  offeringAmount: 1000000000000,
  /** The types of 奉獻 a church counts at once. */
  offeringCategories: 20,
  /** Those and the ones taken away, which stay for what was counted (firestore.rules cannot tell them apart). */
  offeringCategoriesKept: 100,
  /** The 財務 a church names. */
  offeringFinance: 20,
  /** Who fills in a service's 奉獻. */
  offeringFillers: 20,
  /** The 服事項目 whose people fill in a service's 人數 (2026-12-06). */
  attendanceFillerDuties: 20,
  /** The 負責人 taken off a group's 負責回報 (2026-12-13). */
  attendanceLeadsOff: 20,
  /** A 聚會時間's weeks of each month: the first four, a fifth is not in every month. */
  monthWeeks: 4,
  /** A member's stretches of 不能服事的日子 (#91). */
  unavailableSpans: 100,
  /** The duties a stretch of them ticks as still possible (這天還可以做). */
  unavailableCan: 30,
  /** One of those, `<service>/<duty>`, in UTF-16 code units. */
  unavailableCanKey: 200,
  /** A service's 小組, or the 其他聚會, put in order by hand. */
  ordered: 200,
  /** Files on a roster's 備註. */
  noteFiles: 5,
  /** The most a file on a 備註 can be, in bytes (20 MB; storage.rules too). */
  noteFileBytes: 20971520,
  /** A file's name on a 備註, in UTF-16 code units. */
  noteFileName: 200,
  /** A file's download URL on a 備註. */
  noteFileUrl: 2048,
  /** A 備註 goes this many days after its roster's last day. */
  noteDays: 30,
} as const;

/**
 * 線上支持 (the website's ECPay payments), in whole NT$. Only the
 * website and the Functions check it, not the app: landing/support.html
 * has the same bounds on its amount field (test/limits.test.ts).
 */
export const SUPPORT_AMOUNT = {
  min: 30,
  max: 1000,
} as const;

/**
 * firestore.rules counts UTF-16 code units, not characters, so for a text
 * limit it allows this many times as many: an abuse guard, not the limit.
 * The Functions apply the same guard before counting characters.
 */
export const RULES_SIZE_FACTOR = 4;

/** At most [max] characters and at most [max] × RULES_SIZE_FACTOR UTF-16 code units. */
export function withinTextLimit(text: string, max: number): boolean {
  return text.length <= max * RULES_SIZE_FACTOR && characterCount(text) <= max;
}

/**
 * [text] trimmed and cut to [max] characters, for text the backend copies
 * from somewhere that did not hold the limit: a sign-in name, a profile
 * written past the app, a moved-in file.
 */
export function cutText(text: string, max: number): string {
  return characters(text.trim()).slice(0, max).join('').trim();
}

/** A person's name as a member doc keeps it. */
export const personName = (name: unknown): string =>
  typeof name === 'string' ? cutText(name, TEXT_LIMITS.profileName) : '';
