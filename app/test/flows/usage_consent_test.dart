import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/core/region.dart';
import 'package:martha/core/telemetry.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/analytics_gate.dart';
import 'package:martha/state/app_build.dart';
import 'package:martha/state/app_consent.dart';
import 'package:martha/state/session.dart';
import 'package:martha/state/shared_import.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/consent.dart';
import '../support/harness.dart';
import '../support/seed.dart';
import '../support/shared_images.dart';
import 'shared_import_test.dart' show agreed;

const title = '要分享使用狀況嗎？';
const row = '分享使用狀況';

/// The store app as main() wires it once its project has a region site.
class Phone {
  Phone(this.backend);

  final MemoryBackend backend;
  RecordingAnalytics sdk = RecordingAnalytics();
  RegionSite site = RegionSite();
  DateTime now = testNow;

  Future<void> open(
    WidgetTester tester, {
    AppBuild? build,
    double textScale = 1,
    List<Locale> deviceLocales = const [Locale('zh', 'TW')],
    SharedBatch? shared,
  }) async {
    // Written by the last launch, through an instance of its own.
    await (await SharedPreferences.getInstance()).reload();
    final kept = await phonePrefs();
    SharedPreferences.setMockInitialValues(kept);
    sdk = RecordingAnalytics();
    site = RegionSite();
    final gate = GatedAnalytics(() => sdk, running: true);
    final consent = AppConsent(prefs: await SharedPreferences.getInstance(), region: site.call, clock: () => now);
    addTearDown(consent.dispose);
    followAppConsent(consent, gate);
    await tester.pumpWidget(const SizedBox());
    await pumpApp(
      tester,
      backend,
      savedPrefs: kept,
      textScale: textScale,
      deviceLocales: deviceLocales,
      overrides: [
        telemetryProvider.overrideWithValue(FirebaseTelemetry(cloud: backend.cloud, gated: gate, web: true)),
        appConsentProvider.overrideWithValue(consent),
        appBuildProvider.overrideWithValue(build),
        sharedImagesProvider.overrideWithValue(FakeSharedImages(shared)),
      ],
    );
  }

  Future<void> answer(WidgetTester tester, Region region) async {
    site.answerNow(region);
    await settle(tester);
  }
}

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

Future<void> tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await settle(tester);
}

SwitchRow switchRow(WidgetTester tester) =>
    tester.widget<SwitchRow>(find.ancestor(of: find.text(row), matching: find.byType(SwitchRow)));

