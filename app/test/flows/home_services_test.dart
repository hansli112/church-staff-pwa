import 'package:flutter_test/flutter_test.dart';
import 'package:martha/data/memory/memory_backend.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';

import '../support/harness.dart';
import '../support/seed.dart';

/// [staffMei] on a Sunday [day], 招待.
void serveOn(MemoryBackend b, Day day) {
  b.rosters['grace']![Roster.idFor('sunday', day)] = Roster(
    type: 'sunday',
    day: day,
    duties: const [
      Duty(role: '招待', people: ['李美玉'], uids: {'李美玉': 'mei'}),
    ],
  );
}

void main() {
  group('首頁 我接下來的服事 (2026-12-06)', () {
    testWidgets('shows five, with 查看全部 to every one, by month, from today on', (tester) async {
      final b = seededChurch(as: staffMei);
      // The seed has Oct 4 and Oct 11; five more makes seven.
      for (final day in [Day(2026, 10, 18), Day(2026, 10, 25), Day(2026, 11, 1), Day(2026, 11, 8), Day(2026, 12, 6)]) {
        serveOn(b, day);
      }
      await pumpApp(tester, b);
      expect(findDay('10月4日'), findsOneWidget);
      expect(findDay('11月1日'), findsOneWidget);
      expect(findDay('11月8日'), findsNothing, reason: 'the sixth is past the five');
      expect(find.text('查看全部'), findsOneWidget);

      await tester.tap(find.text('查看全部'));
      await settle(tester);
      expect(find.text('全部服事'), findsOneWidget);
      expect(findDay('12月6日'), findsOneWidget, reason: 'no limit on weeks');
      expect(findDay('11月8日'), findsOneWidget);
      expect(find.text('2026年10月'), findsOneWidget);
      expect(find.text('2026年11月'), findsOneWidget);
      expect(find.text('2026年12月'), findsOneWidget);
    });

    testWidgets('five or fewer have no 查看全部', (tester) async {
      final b = seededChurch(as: staffMei);
      for (final day in [Day(2026, 10, 18), Day(2026, 10, 25), Day(2026, 11, 1)]) {
        serveOn(b, day);
      }
      await pumpApp(tester, b);
      expect(findDay('11月1日'), findsOneWidget);
      expect(find.text('查看全部'), findsNothing);
    });

    testWidgets('an event of mine in 我接下來的服事 is left out of 近期活動', (tester) async {
      final b = seededChurch(as: staffMei);
      b.connectCalendar('grace', calendarName: '教會行事曆');
      b.calendarEvents['grace'] = [
        CalendarEvent(id: 'camp', title: '秋季退修會', start: DateTime(2026, 10, 9), end: DateTime(2026, 10, 9, 12)),
      ];
      b.rosters['grace']!['ev_camp'] = Roster(
        type: '',
        day: Day(2026, 10, 9),
        duties: const [
          Duty(role: '報到', people: ['李美玉'], uids: {'李美玉': 'mei'}),
        ],
        forEvent: RosterEvent(eventId: 'camp', title: '秋季退修會', lastDay: Day(2026, 10, 9)),
      );
      await pumpApp(tester, b);
      expect(find.text('秋季退修會'), findsOneWidget, reason: 'once, among 我接下來的服事');
      expect(find.text('近期活動'), findsNothing, reason: 'nothing else is left to list');
    });

    testWidgets('an event of mine already under way is still in 全部服事', (tester) async {
      final b = seededChurch(as: staffMei);
      for (final day in [Day(2026, 10, 18), Day(2026, 10, 25), Day(2026, 11, 1), Day(2026, 11, 8), Day(2026, 12, 6)]) {
        serveOn(b, day);
      }
      // Began yesterday, ends tomorrow: 首頁 lists it first.
      b.rosters['grace']!['ev_camp'] = Roster(
        type: '',
        day: Day(2026, 9, 30),
        duties: const [
          Duty(role: '報到', people: ['李美玉'], uids: {'李美玉': 'mei'}),
        ],
        forEvent: RosterEvent(eventId: 'camp', title: '秋季退修會', lastDay: Day(2026, 10, 2)),
      );
      await pumpApp(tester, b);
      expect(find.text('秋季退修會'), findsOneWidget);
      await tester.tap(find.text('查看全部'));
      await settle(tester);
      expect(find.text('秋季退修會'), findsOneWidget, reason: 'the same days 首頁 lists, and the rest');
      expect(find.text('2026年9月'), findsNothing, reason: 'under way is on today, in this month');
    });
  });

  testWidgets('首頁 近期活動 shows four of six, with no 查看全部 (2026-12-13)', (tester) async {
    final b = seededChurch(as: staffMei);
    b.connectCalendar('grace', calendarName: '教會行事曆');
    b.calendarEvents['grace'] = [
      for (var i = 1; i <= 6; i++)
        CalendarEvent(
          id: 'e$i',
          title: '活動$i',
          start: DateTime(2026, 10, 1 + i, 19),
          end: DateTime(2026, 10, 1 + i, 20),
        ),
    ];
    await pumpApp(tester, b);
    for (final n in [1, 2, 3, 4]) {
      expect(find.text('活動$n'), findsOneWidget);
    }
    expect(find.text('活動5'), findsNothing);
    expect(find.text('活動6'), findsNothing);
    expect(find.text('查看全部'), findsNothing);
  });
}
