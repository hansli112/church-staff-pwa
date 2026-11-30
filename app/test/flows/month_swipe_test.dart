import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/features/calendar/month_grid.dart';

import '../support/calendar.dart';
import '../support/harness.dart';
import '../support/seed.dart';

// Turning a month, or a week (core/design/swipe_pager.dart): the page
// follows the finger, as on Google's calendar; let go short of half way it
// goes back, past half it turns. ‹ › slide the same way. With 減少動態效果
// on, it changes at once. The tests start on Thursday 1 October 2026.

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

Future<void> openCalendar(WidgetTester tester) async {
  await pumpApp(tester, seededChurch()..connectCalendar('grace', calendarName: '教會行事曆'));
  await go(tester, '/calendar');
}

/// A finger on the month grid moved [dx] slowly, over a second: no flick.
Future<TestGesture> holdDragged(WidgetTester tester, double dx) async {
  final gesture = await tester.startGesture(tester.getCenter(find.byType(MonthGrid)));
  for (var i = 0; i < 10; i++) {
    await gesture.moveBy(Offset(dx / 10, 0), timeStamp: Duration(milliseconds: 100 * (i + 1)));
    await tester.pump(const Duration(milliseconds: 100));
  }
  return gesture;
}

double screenWidth(WidgetTester tester) => tester.view.physicalSize.width / tester.view.devicePixelRatio;

/// October's month grid, wherever it stands; the 31st is October's alone.
Finder octoberGrid() => find.ancestor(of: find.text('31'), matching: find.byType(MonthGrid));

void main() {
  testWidgets('the month follows the finger, and let go past half way, turns', (tester) async {
    await openCalendar(tester);
    final gesture = await holdDragged(tester, -screenWidth(tester) * 0.6);
    expect(find.byType(MonthGrid), findsNWidgets(2), reason: 'November comes in beside October');
    expect(tester.getTopLeft(octoberGrid()).dx, lessThan(-screenWidth(tester) * 0.5), reason: 'under the finger');
    expect(calendarMonth('10月 2026'), findsOneWidget, reason: 'not turned while held');
    await gesture.up();
    await tester.pump();
    expect(calendarMonth('11月 2026'), findsOneWidget, reason: 'the title as it is let go');
    await settle(tester);
    expect(find.byType(MonthGrid), findsOneWidget);
    expect(tester.getTopLeft(find.byType(MonthGrid)).dx, 0);
    expect(find.text('31'), findsNothing, reason: 'November has 30 days');
  });

  testWidgets('let go short of half way, the month goes back', (tester) async {
    await openCalendar(tester);
    final gesture = await holdDragged(tester, screenWidth(tester) * 0.3);
    expect(find.byType(MonthGrid), findsNWidgets(2), reason: 'September comes in from the left');
    expect(tester.getTopLeft(octoberGrid()).dx, greaterThan(screenWidth(tester) * 0.2));
    await gesture.up();
    await settle(tester);
    expect(calendarMonth('10月 2026'), findsOneWidget);
    expect(find.byType(MonthGrid), findsOneWidget);
    expect(tester.getTopLeft(octoberGrid()).dx, 0);
  });

  testWidgets('a flick turns the month, however short', (tester) async {
    await openCalendar(tester);
    await tester.fling(find.byType(MonthGrid), const Offset(-60, 0), 1500);
    await settle(tester);
    expect(calendarMonth('11月 2026'), findsOneWidget);
  });

  testWidgets('‹ › slide the month the same way, and settle on it', (tester) async {
    await pumpApp(tester, seededChurch());
    await go(tester, '/me/unavailable');
    final october = tester.getTopLeft(find.text('15')).dx;
    await tester.tap(find.byTooltip('下個月'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('2026年11月'), findsOneWidget, reason: 'the month named at once');
    final fifteens = [for (final e in find.text('15').evaluate()) tester.getTopLeft(find.byWidget(e.widget)).dx]
      ..sort();
    expect(fifteens, hasLength(2), reason: 'October going out, November coming in');
    expect(fifteens.first, lessThan(october), reason: 'October moves off to the left');
    await settle(tester);
    expect(find.text('15'), findsOneWidget);
    expect(tester.getTopLeft(find.text('15')).dx, inInclusiveRange(0, screenWidth(tester)), reason: 'at rest');
    expect(find.text('31'), findsNothing, reason: 'November shows');

    await tester.tap(find.byTooltip('上個月'));
    await settle(tester);
    expect(find.text('2026年10月'), findsOneWidget);
    expect(find.text('31'), findsOneWidget);
  });

  testWidgets('with 減少動態效果 on, the month changes at once, by a swipe or ‹ ›', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    await openCalendar(tester);
    final gesture = await holdDragged(tester, -screenWidth(tester) * 0.6);
    expect(find.byType(MonthGrid), findsOneWidget, reason: 'nothing follows the finger');
    expect(tester.getTopLeft(find.byType(MonthGrid)).dx, 0);
    await gesture.up();
    await tester.pump();
    expect(calendarMonth('11月 2026'), findsOneWidget);
    expect(find.byType(MonthGrid), findsOneWidget, reason: 'no slide');
    expect(find.text('31'), findsNothing);

    await go(tester, '/me/unavailable');
    await tester.tap(find.byTooltip('下個月'));
    await tester.pump();
    expect(find.text('15'), findsOneWidget, reason: 'no slide');
    expect(find.text('31'), findsNothing, reason: 'November at once');
  });
}
