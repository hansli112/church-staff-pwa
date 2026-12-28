import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show Intl;
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/features/rosters/people_picker.dart';
import 'package:martha/app.dart';
import 'package:martha/core/design/balanced_text.dart';
import 'package:martha/core/design/components.dart' show DateBlock, ListRow;
import 'package:martha/core/design/theme.dart';
import 'package:martha/core/builtin_localizations.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/deferred_pages.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/church_time.dart';
import 'package:martha/domain/whats_new.dart';
import 'package:martha/features/common/time_zones.dart';
import 'package:martha/l10n/app_localizations.dart';
import 'package:martha/state/providers.dart';
import 'package:martha/state/whats_new.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

/// Thursday 2026-10-01, 09:00 at the church: the time every widget test
/// starts at, whatever zone the machine running the tests is in (CI is UTC).
final testNow = ChurchTimeZone.taipei.instantOf(DateTime.utc(2026, 10, 1, 9));
final testToday = ChurchTimeZone.taipei.today(testNow);

/// The clock a test backend runs on unless the test moves time itself.
DateTime testClock() => testNow;

/// A phone in Taiwan unless [phoneOffset] and [phoneTimeZone] put it
/// elsewhere, whatever zone the machine running the tests is in.
Future<List<Override>> testOverrides(
  MemoryBackend backend, {
  Duration phoneOffset = const Duration(hours: 8),
  ChurchTimeZone phoneTimeZone = ChurchTimeZone.taipei,
  String? phoneZoneId,
  Map<String, Object> savedPrefs = const {},
  List<WhatsNew> whatsNew = const [],
}) async {
  // On the real clock, what a test sees would change from day to day.
  if (identical(backend.clock, DateTime.now)) {
    throw ArgumentError('Give the test backend a clock: MemoryBackend(clock: testClock)');
  }
  SharedPreferences.setMockInitialValues(savedPrefs);
  final prefs = await SharedPreferences.getInstance();
  return [
    backendProvider.overrideWithValue(backend),
    prefsProvider.overrideWithValue(prefs),
    // None unless a test is about 新功能: the shipped list grows each release.
    whatsNewItemsProvider.overrideWithValue(whatsNew),
    deviceOffsetProvider.overrideWithValue((_) => phoneOffset),
    deviceTimeZoneProvider.overrideWithValue(() async => phoneTimeZone),
    // Its own IANA zone, [phoneTimeZone]'s unless one only near it.
    deviceZoneIdProvider.overrideWithValue(() async => phoneZoneId ?? phoneTimeZone.id),
  ];
}

/// What this phone has saved: pass it as `savedPrefs` to open the app on
/// it again.
Future<Map<String, Object>> phonePrefs() async {
  final prefs = await SharedPreferences.getInstance();
  return {for (final k in prefs.getKeys()) k: prefs.get(k)!};
}

/// Pumps the whole app on [backend], phone-sized, and settles it unless
/// not [settled].
Future<void> pumpApp(
  WidgetTester tester,
  MemoryBackend backend, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
  List<Override> overrides = const [],
  List<Locale> deviceLocales = const [Locale('zh', 'TW')],
  Duration phoneOffset = const Duration(hours: 8),
  ChurchTimeZone phoneTimeZone = ChurchTimeZone.taipei,
  String? phoneZoneId,
  Map<String, Object> savedPrefs = const {},
  bool settled = true,
  List<WhatsNew> whatsNew = const [],
}) async {
  // VM deferred snapshots use real async work, not the widget test's fake
  // clock. Download delays/failures are injected at loadPageLibraryProvider;
  // actual web script delivery is checked by the browser smoke test.
  await tester.runAsync(() async {
    for (final library in PageLibrary.values) {
      await library.load();
    }
  });
  tester.view.physicalSize = const Size(393 * 3, 852 * 3);
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  tester.platformDispatcher.localesTestValue = deviceLocales;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  // The language last shown sets intl's default (builtin_localizations.dart).
  addTearDown(() => Intl.defaultLocale = null);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...await testOverrides(
          backend,
          phoneOffset: phoneOffset,
          phoneTimeZone: phoneTimeZone,
          phoneZoneId: phoneZoneId,
          savedPrefs: savedPrefs,
          whatsNew: whatsNew,
        ),
        ...overrides,
      ],
      retry: (_, _) => null,
      child: const MarthaApp(),
    ),
  );
  // Not settled, for a test that looks at the app's first second.
  if (settled) await settle(tester);
}

