// 安排服事's own 和別週交換 and dragging (#169): a trade that would put
// someone on a day they marked as one they cannot serve is not offered.
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

/// The cell of [role] on [month]/[date] (2026).
Finder cell(String role, int date, {int month = 10}) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == '$role, $month月$date日 週日',
);

Finder shownOn(String role, int date, String name) => find.descendant(of: cell(role, date), matching: find.text(name));

UnavailableDays off(int month, int day, {String note = ''}) =>
    const UnavailableDays().add(Day(2026, month, day), Day(2026, month, day), note: note);

/// How faded [role] on [date] is: 1 for not at all.
double fadeOf(WidgetTester tester, String role, int date) => tester
    .widgetList<FadeTransition>(find.descendant(of: cell(role, date), matching: find.byType(FadeTransition)))
    .first
    .opacity
    .value;

Future<TestGesture> hold(WidgetTester tester, Finder from, Finder over) async {
  final gesture = await tester.startGesture(tester.getCenter(from));
  await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
  await gesture.moveTo(tester.getCenter(over));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  return gesture;
}

Future<void> openSwap(WidgetTester tester, Finder from) async {
  await tester.tap(from);
  await settle(tester);
  await tester.tap(find.text('和別週交換'));
  await settle(tester);
}

Future<void> go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(path);
  await settle(tester);
}

Future<void> finish(WidgetTester tester) async {
  await tester.tap(find.text('完成'));
  await settle(tester);
}

