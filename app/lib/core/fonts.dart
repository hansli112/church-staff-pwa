import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../deep_link.dart' show appLocation, churchUrlId, inviteChurchId;
import 'date_data.dart';
import 'languages.dart';

/// The app's strings in [language], shipped as assets so their characters
/// are known before any page is drawn.
String uiStringsAsset(AppLanguage language) => switch (language) {
  AppLanguage.zhHant => 'lib/l10n/app_zh.arb',
  AppLanguage.zhHans => 'lib/l10n/app_zh_Hans.arb',
  AppLanguage.en => 'lib/l10n/app_en.arb',
  AppLanguage.ja => 'lib/l10n/app_ja.arb',
  AppLanguage.ko => 'lib/l10n/app_ko.arb',
  AppLanguage.it => 'lib/l10n/app_it.arb',
  AppLanguage.de => 'lib/l10n/app_de.arb',
  AppLanguage.es => 'lib/l10n/app_es.arb',
  AppLanguage.ptPt => 'lib/l10n/app_pt.arb',
};

/// How long the page's loading screen waits for fonts at most, once the
/// app is ready to show a page.
const fontsWaitLimit = Duration(seconds: 3);

/// Two characters from each of the files Google Fonts splits a Noto Sans
/// font for Chinese, Japanese or Korean into, of its most used characters:
/// in Noto Sans TC the last 20 of its about 100 files hold some 4,300
/// characters, nearly every name and word a church types. Laying these out
/// fetches all 20 (about 740 KB, 15 of them needed for the app's own text
/// anyway), so names show at once too, not only the app's text.
///
/// The font is the one the engine draws these in for a browser whose
/// language is [browserLanguage] (navigator.language), as its font fallback
/// picks (font_fallbacks.dart, `_selectFont`): Traditional Chinese, Hong
/// Kong's, Japanese or Korean for theirs, else Simplified Chinese, which it
/// takes on a tie. The app's language does not change it.
///
/// Picked from the engine's copy of the lists (font_fallback_data.dart),
/// whose files go from the least used characters to the most: two from each
/// of the 20 numbered last (`.100.woff2` to `.119.woff2`). Check them again
/// on a Flutter upgrade: a new copy may split them differently.
String commonCharacters(String browserLanguage) => switch (browserLanguage) {
  'zh-Hant' || 'zh-TW' || 'zh-MO' => '玖誦砌蠶渦蔻瀚舜濤蔚滷蒜瑩菸毅芒槽芽疊蘿淚蒂洞舖棄苗武耳減聖泰詳瀏該比著服聯心正',
  'zh-HK' => '昊糯樟茸拱竄戳綫揉筍户綺昂罷拘盃惱籌斤胃捕纖拆糕幻穩扣禁ェ・怎羅投育康約工相台最',
  'ja' => '息繁幅百導盛復策振群星緒扱級富準座絶役聞想福工組常素天細売次対機後索合株月点べソ',
  'ko' => '智늪市뀜比룽最뺨小랏英쏙꽉얌돕썩뜬앵랬앗뢰옛맘젝뜨읽벨좌몰첨맨잘르외른임미은로시',
  _ => '極舅搓級梧缤暮磷拐绽挪缆扯纲悔筛敦聪撒胞措绑忧珍尊瓣恋稳庆突局秘带签完码外次もデ',
};