void main() {
  late Phone phone;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    phone = Phone(seededChurch(as: staffMei));
  });

  testWidgets('outside Europe nothing comes up, there is no switch, and it is counted as before', (tester) async {
    await phone.open(tester);
    await phone.answer(tester, Region.elsewhere);
    expect(find.text(title), findsNothing);
    expect(phone.sdk.calls, containsAll(['uid ${staffMei.uid}', 'church_id grace', 'role staff']));
    await go(tester, '/me/about');
    expect(find.text(row), findsNothing);
    expect(phone.sdk.calls, contains('screen /me/about'));
  });

  testWidgets('the app opens and works while the region is being looked up', (tester) async {
    await phone.open(tester);
    await go(tester, '/rosters');
    expect(find.text('服事表'), findsWidgets);
    expect(find.text(title), findsNothing);
    expect(phone.sdk.calls, ['enabled false']);
  });

  testWidgets('in Europe: asked before signing in; 同意 counts from then on, without the church', (tester) async {
    phone = Phone(MemoryBackend(clock: testClock));
    await phone.open(tester);
    await phone.answer(tester, Region.europe);
    expect(find.text(title), findsOneWidget);
    expect(phone.sdk.calls.where((c) => c.startsWith('screen')), isEmpty);
    await tap(tester, '同意');
    expect(find.text(title), findsNothing);
    expect(phone.sdk.calls, containsAllInOrder(['enabled true', 'uid null', 'church_id null', 'screen /login']));
  });

  testWidgets('不同意: the app goes on, nothing is counted, and the next launch does not ask', (tester) async {
    await phone.open(tester);
    await phone.answer(tester, Region.europe);
    await tap(tester, '不同意');
    await go(tester, '/rosters');
    expect(phone.sdk.calls, everyElement(anyOf('enabled false', 'forget')));
    await phone.open(tester);
    await settle(tester);
    expect(find.text(title), findsNothing);
    expect(phone.site.asked, 0);
  });

  testWidgets('swiped away: not agreed, not asked again until the next launch', (tester) async {
    await phone.open(tester);
    await phone.answer(tester, Region.europe);
    await tester.tapAt(const Offset(200, 40));
    await settle(tester);
    expect(find.text(title), findsNothing);
    await go(tester, '/rosters');
    expect(find.text(title), findsNothing);
    expect(phone.sdk.calls, everyElement(anyOf('enabled false', 'forget')));
    await phone.open(tester);
    await phone.answer(tester, Region.europe);
    expect(find.text(title), findsOneWidget);
  });

  testWidgets('關於 has the switch between the policy and the terms: on counts, off stops and forgets', (tester) async {
    await phone.open(tester);
    await phone.answer(tester, Region.europe);
    await tap(tester, '不同意');
    await go(tester, '/me/about');
    final at = tester.getCenter(find.text(row)).dy;
    expect(at, greaterThan(tester.getCenter(find.text('隱私權政策')).dy));
    expect(at, lessThan(tester.getCenter(find.text('服務條款')).dy));
    expect(switchRow(tester).value, isFalse);
    await tap(tester, row);
    expect(switchRow(tester).value, isTrue);
    expect(phone.sdk.calls, containsAllInOrder(['enabled true', 'uid ${staffMei.uid}', 'screen /me/about']));
    phone.sdk.calls.clear();
    await tap(tester, row);
    expect(switchRow(tester).value, isFalse);
    await go(tester, '/rosters');
    expect(phone.sdk.calls, ['enabled false', 'forget']);
  });

  testWidgets('it does not come up over a sheet, but on the next page', (tester) async {
    await phone.open(tester);
    final context = tester.element(find.byType(Scaffold).first);
    unawaited(showAppSheet<void>(context, builder: (_) => const SizedBox(height: 200, child: Text('a sheet'))));
    await settle(tester);
    await phone.answer(tester, Region.europe);
    expect(find.text(title), findsNothing);
    Navigator.of(context, rootNavigator: true).pop();
    await settle(tester);
    await go(tester, '/rosters');
    expect(find.text(title), findsOneWidget);
  });

  for (final (what, over) in [
    ('a page inside a tab', '/me/about'),
    ('a roster import', '/rosters/import/sunday'),
  ]) {
    testWidgets('it does not come up over $what, but on the next page', (tester) async {
      phone = Phone(agreed(editor));
      await phone.open(tester);
      await go(tester, over);
      await phone.answer(tester, Region.europe);
      expect(find.text(title), findsNothing);
      await go(tester, '/rosters');
      expect(find.text(title), findsOneWidget);
    });
  }

  testWidgets('it does not come up over pictures shared to import, but on the next page', (tester) async {
    phone = Phone(agreed(editor));
    await phone.open(tester, shared: sharedBatch());
    expect(find.text('匯入服事表'), findsWidgets);
    await phone.answer(tester, Region.europe);
    expect(find.text(title), findsNothing);
    await go(tester, '/rosters');
    expect(find.text(title), findsOneWidget);
  });

  testWidgets('it does not come up over a menu in a tab, but on the next page', (tester) async {
    await phone.open(tester);
    await go(tester, '/calendar');
    // As a PopupMenuButton opens it: on the tab's own navigator.
    unawaited(
      showMenu<int>(
        context: tester.element(find.byType(Scaffold).last),
        position: const RelativeRect.fromLTRB(100, 100, 100, 100),
        items: const [PopupMenuItem(value: 1, child: Text('a menu'))],
      ),
    );
    await settle(tester);
    expect(find.text('a menu'), findsOneWidget);
    await phone.answer(tester, Region.europe);
    expect(find.text(title), findsNothing);
    await tap(tester, 'a menu');
    await go(tester, '/rosters');
    expect(find.text(title), findsOneWidget);
  });

  // Signing out, or in as somebody else, changes who is counted, not the
  // choice, which is this phone's.
  testWidgets('signed out: the choice stays, the account goes', (tester) async {
    await phone.open(tester);
    await phone.answer(tester, Region.europe);
    await tap(tester, '同意');
    phone.sdk.calls.clear();
    await phone.backend.auth.signOut();
    await settle(tester);
    expect(phone.sdk.calls, contains('uid null'));
    await phone.open(tester);
    expect(find.text(title), findsNothing);
    expect(phone.sdk.calls, contains('uid null'));
  });

  // Raising minBuild only covers the page: what is counted goes on by the
  // same rule underneath.
  group('held back by minBuild', () {
    const old = AppBuild(store: AppStore.googlePlay, version: '1.0.13', number: 40);
    setUp(() => phone.backend.minimumBuilds = const MinimumBuilds(android: 41));

    testWidgets('outside Europe it still counts', (tester) async {
      await phone.open(tester, build: old);
      await phone.answer(tester, Region.elsewhere);
      expect(find.text('請更新馬大別忙'), findsOneWidget);
      expect(phone.sdk.calls, containsAll(['uid ${staffMei.uid}', 'church_id grace']));
    });

    testWidgets('in Europe it does not, and does not ask', (tester) async {
      await phone.open(tester, build: old);
      await phone.answer(tester, Region.europe);
      expect(find.text(title, skipOffstage: false), findsNothing);
      expect(phone.sdk.calls, everyElement(anyOf('enabled false', 'forget')));
    });
  });

  testWidgets('without a region site (as before): no question, no switch', (tester) async {
    await pumpApp(tester, phone.backend);
    expect(find.text(title), findsNothing);
    await go(tester, '/me/about');
    expect(find.text(row), findsNothing);
  });

  for (final (locale, no, yes) in const [
    (Locale('zh', 'TW'), '不同意', '同意'),
    (Locale('zh', 'CN'), '不同意', '同意'),
    (Locale('ja'), '同意しない', '同意する'),
    (Locale('ko'), '동의 안 함', '동의'),
    (Locale('en'), 'Disagree', 'Agree'),
    (Locale('it'), 'Rifiuta', 'Accetta'),
    (Locale('de'), 'Ablehnen', 'Zustimmen'),
    (Locale('es'), 'Rechazar', 'Aceptar'),
    (Locale('pt', 'PT'), 'Rejeitar', 'Aceitar'),
  ]) {
    testWidgets('$locale: the two buttons are the same size and whole, at twice the text size too', (tester) async {
      // The app's own Latin letters: the test font's are all as wide as they
      // are high, as only the East Asian ones are.
      if (!const {'zh', 'ja', 'ko'}.contains(locale.languageCode)) {
        await tester.runAsync(() async {
          final font = File('assets/fonts/MarthaLatin.ttf').readAsBytesSync();
          await (FontLoader('Martha Latin')..addFont(Future.value(ByteData.sublistView(font)))).load();
        });
      }
      for (final scale in [1.0, 2.0]) {
        SharedPreferences.setMockInitialValues({});
        phone = Phone(MemoryBackend(clock: testClock));
        await phone.open(tester, textScale: scale, deviceLocales: [locale]);
        await phone.answer(tester, Region.europe);
        final refuse = find.widgetWithText(FilledButton, no), agree = find.widgetWithText(FilledButton, yes);
        expect(tester.getSize(refuse), tester.getSize(agree));
        // Both on screen, each on one line.
        for (final (button, label) in [(refuse, no), (agree, yes)]) {
          expect(tester.getRect(button).bottom, lessThanOrEqualTo(852));
          final text = find.descendant(of: button, matching: find.text(label));
          expect(tester.getSize(text).height, lessThan(17 * scale * 2));
        }
        expect(tester.takeException(), isNull);
        // Nor is the policy's name, whichever language's.
        final policy = find.descendant(
          of: find.descendant(of: find.byType(BottomSheet), matching: find.byType(SecondaryButton)),
          matching: find.byType(Text),
        );
        expect(tester.getSize(policy).height, lessThan(17 * scale * 2));
        // No word of the question is split.
        if (locale.languageCode case 'en' || 'it' || 'de' || 'es' || 'pt') {
          final question = tester.renderObject<RenderParagraph>(
            find.descendant(of: find.byType(BottomSheet), matching: find.byType(RichText)).first,
          );
          final text = question.text.toPlainText();
          for (final word in RegExp(r'\S+').allMatches(text)) {
            final boxes = question.getBoxesForSelection(TextSelection(baseOffset: word.start, extentOffset: word.end));
            expect({for (final box in boxes) box.top}, hasLength(1), reason: '$text: ${word[0]}');
          }
        }
      }
    });
  }
}
