import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/core/languages.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/features/church/heard_from.dart';
import 'package:martha/state/push.dart';
import 'package:martha/state/session.dart';
import 'package:martha/state/web_page.dart';

import '../support/fake_push.dart';
import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

const question = '你從哪裡知道馬大別忙？';

const iphone =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(findShown(text).last);
  await tester.tap(findShown(text).last);
  await settle(tester);
}

/// Someone signed in and in no church yet, who has typed a name for a new
/// church and is about to tap 建立. The question is on unless [ask] is off.
Future<MemoryBackend> aboutToCreate(
  WidgetTester tester, {
  bool ask = true,
  List<Override> overrides = const [],
}) async {
  final b = MemoryBackend(clock: testClock)..minimumBuilds = MinimumBuilds(askHeardFrom: ask);
  b.auth.signInAs('new@gmail.com');
  await pumpApp(tester, b, overrides: [pushServiceProvider.overrideWithValue(FakePush()), ...overrides]);
  await tapText(tester, '建立新教會');
  await tester.enterText(find.widgetWithText(TextField, '教會名稱'), '恩典堂');
  await tester.enterText(find.widgetWithText(TextField, '你的名字'), '林愛麗');
  await tester.pump();
  return b;
}

Future<MemoryBackend> create(
  WidgetTester tester, {
  bool ask = true,
  List<Override> overrides = const [],
}) async {
  final b = await aboutToCreate(tester, ask: ask, overrides: overrides);
  await tapText(tester, '建立');
  return b;
}

/// Where creating a church led before the question existed: 開啟通知, the
/// first time on a device.
final onward = find.text('開啟通知');

