import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/push.dart';

import '../support/fake_push.dart';
import '../support/harness.dart';
import '../support/seed.dart';

/// Whether the choice row with [title] has its check mark.
bool checked(WidgetTester tester, String title) => find
    .descendant(
      of: find.ancestor(of: find.text(title), matching: find.byType(InkWell)).first,
      matching: find.byIcon(Symbols.check_rounded),
    )
    .evaluate()
    .isNotEmpty;

void main() {
  testWidgets('reminders come every Monday at 7 p.m. until another day or hour is picked', (tester) async {
    final b = seededChurch(as: staffMei);
    await pumpApp(tester, b);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
    await settle(tester);
    ReminderTiming timing() => b.members['grace']!['mei']!.reminderTiming;

    // The choice below says when; the switch does not say it again.
    expect(find.text('每週一，列出這週的服事'), findsNothing);
    expect(find.text('兩個都要'), findsNothing);
    expect(find.text('可以兩個都選。天數 1 到 14'), findsOneWidget);
    expect(checked(tester, '每週一'), isTrue);
    expect(checked(tester, '服事前'), isFalse);

    // The last one on stays on: the switch above turns reminders off.
    await tester.tap(find.text('每週一'));
    await settle(tester);
    expect(timing(), ReminderTiming.weekly);
    expect(checked(tester, '每週一'), isTrue);

    await tester.tap(find.text('服事前'));
    await settle(tester);
    expect(timing(), ReminderTiming.both);
    await tester.tap(find.text('每週一'));
    await settle(tester);
    expect(timing(), ReminderTiming.dayBefore);
    expect(checked(tester, '每週一'), isFalse);
    await tester.tap(find.text('服事前'));
    await settle(tester);
    expect(timing(), ReminderTiming.dayBefore);

    expect(find.text('晚上 7 點'), findsOneWidget);
    await tester.tap(find.text('提醒時間'));
    await settle(tester);
    for (final hour in ['早上 6 點', '中午 12 點', '下午 1 點', '晚上 10 點']) {
      expect(find.text(hour), findsOneWidget);
    }
    expect(find.text('早上 5 點'), findsNothing);
    expect(find.text('晚上 11 點'), findsNothing);
    await tester.tap(find.text('早上 8 點'));
    await settle(tester);
    expect(b.members['grace']!['mei']!.reminderHour, 8);
    expect(find.text('早上 8 點'), findsOneWidget, reason: 'the sheet closed, the row says it');
  });

  testWidgets('how many days before: typed in the row, saved when done, kept as it was when not 1 to 14', (
    tester,
  ) async {
    final b = seededChurch(as: staffMei);
    await pumpApp(tester, b);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
    await settle(tester);
    int days() => b.members['grace']!['mei']!.reminderDays;
    final field = find.byType(TextField);
    String shown() => tester.widget<TextField>(field).controller!.text;
    expect(shown(), '1');

    // Typing a number is choosing it: the row turns on.
    await tester.enterText(field, '3');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(days(), 3);
    expect(b.members['grace']!['mei']!.reminderTiming, ReminderTiming.both);
    expect(checked(tester, '服事前'), isTrue);

    for (final wrong in ['', '0', '15']) {
      await tester.enterText(field, wrong);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester);
      expect(days(), 3, reason: '"$wrong"');
      expect(shown(), '3', reason: '"$wrong" goes back to the last');
    }

    await tester.enterText(field, '14');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    expect(days(), 14);
  });

  testWidgets('with reminders off, there is no time to pick', (tester) async {
    final b = seededChurch(as: staffMei);
    await pumpApp(tester, b);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
    await settle(tester);

    await tester.tap(find.text('服事提醒'));
    await settle(tester);
    expect(b.members['grace']!['mei']!.mutedNotifications, {NotificationKind.reminder});
    expect(find.text('服事前'), findsNothing);
    expect(find.text('提醒時間'), findsNothing);
    expect(find.text('可以兩個都選。天數 1 到 14'), findsNothing);
    expect(find.text('每週一，列出這週的服事'), findsOneWidget, reason: 'what turning it on would bring');
  });

  testWidgets('服事提醒 is the first row of its group, with 每週一, 服事前 and 提醒時間 right under it (2026-12-06)', (tester) async {
    await pumpApp(tester, seededChurch(as: staffMei));
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
    await settle(tester);
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('服事提醒'), lessThan(top('每週一')));
    expect(top('每週一'), lessThan(top('服事前')));
    expect(top('服事前'), lessThan(top('提醒時間')));
    expect(top('提醒時間'), lessThan(top('服事表異動')), reason: 'the other switches come after the group');
    expect(find.text('時間'), findsNothing, reason: 'no row of its own any more');
  });

  testWidgets('活動 is a switch of its own, 新增或取消活動時; the night wait is said once, under the switches', (tester) async {
    final b = seededChurch(as: staffMei);
    await pumpApp(tester, b);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
    await settle(tester);
    expect(find.text('新增或取消活動時'), findsOneWidget);
    expect(find.text('晚上 10 點後的通知，會在隔天早上 7 點送出'), findsOneWidget);
    expect(find.textContaining('早上 7 點才通知'), findsNothing, reason: 'not said again under 服事表異動');

    await tester.tap(find.text('活動'));
    await settle(tester);
    expect(b.members['grace']!['mei']!.mutedNotifications, {NotificationKind.event});
    await tester.tap(find.text('活動'));
    await settle(tester);
    expect(b.members['grace']!['mei']!.mutedNotifications, isEmpty);
  });

  group('who arranges sees whether 服事表異動 is on (#341)', () {
    const line = '排服事的人看得到你有沒有開啟「服事表異動」通知';
    const night = '晚上 10 點後的通知，會在隔天早上 7 點送出';

    Future<void> openAs(WidgetTester tester, Member who, {required bool on}) async {
      final b = seededChurch(as: who)..minimumBuilds = MinimumBuilds(showNotificationsOff: on);
      await pumpApp(tester, b);
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
      await settle(tester);
    }

    testWidgets('said on a line of its own under those switches', (tester) async {
      await openAs(tester, staffMei, on: true);
      expect(find.byWidgetPredicate((w) => w is BalancedText && w.text == '$night\n$line'), findsOneWidget);
    });

    testWidgets('an admin has it under 服事表異動, not under 管理員', (tester) async {
      await openAs(tester, pastor, on: true);
      expect(tester.getTopLeft(find.text(line)).dy, greaterThan(tester.getTopLeft(find.text('服事表異動')).dy));
      expect(tester.getTopLeft(find.text(line)).dy, lessThan(tester.getTopLeft(find.text('管理員')).dy));
      expect(find.text(night), findsOneWidget);
    });

    testWidgets('not said while it is off', (tester) async {
      await openAs(tester, staffMei, on: false);
      expect(find.textContaining('看得到你'), findsNothing);
      expect(find.text(night), findsOneWidget);
    });
  });

  testWidgets("an admin's own notifications are under 管理員; nobody else has them", (tester) async {
    await pumpApp(tester, seededChurch());
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
    await settle(tester);
    expect(find.text('管理員'), findsOneWidget);
    for (final kind in ['同工加入', '同工退出', '申請加入']) {
      expect(find.text(kind), findsOneWidget);
    }
    expect(find.textContaining('只通知管理員'), findsNothing, reason: 'the heading says it');

    await pumpApp(tester, seededChurch(as: staffMei));
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
    await settle(tester);
    expect(find.text('管理員'), findsNothing);
    expect(find.text('同工加入'), findsNothing);
  });

  testWidgets("every service's 服事表異動: admins and 行政 hear them; a whole church's 牧者 once turned on (2026-12-01)", (
    tester,
  ) async {
    bool on(String title) => tester
        .widget<Switch>(find.descendant(of: find.widgetWithText(SwitchRow, title), matching: find.byType(Switch)))
        .value;
    Future<void> open(Member as, {List<Member> extra = const []}) async {
      await pumpApp(tester, seededChurch(as: as, extra: extra));
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
      await settle(tester);
    }

    await open(pastor);
    expect(on('每個聚會的服事表異動'), isTrue);
    await open(office, extra: [office]);
    expect(on('每個聚會的服事表異動'), isTrue);
    await open(editor);
    expect(find.text('每個聚會的服事表異動'), findsNothing, reason: "one service's 負責人 hears of its own, as before");

    // As the backend leaves one just made a 牧者 (onPastorMade).
    const lin = Member(
      uid: 'lin',
      name: '林牧師',
      identities: [PastorIdentity(null)],
      groups: {Group.pastors},
      mutedNotifications: {NotificationKind.rosterOversight},
    );
    final b = seededChurch(as: lin, extra: [lin]);
    await pumpApp(tester, b);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
    await settle(tester);
    expect(find.text('管理員'), findsNothing, reason: 'no admin');
    expect(find.text('同工加入'), findsNothing);
    expect(on('負責聚會的服事表異動'), isFalse);
    expect(find.text('每個聚會的服事表異動'), findsNothing, reason: 'a 牧者 who is no admin hears of the services led');
    await tester.tap(find.text('負責聚會的服事表異動'));
    await settle(tester);
    expect(b.members['grace']!['lin']!.mutedNotifications, isEmpty);
  });

  group('turned on the first time, while the phone asks', () {
    bool shownOn(WidgetTester tester, String title) => tester
        .widget<Switch>(find.descendant(of: find.widgetWithText(SwitchRow, title), matching: find.byType(Switch)))
        .value;

    Future<FakePush> open(WidgetTester tester, PushPermission answer, Completer<void> prompt) async {
      final push = FakePush(answer: answer, prompt: prompt);
      await pumpApp(
        tester,
        seededChurch(as: staffMei),
        overrides: [pushServiceProvider.overrideWithValue(push)],
        savedPrefs: {'roster_notifications_asked': true},
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
      await settle(tester);
      return push;
    }

    testWidgets('the switch shows on at once, asked once however often tapped', (tester) async {
      final prompt = Completer<void>();
      final push = await open(tester, PushPermission.granted, prompt);
      expect(shownOn(tester, '服事提醒'), isFalse);
      await tester.tap(find.text('服事提醒'));
      await settle(tester);
      expect(shownOn(tester, '服事提醒'), isTrue);
      await tester.tap(find.text('服事提醒'));
      await tester.tap(find.text('找人代／交換'));
      await settle(tester);
      expect(push.asked, 1);
      prompt.complete();
      await settle(tester);
      expect(shownOn(tester, '服事提醒'), isTrue);
      expect(shownOn(tester, '找人代／交換'), isFalse);
    });

    testWidgets('refused, it goes back off', (tester) async {
      final prompt = Completer<void>();
      await open(tester, PushPermission.denied, prompt);
      await tester.tap(find.text('服事提醒'));
      await settle(tester);
      expect(shownOn(tester, '服事提醒'), isTrue);
      prompt.complete();
      await settle(tester);
      expect(shownOn(tester, '服事提醒'), isFalse);
    });
  });

  group('通知還沒開好', () {
    Future<FakePush> open(
      WidgetTester tester, {
      PushTrouble? trouble,
      PushPermission state = PushPermission.granted,
    }) async {
      final push = FakePush(state: state);
      await pumpApp(
        tester,
        seededChurch(as: staffMei),
        overrides: [pushServiceProvider.overrideWithValue(push)],
        savedPrefs: {'roster_notifications_asked': true},
      );
      push.troubled = trouble;
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
      await settle(tester);
      return push;
    }

    testWidgets('not shown while registering works', (tester) async {
      await open(tester);
      expect(find.text('通知還沒開好'), findsNothing);
    });

    testWidgets('after it kept failing: says so, and 再試一次 registers again and takes it away', (tester) async {
      final push = await open(tester, trouble: PushTrouble.retry);
      expect(find.text('通知還沒開好'), findsOneWidget);
      final before = push.refreshed;
      await tester.tap(find.text('再試一次'));
      await settle(tester);
      expect(push.refreshed, before + 1);
      expect(find.text('通知還沒開好'), findsNothing);
    });

    testWidgets('a failure that trying again will not fix has other words and no button', (tester) async {
      await open(tester, trouble: PushTrouble.other);
      expect(find.text('通知還沒開好'), findsOneWidget);
      expect(find.text('再試一次'), findsNothing);
      expect(find.textContaining('更新 App'), findsOneWidget);
    });

    testWidgets('turned off on the phone: the settings row, not this one', (tester) async {
      await open(tester, trouble: PushTrouble.retry, state: PushPermission.denied);
      expect(find.text('通知還沒開好'), findsNothing);
      expect(find.text('到系統設定開啟通知'), findsOneWidget);
    });
  });
}