/// Text on the first login/home pages and the auth/church-entry states that
/// may appear instead. Other screens ask for their fonts when opened.
const _startupKeys = {
  'appName',
  'tabHome',
  'tabRosters',
  'tabCalendar',
  'tabSettings',
  'cancel',
  'done',
  'retry',
  'close',
  'loadFailed',
  'noPermission',
  'signInWithGoogle',
  'signInWithApple',
  'signInWithEmail',
  'inAppBrowserNote',
  'copyPageUrl',
  'pageUrlCopied',
  'loginTagline',
  'loginTaglineSource',
  'loginInvitedTo',
  'email',
  'password',
  'yourName',
  'signIn',
  'register',
  'createAccount',
  'haveAccount',
  'forgotPassword',
  'movedPasswordNote',
  'verifyEmailTitle',
  'verifyEmailBody',
  'verifyEmailNoMail',
  'deleteAccount',
  'verifyResend',
  'verifyResent',
  'welcomeTitle',
  'welcomeBody',
  'welcomeAskedToJoin',
  'createChurch',
  'signedInWith',
  'switchAccount',
  'signOut',
  'churchName',
  'createChurchVerifyFirst',
  'create',
  'joinTitle',
  'join',
  'joined',
  'alreadyMember',
  'errInviteInvalid',
  'errInviteExpired',
  'errChurchClosed',
  'churchSuspendedTitle',
  'churchSuspendedBody',
  'churchDeletedTitle',
  'churchDeletedBody',
  'churchDeletedExpired',
  'churchUnavailable',
  'restoreChurch',
  'churchRestored',
  'switchChurch',
  'myServicesTitle',
  'noUpcomingServices',
  'viewRosters',
  'gettingStarted',
  'inviteMembers',
  'gettingStartedInviteBody',
  'gettingStartedServices',
  'gettingStartedServicesBody',
  'nobodyYet',
  'noServicesConfigured',
  'setUpServices',
  'noRostersAhead',
  'today',
  'tomorrow',
  'offlineShowingCached',
  'waitingForZone',
  'claimTitle',
  'claimBody',
  'claimByNameTitle',
  'claimByNameBody',
  'claimByNameYes',
  'claimByNameNo',
  'claimSmallGroups',
  'claimServe',
  'claimJoin',
  'claimDecline',
  'addToHome',
  'addToHomeCardBody',
  'addToHomeCardHide',
  'notifEnable',
  'notifNotAllowed',
  'notifRegisterFailed',
  'notifAskTitle',
  'notifAskBody',
  'notifNextTitle',
  'notifNextBody',
  'notifNextBodyToday',
  'notifSeenByArrangers',
  'notifAskLater',
  'notifCardHide',
  'notifOpenSettings',
  'pushView',
  'goHome',
  'churchNotFound',
  'churchEntryNotMember',
  'churchEntryCanAsk',
  'askToJoin',
  'askAgain',
  'joinRequestPending',
  'joinRequestRejected',
  'withdrawJoinRequest',
  'weekday1',
  'weekday2',
  'weekday3',
  'weekday4',
  'weekday5',
  'weekday6',
  'weekday7',
};

const _rosterKeys = {
  'eventRosterGone',
  'eventRoster',
  'eventRosterPeople',
  'eventRosterEmpty',
  'addEventStaff',
  'groupStaff',
  'dutyCount',
  'edit',
  'addDuty',
  'events',
  'eventTheme',
  'emptySlot',
  'rosterNote',
  'addRosterNote',
  'noService',
  'noServiceDay',
  'restoreService',
  'noServiceReason',
  'moveDay',
  'movedTo',
  'movedFrom',
  'moveBack',
};

const _churchInfoKeys = {
  'churchInfo',
  'churchLogo',
  'timeZone',
  'cityAuckland',
  'citySydney',
  'cityMelbourne',
  'cityTokyo',
  'citySeoul',
  'cityTaipei',
  'cityHongKong',
  'citySingapore',
  'cityKualaLumpur',
  'cityLondon',
  'cityNewYork',
  'cityToronto',
  'cityChicago',
  'cityDenver',
  'cityLosAngeles',
  'cityVancouver',
  'cityBrisbane',
  'cityBangkok',
  'cityJakarta',
  'cityBerlin',
  'cityParis',
  'cityPhoenix',
  'cityHonolulu',
  'cityGuam',
  'cityBeijing',
  'cityManila',
  'cityPerth',
  'citySaoPaulo',
  'cityRome',
  'cityMadrid',
  'cityLisbon',
  'cityBuenosAires',
  'countryOrRegion',
  'countryTW',
  'countryHK',
  'countryMO',
  'countryCN',
  'countrySG',
  'countryMY',
  'countryUS',
  'countryCA',
  'countryJP',
  'countryKR',
  'countryDE',
  'countryGB',
  'countryAU',
  'countryOther',
  'addToHomeIosNote',
  'members',
  'invites',
  'groupsTitle',
  'groupsSub',
  'calendarSetting',
  'churchLink',
  'churchLinkNone',
  'webhook',
  'webhookRowSub',
  'uploadLogo',
  'changeLogo',
  'exportData',
  'adminCannotLeave',
  'deleteChurch',
  'leaveChurch',
};

Set<String>? _initialKeys(Uri location, [int depth = 0]) {
  if (depth >= 4) return null;
  if (churchUrlId(location) != null || inviteChurchId(location) != null) {
    final to = appLocation(location.queryParameters['to']);
    final destination = to == null ? null : Uri.tryParse(to);
    return destination == null ? _startupKeys : _initialKeys(destination, depth + 1);
  }
  if (const {'/login', '/get-app', '/loading', '/verify'}.contains(location.path)) {
    final from = appLocation(location.queryParameters['from']);
    final destination = from == null ? null : Uri.tryParse(from);
    return destination == null ? _startupKeys : _initialKeys(destination, depth + 1);
  }
  if (const {'', '/', '/home'}.contains(location.path)) return _startupKeys;
  if (location.path == '/me/church') return {..._startupKeys, ..._churchInfoKeys};
  final parts = location.pathSegments;
  // A day's or an event's roster; not 安排服事 or 匯入, under the same path.
  if (parts.length == 3 && parts.first == 'rosters' && !const {'import', 'plan'}.contains(parts[1])) {
    return {..._startupKeys, ..._rosterKeys};
  }
  return null;
}

