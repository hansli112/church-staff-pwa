/// Length limits. The Cloud Functions keep the same numbers in
/// functions/src/limits.ts and firestore.rules guards some of them;
/// functions/test/limits.test.ts reads all three and fails when they
/// disagree. Keep every value a plain number so it can.
library;

import 'package:characters/characters.dart';

import 'text.dart';

/// Text limits, in characters as a person counts them (grapheme clusters,
/// [characterCount]): "🙏" and "👨‍👩‍👧" are one each. The text fields, the
/// MemoryBackend and the Functions count this way.
abstract final class TextLimits {
  /// 教會名稱.
  static const churchName = 60;

  /// 主畫面名稱. Past `Church.homeNameSafeLength` some phones cut it off.
  static const homeName = 8;

  /// 教會連結 title and body.
  static const linkTitle = 30;
  static const linkBody = 120;

  /// A cost on the funding page (平台營運者).
  static const costName = 40;

  /// The name on the profile.
  static const profileName = 40;

  /// An event's title as its roster keeps it, cut from the calendar's.
  static const eventTitle = 200;

  /// The note with a meeting's 人數 (回報人數, #85).
  static const attendanceNote = 500;

  /// What someone asking to join tells the admin (申請加入, #88).
  static const joinNote = 100;

  /// What a member says about days they cannot serve (不能服事的日子, #91).
  static const unavailableNote = 30;

  /// A day's 備註 on its roster.
  static const rosterNote = 500;

  /// Why a day has no meeting (沒有聚會的原因).
  static const noServiceReason = 30;

  /// A day's 每週主題, typed in its sheet.
  static const dayTheme = 30;

  /// A duty a 事工's 負責人 adds to a day (#115).
  static const ledDutyName = 40;

  /// A type of 奉獻 (奉獻統計, #135).
  static const offeringCategoryName = 20;

  /// Who counted a meeting's 奉獻 with them (確認的人).
  static const offeringConfirmedBy = 40;
}

/// Limits whose unit is the same everywhere: URLs in UTF-16 code units,
/// services as a count.
abstract final class Limits {
  /// The church link's URL and content source, the webhook URL.
  static const url = 500;

  /// Service types per church.
  static const services = 20;

  /// Calendar groups a webhook can be set to tell about.
  static const webhookCalendarGroups = 500;

  /// The language tag the profile says the app shows (users/{uid}.appLocale).
  static const appLocale = 16;

  /// An invite expires sooner than this many days.
  static const inviteDays = 31;

  /// Photos read into rosters, per church per month.
  static const photosPerMonth = 30;

  /// The most a photo read into a roster can be, in bytes (2 MB).
  static const photoBytes = 2097152;

  /// The most a meeting's 人數 can be (回報人數, #85).
  static const attendanceCount = 100000;

  /// A group's pauses, kept once over (回報人數, #85).
  static const attendancePauses = 50;

  /// A group's meetings moved to another day (改到別天, #93), the last
  /// weeks' only.
  static const attendanceMoves = 50;

  /// The other 小組 one met with (聯合小組, #93).
  static const attendanceTogether = 20;

  /// Who else fills in a group's 人數 (負責回報).
  static const attendanceFillers = 20;

  /// The most an amount of 奉獻 can be, in minor units (奉獻統計, #135).
  static const offeringAmount = 1000000000000;

  /// The types of 奉獻 a church counts at once.
  static const offeringCategories = 20;

  /// Those and the ones taken away, which stay for what was counted (firestore.rules cannot tell them apart).
  static const offeringCategoriesKept = 100;

  /// The 財務 a church names.
  static const offeringFinance = 20;

  /// Who fills in a service's 奉獻.
  static const offeringFillers = 20;

  /// The 負責人 taken off a group's 負責回報 (2026-12-13).
  static const attendanceLeadsOff = 20;

  /// The 服事項目 whose people fill in a service's 人數 (2026-12-06).
  static const attendanceFillerDuties = 20;

  /// A 聚會時間's weeks of each month: the first four, a fifth is not in every month.
  static const monthWeeks = 4;

  /// A member's stretches of 不能服事的日子 (#91).
  static const unavailableSpans = 100;

  /// The duties a stretch of them ticks as still possible (這天還可以做).
  static const unavailableCan = 30;

  /// One of those, `<service>/<duty>`, in UTF-16 code units.
  static const unavailableCanKey = 200;

  /// A service's 小組, or the 其他聚會, put in order by hand.
  static const ordered = 200;

  /// Files on a roster's 備註.
  static const noteFiles = 5;

  /// The most a file on a 備註 can be, in bytes (20 MB; storage.rules too).
  static const noteFileBytes = 20971520;

  /// A file's name on a 備註, in UTF-16 code units.
  static const noteFileName = 200;

  /// A file's download URL on a 備註.
  static const noteFileUrl = 2048;

  /// A 備註 goes this many days after its roster's last day.
  static const noteDays = 30;
}

/// firestore.rules counts UTF-16 code units, not characters, so for a
/// [TextLimits] value it allows that many times as many: an abuse guard,
/// not the limit. A character longer than this (a family emoji, a flag with
/// tags) can reach the guard before the limit.
const rulesSizeFactor = 4;

/// Whether the backend takes [text] for a field limited to [max]
/// characters: at most [max] characters and at most [max] ×
/// [rulesSizeFactor] UTF-16 code units.
bool withinTextLimit(String text, int max) => text.length <= max * rulesSizeFactor && characterCount(text) <= max;

/// [text] trimmed and cut to [max] characters, for text the app takes from
/// elsewhere (the name a Google account gives).
String cutText(String text, int max) => text.trim().characters.take(max).toString().trim();
