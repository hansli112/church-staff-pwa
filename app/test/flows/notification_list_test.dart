import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/data/backend.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/features/calendar/calendar_settings_screen.dart';
import 'package:martha/features/me/notifications_screen.dart';
import 'package:martha/features/rosters/roster_day_screen.dart';
import 'package:martha/state/push.dart';

import '../support/fake_push.dart';
import '../support/harness.dart';
import '../support/seed.dart';

/// 李美玉, in 恩典堂 and 希望堂, with two notifications from 恩典堂 and one
/// from 希望堂, none of them seen.
MemoryBackend _withNotifications() {
  final b = seededChurch(as: staffMei);
  b.addChurch('希望堂', id: 'hope');
  b.addMember('hope', staffMei);
  b.addNotification(
    'mei',
    NotificationItem(
      id: 'put-on',
      churchId: 'grace',
      kind: NotificationKind.rosterChange,
      title: '恩典堂',
      body: '你被排進 10/4 主日崇拜：司琴',
      link: '/rosters/sunday/2026-10-04',
      at: testNow.subtract(const Duration(hours: 3)),
    ),
  );
  b.addNotification(
    'mei',
    NotificationItem(
      id: 'week',
      churchId: 'grace',
      kind: NotificationKind.reminder,
      title: '平安 李美玉，這週的服事',
      body: '10/4（週日）主日崇拜 司琴、招待',
      link: '/home',
      at: testNow.subtract(const Duration(minutes: 30)),
    ),
  );
  b.addNotification(
    'mei',
    NotificationItem(
      id: 'hope',
      churchId: 'hope',
      kind: NotificationKind.reminder,
      title: '平安 李美玉，這週的服事',
      body: '10/3（週六）青年崇拜 司會',
      link: '/home',
      at: testNow.subtract(const Duration(hours: 1)),
    ),
  );
  return b;
}

Future<void> _openList(WidgetTester tester) async {
  await tester.tap(find.byTooltip('通知，有未讀的'));
  await settle(tester);
}

PopupMenuItem<String> markAllRead(WidgetTester tester) =>
    tester.widget(find.widgetWithText(PopupMenuItem<String>, '全部標示為已讀'));

