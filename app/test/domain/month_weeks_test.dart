import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/holidays.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/month_weeks.dart';

CalendarEvent allDay(String title, Day from, Day to) => CalendarEvent(
  title: title,
  start: DateTime(from.year, from.month, from.day),
  end: DateTime(to.year, to.month, to.day + 1),
  allDay: true,
);

CalendarEvent at(String title, Day day, int hour) => CalendarEvent(
  title: title,
  start: DateTime(day.year, day.month, day.day, hour),
  end: DateTime(day.year, day.month, day.day, hour + 1),
);

void main() {
  final october = Day(2026, 10, 1); // a Thursday

  test('weeks start on the given weekday and cover the whole month', () {
    final sunday = monthWeeks(const [], month: october, firstWeekday: 0, lanes: 2);
    expect(sunday.map((w) => w.start.key), ['2026-09-27', '2026-10-04', '2026-10-11', '2026-10-18', '2026-10-25']);
    final monday = monthWeeks(const [], month: october, firstWeekday: 1, lanes: 2);
    expect(monday.first.start.key, '2026-09-28');
    expect(monday.last.start.key, '2026-10-26');
  });

  test('an event over a weekend breaks into a bar per week, each saying it goes on', () {
    final weeks = monthWeeks(
      [allDay('營會', Day(2026, 10, 9), Day(2026, 10, 12))],
      month: october,
      firstWeekday: 0,
      lanes: 2,
    );
    final first = weeks[1].bars.single;
    expect((first.from, first.to, first.continuesBefore, first.continuesAfter), (5, 6, false, true));
    final second = weeks[2].bars.single;
    expect((second.from, second.to, second.continuesBefore, second.continuesAfter), (0, 1, true, false));
  });

  test('bars stay inside the month', () {
    final weeks = monthWeeks(
      [allDay('退修會', Day(2026, 9, 29), Day(2026, 10, 2))],
      month: october,
      firstWeekday: 0,
      lanes: 2,
    );
    final bar = weeks.first.bars.single;
    expect((bar.from, bar.to, bar.continuesBefore), (4, 5, true));
  });

  test('a day with more events than lanes keeps its last lane for the count', () {
    final d = Day(2026, 10, 14);
    final weeks = monthWeeks(
      [at('早禱', d, 6), at('同工會', d, 19), allDay('特會', d, d.addDays(2)), at('詩班', d, 20)],
      month: october,
      firstWeekday: 0,
      lanes: 2,
    );
    final week = weeks[2];
    expect({for (final b in week.bars) b.event.title: b.lane}, {'特會': 0});
    expect(week.hidden, {3: 3});
  });

  test('a lane freed in the middle of the week is used again', () {
    final weeks = monthWeeks(
      [
        allDay('A', Day(2026, 10, 11), Day(2026, 10, 12)),
        allDay('B', Day(2026, 10, 11), Day(2026, 10, 11)),
        allDay('C', Day(2026, 10, 13), Day(2026, 10, 14)),
      ],
      month: october,
      firstWeekday: 0,
      lanes: 2,
    );
    expect({for (final b in weeks[2].bars) b.event.title: b.lane}, {'A': 0, 'B': 1, 'C': 0});
    expect(weeks[2].hasHidden, isFalse);
  });

  test('an event with no lane for all its days is drawn where there is room, and counted only where there is none', () {
    final weeks = monthWeeks(
      [
        allDay('A', Day(2026, 10, 11), Day(2026, 10, 12)),
        allDay('B', Day(2026, 10, 11), Day(2026, 10, 12)),
        allDay('C', Day(2026, 10, 12), Day(2026, 10, 14)),
      ],
      month: october,
      firstWeekday: 0,
      lanes: 2,
    );
    final bars = {for (final b in weeks[2].bars) b.event.title: (b.from, b.to, b.lane)};
    expect(bars, {'A': (0, 1, 0), 'B': (0, 0, 1), 'C': (2, 3, 0)});
    expect(weeks[2].bars.singleWhere((b) => b.event.title == 'C').continuesBefore, isTrue);
    expect(weeks[2].hidden, {1: 2});
  });

  test('with no lanes every day an event is on counts it', () {
    final weeks = monthWeeks(
      [allDay('營會', Day(2026, 10, 9), Day(2026, 10, 12)), at('同工會', Day(2026, 10, 10), 19)],
      month: october,
      firstWeekday: 0,
      lanes: 0,
    );
    expect(weeks[1].bars, isEmpty);
    expect(weeks[1].hidden, {5: 1, 6: 2});
    expect(weeks[2].hidden, {0: 1, 1: 1});
  });

  group('holidays', () {
    final october27 = Day(2027, 10, 1); // a Friday
    final holidays = holidaysWithin(
      october27.firstOfMonth,
      october27.lastOfMonth,
      country: HolidayCountry.tw,
      feasts: true,
    );

    test('share the events lanes, first, taking only their own days', () {
      final weeks = monthWeeks(
        [at('受洗典禮', Day(2027, 10, 10), 10), at('詩班練唱', Day(2027, 10, 13), 13)],
        holidays: holidays,
        month: october27,
        firstWeekday: 0,
        lanes: 3,
      );
      // 10/10–16: 國慶日 (col 0), 國慶日補假 and 贖罪日 (col 1), 住棚節 from col 6.
      final week = weeks[2];
      final bars = {for (final b in week.holidayBars) b.holiday: (b.from, b.to, b.lane)};
      expect(bars.values.toSet(), {(0, 0, 0), (1, 1, 0), (1, 1, 1), (6, 6, 0)});
      // 受洗典禮 is under 國慶日; 詩班練唱 on 10/13 has no holiday, so lane 0.
      final lanes = {for (final b in week.bars) b.event.title: b.lane};
      expect(lanes, {'受洗典禮': 1, '詩班練唱': 0});
      expect(week.hidden, isEmpty);
    });

    test('a holiday takes a lane from the day, and what is left over counts in 「+N」', () {
      final weeks = monthWeeks(
        [
          for (final t in ['甲', '乙', '丙', '丁']) at(t, Day(2027, 10, 10), 10),
          at('他日', Day(2027, 10, 12), 10),
        ],
        holidays: holidays,
        month: october27,
        firstWeekday: 0,
        lanes: 2,
      );
      final week = weeks[2];
      // 10/10: 國慶日 on lane 0, lane 1 kept for 「+N」: none of the 4 events is drawn.
      expect(week.bars.where((b) => b.from == 0), isEmpty);
      expect(week.hidden[0], 4);
      // 10/12: no holiday, the lone event is on lane 0.
      expect(week.bars.singleWhere((b) => b.event.title == '他日').lane, 0);
      expect(week.hidden.containsKey(2), isFalse);
    });

    test('a holiday day with room left puts events under it', () {
      final weeks = monthWeeks(
        [at('甲', Day(2027, 10, 10), 10), at('乙', Day(2027, 10, 10), 11)],
        holidays: holidays,
        month: october27,
        firstWeekday: 0,
        lanes: 3,
      );
      final week = weeks[2];
      expect({for (final b in week.bars) b.event.title: b.lane}, {'甲': 1, '乙': 2});
      expect(week.hidden, isEmpty);
    });

    test('a seven-day holiday is one bar on lane 0 for those days alone', () {
      final weeks = monthWeeks(
        [at('音控訓練', Day(2027, 10, 23), 10)],
        holidays: holidays,
        month: october27,
        firstWeekday: 0,
        lanes: 2,
      );
      // 10/17–23: 住棚節 carries on from the week before, over 10/17–22.
      final tabernacles = weeks[3].holidayBars.single;
      expect((tabernacles.from, tabernacles.to, tabernacles.lane, tabernacles.continuesBefore), (0, 5, 0, true));
      // 10/23 (col 6) is past it: its event is on lane 0.
      final training = weeks[3].bars.single;
      expect((training.from, training.lane), (6, 0));
    });

    test('two holidays on a day take lanes 0 and 1; with an event too and no room, 「+N」 counts what is not drawn', () {
      // 10/11: 國慶日補假 and 贖罪日.
      final one = monthWeeks(
        [at('甲', Day(2027, 10, 11), 10)],
        holidays: holidays,
        month: october27,
        firstWeekday: 0,
        lanes: 3,
      )[2];
      expect({for (final b in one.holidayBars.where((b) => b.from == 1)) b.lane}, {0, 1});
      expect(one.bars.single.lane, 2);
      expect(one.hidden, isEmpty);

      final tight = monthWeeks(
        [at('甲', Day(2027, 10, 11), 10)],
        holidays: holidays,
        month: october27,
        firstWeekday: 0,
        lanes: 2,
      )[2];
      // Three on a day, two lanes: the last lane is 「+N」, so the first holiday
      // alone is drawn; the second holiday and the event are counted.
      expect({for (final b in tight.holidayBars.where((b) => b.from == 1)) b.lane}, {0});
      expect(tight.bars, isEmpty);
      expect(tight.hidden, {1: 2});

      final bare = monthWeeks(const [], holidays: holidays, month: october27, firstWeekday: 0, lanes: 2)[2];
      expect({for (final b in bare.holidayBars.where((b) => b.from == 1)) b.lane}, {0, 1});
      expect(bare.hidden, isEmpty);
    });

    test('a month without any has no holiday bars', () {
      final weeks = monthWeeks(const [], month: october27, firstWeekday: 0, lanes: 2);
      expect(weeks.every((w) => w.holidayBars.isEmpty), isTrue);
    });
  });
}
