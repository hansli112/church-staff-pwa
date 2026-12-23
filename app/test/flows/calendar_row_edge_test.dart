import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:martha/core/design/components.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/features/calendar/calendar_screen.dart';
import 'package:martha/features/calendar/month_grid.dart';

import '../support/calendar.dart';
import '../support/harness.dart';
import '../support/seed.dart';
import 'calendar_screen_test.dart' show agendaEvent, monthDay, openCalendar;

/// What the calendar's list shows first: below the card that stays, if one
/// does. No row of it, nor a week of the grid that scrolls with it, is cut
/// in two there.
void expectWholeRowOnTop(WidgetTester tester, String reason) {
  final list = find.byType(CustomScrollView);
  var top = tester.getTopLeft(list).dy;
  final card = find.descendant(of: list, matching: find.byType(PinnedHeaderSliver));
  final rows = find.descendant(of: list, matching: find.byWidgetPredicate(isCalendarRow));
  final inCard = find.descendant(of: card, matching: find.byType(ListRow)).evaluate().toSet();
  if (inCard.isNotEmpty) {
    top = tester.getBottomLeft(find.descendant(of: card, matching: find.byType(ColoredBox)).first).dy;
  }
  for (final element in rows.evaluate()) {
    if (inCard.contains(element)) continue;
    final box = element.renderObject! as RenderBox;
    final y = box.localToGlobal(Offset.zero).dy;
    expect(
      y < top - 0.5 && y + box.size.height > top + 0.5,
      isFalse,
      reason: '$reason: cut, $y..${y + box.size.height} at $top',
    );
  }
}

/// [title]'s row is all on screen, not cut by the list's bottom edge.
void expectRowInView(WidgetTester tester, String title, String reason) {
  final list = tester.getRect(find.byType(CustomScrollView));
  final row = tester.getRect(find.ancestor(of: agendaEvent(title), matching: find.byType(ListRow)));
  expect(row.top, greaterThanOrEqualTo(list.top - 0.5), reason: '$reason: $row in $list');
  expect(row.bottom, lessThanOrEqualTo(list.bottom + 0.5), reason: '$reason: $row in $list');
}

double scrolled(WidgetTester tester) => tester
    .state<ScrollableState>(find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)))
    .position
    .pixels;

CalendarEvent meeting(int day, [String? title]) => CalendarEvent(
  id: '$day',
  title: title ?? '活動$day',
  start: DateTime(2027, 3, day, 19),
  end: DateTime(2027, 3, day, 20),
);

/// 3/8, as in the picture of #245: 和平紀念日補假 on 3/1 is past.
DateTime march8() => DateTime.utc(2027, 3, 8, 2);

final short = [meeting(12, '同工會'), meeting(28, '復活節愛宴')];
final long = [for (var day = 1; day <= 30; day++) meeting(day)];

/// Taps [day] in the grid, scrolled back to first where the list took it.
Future<void> tapDay(WidgetTester tester, int day) async {
  final list = find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable));
  tester.state<ScrollableState>(list).position.jumpTo(0);
  await settle(tester);
  await tester.ensureVisible(monthDay(day));
  await settle(tester);
  await tester.tap(monthDay(day));
  await settle(tester);
}

Future<void> resize(WidgetTester tester, double height) async {
  tester.view.physicalSize = Size(390 * 3, height * 3);
  await settle(tester);
}

void main() {
  for (final textScale in [1.0, 1.3]) {
    for (final card in [true, false]) {
      for (final (length, events) in [('short', short), ('long', long)]) {
        testWidgets('opening this month leaves a whole row on top: $textScale, card $card, $length', (tester) async {
          // The admin is asked to connect Google's calendar.
          final b = seededChurch(as: card ? pastor : staffMei, clock: march8);
          if (!card) b.connectCalendar('grace', calendarName: '教會行事曆');
          b.calendarEvents['grace'] = events;
          await pumpApp(tester, b, textScale: textScale);
          await resize(tester, 844);
          await openCalendar(tester);
          // In larger words it is below the grid, not built yet.
          if (textScale == 1) expect(find.text('連接 Google 日曆'), card ? findsOneWidget : findsNothing);
          // Phones of many heights: the list ends at another place on each.
          // A long list reaches today at any of them: one is enough.
          for (final height in length == 'long' ? [844.0] : [700.0, 736.0, 772.0, 844.0, 916.0]) {
            await resize(tester, height);
            await swipeMonth(tester, 1);
            await settle(tester);
            await swipeMonth(tester, -1);
            await settle(tester);
            expectWholeRowOnTop(tester, '$height tall');
            // In larger words the card scrolls with the rows, and the month
            // opens at its top.
            if (card && textScale > 1.15) expect(scrolled(tester), 0, reason: '$height tall');
          }
        });
      }
    }

    testWidgets('a day picked leaves a whole row on top: $textScale', (tester) async {
      final b = seededChurch(clock: march8);
      b.calendarEvents['grace'] = short;
      await pumpApp(tester, b, textScale: textScale);
      await openCalendar(tester);
      // Short enough that the grid scrolls with the rows.
      for (final height in [480.0, 540.0, 600.0, 660.0]) {
        await resize(tester, height);
        await tapDay(tester, 12);
        expectWholeRowOnTop(tester, '$height tall');
        expectRowInView(tester, '同工會', '$height tall');
        // The same day again: the whole month.
        await tapDay(tester, 12);
      }
    });
  }

  testWidgets('today last in the month: its row is all in view, under the card', (tester) async {
    // The pastor is asked to connect Google's calendar.
    final b = seededChurch(clock: march8);
    b.calendarEvents['grace'] = [for (var day = 1; day <= 8; day++) meeting(day)];
    await pumpApp(tester, b);
    await resize(tester, 844);
    await openCalendar(tester);
    for (final height in [736.0, 772.0, 808.0, 844.0, 868.0]) {
      await resize(tester, height);
      await swipeMonth(tester, 1);
      await settle(tester);
      await swipeMonth(tester, -1);
      await settle(tester);
      expectWholeRowOnTop(tester, '$height tall');
      expectRowInView(tester, '活動8', '$height tall');
    }
  });

  testWidgets("a day picked at the list's end: its event is all in view", (tester) async {
    final b = seededChurch(clock: march8);
    b.calendarEvents['grace'] = short;
    await pumpApp(tester, b, textScale: 1.3);
    await openCalendar(tester);
    // A phone on its side, or nearly: the grid scrolls with the rows.
    for (var height = 360.0; height <= 480; height += 20) {
      await resize(tester, height);
      await tapDay(tester, 12);
      expectWholeRowOnTop(tester, '$height tall');
      expectRowInView(tester, '同工會', '$height tall');
      await tapDay(tester, 12);
    }
  });

  testWidgets('a list that all but fits is not scrolled', (tester) async {
    final b = seededChurch(clock: march8);
    b.calendarEvents['grace'] = short;
    await pumpApp(tester, b);
    await openCalendar(tester);
    expect(agendaEvent('同工會').hitTestable(), findsOneWidget);
    expect(find.text('和平紀念日補假').hitTestable(), findsOneWidget);
    expect(find.byType(MonthGrid), findsOneWidget);
  });
}
