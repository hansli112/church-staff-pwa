import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/event_roster.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

// 安排服事's ⋯ 每人排了幾次. Today is Thursday 1 October 2026; the seeded
// Sundays: 10/4 林同工 司會, 李美玉 司琴 and 招待, 陳志豪 招待; 10/11
// 王牧師 司會, 李美玉 招待.

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

/// [seededChurch], 王牧師 also on 青年崇拜 the three Saturdays after 10/11
/// (four weeks in a row with it), 陳志豪 on a November event.
MemoryBackend church() {
  final b = seededChurch();
  for (final d in [17, 24, 31]) {
    b.rosters['grace']![Roster.idFor('youth', Day(2026, 10, d))] = Roster(
      type: 'youth',
      day: Day(2026, 10, d),
      duties: const [
        Duty(role: '司會', people: ['王牧師'], uids: {'王牧師': 'pastor'}),
      ],
    );
  }
  final lunch = CalendarEvent(
    id: 'lunch',
    title: '感恩餐會',
    start: DateTime(2026, 11, 14, 12),
    end: DateTime(2026, 11, 14, 14),
  );
  b.calendarEvents['grace'] = [lunch];
  b.rosters['grace']![Roster.idForEvent('lunch')] = eventRoster(
    lunch,
    duties: const [
      Duty(role: '招待', people: ['陳志豪'], uids: {'陳志豪': 'hao'}),
    ],
  ).copyWith(saved: true);
  b.notify();
  return b;
}

Future<void> open(WidgetTester tester) async {
  await go(tester, '/rosters/plan/sunday');
  await tester.tap(find.byIcon(Symbols.more_horiz_rounded));
  await settle(tester);
  await tester.tap(find.text('每人排了幾次'));
  await settle(tester);
}

/// The list on the sheet.
final list = find.ancestor(of: find.text('所有聚會和活動'), matching: find.byType(ListSection));

/// [name] on the sheet, not on the table behind it.
Finder person(String name) => find.descendant(of: list, matching: find.text(name));

/// The row of [name] on the sheet.
Finder row(String name) => find.ancestor(of: person(name), matching: find.byType(InkWell)).first;

void main() {
  testWidgets('⋯ 每人排了幾次: days each serves across services and events, most first; '
      'a line only for weeks in a row or two duties a day', (tester) async {
    await pumpApp(tester, church());
    await open(tester);

    for (final month in ['10月', '11月', '12月', '10–12月']) {
      expect(find.text(month), findsOneWidget, reason: month);
    }
    expect(find.text('所有聚會和活動'), findsOneWidget);
    // The three months together, at first.
    final names = ['王牧師', '李美玉', '陳志豪', '林同工'];
    final ys = [for (final n in names) tester.getTopLeft(person(n)).dy];
    expect(ys, [...ys]..sort(), reason: 'most days first, then most duties: 4; 2 with 3 duties; 2; 1');
    expect(find.descendant(of: row('王牧師'), matching: find.text('4 天')), findsOneWidget);
    expect(find.descendant(of: row('王牧師'), matching: find.text('連續 4 週')), findsOneWidget);
    expect(find.descendant(of: row('李美玉'), matching: find.text('2 天')), findsOneWidget);
    expect(find.descendant(of: row('李美玉'), matching: find.text('3 項，有 1 天排兩項')), findsOneWidget);
    expect(
      find.descendant(of: row('陳志豪'), matching: find.text('2 天')),
      findsOneWidget,
      reason: "the November event's day too",
    );
    expect(find.descendant(of: row('林同工'), matching: find.text('1 天')), findsOneWidget);
    expect(
      find.descendant(of: row('林同工'), matching: find.byType(Text)),
      findsNWidgets(2),
      reason: 'nothing more to say: the name and the days',
    );

    await tester.tap(find.text('11月'));
    await settle(tester);
    expect(find.descendant(of: row('陳志豪'), matching: find.text('1 天')), findsOneWidget);
    expect(person('王牧師'), findsNothing);

    await tester.tap(find.text('12月'));
    await settle(tester);
    expect(find.text('還沒有人排'), findsOneWidget);

    await tester.tap(find.text('完成').last);
    await settle(tester);
    expect(find.text('所有聚會和活動'), findsNothing);
  });

  testWidgets('at 390 wide, a three-character name stays whole beside its line and days', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final b = church();
    // 李美玉 on two duties every Sunday of October: weeks in a row and two a day.
    for (final d in [18, 25]) {
      b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, d))] = Roster(
        type: 'sunday',
        day: Day(2026, 10, d),
        duties: const [
          Duty(role: '司琴', people: ['李美玉'], uids: {'李美玉': 'mei'}),
          Duty(role: '招待', people: ['李美玉'], uids: {'李美玉': 'mei'}),
        ],
      );
    }
    b.notify();
    await pumpApp(tester, b);
    await open(tester);

    // Kept from breaking mid-word with word joiners where it wraps.
    final line = find.descendant(
      of: row('李美玉'),
      matching: find.byWidgetPredicate((w) => w is Text && w.data?.replaceAll('\u2060', '') == '連續 4 週，7 項，有 3 天排兩項'),
    );
    expect(line, findsOneWidget);
    for (final text in [person('李美玉'), line, find.descendant(of: row('李美玉'), matching: find.text('4 天'))]) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: text, matching: find.byType(RichText)).first,
      );
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(tester.getRect(text).right, lessThanOrEqualTo(390));
    }
    expect(
      tester.getRect(person('李美玉')).right,
      lessThan(tester.getRect(find.descendant(of: row('李美玉'), matching: find.text('4 天'))).left),
    );
  });
}
