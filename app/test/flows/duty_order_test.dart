import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

/// 這天自己的服事項目順序 (2026-12-10): a day's duties dragged into another
/// order on its page, just that day, over the service's order.

/// Holds [role]'s row and drags it [rows] rows (up when negative).
Future<void> dragDuty(WidgetTester tester, String role, int rows) async {
  final row = find
      .ancestor(of: find.text(role).first, matching: find.byType(ReorderableDelayedDragStartListener))
      .first;
  final height = tester.getSize(row).height;
  final gesture = await tester.startGesture(tester.getCenter(row));
  await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
  await gesture.moveBy(Offset(0, rows.sign * 20.0));
  await tester.pump(const Duration(milliseconds: 100));
  await gesture.moveBy(Offset(0, height * (rows + rows.sign * 0.8)));
  await tester.pump(const Duration(milliseconds: 500));
  await gesture.up();
  await settle(tester);
}

Future<void> go(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await settle(tester);
}

Roster day(MemoryBackend b, int d) => b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, d))]!;

List<String> shownRoles(WidgetTester tester) {
  final rows = find.byType(ReorderableDelayedDragStartListener).evaluate().toList();
  return [
    for (final r in rows)
      for (final role in const ['司會', '司琴', '招待'])
        if (find.descendant(of: find.byWidget(r.widget), matching: find.text(role)).evaluate().isNotEmpty) role,
  ];
}

void main() {
  testWidgets('holding a duty and dragging it saves that day\'s order, says so with 復原; the service is untouched', (
    tester,
  ) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-11');
    expect(shownRoles(tester), ['司會', '司琴', '招待']);
    expect(find.text('還原成聚會的順序'), findsNothing, reason: "the service's order, nothing to put back");

    await dragDuty(tester, '招待', -2);

    expect(day(b, 11).dutyOrder, ['招待', '司會', '司琴']);
    expect(shownRoles(tester), ['招待', '司會', '司琴']);
    expect(find.text('已調整這天的順序'), findsOneWidget);
    expect(b.services['grace']!.byId('sunday')!.duties, ['司會', '司琴', '招待']);
    expect(day(b, 4).dutyOrder, isEmpty, reason: 'only that day');
    expect(find.text('還原成聚會的順序'), findsOneWidget);

    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(day(b, 11).dutyOrder, isEmpty);
    expect(shownRoles(tester), ['司會', '司琴', '招待']);
    expect(find.text('還原成聚會的順序'), findsNothing);
  });

  testWidgets('a duty dropped where it was changes nothing, and says nothing', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-11');
    final row = find
        .ancestor(of: find.text('司琴').first, matching: find.byType(ReorderableDelayedDragStartListener))
        .first;
    final height = tester.getSize(row).height;
    final gesture = await tester.startGesture(tester.getCenter(row));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    await gesture.moveBy(Offset(0, height * 1.2));
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.moveBy(Offset(0, -height * 1.2));
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await settle(tester);

    expect(shownRoles(tester), ['司會', '司琴', '招待']);
    expect(day(b, 11).dutyOrder, isEmpty);
    expect(find.text('已調整這天的順序'), findsNothing);
  });

  testWidgets('還原成聚會的順序 puts it back at once, without asking; 復原 takes it back', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-11');
    await dragDuty(tester, '招待', -2);

    await tester.tap(find.text('還原成聚會的順序'));
    await settle(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(day(b, 11).dutyOrder, isEmpty);
    expect(shownRoles(tester), ['司會', '司琴', '招待']);
    expect(find.text('已還原這天的順序'), findsOneWidget);
    expect(find.text('還原成聚會的順序'), findsNothing);

    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(day(b, 11).dutyOrder, ['招待', '司會', '司琴']);
    expect(find.text('還原成聚會的順序'), findsOneWidget);
  });

  testWidgets("dragged back to the service's order, the day follows the service again", (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-11');
    await dragDuty(tester, '招待', -2);
    await dragDuty(tester, '招待', 2);

    expect(day(b, 11).dutyOrder, isEmpty);
    expect(find.text('還原成聚會的順序'), findsNothing);
  });

  testWidgets('a day nobody saved is saved by the drag; 復原 takes it away again', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-18');
    expect(b.rosters['grace']!.containsKey(Roster.idFor('sunday', Day(2026, 10, 18))), isFalse);

    await dragDuty(tester, '司會', 1);
    final saved = b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))]!;
    expect(saved.dutyOrder, ['司琴', '司會', '招待']);
    expect(saved.duties.map((d) => d.role), ['司會', '司琴', '招待'], reason: 'the duties themselves as they were');

    await tester.tap(find.text('復原'));
    await settle(tester);
    expect(b.rosters['grace']!.containsKey(Roster.idFor('sunday', Day(2026, 10, 18))), isFalse);
  });

  testWidgets('a duty added to the day afterwards comes last; one taken off is simply gone', (tester) async {
    final b = seededChurch();
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-11');
    await dragDuty(tester, '招待', -2);

    final saved = day(b, 11);
    b.rosters['grace']![saved.id] = saved.copyWith(
      duties: [
        for (final d in saved.duties)
          if (d.role != '司琴') d,
        const Duty(role: '音控'),
      ],
    );
    b.notify();
    await settle(tester);
    expect(find.text('音控'), findsOneWidget);
    expect(find.text('司琴'), findsNothing);
    final roles = <String>[
      for (final r in find.byType(ReorderableDelayedDragStartListener).evaluate())
        for (final role in const ['招待', '司會', '音控'])
          if (find.descendant(of: find.byWidget(r.widget), matching: find.text(role)).evaluate().isNotEmpty) role,
    ];
    expect(roles, ['招待', '司會', '音控']);
  });

  testWidgets("a duty's 負責人 sees the duties but cannot drag them, nor put an order back", (tester) async {
    final lead = staffHao.withIdentities(const [DutyLead('sunday', '司琴')]);
    final b = seededChurch(as: lead, extra: [lead]);
    final saved = day(b, 11);
    b.rosters['grace']![saved.id] = saved.copyWith(dutyOrder: const ['招待', '司會', '司琴']);
    b.notify();
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-11');

    expect(find.byType(ReorderableDelayedDragStartListener), findsNothing);
    expect(find.text('還原成聚會的順序'), findsNothing);
  });

  testWidgets('who may not change the day sees the day\'s order, and cannot drag it', (tester) async {
    final b = seededChurch(as: staffMei);
    final saved = day(b, 11);
    b.rosters['grace']![saved.id] = saved.copyWith(dutyOrder: const ['招待', '司會', '司琴']);
    b.notify();
    await pumpApp(tester, b);
    await go(tester, '/rosters/sunday/2026-10-11');

    expect(find.byType(ReorderableDelayedDragStartListener), findsNothing);
    expect(find.text('還原成聚會的順序'), findsNothing);
    expect(tester.getTopLeft(find.text('招待').first).dy < tester.getTopLeft(find.text('司會').first).dy, isTrue);
  });

  testWidgets("a day with its own order does not change 安排服事's table", (tester) async {
    final b = seededChurch();
    final saved = day(b, 11);
    b.rosters['grace']![saved.id] = saved.copyWith(dutyOrder: const ['招待', '司會', '司琴']);
    b.notify();
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    final heads = ['司會', '司琴', '招待'];
    final xs = [for (final h in heads) tester.getTopLeft(find.text(h).first).dx];
    expect(xs[0] < xs[1] && xs[1] < xs[2], isTrue, reason: 'columns in the service\'s order');
  });
}