void main() {
  testWidgets('with the flag off, creating a church goes on as before', (tester) async {
    await create(tester, ask: false);
    expect(find.text(question), findsNothing);
    expect(onward, findsOneWidget);
  });

  testWidgets('after creating a church, one tap answers and goes on', (tester) async {
    final telemetry = RecordingTelemetry();
    final b = await create(tester, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    expect(find.text(question), findsOneWidget);
    expect(onward, findsNothing);
    // The choices, in the order given; on Android the store is Google Play.
    final shown = [
      '朋友或其他教會介紹',
      'LINE 或 WhatsApp 群組',
      'Google 搜尋',
      'Google Play 搜尋',
      'Instagram',
      'Facebook',
      'Threads',
      'YouTube',
      '其他',
    ];
    final tops = [for (final t in shown) tester.getTopLeft(findShown(t)).dy];
    expect(tops, [...tops]..sort());

    await tester.tap(findShown('LINE 或 WhatsApp 群組'));
    await tester.pump();
    expect(find.byIcon(Symbols.check_rounded), findsOneWidget, reason: 'ticked before it goes on');
    await settle(tester);

    expect(onward, findsOneWidget);
    expect(b.heardFrom.values, [HeardFrom.chatGroup]);
    expect(telemetry.named('heard_from'), [
      {'answer': 'chat_group'},
    ]);
  });

  testWidgets('an iPhone says App Store', variant: TargetPlatformVariant.only(TargetPlatform.iOS), (tester) async {
    await create(tester);
    expect(findShown('App Store 搜尋'), findsOneWidget);
  });

  testWidgets('略過 goes on and records nothing', (tester) async {
    final telemetry = RecordingTelemetry();
    final b = await create(tester, overrides: [telemetryProvider.overrideWithValue(telemetry)]);
    await tapText(tester, '略過');
    expect(onward, findsOneWidget);
    expect(b.heardFrom, isEmpty);
    expect(telemetry.named('heard_from'), isEmpty);
  });

  testWidgets('a refused answer does not hold the screen up', (tester) async {
    final b = await create(tester);
    b.failNextWrite = const CloudException(CloudErrorCode.unknown);
    await tapText(tester, '其他');
    expect(onward, findsOneWidget);
    expect(b.heardFrom, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('nor does a send that has not come back', (tester) async {
    final b = await create(tester);
    b.writeHeld = Completer();
    await tapText(tester, '其他');
    expect(onward, findsOneWidget);
    b.writeHeld!.complete();
    await settle(tester);
    expect(b.heardFrom.values, [HeardFrom.other]);
  });

  testWidgets('nor being offline', (tester) async {
    final b = await create(tester);
    b.setOnline(false);
    await tapText(tester, '其他');
    expect(onward, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the send is woken as the question opens', (tester) async {
    final b = await create(tester);
    expect(b.warmedUp, contains(WarmUp.heardFrom));
  });

  /// A new church's maker on a phone's browser, at the question: what goes
  /// on from it loads the church's own page anew, which drops a request
  /// still on its way. [pages]: the pages loaded so far.
  Future<(MemoryBackend, List<String>)> onPhoneBrowser(
    WidgetTester tester, {
    List<Override> overrides = const [],
  }) async {
    final pages = <String>[];
    final b = await create(
      tester,
      overrides: [
        userAgentProvider.overrideWithValue(iphone),
        pageChurchProvider.overrideWithValue(null),
        loadPageProvider.overrideWithValue(pages.add),
        ...overrides,
      ],
    );
    expect(find.text(question), findsOneWidget);
    expect(pages, isEmpty);
    return (b, pages);
  }

  testWidgets('a page about to load anew waits for the answer to be sent', (tester) async {
    final (b, pages) = await onPhoneBrowser(tester);
    b.writeHeld = Completer();
    await tester.tap(findShown('其他'));
    await tester.pump(const Duration(seconds: 1));
    expect(pages, isEmpty);
    expect(find.byIcon(Symbols.check_rounded), findsOneWidget);
    // Neither another answer nor 略過 while it waits.
    await tester.tap(findShown('Threads'));
    await tester.tap(findShown('略過'));
    await tester.pump();
    expect(pages, isEmpty);

    b.writeHeld!.complete();
    await settle(tester);
    expect(pages, hasLength(1));
    expect(b.heardFrom.values, [HeardFrom.other]);
  });

  testWidgets('but no longer than 3 seconds', (tester) async {
    final (b, pages) = await onPhoneBrowser(tester);
    b.writeHeld = Completer();
    await tester.tap(findShown('其他'));
    await tester.pump(const Duration(milliseconds: 2900));
    expect(pages, isEmpty);
    await tester.pump(const Duration(milliseconds: 200));
    expect(pages, hasLength(1));
  });

  testWidgets('nor after a send that failed', (tester) async {
    final (b, pages) = await onPhoneBrowser(tester);
    b.failNextWrite = const CloudException(CloudErrorCode.unknown);
    await tapText(tester, '其他');
    expect(pages, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  for (final (how, tap) in [('answered', '其他'), ('skipped', '略過')]) {
    testWidgets('once $how, going back to the question goes home instead', (tester) async {
      final b = await create(tester);
      await tapText(tester, tap);
      final cid = b.churches.keys.single;
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/heard-from?church=$cid');
      await settle(tester);
      expect(find.text(question), findsNothing);
      expect(find.text('開始使用'), findsOneWidget);
    });
  }

  testWidgets('on a phone browser it comes before 加入主畫面', (tester) async {
    await create(
      tester,
      overrides: [
        userAgentProvider.overrideWithValue(iphone),
        pageChurchProvider.overrideWithValue(null),
      ],
    );
    expect(find.text(question), findsOneWidget);
  });

  testWidgets('a second church made on the same device is asked too', (tester) async {
    final b = await create(tester);
    await tapText(tester, '略過');
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/welcome/create');
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, '教會名稱'), '希望堂');
    await tester.pump();
    await tapText(tester, '建立');
    expect(b.churches, hasLength(2));
    expect(find.text(question), findsOneWidget);
  });

  // The browser's back button may show the page as it was left, with the
  // choice ticked and nothing to tap.
  for (final (how, tap) in [('answered', '其他'), ('skipped', '略過')]) {
    testWidgets('once $how, the page restored by the browser goes home', (tester) async {
      final restores = <void Function()>{};
      final (_, pages) = await onPhoneBrowser(
        tester,
        overrides: [
          watchPageRestoredProvider.overrideWithValue((restored) {
            restores.add(restored);
            return () => restores.remove(restored);
          }),
        ],
      );
      await tapText(tester, tap);
      expect(pages, hasLength(1));
      for (final restored in [...restores]) {
        restored();
      }
      await settle(tester);
      expect(find.text(question), findsNothing);
      expect(find.text('開始使用'), findsOneWidget);
    });
  }

  testWidgets('restored before any choice, the question stays', (tester) async {
    final restores = <void Function()>{};
    await onPhoneBrowser(
      tester,
      overrides: [
        watchPageRestoredProvider.overrideWithValue((restored) {
          restores.add(restored);
          return () => restores.remove(restored);
        }),
      ],
    );
    for (final restored in [...restores]) {
      restored();
    }
    await settle(tester);
    expect(find.text(question), findsOneWidget);
  });

  testWidgets('joining a church does not ask', (tester) async {
    final b = seededChurch()..minimumBuilds = const MinimumBuilds(askHeardFrom: true);
    b.invites['GRACE2026'] = Invite(
      code: 'GRACE2026',
      churchId: 'grace',
      churchName: '恩典堂',
      expiresAt: testNow.add(const Duration(days: 7)),
    );
    b.auth.signInAs('new@gmail.com');
    await pumpApp(tester, b, overrides: [pushServiceProvider.overrideWithValue(FakePush())]);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/c/grace/join/GRACE2026');
    await settle(tester);
    await tapText(tester, '加入');
    expect(find.text(question), findsNothing);
    expect(onward, findsOneWidget);
  });

  for (final language in AppLanguage.values) {
    testWidgets('the question fits a narrow phone in ${language.label}, large text', (tester) async {
      final b = MemoryBackend(clock: testClock)..minimumBuilds = const MinimumBuilds(askHeardFrom: true);
      b.auth.signInAs('new@gmail.com');
      final cid = b.addChurch('恩典堂', id: 'grace');
      await pumpApp(tester, b, deviceLocales: [language.locale], textScale: 1.6);
      tester.view.physicalSize = const Size(390 * 3, 664 * 3);
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/heard-from?church=$cid');
      await settle(tester);
      expect(find.byType(HeardFromScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      // Every choice is shown whole.
      for (final text in tester.widgetList<Text>(
        find.descendant(of: find.byType(HeardFromScreen), matching: find.byType(Text)),
      )) {
        expect(text.overflow, isNot(TextOverflow.ellipsis), reason: text.data);
      }
    });
  }
}
