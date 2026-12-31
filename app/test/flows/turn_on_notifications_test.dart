import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/core/design/tokens.dart';
import 'package:martha/core/telemetry.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/push.dart';
import 'package:martha/state/session.dart';

import '../support/fake_push.dart';
import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

class _Errors extends NoTelemetry {
  final errors = <Object>[];

  @override
  void recordError(Object error, StackTrace stack, {bool fatal = false, String? during, String? library}) =>
      errors.add(error);
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await settle(tester);
}

/// Someone signed in and in no church yet, with an invite to 恩典堂 and
/// one to 希望堂.
MemoryBackend invited() {
  final b = MemoryBackend(clock: testClock);
  for (final (id, name, code) in [('grace', '恩典堂', 'GRACE2026'), ('hope', '希望堂', 'HOPE2026')]) {
    b.addChurch(name, id: id);
    b.addMember(id, const Member(uid: 'admin', name: '牧師', role: Role.admin));
    b.invites[code] = Invite(
      code: code,
      churchId: id,
      churchName: name,
      expiresAt: testNow.add(const Duration(days: 7)),
    );
  }
  b.auth.signInAs('new@gmail.com');
  return b;
}

Future<void> join(WidgetTester tester, String church, String code) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/c/$church/join/$code');
  await settle(tester);
  await tapText(tester, '加入');
}

Future<void> resume(WidgetTester tester) async {
  // Off to the phone's settings and back, one state at a time.
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await settle(tester);
}

/// The sheet that asks when I am first in a service has been seen, so a
/// test of the card is not in its way.
const rosterAsked = {'roster_notifications_asked': true};

/// The text said, however its lines break.
Finder says(String text) => find.byWidgetPredicate((w) => w is BalancedText && w.text == text);

