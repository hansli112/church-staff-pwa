import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/data/memory/demo_data.dart';
import 'package:martha/features/calendar/month_grid.dart';
import 'package:martha/features/shell/shell.dart';

import '../support/calendar.dart';
import '../support/harness.dart';
import '../support/seed.dart';

// The iPhone's 減少動態效果 (#340): Flutter reports it as reduceMotion alone,
// not as disableAnimations, and the app is still for either. The tests start
// on Thursday 1 October 2026.

const reduceMotion = FakeAccessibilityFeatures(reduceMotion: true);

Future<void> openCalendar(WidgetTester tester) async {
  await pumpApp(tester, seededChurch()..connectCalendar('grace', calendarName: '教會行事曆'));
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/calendar');
  await settle(tester);
}

/// A finger on the month grid moved left past half way, and still down.
Future<TestGesture> holdDragged(WidgetTester tester) async {
  final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  final gesture = await tester.startGesture(tester.getCenter(find.byType(MonthGrid).first));
  for (var i = 0; i < 10; i++) {
    await gesture.moveBy(Offset(-width * 0.06, 0), timeStamp: Duration(milliseconds: 100 * (i + 1)));
    await tester.pump(const Duration(milliseconds: 100));
  }
  return gesture;
}

/// What the page the four tabs are on is wrapped in, half way in.
Widget halfWayIn(WidgetTester tester) {
  final shell = tester.element(find.byType(AppShell));
  final page = ModalRoute.of(shell)!.settings as CustomTransitionPage<void>;
  return page.transitionsBuilder(
    shell,
    const AlwaysStoppedAnimation(0.5),
    const AlwaysStoppedAnimation(0),
    const SizedBox(),
  );
}

void main() {
  testWidgets('with iOS 減少動態效果 on, a swipe changes the month at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = reduceMotion;
    await openCalendar(tester);
    final gesture = await holdDragged(tester);
    expect(find.byType(MonthGrid), findsOneWidget, reason: 'nothing follows the finger');
    expect(tester.getTopLeft(find.byType(MonthGrid)).dx, 0);
    await gesture.up();
    await tester.pump();
    expect(calendarMonth('11月 2026'), findsOneWidget);
    expect(find.byType(MonthGrid), findsOneWidget, reason: 'no slide');
    expect(find.text('31'), findsNothing);
  });

  testWidgets('with iOS 減少動態效果 on, the app is there without fading in', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = reduceMotion;
    await pumpApp(tester, demoBackend(clock: testClock));
    expect(halfWayIn(tester), isNot(isA<FadeTransition>()));
  });

  testWidgets('a sheet over the app is still too', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = reduceMotion;
    await pumpApp(tester, demoBackend(clock: testClock));
    late bool still;
    unawaited(
      showModalBottomSheet<void>(
        context: tester.element(find.byType(AppShell)),
        useRootNavigator: true,
        builder: (context) {
          still = MediaQuery.disableAnimationsOf(context);
          return const SizedBox(height: 100);
        },
      ),
    );
    await settle(tester);
    expect(still, isTrue);
  });

  testWidgets('減少動態效果 turned on, then off, with the app open', (tester) async {
    await openCalendar(tester);
    expect(halfWayIn(tester), isA<FadeTransition>());

    tester.platformDispatcher.accessibilityFeaturesTestValue = reduceMotion;
    await tester.pump();
    expect(halfWayIn(tester), isNot(isA<FadeTransition>()));
    var gesture = await holdDragged(tester);
    expect(find.byType(MonthGrid), findsOneWidget, reason: 'nothing follows the finger');
    await gesture.up();
    await settle(tester);
    expect(calendarMonth('11月 2026'), findsOneWidget);

    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
    await tester.pump();
    gesture = await holdDragged(tester);
    expect(find.byType(MonthGrid), findsNWidgets(2), reason: 'the next month comes in beside it again');
    await gesture.up();
    await settle(tester);
    expect(calendarMonth('12月 2026'), findsOneWidget);
  });
}
