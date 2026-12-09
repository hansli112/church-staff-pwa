// 安排服事: a name held and let go without moving opens its menu (換人,
// 移出名單); dragged to another cell it trades as before.
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/harness.dart';
import '../support/seed.dart';

Finder cell(String role, int date) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == '$role, 10月$date日 週日',
);

Finder nameIn(String role, int date, String name) => find.descendant(of: cell(role, date), matching: find.text(name));

Future<void> go(WidgetTester tester) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/rosters/plan/sunday');
  await settle(tester);
}

Future<TestGesture> hold(WidgetTester tester, Finder name) async {
  final gesture = await tester.startGesture(tester.getCenter(name));
  await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
  return gesture;
}

void main() {
  testWidgets('held and let go where it is: 換人 and 移出名單', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester);
    final gesture = await hold(tester, nameIn('招待', 4, '陳志豪'));
    expect(find.text('換人'), findsNothing, reason: 'not before it is let go');
    await gesture.up();
    await settle(tester);
    expect(find.text('換人'), findsOneWidget);
    expect(find.text('移出名單'), findsOneWidget);
    expect(peopleOn(b, 4, '招待'), ['陳志豪', '李美玉'], reason: 'nothing changed yet');
  });

  testWidgets('移出名單: off the duty list, still on the day, said with 復原', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester);
    final gesture = await hold(tester, nameIn('招待', 4, '陳志豪'));
    await gesture.up();
    await settle(tester);
    await tester.tap(find.text('移出名單'));
    await settle(tester);
    expect(findShown('已把陳志豪移出招待名單'), findsOneWidget);
    expect(b.members['grace']!['hao']!.zones.expand((z) => z.duties), isNot(contains('招待')));
    expect(nameIn('招待', 4, '陳志豪'), findsOneWidget, reason: 'still on that day');
    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(b.members['grace']!['hao']!.zones.expand((z) => z.duties), contains('招待'));
  });

  testWidgets('換人: the picker of that cell', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester);
    final gesture = await hold(tester, nameIn('司會', 4, '林同工'));
    await gesture.up();
    await settle(tester);
    await tester.tap(find.text('換人'));
    await settle(tester);
    expect(find.text('王牧師'), findsWidgets);
    expect(find.text('先空著'), findsOneWidget);
  });

  testWidgets('dragged to another cell: trades, no menu', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester);
    final gesture = await hold(tester, nameIn('司會', 4, '林同工'));
    await gesture.moveTo(tester.getCenter(cell('司會', 11)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.up();
    await settle(tester);
    expect(find.text('換人'), findsNothing);
    expect(nameIn('司會', 4, '王牧師'), findsOneWidget);
    expect(nameIn('司會', 11, '林同工'), findsOneWidget);
  });
}