void main() {
  testWidgets('joining asks for notifications, and the phone asks only once 開啟通知 is tapped', (tester) async {
    final push = FakePush(answer: PushPermission.granted);
    final telemetry = RecordingTelemetry();
    await pumpApp(
      tester,
      invited(),
      overrides: [pushServiceProvider.overrideWithValue(push), telemetryProvider.overrideWithValue(telemetry)],
    );
    await join(tester, 'grace', 'GRACE2026');

    expect(find.text('被排到服事時通知你'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(push.asked, 0, reason: 'no system prompt before the person asks');

    await tapText(tester, '開啟通知');
    expect(push.asked, 1);
    expect(telemetry.named('notification_permission'), [
      {'result': 'granted'},
    ]);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('開啟通知'), findsNothing, reason: 'on, so the home page does not offer it');
  });

  testWidgets('starting a church asks too', (tester) async {
    final b = MemoryBackend(clock: testClock)..auth.signInAs('new@gmail.com');
    await pumpApp(tester, b, overrides: [pushServiceProvider.overrideWithValue(FakePush())]);
    await tapText(tester, '建立新教會');
    await tester.enterText(find.byType(TextField).first, '恩典堂');
    await tester.pump();
    await tapText(tester, '建立');

    expect(find.text('被排到服事時通知你'), findsOneWidget);
  });

  testWidgets('not now: the home page offers it until hidden, and joining again does not ask', (tester) async {
    final push = FakePush();
    await pumpApp(tester, invited(), overrides: [pushServiceProvider.overrideWithValue(push)]);
    await join(tester, 'grace', 'GRACE2026');
    await tapText(tester, '稍後再說');

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(push.asked, 0);
    await tapText(tester, '開啟通知');
    expect(push.asked, 1);
    expect(find.textContaining('請點「允許」'), findsOneWidget, reason: 'the prompt was dismissed');

    await tester.tap(find.byTooltip('不再顯示'));
    await settle(tester);
    expect(find.text('開啟通知'), findsNothing);

    await join(tester, 'hope', 'HOPE2026');
    expect(find.text('被排到服事時通知你'), findsNothing, reason: 'asked once on this phone');
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets(
    'allowed from the home page: the app comes back before the prompt answers, and registering still finishes',
    (
      tester,
    ) async {
      final prompt = Completer<void>();
      final push = FakePush(answer: PushPermission.granted, prompt: prompt);
      await pumpApp(
        tester,
        seededChurch(as: staffMei),
        overrides: [pushServiceProvider.overrideWithValue(push)],
        savedPrefs: rosterAsked,
      );

      await tapText(tester, '開啟通知');
      // Android's prompt pauses the app; back, it sees notifications on and
      // the card goes, while registering is still under way.
      await resume(tester);
      expect(find.text('開啟通知'), findsNothing);

      prompt.complete();
      await settle(tester);
      expect(push.asked, 1);
      expect(find.text('開啟通知'), findsNothing);
    },
  );

  testWidgets('開啟通知 on the home page asks once, however often tapped while the phone asks', (tester) async {
    final prompt = Completer<void>();
    final push = FakePush(answer: PushPermission.granted, prompt: prompt);
    await pumpApp(
      tester,
      seededChurch(as: staffMei),
      overrides: [pushServiceProvider.overrideWithValue(push)],
      savedPrefs: rosterAsked,
    );

    await tapText(tester, '開啟通知');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    // The button shows the spinner in place of its label.
    await tester.tap(find.byType(FilledButton));
    await settle(tester);
    expect(push.asked, 1);
    prompt.complete();
    await settle(tester);
    expect(find.text('開啟通知'), findsNothing);
  });

  testWidgets('allowed from the home page, the card gone, then no token: recorded, and nothing breaks', (tester) async {
    final prompt = Completer<void>();
    final push = FakePush(answer: PushPermission.granted, registers: false, prompt: prompt);
    final telemetry = _Errors();
    await pumpApp(
      tester,
      seededChurch(as: staffMei),
      overrides: [pushServiceProvider.overrideWithValue(push), telemetryProvider.overrideWithValue(telemetry)],
      savedPrefs: rosterAsked,
    );

    await tapText(tester, '開啟通知');
    await resume(tester);
    prompt.complete();
    await settle(tester);
    expect(telemetry.errors, hasLength(1));
  });

  testWidgets('the home page card says why in a tinted card with a full-width button and a close', (tester) async {
    await pumpApp(
      tester,
      seededChurch(as: staffMei),
      overrides: [pushServiceProvider.overrideWithValue(FakePush())],
      savedPrefs: rosterAsked,
    );

    expect(find.text('每次服事前提醒你'), findsOneWidget);
    expect(says('服事表有變動也會通知。你下次服事是10月4日'), findsOneWidget);
    final card = find.ancestor(of: find.text('每次服事前提醒你'), matching: find.byType(DecoratedBox)).first;
    final colors = AppColors.of(tester.element(card));
    expect((tester.widget<DecoratedBox>(card).decoration as BoxDecoration).color, colors.accentSoft);
    final button = find.widgetWithText(FilledButton, '開啟通知');
    expect(button, findsOneWidget);
    expect(
      tester.getSize(button).width,
      tester.getSize(card).width - 2 * Space.m,
      reason: 'full width inside the card',
    );
    expect(find.byTooltip('不再顯示'), findsOneWidget);
    final bell = find.descendant(of: card, matching: find.byIcon(Symbols.notifications_active_rounded));
    expect(bell, findsOneWidget, reason: 'the filled bell drawn on the canvas');
    expect(tester.widget<Icon>(bell).color, colors.accent);
  });

  group('the card and the first ask say when I serve next (#341)', () {
    Future<void> openOn(WidgetTester tester, MemoryBackend b, {Map<String, Object> prefs = rosterAsked}) => pumpApp(
      tester,
      b,
      overrides: [pushServiceProvider.overrideWithValue(FakePush())],
      savedPrefs: prefs,
    );

    testWidgets('serving today says 今天', (tester) async {
      final sunday = testNow.add(const Duration(days: 3));
      await openOn(tester, seededChurch(as: staffMei, clock: () => sunday));
      expect(find.text('每次服事前提醒你'), findsOneWidget);
      expect(says('服事表有變動也會通知。你下次服事是今天'), findsOneWidget);
    });

    testWidgets('a day with no meeting is not the next', (tester) async {
      final b = seededChurch(as: staffMei);
      final id = Roster.idFor('sunday', Day(2026, 10, 4));
      b.rosters['grace']![id] = b.rosters['grace']![id]!.copyWith(noService: true);
      await openOn(tester, b);
      expect(says('服事表有變動也會通知。你下次服事是10月11日'), findsOneWidget);
    });

    testWidgets('serving nothing ahead: as before', (tester) async {
      await openOn(tester, seededChurch(as: john));
      expect(find.text('被排到服事時通知你'), findsOneWidget);
      expect(find.text('每次服事前提醒你'), findsNothing);
    });

    testWidgets('the first ask, and the notification list, say the same', (tester) async {
      await openOn(tester, seededChurch(as: staffMei), prefs: const {});
      expect(find.text('稍後再說'), findsOneWidget);
      expect(says('服事表有變動也會通知。你下次服事是10月4日'), findsOneWidget, reason: 'the card');
      expect(says('服事表有變動也會通知。\n你下次服事是10月4日'), findsOneWidget, reason: 'the sheet');
      await tapText(tester, '稍後再說');
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/home/notifications');
      await settle(tester);
      expect(says('服事表有變動也會通知。你下次服事是10月4日'), findsWidgets);
    });
  });

  group('who arranges sees whether notifications are on (#341)', () {
    const line = '排服事的人看得到你有沒有開啟通知';

    testWidgets('said on the page after joining, once the operator turned it on', (tester) async {
      final b = invited()..minimumBuilds = const MinimumBuilds(showNotificationsOff: true);
      await pumpApp(tester, b, overrides: [pushServiceProvider.overrideWithValue(FakePush())]);
      await join(tester, 'grace', 'GRACE2026');
      expect(find.text('被排到服事時通知你'), findsOneWidget);
      expect(says(line), findsOneWidget);
    });

    testWidgets('not said while it is off', (tester) async {
      await pumpApp(tester, invited(), overrides: [pushServiceProvider.overrideWithValue(FakePush())]);
      await join(tester, 'grace', 'GRACE2026');
      expect(find.text('被排到服事時通知你'), findsOneWidget);
      expect(says(line), findsNothing);
    });
  });

  testWidgets('a phone that already allows them is not asked', (tester) async {
    final push = FakePush(state: PushPermission.granted);
    await pumpApp(tester, invited(), overrides: [pushServiceProvider.overrideWithValue(push)]);
    await join(tester, 'grace', 'GRACE2026');

    expect(find.text('被排到服事時通知你'), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('開啟通知'), findsNothing);
  });

  testWidgets('turned off on the phone: home and 通知 open its settings, and coming back sees them on', (
    tester,
  ) async {
    final push = FakePush(state: PushPermission.denied);
    await pumpApp(
      tester,
      seededChurch(as: staffMei),
      overrides: [pushServiceProvider.overrideWithValue(push)],
      savedPrefs: rosterAsked,
    );

    await tapText(tester, '到系統設定開啟通知');
    expect(push.settingsOpened, 1);
    expect(push.asked, 0, reason: 'the phone would not ask again');

    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
    await settle(tester);
    await tapText(tester, '到系統設定開啟通知');
    expect(push.settingsOpened, 2);

    push.state = PushPermission.granted;
    await resume(tester);
    expect(find.text('到系統設定開啟通知'), findsNothing);
    final reminders = tester.widget<Switch>(
      find.descendant(
        of: find.ancestor(of: find.text('服事提醒'), matching: find.byType(InkWell)),
        matching: find.byType(Switch),
      ),
    );
    expect(reminders.value, isTrue, reason: 'the switches work again');

    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/home');
    await settle(tester);
    expect(find.text('到系統設定開啟通知'), findsNothing);
  });

  testWidgets('a phone with no settings page to open says where to look', (tester) async {
    final push = FakePush(state: PushPermission.denied, hasSettings: false);
    await pumpApp(
      tester,
      seededChurch(as: staffMei),
      overrides: [pushServiceProvider.overrideWithValue(push)],
      savedPrefs: rosterAsked,
    );

    await tapText(tester, '到系統設定開啟通知');
    expect(find.text('通知被關掉了，請到系統設定開啟'), findsOneWidget);
  });

  group('the card after ✕', () {
    Future<void> openWith(WidgetTester tester, Map<String, Object> prefs) => pumpApp(
      tester,
      seededChurch(as: staffMei),
      overrides: [pushServiceProvider.overrideWithValue(FakePush())],
      savedPrefs: {...rosterAsked, ...prefs},
    );

    int dismissedAgo(Duration ago) => testNow.subtract(ago).millisecondsSinceEpoch;

    testWidgets('tapping ✕ hides it, and it is back after 30 days', (tester) async {
      await openWith(tester, {});
      await tester.tap(find.byTooltip('不再顯示'));
      await settle(tester);
      expect(find.text('開啟通知'), findsNothing);
      final saved = await phonePrefs();
      expect(saved['notifications_card_dismissed_at'], testNow.millisecondsSinceEpoch);

      await openWith(tester, {...saved, 'notifications_card_dismissed_at': dismissedAgo(const Duration(days: 29))});
      expect(find.text('開啟通知'), findsNothing, reason: '29 days later');
      await openWith(tester, {'notifications_card_dismissed_at': dismissedAgo(const Duration(days: 31))});
      expect(find.text('開啟通知'), findsOneWidget, reason: '31 days later');
    });

    testWidgets('dismissed for good before: counts as dismissed now, and comes back in 30 days', (tester) async {
      await openWith(tester, {'notifications_card_hidden': true});
      expect(find.text('開啟通知'), findsNothing);
      final saved = await phonePrefs();
      expect(saved['notifications_card_dismissed_at'], testNow.millisecondsSinceEpoch);
      expect(saved.containsKey('notifications_card_hidden'), isFalse);

      await openWith(tester, {'notifications_card_dismissed_at': dismissedAgo(const Duration(days: 31))});
      expect(find.text('開啟通知'), findsOneWidget);
    });
  });

  group('the ask when first in a service', () {
    Future<FakePush> openAs(WidgetTester tester, PushPermission state, {Map<String, Object> prefs = const {}}) async {
      final push = FakePush(state: state, answer: PushPermission.granted);
      await pumpApp(
        tester,
        seededChurch(as: staffMei),
        overrides: [pushServiceProvider.overrideWithValue(push)],
        savedPrefs: prefs,
      );
      return push;
    }

    testWidgets('asks once, and 開啟通知 in it asks the phone', (tester) async {
      final push = await openAs(tester, PushPermission.notAsked);
      expect(find.text('稍後再說'), findsOneWidget);
      expect(push.asked, 0);

      await tester.tap(find.text('開啟通知').last);
      await settle(tester);
      expect(push.asked, 1);
      expect(find.text('稍後再說'), findsNothing);
    });

    testWidgets('稍後再說 closes it, and opening the app again does not ask', (tester) async {
      await openAs(tester, PushPermission.notAsked);
      await tapText(tester, '稍後再說');
      expect(find.text('稍後再說'), findsNothing);
      expect(find.text('開啟通知'), findsOneWidget, reason: 'the card is still there');

      await openAs(tester, PushPermission.notAsked, prefs: await phonePrefs());
      expect(find.text('稍後再說'), findsNothing);
    });

    testWidgets('turned off on the phone: the sheet opens its settings', (tester) async {
      final push = await openAs(tester, PushPermission.denied);
      expect(find.text('稍後再說'), findsOneWidget);
      await tester.tap(find.text('到系統設定開啟通知').last);
      await settle(tester);
      expect(push.settingsOpened, 1);
      expect(push.asked, 0);
    });

    testWidgets('a phone that allows them is not asked', (tester) async {
      await openAs(tester, PushPermission.granted);
      expect(find.text('稍後再說'), findsNothing);
    });
  });

  group('the first ask breaks after the first sentence, not after 你 (#341)', () {
    // The sheet, on a narrow phone.
    Future<void> openSheet(
      WidgetTester tester, {
      required Day day,
      DateTime? now,
      Locale locale = const Locale('zh', 'TW'),
      double width = 390,
      double height = 844,
      double textScale = 1,
    }) async {
      final b = seededChurch(as: staffMei, clock: now == null ? testClock : () => now);
      final rosters = b.rosters['grace']!;
      final mine = rosters[Roster.idFor('sunday', Day(2026, 10, 4))]!;
      rosters
        ..clear()
        ..[Roster.idFor('sunday', day)] = mine.copyWith(day: day);
      await pumpApp(
        tester,
        b,
        overrides: [pushServiceProvider.overrideWithValue(FakePush())],
        deviceLocales: [locale],
        textScale: textScale,
      );
      tester.view.physicalSize = Size(width * 3, height * 3);
      await settle(tester);
    }

    // The lines of its body.
    Future<List<String>> lines(
      WidgetTester tester, {
      required Day day,
      DateTime? now,
      Locale locale = const Locale('zh', 'TW'),
      double width = 390,
      double textScale = 1,
    }) async {
      await openSheet(tester, day: day, now: now, locale: locale, width: width, textScale: textScale);
      final body = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byWidgetPredicate((w) => w is BalancedText && w.text.contains('。')),
      );
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: body, matching: find.byType(RichText)),
      );
      final text = paragraph.text.toPlainText(includeSemanticsLabels: false);
      final out = <double, StringBuffer>{};
      for (var i = 0; i < text.length; i++) {
        if (text[i] == '\n' || text[i] == '\u2060') continue;
        final box = paragraph.getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + 1)).first;
        (out[box.top] ??= StringBuffer()).write(text[i]);
      }
      expect(tester.takeException(), isNull);
      return [for (final line in out.values) '$line'];
    }

    testWidgets('with a date', (tester) async {
      expect(await lines(tester, day: Day(2027, 1, 3)), ['服事表有變動也會通知。', '你下次服事是2027年1月3日']);
    });

    testWidgets('with 今天', (tester) async {
      expect(await lines(tester, day: Day(2026, 10, 4), now: testNow.add(const Duration(days: 3))), [
        '服事表有變動也會通知。',
        '你下次服事是今天',
      ]);
    });

    testWidgets('in Simplified Chinese', (tester) async {
      expect(await lines(tester, day: Day(2027, 1, 3), locale: const Locale('zh', 'CN')), [
        '服事表有变动也会通知。',
        '你下次服事是2027年1月3日',
      ]);
    });

    testWidgets('in Japanese, a line for each sentence', (tester) async {
      expect(await lines(tester, day: Day(2027, 1, 3), locale: const Locale('ja')), [
        '奉仕表が変わったときもお知らせします。',
        '次の奉仕は2027年1月3日です。',
      ]);
    });

    for (final (name, locale, textScale) in [
      ('Chinese at twice the text size', const Locale('zh', 'TW'), 2.0),
      ('Japanese at twice the text size', const Locale('ja'), 2.0),
      ('German', const Locale('de'), 1.0),
    ]) {
      testWidgets('on a short phone, $name: scrolls to both buttons, no overflow', (tester) async {
        await openSheet(tester, day: Day(2027, 1, 3), locale: locale, width: 320, height: 568, textScale: textScale);
        expect(tester.takeException(), isNull);
        for (final type in [PrimaryButton, SecondaryButton]) {
          final button = find.descendant(of: find.byType(BottomSheet), matching: find.byType(type));
          await tester.ensureVisible(button);
          await settle(tester);
          expect(button.hitTestable(), findsOneWidget);
        }
        await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.byType(SecondaryButton)));
        await settle(tester);
        expect(find.byType(BottomSheet), findsNothing);
      });
    }

    testWidgets('narrow and twice the text size: wraps within each sentence, nothing cut', (tester) async {
      final shown = await lines(tester, day: Day(2027, 1, 3), width: 320, textScale: 2);
      expect(shown.join(), '服事表有變動也會通知。你下次服事是2027年1月3日');
      expect(shown.any((line) => line.endsWith('。')), isTrue);
    });
  });

  group('coming back to the app', () {
    testWidgets('registers again although notifications were on already, but not within five minutes', (tester) async {
      final push = FakePush(state: PushPermission.granted);
      await pumpApp(
        tester,
        seededChurch(as: staffMei),
        overrides: [pushServiceProvider.overrideWithValue(push)],
        savedPrefs: rosterAsked,
      );
      final atStart = push.refreshed;
      await resume(tester);
      expect(push.refreshed, atStart + 1);
      await resume(tester);
      expect(push.refreshed, atStart + 1, reason: 'asked a moment ago');
    });

    testWidgets('back from the settings with them turned on registers at once', (tester) async {
      final push = FakePush(state: PushPermission.denied);
      await pumpApp(
        tester,
        seededChurch(as: staffMei),
        overrides: [pushServiceProvider.overrideWithValue(push)],
        savedPrefs: rosterAsked,
      );
      await resume(tester);
      final before = push.refreshed;
      push.state = PushPermission.granted;
      await resume(tester);
      expect(push.refreshed, before + 1);
    });

    testWidgets('a failure is recorded, and shows nothing', (tester) async {
      final push = FakePush(state: PushPermission.granted)..refreshError = Exception('apns-token-not-set');
      final telemetry = _Errors();
      await pumpApp(
        tester,
        seededChurch(as: staffMei),
        overrides: [pushServiceProvider.overrideWithValue(push), telemetryProvider.overrideWithValue(telemetry)],
        savedPrefs: rosterAsked,
      );
      await resume(tester);
      expect(telemetry.errors, isNotEmpty);
      expect(find.text('通知還沒設定好，下次開啟 App 會再試'), findsNothing);
    });
  });
}
