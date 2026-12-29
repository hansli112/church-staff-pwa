import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/domain/my_events.dart';
import 'package:martha/features/calendar/calendar_screen.dart';
import 'package:martha/features/calendar/month_grid.dart';
import 'package:martha/state/calendar_filter.dart';

import 'harness.dart';
import 'seed.dart';

/// The month the calendar shows, as its title has it: 「10月 2026」.
Finder calendarMonth(String title) => find.text(title, findRichText: true);

/// The app on its calendar, with the church's calendar connected.
Future<void> openChurchCalendar(WidgetTester tester) async {
  await pumpApp(tester, seededChurch()..connectCalendar('grace', calendarName: '教會行事曆'));
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/calendar');
  await settle(tester);
}

double screenWidth(WidgetTester tester) => tester.view.physicalSize.width / tester.view.devicePixelRatio;

/// A finger on the month grid moved [dx] slowly, over a second (no flick),
/// and still down.
Future<TestGesture> holdDragged(WidgetTester tester, double dx) async {
  final gesture = await tester.startGesture(tester.getCenter(find.byType(MonthGrid).first));
  for (var i = 0; i < 10; i++) {
    await gesture.moveBy(Offset(dx / 10, 0), timeStamp: Duration(milliseconds: 100 * (i + 1)));
    await tester.pump(const Duration(milliseconds: 100));
  }
  return gesture;
}

/// Swipes the calendar [by] months on (back, when negative), anywhere on
/// it: over the agenda, so with the month grid folded away too. Not
/// settled, for a test that holds the read.
Future<void> swipeMonth(WidgetTester tester, int by) => tester.fling(
  find.descendant(of: find.byType(CalendarScreen), matching: find.byType(CustomScrollView)),
  Offset(by > 0 ? -300 : 300, 0),
  1000,
);

/// Opens the calendar's 顯示與篩選 menu.
Future<void> openCalendarMenu(WidgetTester tester) async {
  await tester.tap(find.byTooltip('顯示與篩選'));
  await settle(tester);
}

/// Picks [label] in the calendar's menu: 月曆和列表, 只看列表 or a filter.
/// The menu stays open for a filter, to tick on; here it is closed again.
/// Not settled, for a test that looks while it folds.
Future<void> pickInCalendarMenu(WidgetTester tester, String label) async {
  await openCalendarMenu(tester);
  if (label == '月曆和列表' || label == '只看列表') {
    await tester.tap(find.ancestor(of: find.text(label).last, matching: find.byType(CheckedPopupMenuItem<Object>)));
  } else {
    await tester.tap(find.text(label).last);
    await tester.pump();
    await tester.tapAt(const Offset(5, 300));
  }
}

/// Ticks [label] in the calendar's menu and leaves the menu open (opened
/// first when it is not), as it stays for the next tick.
Future<void> tickInCalendarMenu(WidgetTester tester, String label) async {
  if (find.text('只看列表').evaluate().isEmpty) await openCalendarMenu(tester);
  await tester.tap(find.text(label).last);
  await tester.pump();
}

/// Only [label] ticked: from 全部 (every row ticked) to 跟我有關的 alone,
/// then [label] ticked and 跟我有關的 off.
Future<void> pickOnlyInCalendarMenu(WidgetTester tester, String label) async {
  await tickInCalendarMenu(tester, '全部');
  await tickInCalendarMenu(tester, '跟我有關的');
  if (label != '跟我有關的') {
    await tickInCalendarMenu(tester, label);
    await tickInCalendarMenu(tester, '跟我有關的');
  }
  await tester.tapAt(const Offset(5, 300));
}

/// The filters shown by the calendar, read from its state, in the menu's
/// order (the menu is closed again, as it was left). 全部 is the one filter
/// when it is picked, though every row shows ticked.
Future<List<String>> calendarFiltersShown(WidgetTester tester) async {
  if (find.text('只看列表').evaluate().isNotEmpty) {
    await tester.tapAt(const Offset(5, 300));
    await settle(tester);
  }
  final container = ProviderScope.containerOf(tester.element(find.byType(CalendarScreen)));
  final names = {
    for (final o in container.read(calendarFilterOptionsProvider) ?? const <CalendarFilterOption>[]) ...{
      o.key: o.name,
      for (final c in o.children) c.key: c.name,
    },
    'mine': '跟我有關的',
    'all': '全部',
  };
  final shown = container.read(shownCalendarFilterProvider);
  // 全部 with some left out: the rows still ticked.
  if (shown.contains('all') && shown.length > 1) {
    return [
      for (final o in container.read(calendarFilterOptionsProvider) ?? const <CalendarFilterOption>[])
        if (o.key != 'mine' && o.key != 'all' && calendarFilterTicked(shown, o.key)) o.name,
    ];
  }
  return [for (final k in shown) names[k] ?? k];
}

/// The one filter shown by the calendar.
Future<String> calendarFilterShown(WidgetTester tester) async => (await calendarFiltersShown(tester)).single;

/// Taps the calendar's 「+」 and, asked whose the new event is (a 負責人 of
/// more than one group), picks [group].
Future<void> openNewEvent(WidgetTester tester, {String group = '全教會'}) async {
  await tester.tap(find.byTooltip('新增活動'));
  await settle(tester);
  if (find.text('新增到哪個群組？').evaluate().isNotEmpty) {
    await tester.tap(find.text(group).last);
    await settle(tester);
  }
}