void main() {
  testWidgets('和別週交換: a week either of them cannot serve is grey, says who and which day, last, and does nothing', (
    tester,
  ) async {
    final b = seededChurch();
    // 王牧師 (on the 11th) cannot the 4th; 林同工 (on the 4th) cannot the 18th.
    b.unavailable['grace'] = {'pastor': off(10, 4, note: '開會'), 'editor': off(10, 18)};
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await openSwap(tester, cell('司會', 4));
    expect(find.text('和誰交換司會？'), findsOneWidget);
    expect(findShown('王牧師 10月4日不行：開會'), findsOneWidget);
    expect(findShown('林同工 10月18日不行'), findsOneWidget);
    // In date order, those that cannot go after the rest.
    final days = [
      for (final d in ['10月11日 週日', '10月18日 週日', '10月25日 週日']) (d, tester.getTopLeft(find.text(d).last).dy),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    expect(days.map((d) => d.$1), ['10月25日 週日', '10月11日 週日', '10月18日 週日']);

    await tester.tap(find.text('10月11日 週日').last);
    await settle(tester);
    expect(find.text('和誰交換司會？'), findsOneWidget, reason: 'not taken: still open');
    expect(findShownContaining('已交換'), findsNothing);

    await tester.tap(find.text('10月25日 週日').last);
    await settle(tester);
    expect(shownOn('司會', 25, '林同工'), findsOneWidget);
  });

  testWidgets('和別週交換 of one of several: the same, for the one picked', (tester) async {
    final b = seededChurch();
    b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))] = Roster(
      type: 'sunday',
      day: Day(2026, 10, 18),
      duties: const [
        Duty(role: '司會'),
        Duty(role: '司琴'),
        Duty(role: '招待', people: ['王牧師', '林同工'], uids: {'王牧師': 'pastor', '林同工': 'editor'}),
      ],
    );
    b.unavailable['grace'] = {'pastor': off(10, 4)};
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await openSwap(tester, cell('招待', 4));
    await tester.tap(find.text('陳志豪').last);
    await settle(tester);
    expect(findShown('王牧師 10月4日不行'), findsOneWidget);
    await tester.tap(find.text('王牧師').last);
    await settle(tester);
    expect(findShownContaining('已交換'), findsNothing);
    await tester.tap(find.text('林同工').last);
    await settle(tester);
    expect(findShown('已交換「陳志豪」和「林同工」'), findsOneWidget);
  });

  testWidgets('dragged onto someone who cannot serve the day it leaves: faded while held, says so, back where it was', (
    tester,
  ) async {
    final b = seededChurch();
    b.unavailable['grace'] = {'pastor': off(10, 4, note: '開會')};
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    final gesture = await hold(tester, cell('司會', 4), cell('司會', 11));
    expect(fadeOf(tester, '司會', 11), lessThan(1), reason: 'faded like any day it cannot go to');
    expect(fadeOf(tester, '司會', 18), 1);
    expect(find.text('王牧師 10月4日不行：開會'), findsOneWidget, reason: 'said under the finger');
    await gesture.up();
    await settle(tester);
    expect(findShown('王牧師 10月4日不行，沒有交換'), findsOneWidget);
    expect(shownOn('司會', 4, '林同工'), findsOneWidget);
    expect(shownOn('司會', 11, '王牧師'), findsOneWidget);
    expect(find.text('王牧師 10月4日不行：開會'), findsNothing, reason: 'gone once let go');
    await finish(tester);
    expect(peopleOn(b, 4, '司會'), ['林同工']);
  });

  testWidgets('dragged onto a cell of two: only the one who cannot serve stops it', (tester) async {
    final b = seededChurch();
    b.rosters['grace']![Roster.idFor('sunday', Day(2026, 10, 18))] = Roster(
      type: 'sunday',
      day: Day(2026, 10, 18),
      duties: const [
        Duty(role: '司會'),
        Duty(role: '司琴'),
        Duty(role: '招待', people: ['王牧師', '林同工'], uids: {'王牧師': 'pastor', '林同工': 'editor'}),
      ],
    );
    b.unavailable['grace'] = {'pastor': off(10, 4)};
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    final gesture = await hold(tester, shownOn('招待', 4, '陳志豪'), shownOn('招待', 18, '王牧師'));
    expect(fadeOf(tester, '招待', 18), 1, reason: '林同工 there can trade');
    expect(find.text('王牧師 10月4日不行'), findsOneWidget);
    await gesture.moveTo(tester.getCenter(shownOn('招待', 18, '林同工')));
    await tester.pump();
    expect(find.text('王牧師 10月4日不行'), findsNothing);
    await gesture.moveTo(tester.getCenter(shownOn('招待', 18, '王牧師')));
    await tester.pump();
    await gesture.up();
    await settle(tester);
    expect(findShown('王牧師 10月4日不行，沒有交換'), findsOneWidget);
    expect(shownOn('招待', 4, '陳志豪'), findsOneWidget);

    final again = await hold(tester, shownOn('招待', 4, '陳志豪'), shownOn('招待', 18, '林同工'));
    await again.up();
    await settle(tester);
    expect(findShown('已交換「陳志豪」和「林同工」'), findsOneWidget);
  });

  testWidgets('390 wide, five Sundays, three-character names: who and which day said whole beside the date', (
    tester,
  ) async {
    final b = seededChurch();
    b.setServices('grace', [
      sundayService.copyWith(duties: ['司會', '司琴', '招待', '音控', '投影']),
      youthService,
    ]);
    for (final (date, name, uid) in [(1, '李美玉', 'mei'), (8, '陳志豪', 'hao'), (15, '林同工', 'editor')]) {
      b.rosters['grace']![Roster.idFor('sunday', Day(2026, 11, date))] = Roster(
        type: 'sunday',
        day: Day(2026, 11, date),
        duties: [
          Duty(role: '司會', people: [name], uids: {name: uid}),
        ],
      );
    }
    b.unavailable['grace'] = {'mei': off(11, 8, note: '回高雄')};
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpApp(tester, b);
    await go(tester, '/rosters/plan/sunday');
    await tester.tap(find.byTooltip('下個月'));
    await settle(tester);
    await openSwap(tester, cell('司會', 8, month: 11));
    final said = findShown('李美玉 11月8日不行：回高雄');
    expect(said, findsOneWidget);
    final text = tester.renderObject<RenderParagraph>(find.descendant(of: said, matching: find.byType(RichText)).first);
    expect(text.didExceedMaxLines, isFalse);
    expect(tester.getRect(said).right, lessThanOrEqualTo(390));
    final date = find.text('11月1日 週日').last;
    expect(tester.getRect(date).right, lessThanOrEqualTo(390));
    expect(tester.getRect(said).overlaps(tester.getRect(date)), isFalse, reason: 'not over the date');
    final name = tester.renderObject<RenderParagraph>(
      find.descendant(of: findShown('李美玉').last, matching: find.byType(RichText)).first,
    );
    expect(name.didExceedMaxLines, isFalse);
  });
}
