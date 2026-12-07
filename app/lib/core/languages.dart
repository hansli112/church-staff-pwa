import 'package:flutter/widgets.dart';

/// The languages the app is written in. Each has its ARB file in lib/l10n,
/// and Flutter's own text and date data in builtin_localizations.dart.
enum AppLanguage {
  zhHant(
    tag: 'zh-Hant',
    locale: Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant', countryCode: 'TW'),
    intlLocale: 'zh_TW',
    label: '繁體中文',
    monthByName: false,
    emailLanguage: 'zh-TW',
  ),
  zhHans(
    tag: 'zh-Hans',
    locale: Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    intlLocale: 'zh',
    label: '简体中文',
    monthByName: false,
    emailLanguage: 'zh-CN',
  ),
  en(tag: 'en', locale: Locale('en'), intlLocale: 'en', label: 'English', monthByName: true, emailLanguage: 'en'),
  ja(tag: 'ja', locale: Locale('ja'), intlLocale: 'ja', label: '日本語', monthByName: false, emailLanguage: 'ja'),
  ko(tag: 'ko', locale: Locale('ko'), intlLocale: 'ko', label: '한국어', monthByName: false, emailLanguage: 'ko'),
  it(tag: 'it', locale: Locale('it'), intlLocale: 'it', label: 'Italiano', monthByName: false, emailLanguage: 'it'),
  de(tag: 'de', locale: Locale('de'), intlLocale: 'de', label: 'Deutsch', monthByName: false, emailLanguage: 'de'),
  es(tag: 'es', locale: Locale('es'), intlLocale: 'es', label: 'Español', monthByName: false, emailLanguage: 'es'),
  ptPt(
    tag: 'pt-PT',
    locale: Locale('pt', 'PT'),
    intlLocale: 'pt_PT',
    label: 'Português',
    monthByName: false,
    emailLanguage: 'pt-PT',
  );

  const AppLanguage({
    required this.tag,
    required this.locale,
    required this.intlLocale,
    required this.label,
    required this.monthByName,
    required this.emailLanguage,
  });

  /// Kept on the profile when chosen (`users/{uid}.locale`), and as the one
  /// shown (`users/{uid}.appLocale`) for the server's pushes.
  final String tag;

  final Locale locale;

  /// intl's name for its dates.
  final String intlLocale;

  /// Its name in itself, the same whatever language is shown.
  final String label;

  /// Short dates name the month (Oct 18): 10/18 reads one way in America
  /// and the other in Malaysia.
  final bool monthByName;

  /// Firebase Auth's code for the verification and password reset emails
  /// it sends in this language.
  final String emailLanguage;

  /// The language [context] is shown in.
  static AppLanguage shownIn(BuildContext context) => of(Localizations.localeOf(context))!;

  static AppLanguage? fromTag(String? tag) => values.where((l) => l.tag == tag).firstOrNull;

  /// [page] (/privacy) on the website in this language: Traditional Chinese
  /// at the root, the others under their tag (/en/). `lang` makes the website keep
  /// it, rather than send the visitor to their browser's language
  /// (scripts/build-site.mjs). [fromApp]: opened from the iOS or Android app,
  /// so the page hides its ways to the website's payments.
  String sitePage(String page, {bool fromApp = false}) =>
      '${this == zhHant ? page : '/$tag$page'}?lang=$tag${fromApp ? '&from=app' : ''}';

  /// The language for a device or browser asking for [locale], if the app
  /// speaks it. Chinese is Simplified when it says so, or comes from where
  /// Simplified is written (China, Singapore, Malaysia) without saying
  /// Traditional; else Traditional, plain `zh` too. Cantonese (`yue`, as a
  /// phone set to it says: yue-Hant-HK, yue-Hans-CN) the same.
  static AppLanguage? of(Locale locale) => switch (locale.languageCode) {
    'zh' || 'yue' =>
      locale.scriptCode == 'Hans' || (locale.scriptCode == null && _simplifiedRegions.contains(locale.countryCode))
          ? zhHans
          : zhHant,
    'en' => en,
    'ja' => ja,
    'ko' => ko,
    'it' => it,
    'de' => de,
    'es' => es,
    // Portuguese is Europe's whatever the region, Brazil's too.
    'pt' => ptPt,
    _ => null,
  };

  static const _simplifiedRegions = {'CN', 'SG', 'MY'};

  /// Following the device: the first language on its list the app speaks,
  /// else English, which more people read than Chinese.
  static AppLanguage resolve(Iterable<Locale> preferred) => preferred.map(of).nonNulls.firstOrNull ?? en;
}

/// Where this device keeps the language last shown, for the web build's
/// font warmup when the app opens next (main.dart): the profile's choice is
/// not known so early.
const shownLanguagePref = 'shownLanguage';
