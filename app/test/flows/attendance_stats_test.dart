import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/state/attendance.dart';
import 'package:martha/state/providers.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../support/harness.dart';
import '../support/seed.dart';
import 'attendance_test.dart' show eveningOf, go, tapText, withAttendance;

// 人數統計's 統計 (2026-12-25): one group at a time, on average. It is Sunday
// 12/20, 21:30.

MemoryBackend _church({Member as = pastor}) {
  final b = withAttendance(seededChurch(as: as, clock: eveningOf(Day(2026, 12, 20)), extra: const [office]));
  b.attendance['grace'] = {
    'service:sunday': AttendanceRecord(
      days: {
        Day(2026, 12, 13): const AttendanceDay.count(125),
        Day(2026, 12, 6): const AttendanceDay.count(118, newcomers: 3, decisions: 1),
        Day(2026, 11, 29): const AttendanceDay.none(),
        Day(2026, 3, 1): const AttendanceDay.count(1200, newcomers: 4),
        Day(2025, 5, 4): const AttendanceDay.count(80),
      },
    ),
    'service:youth': AttendanceRecord(days: {Day(2026, 12, 19): const AttendanceDay.count(42)}),
  };
  return b;
}

Finder _row(String title, String value) =>
    find.byWidgetPredicate((w) => w is ListRow && w.title == title && w.value == value);

/// What the picked bar says over them, by the bar [day] starts.
Future<void> _tapBar(WidgetTester tester, String day) async {
  await tester.tapAt(tester.getBottomLeft(find.byKey(ValueKey('stats-bar-$day'))) + const Offset(4, -1));
  await settle(tester);
}

void main() {
  testWidgets('one meeting at a time: the weeks as told, another by the menu', (tester) async {
    await pumpApp(tester, _church());
    await go(tester, '/me/attendance');
    await tapText(tester, '統計');
    expect(find.text('主日崇拜'), findsOneWidget);
    expect(find.text('最近 6 週'), findsOneWidget);
    expect(findShown('12月13日 – 12月19日'), findsOneWidget, reason: 'the latest told, not this week, 未填');
    expect(find.text('125 人'), findsOneWidget);
    expect(_row('平均每次', '122 人'), findsOneWidget, reason: '118 and 125, not 沒聚會 nor 未填');
    expect(_row('新朋友', '3 人'), findsOneWidget);
    expect(_row('決志', '1 人'), findsOneWidget);

    await _tapBar(tester, '2026-11-29');
    expect(find.text('沒有資料'), findsOneWidget, reason: '沒聚會 is not 0');

    await tapText(tester, '主日崇拜');
    await tapText(tester, '青年崇拜');
    expect(_row('平均每次', '42 人'), findsOneWidget);
  });

  testWidgets('依月 and 依年 are averages, from before the last 12 weeks, read only once picked', (tester) async {
    final reads = <({String key, Day from})>[];
    await pumpApp(
      tester,
      _church(),
      overrides: [
        attendanceSinceProvider.overrideWith((ref, a) {
          reads.add(a);
          return openChurch(ref).attendance.watch(a.key, from: a.from);
        }),
      ],
    );
    await go(tester, '/me/attendance');
    await go(tester, '/me/attendance/stats');
    expect(reads, isEmpty, reason: 'the weeks are read already');

    await tapText(tester, '最近 6 週');
    await tapText(tester, '依月');
    expect(reads, [(key: 'service:sunday', from: Day(2026, 1, 1))], reason: 'only the one shown');
    expect(find.text('2026年12月 · 平均每次'), findsOneWidget);
    expect(find.text('122 人'), findsOneWidget);
    await _tapBar(tester, '2026-03-01');
    expect(find.text('1,200 人'), findsOneWidget);
    expect(_row('平均每次', '481 人'), findsOneWidget);
    expect(_row('新朋友', '7 人'), findsOneWidget);

    await tapText(tester, '依月');
    await tapText(tester, '依年');
    expect(reads.last, (key: 'service:sunday', from: Day(2022, 1, 1)));
    await _tapBar(tester, '2025-01-01');
    expect(find.text('80 人'), findsOneWidget);
  });

  testWidgets('the menu ticks what is shown, and is a tap target of its own', (tester) async {
    await pumpApp(tester, _church());
    await go(tester, '/me/attendance/stats');
    for (final key in ['stats-group', 'stats-period']) {
      expect(tester.getSize(find.byKey(ValueKey(key))).height, greaterThanOrEqualTo(48), reason: key);
    }
    await tapText(tester, '最近 6 週');
    await tapText(tester, '依月');
    await tapText(tester, '依月');
    Finder item(String text) =>
        find.ancestor(of: find.text(text).last, matching: find.byWidgetPredicate((w) => w is PopupMenuItem));
    final tick = find.byIcon(Symbols.check_rounded);
    expect(tick, findsOneWidget);
    expect(find.descendant(of: item('依月'), matching: tick), findsOneWidget);
    expect(tester.getCenter(tick).dx, greaterThan(tester.getCenter(find.text('依月').last).dx));
    expect(find.descendant(of: item('依年'), matching: tick), findsNothing);
  });

  testWidgets('a slow read turns a spinner after a while, not a blank page', (tester) async {
    await pumpApp(
      tester,
      _church(),
      overrides: [attendanceSinceProvider.overrideWith((ref, a) => const Stream.empty())],
    );
    await go(tester, '/me/attendance/stats');
    await tapText(tester, '最近 6 週');
    await tester.tap(find.text('依月').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(DelayedSpinner), findsOneWidget);
    await tester.pump(DelayedSpinner.delay);
    expect(find.byWidgetPredicate((w) => w is CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('who only fills in has no 統計', (tester) async {
    await pumpApp(tester, _church(as: staffMei));
    await go(tester, '/me/attendance/stats');
    expect(find.byKey(const ValueKey('stats-chart')), findsNothing);
  });

  testWidgets('two of the longest menus at twice the type, 390 wide, 粗體文字: nothing overflows', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    tester.platformDispatcher
      ..textScaleFactorTestValue = 2
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(boldText: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await pumpApp(tester, _church());
    await go(tester, '/me/attendance/stats');
    for (final (from, to) in [('最近 6 週', '依月'), ('依月', '依年')]) {
      await tapText(tester, from);
      await tapText(tester, to);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('stats-chart')), findsOneWidget);
    }
  });
}