void main() {
  testWidgets('the bell has a dot while this church has unread ones; the app icon counts every church', (tester) async {
    final push = FakePush(state: PushPermission.granted);
    final b = _withNotifications();
    await pumpApp(tester, b, overrides: [pushServiceProvider.overrideWithValue(push)]);
    expect(find.byTooltip('通知，有未讀的'), findsOneWidget);
    expect(push.badge, 3);

    await _openList(tester);
    // Newest first; a push headed with the church's name says what happened.
    expect(findShown('平安 李美玉，這週的服事'), findsOneWidget);
    expect(findShown('10/4（週日）主日崇拜 司琴、招待\n30 分鐘前'), findsOneWidget);
    expect(findShown('你被排進 10/4 主日崇拜：司琴'), findsOneWidget);
    expect(findShown('3 小時前'), findsOneWidget);
    expect(
      tester.getTopLeft(findShown('平安 李美玉，這週的服事')).dy,
      lessThan(tester.getTopLeft(findShown('你被排進 10/4 主日崇拜：司琴')).dy),
    );
    expect(findShownContaining('青年崇拜'), findsNothing, reason: "希望堂's are in its own list");
    expect(
      find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '未讀'),
      findsNWidgets(2),
      reason: 'unread when it opened',
    );

    // Opening it read them: here and on the app icon, where 希望堂's is left.
    expect(b.users['mei']!.notificationsSeen['grace'], testNow.subtract(const Duration(minutes: 30)));
    expect(push.badge, 1);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.byTooltip('通知，有未讀的'), findsNothing);
    expect(find.byTooltip('通知'), findsOneWidget);
  });

  testWidgets('one opens what it is about; one about 首頁 goes back there', (tester) async {
    final b = _withNotifications();
    await pumpApp(
      tester,
      b,
      overrides: [pushServiceProvider.overrideWithValue(FakePush(state: PushPermission.granted))],
    );
    await _openList(tester);
    await tester.tap(findShown('你被排進 10/4 主日崇拜：司琴'));
    await settle(tester);
    expect(find.byType(RosterDayScreen), findsOneWidget);

    GoRouter.of(tester.element(find.byType(RosterDayScreen))).pop();
    await settle(tester);
    expect(
      find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '未讀'),
      findsOneWidget,
      reason: 'back from the one opened, its dot is gone; the other keeps its own',
    );
    await tester.tap(findShown('平安 李美玉，這週的服事'));
    await settle(tester);
    expect(find.byTooltip('通知'), findsOneWidget, reason: '首頁, its bell');
  });

  testWidgets('a tapped push opens its page and counts as read, unless an older one is still unread', (tester) async {
    final push = FakePush(state: PushPermission.granted);
    final b = _withNotifications();
    await pumpApp(tester, b, overrides: [pushServiceProvider.overrideWithValue(push)]);
    // 你被排進, older, is unread: reading the reminder would read it too.
    push.taps.add((link: '/c/grace?to=%2Fhome&notification=week', kind: null));
    await settle(tester);
    expect(push.badge, 3);

    push.taps.add((link: '/c/grace?to=%2Frosters%2Fsunday%2F2026-10-04&notification=put-on', kind: null));
    await settle(tester);
    expect(find.byType(RosterDayScreen), findsOneWidget);
    expect(push.badge, 2);

    push.taps.add((link: '/c/grace?to=%2Fhome&notification=week', kind: null));
    await settle(tester);
    expect(find.byTooltip('通知'), findsOneWidget, reason: '首頁, no dot: none of 恩典堂 unread');
    expect(push.badge, 1, reason: "希望堂's is left");
  });

  testWidgets('a new one while the list is open is read too', (tester) async {
    final push = FakePush(state: PushPermission.granted);
    final b = _withNotifications();
    await pumpApp(tester, b, overrides: [pushServiceProvider.overrideWithValue(push)]);
    await _openList(tester);
    final now = testNow.add(const Duration(minutes: 1));
    b.addNotification(
      'mei',
      NotificationItem(
        id: 'left',
        churchId: 'grace',
        kind: NotificationKind.rosterChange,
        title: '恩典堂',
        body: '你被移出 10/11 主日崇拜：招待',
        link: '/rosters/sunday/2026-10-11',
        at: now,
      ),
    );
    await settle(tester);
    expect(findShown('你被移出 10/11 主日崇拜：招待'), findsOneWidget);
    expect(b.users['mei']!.notificationsSeen['grace'], now);
    expect(push.badge, 1);
  });

  testWidgets('none yet: it says so, with 開啟通知 until they are on, and the way to the settings', (tester) async {
    final b = seededChurch(as: staffMei);
    await pumpApp(
      tester,
      b,
      savedPrefs: {'roster_notifications_asked': true},
      overrides: [pushServiceProvider.overrideWithValue(FakePush())],
    );
    await tester.tap(find.byTooltip('通知'));
    await settle(tester);
    expect(findShown('最近 30 天沒有通知'), findsOneWidget);
    expect(findShown('開啟通知'), findsWidgets);

    await tester.tap(find.byTooltip('通知設定'));
    await settle(tester);
    expect(find.byType(NotificationsScreen), findsOneWidget);
  });

  testWidgets('what who oversees the rosters hears: a day changed, line by line; one who left as 同工退出', (tester) async {
    final b = seededChurch(as: staffMei);
    for (final (id, body, link, ago) in [
      (
        'edited',
        '「李柏嘉」改了 12/20 主日崇拜\n音控「林京彧」→「李柏嘉」\n投影 排進「周子洪」',
        '/rosters/sunday/2026-12-20',
        const Duration(minutes: 15),
      ),
      ('left', '「陳志明」退出了教會，還排在 12/6、12/20 主日崇拜', '/rosters/sunday/2026-12-06?left', const Duration(hours: 2)),
      ('leftStaff', '「陳志明」退出了教會', '/me/groups/service/sunday/staff?left', const Duration(hours: 3)),
      ('leftOffice', '「陳志明」退出了教會', '/me/members', const Duration(hours: 4)),
    ]) {
      b.addNotification(
        'mei',
        NotificationItem(
          id: id,
          churchId: 'grace',
          kind: NotificationKind.rosterOversight,
          title: '恩典堂',
          body: body,
          link: link,
          at: testNow.subtract(ago),
        ),
      );
    }
    await pumpApp(
      tester,
      b,
      overrides: [pushServiceProvider.overrideWithValue(FakePush(state: PushPermission.granted))],
    );
    await _openList(tester);
    expect(findShownContaining('「李柏嘉」改了 12/20 主日崇拜'), findsOneWidget);
    expect(findShownContaining('投影 排進「周子洪」'), findsOneWidget);
    expect(find.byIcon(Symbols.edit_calendar_rounded), findsOneWidget);
    expect(find.byIcon(Symbols.person_remove_rounded), findsNWidgets(3));
  });

  testWidgets('the calendar link breaking: listed with its own icon, opens the calendar settings', (tester) async {
    final b = seededChurch();
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.addNotification(
      'pastor',
      NotificationItem(
        id: 'broken',
        churchId: 'grace',
        kind: NotificationKind.calendar,
        title: 'Google 日曆連結已中斷',
        body: '點一下重新連結',
        link: '/me/calendar',
        at: testNow.subtract(const Duration(minutes: 5)),
      ),
    );
    await pumpApp(
      tester,
      b,
      overrides: [pushServiceProvider.overrideWithValue(FakePush(state: PushPermission.granted))],
    );
    await _openList(tester);
    expect(find.byIcon(Symbols.event_busy_rounded), findsOneWidget);
    await tester.tap(findShownContaining('重新連結'));
    await settle(tester);
    expect(find.byType(CalendarSettingsScreen), findsOneWidget);
  });

  group('swiping a notification', () {
    Finder dots() => find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '未讀');
    List<String> kept(MemoryBackend b) => [for (final n in b.notifications['mei']!) n.id]..sort();

    /// The toast's 5 seconds, and it going: what 復原 waited for is written.
    Future<void> waitOut(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 6));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> openList(WidgetTester tester, MemoryBackend b) async {
      await pumpApp(
        tester,
        b,
        overrides: [pushServiceProvider.overrideWithValue(FakePush(state: PushPermission.granted))],
      );
      await _openList(tester);
    }

    testWidgets('left deletes: gone at once, 復原 brings it back, written once the toast is gone', (tester) async {
      final b = _withNotifications();
      await openList(tester, b);
      await tester.drag(findShown('你被排進 10/4 主日崇拜：司琴'), const Offset(-500, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(findShown('你被排進 10/4 主日崇拜：司琴'), findsNothing);
      expect(find.text('已刪除'), findsOneWidget);
      expect(kept(b), ['hope', 'put-on', 'week'], reason: 'not written while 復原 is there');

      await tester.tap(find.text('復原'));
      await settle(tester);
      expect(findShown('你被排進 10/4 主日崇拜：司琴'), findsOneWidget);
      await waitOut(tester);
      expect(kept(b), ['hope', 'put-on', 'week']);

      await tester.drag(findShown('你被排進 10/4 主日崇拜：司琴'), const Offset(-500, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await waitOut(tester);
      expect(kept(b), ['hope', 'week']);
      expect(findShown('平安 李美玉，這週的服事'), findsOneWidget);
    });

    testWidgets('a refused delete puts it back', (tester) async {
      final b = _withNotifications();
      await openList(tester, b);
      await tester.drag(findShown('你被排進 10/4 主日崇拜：司琴'), const Offset(-500, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(findShown('你被排進 10/4 主日崇拜：司琴'), findsNothing);
      b.failNextWrite = const CloudException(CloudErrorCode.unavailable);
      await waitOut(tester);
      expect(findShown('你被排進 10/4 主日崇拜：司琴'), findsOneWidget, reason: 'back on the list');
      expect(kept(b), ['hope', 'put-on', 'week'], reason: 'nothing was deleted');
    });

    testWidgets('right reads one: its dot goes, the others keep theirs', (tester) async {
      final b = _withNotifications();
      await openList(tester, b);
      expect(dots(), findsNWidgets(2));
      await tester.drag(findShown('你被排進 10/4 主日崇拜：司琴'), const Offset(500, 0));
      await settle(tester);
      expect(dots(), findsOneWidget);
      expect(findShown('你被排進 10/4 主日崇拜：司琴'), findsOneWidget, reason: 'read, not deleted');
      expect(kept(b), ['hope', 'put-on', 'week']);
    });

    testWidgets('⋯: 全部標示為已讀 and 全部刪除, only this church’s', (tester) async {
      final b = _withNotifications();
      await openList(tester, b);
      await tester.tap(find.byType(PopupMenuButton<String>));
      await settle(tester);
      expect(markAllRead(tester).enabled, isTrue);
      await tester.tap(find.text('全部標示為已讀'));
      await settle(tester);
      expect(dots(), findsNothing);
      expect(findShown('你被排進 10/4 主日崇拜：司琴'), findsOneWidget);

      await tester.tap(find.byType(PopupMenuButton<String>));
      await settle(tester);
      expect(markAllRead(tester).enabled, isFalse, reason: 'nothing unread: greyed, not gone');
      await tester.tap(find.text('全部刪除'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('最近 30 天沒有通知'), findsOneWidget);
      expect(find.text('已刪除'), findsOneWidget);
      await waitOut(tester);
      expect(kept(b), ['hope'], reason: '希望堂’s stays');
    });

    testWidgets('⋯ has nothing to do on an empty list', (tester) async {
      final b = seededChurch(as: staffMei);
      await pumpApp(
        tester,
        b,
        overrides: [pushServiceProvider.overrideWithValue(FakePush(state: PushPermission.granted))],
      );
      await tester.tap(find.byTooltip('通知'));
      await settle(tester);
      expect(find.byType(PopupMenuButton<String>), findsNothing);
    });
  });
}
