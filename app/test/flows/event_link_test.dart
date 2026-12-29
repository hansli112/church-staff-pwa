import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/features/calendar/month_grid.dart';
import 'package:martha/state/push.dart';

import '../support/fake_push.dart';
import '../support/harness.dart';
import '../support/seed.dart';

// An event's notification opens 行事曆 on the event's day (#338). The tests
// start on 1 October 2026.

GoRouter routerOf(WidgetTester tester) => GoRouter.of(tester.element(find.byType(Scaffold).first));

Future<void> go(WidgetTester tester, String location) async {
  routerOf(tester).go(location);
  await settle(tester);
}

/// [text] in the agenda below the month grid.
Finder inAgenda(String text) => find.descendant(of: find.byType(ListSection), matching: shownText(text));

/// The day picked on the month grid shown.
Day? picked(WidgetTester tester) => tester.widget<MonthGrid>(find.byType(MonthGrid)).selected;

MemoryBackend church({DateTime Function() clock = testClock}) {
  final b = seededChurch(clock: clock)..connectCalendar('grace', calendarName: '教會行事曆');
  b.calendarEvents['grace'] = [
    CalendarEvent(id: 'a', title: '敬拜團練習', start: DateTime(2026, 11, 15, 19), end: DateTime(2026, 11, 15, 21)),
    CalendarEvent(id: 'b', title: '同工會', start: DateTime(2026, 11, 20, 19), end: DateTime(2026, 11, 20, 21)),
  ];
  return b;
}

const prefs = {'roster_notifications_asked': true, 'calendar_national_holidays': false};

/// As a push of an event hands its link over.
const tapped = (link: '/c/grace?to=%2Fcalendar%3Fday%3D2026-11-15&notification=n1', kind: 'event');

void expectDayShown(WidgetTester tester) {
  expect(routerOf(tester).state.uri.path, '/calendar');
  expect(picked(tester), Day(2026, 11, 15));
  expect(inAgenda('敬拜團練習'), findsOneWidget);
  expect(inAgenda('同工會'), findsNothing, reason: "that day's alone");
}

void main() {
  Future<FakePush> pump(WidgetTester tester, {Map<String, Object> more = const {}}) async {
    final push = FakePush();
    await pumpApp(
      tester,
      church(),
      savedPrefs: {...prefs, ...more},
      overrides: [pushServiceProvider.overrideWithValue(push)],
    );
    return push;
  }

  testWidgets('a tapped push opens the day, in its month; tapped again after turning away, it does again', (
    tester,
  ) async {
    final push = await pump(tester);
    push.taps.add(tapped);
    await settle(tester);
    expectDayShown(tester);
    // Not kept in the address, so the same link opens it again.
    expect(routerOf(tester).state.uri.toString(), '/calendar');

    await go(tester, '/home');
    await go(tester, '/calendar');
    expect(picked(tester), Day(2026, 11, 15), reason: 'the tab keeps what was looked at');
    await tester.tap(find.descendant(of: find.byType(MonthGrid), matching: find.text('15')));
    await settle(tester);
    expect(picked(tester), isNull);

    // Another push for that day: each names its own notification.
    push.taps.add((link: '/c/grace?to=%2Fcalendar%3Fday%3D2026-11-15&notification=n2', kind: 'event'));
    await settle(tester);
    expectDayShown(tester);
    // The wait for the 通知列表 to mark the two read.
    await tester.pump(const Duration(seconds: 31));
  });

  testWidgets('the month grid put away: the whole month, brought to the day', (tester) async {
    final b = church();
    b.calendarEvents['grace'] = [
      ...b.calendarEvents['grace']!,
      for (var d = 1; d <= 30; d++)
        if (d != 15 && d != 20)
          CalendarEvent(id: 'd$d', title: '聚集 $d', start: DateTime(2026, 11, d, 9), end: DateTime(2026, 11, d, 10)),
    ]..sort((x, y) => x.start.compareTo(y.start));
    await pumpApp(tester, b, savedPrefs: {...prefs, 'calendar_month_grid': false});
    await go(tester, '/calendar?day=2026-11-15');
    final list = tester.getRect(find.byType(CustomScrollView));
    expect(tester.getTopLeft(inAgenda('敬拜團練習')).dy, inInclusiveRange(list.top, list.top + 100));
    // The rest of the month is there, the days before above.
    expect(inAgenda('聚集 16'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
    await settle(tester);
    expect(inAgenda('聚集 13'), findsOneWidget);
  });

  for (final gridShown in [true, false]) {
    testWidgets('on 行事曆 already, its month read a while ago: an event added since is there (grid $gridShown)', (
      tester,
    ) async {
      var now = testNow;
      final push = FakePush();
      final b = church(clock: () => now);
      await pumpApp(
        tester,
        b,
        savedPrefs: {...prefs, 'calendar_month_grid': gridShown},
        overrides: [pushServiceProvider.overrideWithValue(push)],
      );
      await go(tester, '/calendar?day=2026-11-20');
      expect(inAgenda('同工會'), findsOneWidget);

      now = now.add(const Duration(minutes: 5));
      b.calendarEvents['grace'] = [
        CalendarEvent(id: 'new', title: '禱告會', start: DateTime(2026, 11, 3, 19), end: DateTime(2026, 11, 3, 21)),
        ...b.calendarEvents['grace']!,
      ];
      final held = b.calendarEventsHeld = Completer<void>();
      push.taps.add((link: '/c/grace?to=%2Fcalendar%3Fday%3D2026-11-03&notification=n1', kind: 'event'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(shownText('這天沒有活動'), findsNothing, reason: 'still being read');
      held.complete();
      b.calendarEventsHeld = null;
      await settle(tester);
      expect(inAgenda('禱告會'), findsOneWidget);
      await tester.pump(const Duration(seconds: 31));
    });
  }

  testWidgets('a day with nothing on it, as a cancelled event leaves it', (tester) async {
    await pump(tester);
    await go(tester, '/calendar?day=2026-11-16');
    expect(picked(tester), Day(2026, 11, 16));
    expect(inAgenda('敬拜團練習'), findsNothing);
  });

  testWidgets('a day that reads as none opens 行事曆 as it is', (tester) async {
    await pump(tester);
    await go(tester, '/calendar?day=soon');
    expect(routerOf(tester).state.uri.path, '/calendar');
    expect(picked(tester), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('from the 通知列表, and back to the list', (tester) async {
    final b = church();
    b.addNotification(
      pastor.uid,
      NotificationItem(
        id: 'n1',
        churchId: 'grace',
        kind: NotificationKind.event,
        title: '恩典堂',
        body: '新增了活動',
        link: '/calendar?day=2026-11-15',
        at: testNow,
      ),
    );
    await pumpApp(tester, b, savedPrefs: prefs);
    await go(tester, '/home/notifications');
    await tester.tap(find.text('新增了活動'));
    await settle(tester);
    expect(picked(tester), Day(2026, 11, 15));
    expect(inAgenda('敬拜團練習'), findsOneWidget);

    routerOf(tester).pop();
    await settle(tester);
    expect(find.text('新增了活動'), findsOneWidget);
  });
}
