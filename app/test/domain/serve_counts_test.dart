import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/serve_counts.dart';
import 'package:martha/domain/serving_around.dart' show longRunWeeks;

// 排了幾次: who serves how many days in the months picked, across
// every service and event. Sundays of January 2027: 3, 10, 17, 24, 31.

Duty on(String role, Map<String, String> people) => Duty(
  role: role,
  people: people.keys.toList(),
  uids: {
    for (final e in people.entries)
      if (e.value.isNotEmpty) e.key: e.value,
  },
);

Roster sunday(Day day, List<Duty> duties, {String type = 'sunday', bool noService = false}) =>
    Roster(type: type, day: day, duties: duties, noService: noService);

Roster event(String id, Day day, List<Duty> duties) => Roster(
  type: '',
  day: day,
  duties: duties,
  forEvent: RosterEvent(eventId: id, title: '退修會', lastDay: day.addDays(2)),
);

final jan = Day(2027, 1, 1);
final mar = Day(2027, 3, 1);

/// The church's services: each type the tests arrange in.
final services = ServiceSettings(
  services: [
    for (final id in ['sunday', 'youth', 'prayer']) Service(id: id, name: id, weekdays: const [7]),
  ],
  ids: const ['sunday', 'youth', 'prayer', 'old'],
);

List<ServeCount> january(List<Roster> rosters) => serveCounts(rosters, services: services, from: jan, to: jan);

