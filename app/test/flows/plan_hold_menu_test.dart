// 安排服事: a name held and let go without moving opens its menu (換人,
// 移出名單); dragged to another cell it trades as before.
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/staff.dart';
import 'package:martha/state/duty_pick.dart';
import 'package:martha/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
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

class _NoRights extends DutyPicking {
  _NoRights(super.ref);

  @override
  DutyRights rightsOn(Roster roster, String duty) => const DutyRights();
}

class _Flag extends Notifier<bool> {
  @override
  bool build() => false;
  void set() => state = true;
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
    expect(find.text('從招待名單移除'), findsOneWidget);
    expect(peopleOn(b, 4, '招待'), ['陳志豪', '李美玉'], reason: 'nothing changed yet');
  });

  testWidgets('移出名單: off the duty list, still on the day, said with 復原', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester);
    final gesture = await hold(tester, nameIn('招待', 4, '陳志豪'));
    await gesture.up();
    await settle(tester);
    await tester.tap(find.text('從招待名單移除'));
    await settle(tester);
    expect(findShown('已從招待名單移除陳志豪'), findsOneWidget);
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
    await openPickerMenu(tester);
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

  testWidgets('a name not on the duty’s list: 換人 only', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester);
    final gesture = await hold(tester, nameIn('司會', 11, '王牧師'));
    await gesture.up();
    await settle(tester);
    expect(find.text('換人'), findsOneWidget);
    expect(find.text('從司會名單移除'), findsNothing);
  });

  testWidgets('no right on the duty list: 換人 only, and no 移出名單 for the screen reader either', (tester) async {
    final b = seededChurch();
    final handle = tester.ensureSemantics();
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      accessibleNavigation: true,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, b, overrides: [dutyPickingProvider.overrideWith(_NoRights.new)]);
    await go(tester);
    final actions = tester
        .getSemantics(cell('招待', 4))
        .getSemanticsData()
        .customSemanticsActionIds!
        .map((id) => CustomSemanticsAction.getAction(id)!.label);
    expect(actions, contains('換人'));
    expect(actions.where((a) => (a ?? '').contains('名單移除')), isEmpty);
    final gesture = await hold(tester, nameIn('招待', 4, '陳志豪'));
    await gesture.up();
    await settle(tester);
    expect(find.text('換人'), findsOneWidget);
    expect(find.text('從招待名單移除'), findsNothing);
    handle.dispose();
  });

  // A 負責人 only sees the cells of their own duty in 安排服事, so the no-right
  // case above is made with an override; this is the same person with the right.
  testWidgets('a 負責人 on their own duty: 移出名單 is there', (tester) async {
    final lead = staffHao.withIdentities(const [DutyLead('sunday', '司琴')]);
    final b = seededChurch(as: lead, extra: [lead]);
    await pumpApp(tester, b);
    await go(tester);
    final gesture = await hold(tester, nameIn('司琴', 4, '李美玉'));
    await gesture.up();
    await settle(tester);
    expect(find.text('從司琴名單移除'), findsOneWidget);
  });

  testWidgets('staff not loaded when it is let go: nothing thrown', (tester) async {
    final b = seededChurch();
    final unloaded = _Flag();
    final flag = NotifierProvider<_Flag, bool>(() => unloaded);
    await pumpApp(
      tester,
      b,
      overrides: [
        staffProvider.overrideWith((ref) {
          if (ref.watch(flag)) return const AsyncLoading<Staff>();
          return ref.watch(membersProvider).whenData((m) => Staff(m));
        }),
      ],
    );
    await go(tester);
    final gesture = await hold(tester, nameIn('招待', 4, '陳志豪'));
    unloaded.set();
    await gesture.up();
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('換人'), findsOneWidget);
    expect(find.text('從招待名單移除'), findsNothing, reason: 'no list to take anyone off yet');
  });

  testWidgets('screen reader: the cell has 換人 and 把…從名單移除 for each name', (tester) async {
    final b = seededChurch();
    final handle = tester.ensureSemantics();
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      accessibleNavigation: true,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, b);
    await go(tester);
    final actions = tester
        .getSemantics(cell('招待', 4))
        .getSemanticsData()
        .customSemanticsActionIds!
        .map(
          (id) => CustomSemanticsAction.getAction(id)!.label,
        );
    expect(actions, containsAll(['換人', '把陳志豪從招待名單移除', '把李美玉從招待名單移除']));
    handle.dispose();
  });
}