/// What [language]'s pages show that no .arb string holds: what its dates
/// are written with (10月4日 週日), the patterns of the dates pages show and
/// the weekdays.
String _dateText(AppLanguage language) {
  final (symbols, patterns) = dateData(language);
  return [
    for (final p in const ['MMMd', 'MMMEd', 'yMMMd', 'yMMMEd', 'yMMMM']) patterns[p]!,
    ...symbols.SHORTWEEKDAYS,
  ].join();
}

/// Every language's name in itself (简体中文), as the language page lists
/// them. Not with the first page's text unless it is that page: the engine
/// ranks the fonts it fetches together by file name, so Simplified Chinese's
/// and Korean's, fetched for these, would draw the punctuation of
/// Traditional Chinese (？ ！) in their shapes.
final _languageNames = [for (final l in AppLanguage.values) l.label].join();

/// Every string of an .arb file, run together, without its notes (`@`
/// keys).
String arbText(String json) => _text(json);

String _text(String json, {Set<String>? keys}) => [
  for (final MapEntry(:key, :value) in (jsonDecode(json) as Map<String, dynamic>).entries)
    if (!key.startsWith('@') && value is String && (keys == null || keys.contains(key))) value,
].join();

/// On the web the engine fetches Chinese fonts when text first needs them,
/// so the first page can show boxes until they arrive. This starts those
/// downloads before the page is drawn, with the text of its dates and the
/// languages' names.
/// [initialLocation] selects login/home, roster or church-info text,
/// following this app's `from`/`to` links. Other destinations keep the full
/// warmup. Without a location, [startupOnly] retains the login/home
/// selection; the default uses all strings. The strings are [languages]',
/// each one's.
///
/// Completes on the next font change after laying out the initial text, or
/// at once if the strings cannot be used. The loading screen owns its wait
/// limit. When supplied, [afterFirstFrame] also releases an unfinished wait
/// after that screen has timed out, and ignores a late asset read.
///
/// The most used characters ([commonCharacters], for [browserLanguage])
/// warm up only after both readiness and [afterFirstFrame], so they cannot
/// compete with the first usable frame. Without that signal they follow
/// readiness, as before. [layOut] asks the engine for fonts; [systemFonts]
/// reports font changes.
Future<void> warmUpFonts({
  required AssetBundle bundle,
  required Listenable systemFonts,
  Iterable<AppLanguage> languages = const [AppLanguage.zhHant],
  String browserLanguage = '',
  bool startupOnly = false,
  Uri? initialLocation,
  Future<void>? afterFirstFrame,
  void Function(String text) layOut = askForFonts,
}) {
  final done = Completer<void>();
  final namesFirst = initialLocation?.path == '/me/language';
  var reading = true;
  void finish() {
    if (reading || done.isCompleted) return;
    done.complete();
    // Not while it is calling its listeners: it cannot take that.
    scheduleMicrotask(() {
      systemFonts.removeListener(finish);
      unawaited(() async {
        try {
          await afterFirstFrame;
        } catch (_) {
          return;
        }
        layOut(commonCharacters(browserLanguage) + (namesFirst ? '' : _languageNames));
      }());
    });
  }

  systemFonts.addListener(finish);
  unawaited(
    afterFirstFrame?.then<void>((_) {
      // The page can draw after the caller's font wait has timed out.
      reading = false;
      finish();
    }, onError: (Object _) {}),
  );
  unawaited(() async {
    try {
      final keys = initialLocation != null ? _initialKeys(initialLocation) : (startupOnly ? _startupKeys : null);
      final text = [
        for (final language in languages) _text(await bundle.loadString(uiStringsAsset(language)), keys: keys),
      ].join();
      if (done.isCompleted) return;
      reading = false;
      if (text.trim().isEmpty) {
        finish();
      } else {
        layOut(text + languages.map(_dateText).join() + (namesFirst ? _languageNames : ''));
      }
    } catch (_) {
      reading = false;
      // Without them, the first page asks for the fonts it needs.
      finish();
    }
  }());
  return done.future;
}

/// Has the engine fetch the fonts [text] needs, as drawing it would.
///
/// CanvasKit asks for the missing fonts as the text is added; the wasm
/// renderer (Chrome, on computers and Android) only once it is laid out.
/// Any width: all of it is laid out, only the lines break elsewhere.
void askForFonts(String text) {
  final paragraph = (ui.ParagraphBuilder(ui.ParagraphStyle())..addText(text)).build();
  if (kIsWasm) paragraph.layout(const ui.ParagraphConstraints(width: 1000));
  paragraph.dispose();
}