void main() {
  test('days each serves, most first; ones not serving are not listed', () {
    final counts = january([
      sunday(Day(2027, 1, 3), [
        on('司會', {'林豪佳': 'lin'}),
        on('司琴', {'陳志玲': 'chen'}),
      ]),
      sunday(Day(2027, 1, 10), [
        on('司會', {'林豪佳': 'lin'}),
      ]),
      sunday(Day(2027, 1, 17), [
        on('司會', {'林豪佳': 'lin'}),
        on('司琴', {'陳志玲': 'chen'}),
      ]),
      sunday(Day(2027, 1, 24), [
        on('司會', {'趙怡思': 'zhao'}),
      ]),
    ]);
    expect([for (final c in counts) (c.name, c.days)], [('林豪佳', 3), ('陳志玲', 2), ('趙怡思', 1)]);
  });

  test('a day is counted once however many duties on it: how many it holds, and the days with two or more', () {
    final counts = january([
      // 會前禱告 and 奉獻教導 together, as one person usually does them.
      sunday(Day(2027, 1, 3), [
        on('會前禱告', {'林豪佳': 'lin'}),
        on('奉獻教導', {'林豪佳': 'lin'}),
      ]),
      // Two services the same day.
      sunday(Day(2027, 1, 10), [
        on('司會', {'林豪佳': 'lin'}),
      ]),
      sunday(Day(2027, 1, 10), [
        on('司會', {'林豪佳': 'lin'}),
      ], type: 'youth'),
      sunday(Day(2027, 1, 17), [
        on('司會', {'林豪佳': 'lin'}),
      ]),
    ]);
    final lin = counts.single;
    expect(lin.days, 3);
    expect(lin.duties, 5);
    expect(lin.twiceDays, 2);
    expect(lin.mostADay, 2);
  });

  test('three duties a day says so (mostADay)', () {
    final lin = january([
      sunday(Day(2027, 1, 3), [
        on('會前禱告', {'林豪佳': 'lin'}),
        on('奉獻教導', {'林豪佳': 'lin'}),
        on('司會', {'林豪佳': 'lin'}),
      ]),
    ]).single;
    expect((lin.duties, lin.twiceDays, lin.mostADay), (3, 1, 3));
  });

  test("an event's roster counts on its first day, with the services'", () {
    final lin = january([
      sunday(Day(2027, 1, 3), [
        on('司會', {'林豪佳': 'lin'}),
      ]),
      event('retreat', Day(2027, 1, 8), [
        on('司琴', {'林豪佳': 'lin'}),
      ]),
      event('lunch', Day(2027, 1, 3), [
        on('招待', {'林豪佳': 'lin'}),
      ]),
    ]).single;
    expect((lin.days, lin.duties, lin.twiceDays), (2, 3, 1));
  });

  test('only the months picked: from the first of [from] through the end of [to]', () {
    final rosters = [
      sunday(Day(2026, 12, 27), [
        on('司會', {'林豪佳': 'lin'}),
      ]),
      sunday(Day(2027, 1, 3), [
        on('司會', {'林豪佳': 'lin'}),
      ]),
      sunday(Day(2027, 2, 7), [
        on('司會', {'林豪佳': 'lin'}),
      ]),
      sunday(Day(2027, 3, 28), [
        on('司會', {'林豪佳': 'lin'}),
      ]),
      sunday(Day(2027, 4, 4), [
        on('司會', {'林豪佳': 'lin'}),
      ]),
    ];
    expect(serveCounts(rosters, services: services, from: jan, to: jan).single.days, 1);
    expect(serveCounts(rosters, services: services, from: jan, to: mar).single.days, 3);
  });

  test('by account, under the name last shown; a name typed in by itself; a 小組 is not a person', () {
    final counts = january([
      sunday(Day(2027, 1, 3), [
        on('司會', {'林豪佳': 'lin'}),
        on('司琴', {'吳宗翰': ''}),
      ]),
      // Renamed since.
      sunday(Day(2027, 1, 10), [
        on('司會', {'林豪家': 'lin'}),
        on('司琴', {'吳宗翰': ''}),
      ]),
      sunday(Day(2027, 1, 17), [
        const Duty(role: '招待', people: ['喜樂小組'], groups: {'喜樂小組': 'g1'}),
      ]),
    ]);
    expect([for (final c in counts) (c.name, c.days)], [('林豪家', 2), ('吳宗翰', 2)]);
  });

  test('a day with no meeting counts nothing', () {
    final counts = january([
      sunday(Day(2027, 1, 3), [
        on('司會', {'林豪佳': 'lin'}),
      ], noService: true),
    ]);
    expect(counts, isEmpty);
  });

  group('weeks in a row', () {
    List<Roster> sundays(List<int> dates, {String name = '趙怡思', String uid = 'zhao'}) => [
      for (final d in dates)
        sunday(Day(2027, 1, d), [
          on('司會', {name: uid}),
        ]),
    ];

    test('the longest run of weeks, each with a day served', () {
      expect(january(sundays([3, 10, 24, 31])).single.weeks, 2);
      expect(january(sundays([3, 10, 17, 24, 31])).single.weeks, 5);
    });

    test('a weekday and the Sunday after it are one week; days in a week count it once', () {
      final counts = january([
        ...sundays([3]),
        // 禱告會 on Wednesday, then Sunday: Monday to Sunday is one week.
        sunday(Day(2027, 1, 6), [
          on('領禱', {'趙怡思': 'zhao'}),
        ], type: 'prayer'),
        ...sundays([10, 17]),
      ]);
      expect(counts.single.weeks, 3);
    });

    test('notable from $longRunWeeks weeks on', () {
      expect(january(sundays([3, 10, 17])).single.longRun, isFalse);
      expect(january(sundays([3, 10, 17, 24])).single.longRun, isTrue);
    });
  });

  test('ties by more duties, then as first seen', () {
    final counts = january([
      sunday(Day(2027, 1, 3), [
        on('司會', {'沈豪文': 'shen'}),
        on('司琴', {'陳志玲': 'chen'}),
        on('招待', {'陳志玲': 'chen'}),
      ]),
      sunday(Day(2027, 1, 10), [
        on('司會', {'沈豪文': 'shen'}),
        on('司琴', {'周志玲': 'zhou'}),
      ]),
      sunday(Day(2027, 1, 17), [
        on('司會', {'周志玲': 'zhou'}),
        on('司琴', {'陳志玲': 'chen'}),
      ]),
    ]);
    // Each two days; 陳志玲 three duties.
    expect([for (final c in counts) c.name], ['陳志玲', '沈豪文', '周志玲']);
  });

  test("a deleted service's days count nothing: its rosters stay saved, out of sight (#121)", () {
    final counts = january([
      sunday(Day(2027, 1, 3), [
        on('司會', {'林豪佳': 'lin'}),
      ]),
      sunday(Day(2027, 1, 3), [
        on('司會', {'林豪佳': 'lin'}),
        on('事由', {'生日': ''}),
      ], type: 'old'),
      event('e1', Day(2027, 1, 9), [
        on('司琴', {'陳志玲': 'chen'}),
      ]),
    ]);
    expect([for (final c in counts) (c.name, c.days, c.duties)], [('林豪佳', 1, 1), ('陳志玲', 1, 1)]);
  });

  test('a 待定 cell (先空著) is nobody serving', () {
    final counts = january([
      sunday(Day(2027, 1, 3), [
        on('司會', {'林豪佳': 'lin'}),
        const Duty(role: '司琴', people: [], undecided: true),
      ]),
    ]);
    expect([for (final c in counts) (c.name, c.days, c.duties)], [('林豪佳', 1, 1)]);
  });

  group('the months to pick', () {
    final today = Day(2026, 12, 1);

    test('the month shown and the two after it', () {
      expect(serveCountMonths(Day(2027, 1, 1), today: today), [Day(2027, 1, 1), Day(2027, 2, 1), Day(2027, 3, 1)]);
    });

    test('a month gone by shown: from this month', () {
      expect(serveCountMonths(Day(2026, 10, 1), today: today), [Day(2026, 12, 1), Day(2027, 1, 1), Day(2027, 2, 1)]);
    });
  });
}
