import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/features/calendar/calendar_screen.dart';

import 'harness.dart';

/// The month the calendar shows, as its title has it: 「10月 2026」.
Finder calendarMonth(String title) => find.text(title, findRichText: true);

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

/// Only [label] ticked: 全部 first, which the next tick drops.
Future<void> pickOnlyInCalendarMenu(WidgetTester tester, String label) async {
  await tickInCalendarMenu(tester, '全部');
  await tickInCalendarMenu(tester, label);
  await tester.tapAt(const Offset(5, 300));
}

/// The filters ticked in the calendar's menu, which is closed again.
Future<List<String>> calendarFiltersShown(WidgetTester tester) async {
  if (find.text('只看列表').evaluate().isEmpty) await openCalendarMenu(tester);
  final checks = find.byIcon(Symbols.check_rounded);
  final names = [
    for (var i = 0; i < checks.evaluate().length; i++)
      tester
          .widget<Text>(
            find
                .descendant(
                  of: find.ancestor(of: checks.at(i), matching: find.byType(Row)).first,
                  matching: find.byType(Text),
                )
                .first,
          )
          .data!,
  ];
  await tester.tapAt(const Offset(5, 300));
  await settle(tester);
  // 全部 shows every row ticked (2026-12-13): it is the one filter, though.
  return names.contains('全部') ? ['全部'] : names;
}

/// The one filter ticked in the calendar's menu, which is closed again.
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
