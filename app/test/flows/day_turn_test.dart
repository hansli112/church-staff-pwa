import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// A day's page turns to the meeting before or after: ‹ › over it, or a
// swipe across it, a day with no meeting too (core/design/swipe_pager.dart
// does the turning). Back in 安排服事, the month of the day turned to. The
// tests start on Thursday 1 October 2026.

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

String path(WidgetTester tester) => GoRouter.of(tester.element(find.byType(Scaffold).last)).state.uri.path;

/// The day named over the page.
Finder named(String day) => find.text(day);

void main() {
  testWidgets('‹ › turn to the meeting after and before, named over the page', (tester) async {
    await pumpApp(tester, seededChurch(as: pastor));
    await go(tester, '/rosters/sunday/2026-10-04');
    expect(named('10月4日 週日'), findsOneWidget);
    await tester.tap(find.byTooltip('下一次聚會'));
    await settle(tester);
    expect(named('10月11日 週日'), findsOneWidget);
    expect(named('10月4日 週日'), findsNothing);
    await tester.tap(find.byTooltip('上一次聚會'));
    await settle(tester);
    expect(named('10月4日 週日'), findsOneWidget);
    await tester.tap(find.byTooltip('上一次聚會'));
    await settle(tester);
    expect(named('9月27日 週日'), findsOneWidget, reason: 'on back to a day gone by');
  });

  testWidgets('a swipe across the duties turns the page, and does not take a duty off', (tester) async {
    final b = seededChurch(as: pastor);
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-04');
    await tester.fling(find.text('司琴').first, const Offset(-200, 0), 1500);
    await settle(tester);
    expect(named('10月11日 週日'), findsOneWidget);
    expect(find.text('移除'), findsNothing);
    expect(b.rosters['grace']!['2026-10-04_sunday']?.duties.map((d) => d.role) ?? ['司會', '司琴', '招待'], [
      '司會',
      '司琴',
      '招待',
    ]);
    await tester.fling(find.text('司會').first, const Offset(200, 0), 1500);
    await settle(tester);
    expect(named('10月4日 週日'), findsOneWidget);
  });

  testWidgets('a day with no meeting is turned to like any other, and on past it', (tester) async {
    final b = seededChurch(as: pastor);
    b.rosters['grace']!['2026-10-11_sunday'] = Roster(type: 'sunday', day: Day(2026, 10, 11), noService: true);
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-04');
    await tester.tap(find.byTooltip('下一次聚會'));
    await settle(tester);
    expect(named('10月11日 週日'), findsOneWidget);
    expect(find.text('沒有聚會'), findsOneWidget);
    expect(find.text('恢復聚會'), findsOneWidget);
    await tester.tap(find.byTooltip('下一次聚會'));
    await settle(tester);
    expect(named('10月18日 週日'), findsOneWidget);
  });

  testWidgets('gone to another day by its link, that day', (tester) async {
    await pumpApp(tester, seededChurch(as: pastor));
    await go(tester, '/rosters/sunday/2026-10-11');
    await go(tester, '/rosters/sunday/2026-10-04');
    expect(named('10月4日 週日'), findsOneWidget);
  });

  testWidgets('back in 安排服事, the month of the day turned to', (tester) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/rosters/plan/sunday');
    expect(find.text('2026年10月'), findsOneWidget);
    await tester.tap(
      find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '打開 10月25日 週日'),
    );
    await settle(tester);
    expect(path(tester), '/rosters/sunday/2026-10-25');
    await tester.tap(find.byTooltip('下一次聚會'));
    await settle(tester);
    expect(named('11月1日 週日'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(path(tester), '/rosters/plan/sunday');
    expect(find.text('2026年11月'), findsOneWidget);
  });
}