/// Pumps a single widget inside the app theme and localizations.
Future<void> pumpWidgetInApp(
  WidgetTester tester,
  Widget child, {
  MemoryBackend? backend,
  Brightness brightness = Brightness.light,
  double textScale = 1,
  TargetPlatform platform = TargetPlatform.iOS,
  AppLanguage language = AppLanguage.zhHant,
}) async {
  tester.view.physicalSize = const Size(393 * 3, 852 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  addTearDown(() => Intl.defaultLocale = null);
  await tester.pumpWidget(
    ProviderScope(
      overrides: await testOverrides(backend ?? MemoryBackend(clock: testClock)),
      retry: (_, _) => null,
      child: MaterialApp(
        theme: buildTheme(brightness).copyWith(platform: platform),
        localizationsDelegates: const [
          L10n.delegate,
          ...builtinLocalizationsDelegates,
        ],
        locale: language.locale,
        supportedLocales: [for (final l in AppLanguage.values) l.locale],
        home: MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: Scaffold(body: child),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// Lets streams deliver and animations finish, without waiting forever on
/// an indeterminate spinner.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// What the app shared through the system share sheet and copied to the
/// clipboard, recorded instead of reaching the platform. With [blocked], both
/// fail, as in a desktop browser that has no share sheet and refuses the
/// clipboard.
class Outbox {
  final shared = <Map<String, Object?>>[];
  final copied = <String>[];

  List<String> get sharedTexts => [for (final s in shared) ?s['text'] as String?];
}

Outbox captureOutbox(WidgetTester tester, {bool blocked = false}) {
  final out = Outbox();
  final messenger = tester.binding.defaultBinaryMessenger;
  const share = MethodChannel('dev.fluttercommunity.plus/share');
  messenger.setMockMethodCallHandler(share, (call) async {
    if (blocked) throw PlatformException(code: 'unavailable');
    out.shared.add(Map<String, Object?>.from(call.arguments as Map));
    return 'dev.fluttercommunity.plus/share/success';
  });
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData' && blocked) throw PlatformException(code: 'denied');
    if (call.method == 'Clipboard.setData') out.copied.add((call.arguments as Map)['text'] as String);
    return null;
  });
  addTearDown(() {
    messenger.setMockMethodCallHandler(share, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });
  return out;
}

/// Records URLs the app opens instead of launching a browser.
class FakeUrlLauncher extends Fake with MockPlatformInterfaceMixin implements UrlLauncherPlatform {
  final opened = <String>[];

  /// How each of [opened] was opened.
  final modes = <PreferredLaunchMode>[];

  /// The web window each of [opened] was opened in (null: the default).
  final windows = <String?>[];

  /// How many times the app closed the browser sheet it opened.
  var closed = 0;

  @override
  Future<bool> canLaunch(String url) async => true;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    modes.add(options.mode);
    windows.add(options.webOnlyWindowName);
    return true;
  }

  @override
  Future<void> closeWebView() async => closed++;
}

FakeUrlLauncher captureLaunches() {
  final previous = UrlLauncherPlatform.instance;
  final fake = FakeUrlLauncher();
  UrlLauncherPlatform.instance = fake;
  addTearDown(() => UrlLauncherPlatform.instance = previous);
  return fake;
}

/// What the web engine sends once a round of font downloads is done.
Future<void> sendFontsChange(WidgetTester tester) => tester.binding.defaultBinaryMessenger.handlePlatformMessage(
  SystemChannels.system.name,
  SystemChannels.system.codec.encodeMessage({'type': 'fontsChange'}),
  (_) {},
);

/// [text] as shown, also by a [BalancedText], which may join the characters
/// inside 「」 with invisible joiners so a term stays on one line, and break
/// a line after a punctuation mark.
Finder findShown(String text) => _findRead((shown) => shown == _asRead(text));

/// Text shown that contains [part], as [findShown].
Finder findShownContaining(String part) => _findRead((shown) => shown.contains(_asRead(part)));

// A break after a Western mark stood for a space.
String _asRead(String text) =>
    text.replaceAll('\u2060', '').replaceAllMapped(RegExp(r'([,.;:!?)])\n'), (m) => '${m[1]} ').replaceAll('\n', '');

/// A BalancedText by the text it was given; any other Text by what it shows.
Finder _findRead(bool Function(String shown) matches) => find.byElementPredicate((e) {
  final w = e.widget;
  if (w is BalancedText) return matches(_asRead(w.text));
  if (w is! Text) return false;
  var balanced = false;
  var depth = 0;
  e.visitAncestorElements((a) {
    balanced = a.widget is BalancedText;
    return !balanced && ++depth < 4;
  });
  return !balanced && matches(_asRead(w.data ?? w.textSpan?.toPlainText() ?? ''));
});

/// A day shown as a DateBlock, by the date it reads out, e.g. 「10月4日」.
Finder findDay(String date) => find.byWidgetPredicate(
  (w) => w is DateBlock && w.semanticLabel.contains(date),
  description: 'the day $date',
);

/// [text] as shown, whether or not a wrapped line joined its phrases
/// with invisible WORD JOINERs (BalancedText).
Finder shownText(String text) => find.byWidgetPredicate(
  (w) => w is Text && (w.data ?? w.textSpan?.toPlainText())?.replaceAll('⁠', '') == text,
  description: 'text "$text"',
);

/// Holds [text]'s row, then drags it [rows] rows down (up when negative):
/// a list put in order shows no handle.
Future<void> dragRow(WidgetTester tester, String text, int rows) async {
  final row = find.ancestor(of: find.text(text).last, matching: find.byType(ListRow)).first;
  final height = tester.getSize(row).height;
  final gesture = await tester.startGesture(tester.getCenter(row));
  await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
  // Picked up, then well into the row it goes to: the list only gives way
  // once a row is mostly past.
  await gesture.moveBy(Offset(0, rows.sign * 20.0));
  await tester.pump(const Duration(milliseconds: 100));
  await gesture.moveBy(Offset(0, height * (rows + rows.sign * 0.8)));
  await tester.pump(const Duration(milliseconds: 500));
  await gesture.up();
  await settle(tester);
}

/// Waits out the second before the app bar 儲存中… shows (a change
/// confirmed sooner never shows it).
Future<void> savingShows(WidgetTester tester) => tester.pump(const Duration(milliseconds: 1100));

/// Opens the picker's ⋯ (#128): 和別週交換, 先空著, 這一天沒有這項服事.
Future<void> openPickerMenu(WidgetTester tester) async {
  await tester.tap(find.descendant(of: find.byType(PeoplePicker), matching: find.byIcon(Symbols.more_horiz_rounded)));
  await settle(tester);
}

/// [label], out of the picker's ⋯.
Future<void> pickerMenu(WidgetTester tester, String label) async {
  await openPickerMenu(tester);
  await tester.tap(find.text(label));
  await settle(tester);
}
