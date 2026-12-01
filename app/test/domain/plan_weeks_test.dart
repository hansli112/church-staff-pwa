import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/plan_weeks.dart';
import 'package:martha/domain/roster_edit.dart';
import 'package:martha/domain/serving_around.dart';

const sunday = Service(id: 'sunday', name: '主日崇拜', weekdays: [DateTime.sunday], duties: ['司會', '司琴', '招待']);

Roster day(int month, int date, List<Duty> duties, {String type = 'sunday'}) =>
    Roster(type: type, day: Day(2026, month, date), duties: duties);

void main() {
  group('安排服事 (#90)', () {
    test('columns: the template’s duties I arrange, then others the days have', () {
      final days = [
        day(10, 4, const [Duty(role: '司琴'), Duty(role: '敬拜')]),
      ];
      expect(planDuties(sunday, days, const Arranges.all()), ['司會', '司琴', '招待', '敬拜']);
      expect(planDuties(sunday, days, const Arranges.only({'司琴', '敬拜'})), ['司琴', '敬拜']);
    });

    test(
      '空格: the cells I arrange from today on with nobody, by day then column; 待定, 沒有聚會, a duty off the day are none',
      () {
        const mei = ['李美玉'];
        final days = [
          day(12, 6, const [Duty(role: '司琴'), Duty(role: '招待')]),
          day(12, 13, const [Duty(role: '司琴', people: mei), Duty(role: '招待'), Duty(role: '司會')]),
          day(12, 20, const [Duty(role: '司琴', undecided: true), Duty(role: '招待', people: mei)]),
          day(12, 27, const [Duty(role: '司琴')]).copyWith(noService: true),
        ];
        List<String> gaps(Arranges a) => [
          for (final g in emptyCells(days, ['司會', '司琴', '招待'], a, today: Day(2026, 12, 10)))
            '${g.day.day.day} ${g.role}',
        ];
        expect(gaps(const Arranges.all()), ['13 司會', '13 招待']);
        expect(gaps(const Arranges.only({'司琴'})), isEmpty);
        expect(monthArranged([days[2]], const Arranges.all()), isTrue, reason: '待定 is arranged');
      },
    );

    test('空格 by day: how many under each date, none for a day with none', () {
      const mei = ['李美玉'];
      final days = [
        day(12, 6, const [Duty(role: '司琴'), Duty(role: '招待')]),
        day(12, 13, const [Duty(role: '司琴', people: mei), Duty(role: '招待'), Duty(role: '司會')]),
        day(12, 20, const [Duty(role: '司琴', undecided: true), Duty(role: '招待', people: mei)]),
        day(12, 27, const [Duty(role: '司琴')]),
      ];
      final byDay = emptyCellsByDay(days, ['司會', '司琴', '招待'], const Arranges.all(), today: Day(2026, 12, 10));
      expect(byDay, {Day(2026, 12, 13): 2, Day(2026, 12, 27): 1}, reason: '12/6 gone by; 12/20 待定 and filled');
      expect(
        emptyCellsByDay(days, ['司會', '司琴', '招待'], const Arranges.only({'司琴'}), today: Day(2026, 12, 10)),
        {Day(2026, 12, 27): 1},
      );
    });

    test('a month is 已排好 when every duty I arrange on each of its days has someone', () {
      const mei = ['李美玉'];
      final full = [
        day(12, 6, const [Duty(role: '司琴', people: mei), Duty(role: '招待', people: mei)]),
        day(12, 13, const [Duty(role: '司琴', people: mei)]),
      ];
      expect(monthArranged(full, const Arranges.all()), isTrue, reason: 'a duty taken off a day is not missing');
      final gap = [
        ...full,
        day(12, 20, const [Duty(role: '司琴'), Duty(role: '招待', people: mei)]),
      ];
      expect(monthArranged(gap, const Arranges.all()), isFalse);
      expect(monthArranged(gap, const Arranges.only({'招待'})), isTrue, reason: 'only the duties I arrange');
      expect(monthArranged(gap, const Arranges.only({'敬拜'})), isFalse, reason: 'none of mine: nothing arranged');
      expect(monthArranged(const [], const Arranges.all()), isFalse);
      final off = [
        ...full,
        day(12, 20, const [Duty(role: '司琴')]).copyWith(noService: true),
      ];
      expect(monthArranged(off, const Arranges.all()), isTrue, reason: 'a day with no meeting has nobody to arrange');
      expect(
        canSwapDuty('司琴', full.first, off.last),
        isFalse,
        reason: 'nobody is moved onto a day with no meeting',
      );
    });

    test('the days by month: every one on the weekday, and others saved, from today on', () {
      final months = planMonths(
        service: sunday,
        saved: [
          day(10, 14, const [Duty(role: '司琴')]),
        ],
        today: Day(2026, 10, 1),
        month: Day(2026, 10, 1),
        months: 2,
      );
      expect([for (final m in months) m.month], [Day(2026, 10, 1), Day(2026, 11, 1)]);
      // A saved Wednesday does not take its Sunday's place.
      expect([for (final d in months.first.days) d.day.day], [4, 11, 14, 18, 25]);
      expect(months.last.days.map((d) => d.day.day), [1, 8, 15, 22, 29]);
      expect(months.last.days.every((d) => !d.saved), isTrue);
    });

    test('a service on several weekdays has a row for each of them', () {
      const prayer = Service(id: 'prayer', name: '禱告會', weekdays: [DateTime.tuesday, DateTime.thursday]);
      final months = planMonths(
        service: prayer,
        saved: const [],
        today: Day(2026, 10, 20),
        month: Day(2026, 10, 1),
        months: 1,
      );
      expect([for (final d in months.single.days) d.day.day], [20, 22, 27, 29]);
    });

    test('a service every other week has its weeks only, a day saved off them kept', () {
      final prayer = Service(
        id: 'prayer',
        name: '禱告會',
        weekdays: const [DateTime.wednesday],
        every: 2,
        startsOn: Day(2026, 9, 30),
      );
      final months = planMonths(
        service: prayer,
        saved: [Roster(type: 'prayer', day: Day(2026, 11, 4))],
        today: Day(2026, 10, 1),
        month: Day(2026, 10, 1),
        months: 2,
      );
      expect([for (final d in months.first.days) d.day.day], [14, 28]);
      expect([for (final d in months.last.days) d.day.day], [4, 11, 25]);
    });

    test('a service on some weeks of each month has those only', () {
      const prayer = Service(id: 'prayer', name: '禱告會', weekdays: [DateTime.friday], monthWeeks: [1, 3]);
      final months = planMonths(
        service: prayer,
        saved: const [],
        today: Day(2026, 10, 1),
        month: Day(2026, 10, 1),
        months: 1,
      );
      expect([for (final d in months.single.days) d.day.day], [2, 16]);
    });

    test('across a year, and a month with no day left out', () {
      final months = planMonths(
        service: sunday,
        saved: const [],
        today: Day(2026, 12, 28),
        month: Day(2026, 12, 1),
        months: 2,
      );
      expect([for (final m in months) m.month], [Day(2027, 1, 1)], reason: 'December has no Sunday left');
      expect(months.single.days.first.day, Day(2027, 1, 3));
      expect(addMonths(Day(2026, 11, 1), 3), Day(2027, 2, 1));
    });

    test('‹ › step to the months with days', () {
      final months = [Day(2026, 10, 1), Day(2026, 11, 1), Day(2027, 1, 1)];
      expect(planMonthStep(months, Day(2026, 10, 1), 1), Day(2026, 11, 1));
      expect(planMonthStep(months, Day(2026, 11, 1), 1), Day(2027, 1, 1), reason: 'a month with no day passed over');
      expect(planMonthStep(months, Day(2026, 10, 1), -1), isNull, reason: 'nothing before the first');
      expect(planMonthStep(months, Day(2027, 1, 1), 1), isNull, reason: 'nor after the last');
    });

    test('the days gone by: those saved, from the month asked on; no draft before today', () {
      final months = planMonths(
        service: sunday,
        saved: [
          day(9, 13, const [Duty(role: '司琴')]),
          day(10, 4, const [Duty(role: '司琴')]),
          day(10, 7, const [Duty(role: '司琴')]),
        ],
        today: Day(2026, 10, 15),
        month: Day(2026, 9, 1),
        months: 2,
      );
      expect([for (final m in months) m.month], [Day(2026, 9, 1), Day(2026, 10, 1)], reason: 'a month gone by');
      expect([for (final d in months.first.days) d.day.day], [13], reason: 'only what was saved: no Sunday drafted');
      expect([for (final d in months.last.days) d.day.day], [4, 7, 18, 25], reason: 'the 11th, gone and unsaved, not');
    });

    test('opens at the first month with a day from today on: at the month’s end, the next; one picked kept', () {
      PlanMonth m(int month, List<int> dates) => (
        month: Day(2026, month, 1),
        days: [for (final d in dates) Roster(type: 'sunday', day: Day(2026, month, d))],
      );
      final months = [
        m(10, [4, 11]),
        m(11, [1, 29]),
        m(12, [6]),
      ];
      expect(planMonthShown(months, null, today: Day(2026, 11, 30)), Day(2026, 12, 1), reason: '11/29 gone by');
      expect(planMonthShown(months, null, today: Day(2026, 11, 29)), Day(2026, 11, 1), reason: 'a day left today');
      expect(planMonthShown(months, Day(2026, 10, 1), today: Day(2026, 11, 30)), Day(2026, 10, 1));
      expect(planMonthShown(months, Day(2026, 9, 1), today: Day(2026, 11, 30)), Day(2026, 12, 1), reason: 'not there');
      expect(
        planMonthShown(
          [
            m(10, [4]),
          ],
          null,
          today: Day(2026, 11, 30),
        ),
        Day(2026, 10, 1),
        reason: 'none ahead',
      );
      expect(planMonthShown(const [], null, today: Day(2026, 11, 30)), isNull);
    });

    test('‹ from the first month read goes to the one before it with a roster, months with none passed over', () {
      final months = [Day(2026, 10, 1), Day(2026, 11, 1)];
      expect(planMonthBack(months, Day(2026, 11, 1), earlier: Day(2026, 6, 1)), Day(2026, 10, 1));
      expect(
        planMonthBack(months, Day(2026, 10, 1), earlier: Day(2026, 6, 1)),
        Day(2026, 6, 1),
        reason: 'not read yet',
      );
      expect(planMonthBack(months, Day(2026, 10, 1), earlier: null), isNull, reason: 'nothing earlier');
    });

    test('a month’s columns its own: a month gone by only the duties its days had; one to come, the template too', () {
      final gone = [
        day(9, 6, const [Duty(role: '招待'), Duty(role: '敬拜')]),
        day(9, 13, const [Duty(role: '司會'), Duty(role: '舊項目')]),
      ];
      final today = Day(2026, 10, 15);
      expect(
        planMonthDuties(sunday, gone, const Arranges.all(), today: today),
        ['司會', '招待', '敬拜', '舊項目'],
        reason: 'the template’s order first; 司琴 none of its days had',
      );
      expect(planMonthDuties(sunday, gone, const Arranges.only({'招待', '舊項目'}), today: today), ['招待', '舊項目']);
      final half = [
        day(10, 4, const [Duty(role: '舊項目')]),
        Roster(type: 'sunday', day: Day(2026, 10, 18)),
      ];
      expect(
        planMonthDuties(sunday, half, const Arranges.all(), today: today),
        ['司會', '司琴', '招待', '舊項目'],
        reason: 'a day still to come: all the template, to arrange',
      );
    });

    test(
      'the fewer across: a duty a row when there are more duties shown than days in the month, else a day a row',
      () {
        expect(planDutyRows(duties: 6, days: 4), isTrue);
        expect(planDutyRows(duties: 5, days: 5), isFalse, reason: 'as many: a day a row, as before');
        expect(planDutyRows(duties: 2, days: 5), isFalse, reason: 'a 負責人 with two duties');
      },
    );

    test('the days’ columns: all of them across the room when they fit, else the last cut to show there are more', () {
      // An iPhone 390pt wide, the duties' names 64: five Sundays fit.
      final five = planColumns(room: 390 - 64, wanted: 64, count: 5);
      expect(five.fits, isTrue);
      expect(five.width, moreOrLessEquals(65.2));
      final four = planColumns(room: 326, wanted: 64, count: 4);
      expect(four.width, moreOrLessEquals(81.5), reason: 'fewer: wider, across the room');
      final wide = planColumns(room: 326, wanted: 100, count: 5);
      expect(wide.fits, isFalse);
      expect(wide.width, moreOrLessEquals(326 / 2.4), reason: 'two whole and four tenths of the third');
      expect(planColumns(room: 130, wanted: 100, count: 5).width, moreOrLessEquals(130 / 1.4), reason: 'one at least');
      expect(planColumns(room: 326, wanted: 64, count: 0).width, 0);
      final none = planColumns(room: -20, wanted: 64, count: 5);
      expect((none.width, none.fits), (64, false), reason: 'no room beside the names: as wanted, scrolled to');
    });

    test('a 事工’s duty the template lacks is a column once a day has it', () {
      final days = [
        day(10, 4, const [Duty(role: '司會'), Duty(role: '敬拜')]),
        day(10, 11, const [Duty(role: '敬拜')]),
      ];
      expect(planDuties(sunday, days, const Arranges.only({'敬拜', '鼓'})), ['敬拜']);
    });
  });

  group('what someone serves around a day (#90)', () {
    Duty on(String role, String name, String uid) => Duty(role: role, people: [name], uids: {name: uid});

    test('other days in its month anywhere, and what else on the day; the day itself not counted', () {
      final here = day(10, 11, [on('司琴', '美玉', 'mei')]);
      final retreat = Roster(
        type: '',
        day: Day(2026, 10, 10),
        duties: [on('招待', '美玉', 'mei')],
        forEvent: RosterEvent(eventId: 'x1', title: '退修會', lastDay: Day(2026, 10, 11)),
      );
      final around = servingAround(
        here,
        [
          here,
          day(10, 4, [on('司琴', '美玉', 'mei'), on('招待', '美玉', 'mei')]),
          day(10, 4, [on('司琴', '美玉', 'mei')]),
          day(11, 1, [on('司琴', '美玉', 'mei')]),
          day(10, 11, [on('司會', '美玉', 'mei'), on('司琴', '志豪', 'hao')], type: 'youth'),
          retreat,
        ],
        nameOf: (r) => r.forEvent?.title ?? (r.type == 'youth' ? '青年崇拜' : '主日崇拜'),
      );
      expect(around['mei']!.inMonth, 3, reason: 'the 4th once, youth on the 11th, the retreat');
      expect([for (final o in around['mei']!.sameDay) '${o.name} ${o.duties.join('、')}'], ['青年崇拜 司會', '退修會 招待']);
      expect(around['hao']!.inMonth, 1);
    });

    test('on the day itself: their duties there, not counted in the month', () {
      final here = day(10, 11, [on('司會', '美玉', 'mei'), on('司琴', '美玉', 'mei'), on('招待', '志豪', 'hao')]);
      final around = servingAround(here, [here], nameOf: (_) => '主日崇拜');
      expect(around['mei']!.here, ['司會', '司琴']);
      expect(around['mei']!.inMonth, 0);
      expect(around['hao']!.here, ['招待']);
    });

    test('a uid whose name is no longer listed serves nothing', () {
      final around = servingAround(
        day(10, 11, const []),
        [
          day(10, 4, const [
            Duty(role: '司琴', uids: {'美玉': 'mei'}),
          ]),
        ],
        nameOf: (_) => '主日崇拜',
      );
      expect(around, isEmpty);
    });

    test('前 N 週都有服事: weeks running before the day at its service, 沒有聚會 passed over, back to the days read', () {
      final piano = [on('司琴', '美玉', 'mei')];
      final here = day(12, 20, const []);
      final around = servingAround(
        here,
        [
          day(12, 13, [on('招待', '美玉', 'mei'), on('司琴', '志豪', 'hao')]),
          day(12, 6, piano).copyWith(noService: true, duties: const []),
          day(11, 29, piano),
          day(11, 22, [...piano, on('招待', '志豪', 'hao')]),
          day(11, 15, piano),
          // Not that service: no week of it.
          day(11, 14, [on('司會', '志豪', 'hao')], type: 'youth'),
          day(11, 8, piano),
          // 11/1 nobody saved: nobody served.
          day(10, 25, piano),
          // After the day: not before it.
          day(12, 27, [on('司琴', '志豪', 'hao')]),
        ],
        nameOf: (_) => '主日崇拜',
        service: sunday,
        since: Day(2026, 10, 1),
      );
      expect(around['mei']!.weeksRunning, 5, reason: '12/13 to 11/8, 12/6 passed over; 11/1 none');
      expect(around['hao']!.weeksRunning, 1, reason: 'not on 11/29');
      final read = servingAround(
        here,
        [day(12, 13, piano), day(12, 6, piano)],
        nameOf: (_) => '',
        service: sunday,
        since: Day(2026, 12, 1),
      );
      expect(read['mei']!.weeksRunning, 2, reason: 'no further back than read');
      expect(
        servingAround(here, [day(12, 13, piano)], nameOf: (_) => '')['mei']!.weeksRunning,
        0,
        reason: 'no service given',
      );
    });
  });
}
