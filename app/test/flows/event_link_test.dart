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

MemoryBackend church() {
  final b = seededChurch()..connectCalendar('grace', calendarName: '教會行事曆');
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

  testWidgets('the address in a browser, the month grid put away', (tester) async {
    await pump(tester, more: {'calendar_month_grid': false});
    await go(tester, '/calendar?day=2026-11-15');
    expect(inAgenda('敬拜團練習'), findsOneWidget);
    expect(inAgenda('同工會'), findsNothing);
  });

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
