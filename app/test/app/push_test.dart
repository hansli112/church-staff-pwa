import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/push.dart';
import 'package:martha/state/session.dart';

import '../support/fake_push.dart';
import '../support/harness.dart';
import '../support/seed.dart';
import '../support/telemetry.dart';

void main() {
  testWidgets('a notification arriving with the app open shows, and opens its page', (tester) async {
    final push = FakePush();
    final telemetry = RecordingTelemetry();
    await pumpApp(
      tester,
      seededChurch(),
      savedPrefs: {'roster_notifications_asked': true},
      overrides: [pushServiceProvider.overrideWithValue(push), telemetryProvider.overrideWithValue(telemetry)],
    );

    push.notices.add(const PushNotice(title: '恩典堂', body: '你被排進 10/4 主日崇拜：司琴', link: '/rosters', kind: 'rosterChange'));
    await settle(tester);
    expect(find.text('恩典堂：你被排進 10/4 主日崇拜：司琴'), findsOneWidget);

    await tester.tap(find.text('查看'));
    await settle(tester);
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    expect(router.state.uri.path, '/rosters');
    // Once, as from a push; showing it was not a tap.
    expect(telemetry.named('notification_tap'), [
      {'kind': 'rosterChange', 'from': 'push'},
    ]);
  });

  testWidgets('a tapped push is counted by its kind alone, as from a push', (tester) async {
    final push = FakePush();
    final telemetry = RecordingTelemetry();
    await pumpApp(
      tester,
      seededChurch(),
      savedPrefs: {'roster_notifications_asked': true},
      overrides: [pushServiceProvider.overrideWithValue(push), telemetryProvider.overrideWithValue(telemetry)],
    );

    push.taps.add((link: '/rosters', kind: 'rosterChange'));
    await settle(tester);
    // Newer than this app, and none at all.
    push.taps.add((link: '/calendar', kind: 'somethingNew'));
    push.taps.add((link: '/me', kind: null));
    await settle(tester);

    expect(telemetry.named('notification_tap'), [
      {'kind': 'rosterChange', 'from': 'push'},
      {'kind': 'other', 'from': 'push'},
      {'kind': 'other', 'from': 'push'},
    ]);
  });

  testWidgets('one tapped in the 通知列表 is counted as from the list', (tester) async {
    final telemetry = RecordingTelemetry();
    final b = seededChurch();
    for (final (id, kind) in [('n1', NotificationKind.swap), ('n2', null)]) {
      b.addNotification(
        pastor.uid,
        NotificationItem(
          id: id,
          churchId: 'grace',
          kind: kind,
          title: '恩典堂',
          body: '消息 $id',
          link: '/rosters',
          at: testNow,
        ),
      );
    }
    await pumpApp(
      tester,
      b,
      savedPrefs: {'roster_notifications_asked': true},
      overrides: [telemetryProvider.overrideWithValue(telemetry)],
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/home/notifications');
    await settle(tester);

    await tester.tap(find.text('消息 n1'));
    await settle(tester);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/home/notifications');
    await settle(tester);
    await tester.tap(find.text('消息 n2'));
    await settle(tester);

    expect(telemetry.named('notification_tap'), [
      {'kind': 'swap', 'from': 'list'},
      {'kind': 'other', 'from': 'list'},
    ]);
  });

  testWidgets('a notification linking outside the app shows without a way to open it', (tester) async {
    final push = FakePush();
    await pumpApp(
      tester,
      seededChurch(),
      savedPrefs: {'roster_notifications_asked': true},
      overrides: [pushServiceProvider.overrideWithValue(push)],
    );

    push.notices.add(const PushNotice(title: '恩典堂', body: '有新消息', link: '//evil.example'));
    await settle(tester);
    expect(find.text('恩典堂：有新消息'), findsOneWidget);
    expect(find.text('查看'), findsNothing);
  });

  testWidgets('turning notifications on without allowing them says what to do', (tester) async {
    await pumpApp(
      tester,
      seededChurch(),
      savedPrefs: {'roster_notifications_asked': true},
      overrides: [pushServiceProvider.overrideWithValue(FakePush())],
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
    await settle(tester);

    await tester.tap(find.text('服事提醒'));
    await settle(tester);
    expect(find.textContaining('請點「允許」'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isFalse);
  });

  testWidgets('allowed, but the device cannot get a token: says it will try again', (tester) async {
    final push = FakePush(answer: PushPermission.granted, registers: false);
    await pumpApp(
      tester,
      seededChurch(),
      savedPrefs: {'roster_notifications_asked': true},
      overrides: [pushServiceProvider.overrideWithValue(push)],
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
    await settle(tester);

    await tester.tap(find.text('服事提醒'));
    await settle(tester);
    expect(find.textContaining('下次開啟 App 會再試'), findsOneWidget);
  });

  testWidgets('allowed, but the device cannot get a token: the switch turned on stays on', (tester) async {
    final push = FakePush(answer: PushPermission.granted, registers: false);
    final b = seededChurch();
    final pastor = b.members['grace']!['pastor']!;
    b.members['grace']!['pastor'] = pastor.copyWith(mutedNotifications: {NotificationKind.reminder});
    await pumpApp(
      tester,
      b,
      savedPrefs: {'roster_notifications_asked': true},
      overrides: [pushServiceProvider.overrideWithValue(push)],
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
    await settle(tester);

    await tester.tap(find.text('服事提醒'));
    await settle(tester);
    expect(b.members['grace']!['pastor']!.mutedNotifications, {
      NotificationKind.rosterChange,
      NotificationKind.swap,
      NotificationKind.event,
      NotificationKind.rosterOversight,
      NotificationKind.memberJoined,
      NotificationKind.memberLeft,
      NotificationKind.joinRequest,
    });
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue);
  });

  testWidgets('not yet allowed on the phone: the switches are off, and turning one on asks for that one only', (
    tester,
  ) async {
    final push = FakePush(answer: PushPermission.granted);
    final b = seededChurch();
    await pumpApp(
      tester,
      b,
      savedPrefs: {'roster_notifications_asked': true},
      overrides: [pushServiceProvider.overrideWithValue(push)],
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
    await settle(tester);

    expect(find.text('開啟通知'), findsNothing, reason: 'the switches are the way in');
    for (final s in tester.widgetList<Switch>(find.byType(Switch))) {
      expect(s.value, isFalse, reason: 'nothing comes yet');
      expect(s.onChanged, isNotNull);
    }
    expect(find.text('服事前'), findsNothing);

    await tester.tap(find.text('服事提醒'));
    await settle(tester);
    expect(push.asked, 1);
    final on = tester.widgetList<Switch>(find.byType(Switch)).map((s) => s.value);
    expect(on, [true, false, false, false, false, false, false, false], reason: 'the others showed off, and stay off');
    expect(b.members['grace']!['pastor']!.mutedNotifications, {
      NotificationKind.rosterChange,
      NotificationKind.swap,
      NotificationKind.event,
      NotificationKind.rosterOversight,
      NotificationKind.memberJoined,
      NotificationKind.memberLeft,
      NotificationKind.joinRequest,
    });
    expect(find.text('服事前'), findsOneWidget);
  });

  testWidgets('turning one on, then leaving 通知 before the prompt answers: the choice still saves', (tester) async {
    final prompt = Completer<void>();
    final push = FakePush(answer: PushPermission.granted, prompt: prompt);
    final b = seededChurch();
    final pastor = b.members['grace']!['pastor']!;
    b.members['grace']!['pastor'] = pastor.copyWith(mutedNotifications: {NotificationKind.reminder});
    await pumpApp(
      tester,
      b,
      savedPrefs: {'roster_notifications_asked': true},
      overrides: [pushServiceProvider.overrideWithValue(push)],
    );
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    router.go('/me/notifications');
    await settle(tester);

    await tester.tap(find.text('服事提醒'));
    await tester.pump();
    router.go('/me');
    await settle(tester);
    expect(find.text('服事提醒'), findsNothing);
    prompt.complete();
    await settle(tester);
    expect(b.members['grace']!['pastor']!.mutedNotifications, {
      NotificationKind.rosterChange,
      NotificationKind.swap,
      NotificationKind.event,
      NotificationKind.rosterOversight,
      NotificationKind.memberJoined,
      NotificationKind.memberLeft,
      NotificationKind.joinRequest,
    });
  });

  testWidgets('not allowed when asked: the switch stays off', (tester) async {
    final push = FakePush(answer: PushPermission.denied);
    final b = seededChurch();
    await pumpApp(
      tester,
      b,
      savedPrefs: {'roster_notifications_asked': true},
      overrides: [pushServiceProvider.overrideWithValue(push)],
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/notifications');
    await settle(tester);

    await tester.tap(find.text('服事提醒'));
    await settle(tester);
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isFalse);
    expect(find.text('到系統設定開啟通知'), findsOneWidget);
  });

  testWidgets('signing out with no connection signs out, without waiting to forget this device', (tester) async {
    final b = seededChurch();
    await pumpApp(
      tester,
      b,
      savedPrefs: {'roster_notifications_asked': true},
      overrides: [pushServiceProvider.overrideWithValue(FakePush(forgetting: Completer()))],
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/me/profile');
    await settle(tester);

    await tester.tap(find.text('登出'));
    await tester.pump(signOutPushWait);
    await settle(tester);
    expect(b.auth.currentUser, isNull);
  });

  testWidgets('登出 tapped again while still signing out signs out once', (tester) async {
    final push = FakePush(forgetting: Completer());
    final b = MemoryBackend(clock: testClock)..auth.googleAccount = 'alice@gmail.com';
    await pumpApp(
      tester,
      b,
      savedPrefs: {'roster_notifications_asked': true},
      overrides: [pushServiceProvider.overrideWithValue(push)],
    );
    await tester.tap(find.text('使用 Google 登入'));
    await settle(tester);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('帳號'));
      await settle(tester);
      await tester.tap(find.text('登出'));
      await settle(tester);
    }
    expect(push.unregistered, 1);
    await tester.pump(signOutPushWait);
    await settle(tester);
    expect(b.auth.currentUser, isNull);
  });
}
