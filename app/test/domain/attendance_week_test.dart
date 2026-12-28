import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/attendance_week.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';

/// 人數統計 came on 10/1; Sunday 10/11 is today, as in test/flows/attendance_test.dart.
final since = Day(2026, 10, 1);
final today = Day(2026, 10, 11);

/// 主日崇拜, on Sundays with a roster on [rosters], none on [off].
/// Moved (改到別天) to [movedIn] and from [movedOut].
AttendanceGroup sunday({
  Set<Day> rosters = const {},
  Set<Day> off = const {},
  Set<Day> movedIn = const {},
  Set<Day> movedOut = const {},
}) => (
  group: const ServiceGroup('sunday'),
  name: '主日崇拜',
  meetsOn: (Day day, {MeetingTime? time}) => serviceMeets(
    const [DateTime.sunday],
    roster: rosters.contains(day),
    noService: off.contains(day),
    movedIn: movedIn.contains(day),
    movedOut: movedOut.contains(day),
    time: time,
  ),
);

/// 青年崇拜, on Saturdays, never with a roster.
AttendanceGroup youth() => (
  group: const ServiceGroup('youth'),
  name: '青年崇拜',
  meetsOn: (Day day, {MeetingTime? time}) => serviceMeets(const [DateTime.saturday], roster: false, time: time),
);

AttendanceGroup small(SmallGroupDetails g) =>
    (group: g.group, name: g.name, meetsOn: (Day _, {MeetingTime? time}) => g.meets);

/// 喜樂小組 and 平安小組 of 主日崇拜, on Fridays.
const joy = SmallGroupDetails(id: 'joy', name: '喜樂小組', service: 'sunday', weekday: DateTime.friday);
const peace = SmallGroupDetails(id: 'peace', name: '平安小組', service: 'sunday', weekday: DateTime.friday);

/// Every other Wednesday from 10/21.
final hope = SmallGroupDetails(
  id: 'hope',
  name: '盼望小組',
  service: 'sunday',
  weekday: DateTime.wednesday,
  every: 2,
  startsOn: Day(2026, 10, 21),
);

/// 10/4 has 陳志豪 on 招待; 10/11 nobody, 李美玉 on 司琴.
final dutyDays = {
  Day(2026, 10, 4): const [
    Duty(role: '招待', people: ['陳志豪'], uids: {'陳志豪': 'hao'}),
  ],
  Day(2026, 10, 11): const [
    Duty(role: '招待', people: []),
    Duty(role: '司琴', people: ['李美玉'], uids: {'李美玉': 'mei'}),
  ],
};

AttendanceFillers fillersOf(ChurchGroup group, AttendanceRecord record) => AttendanceFillers(
  group,
  fillers: record.fillers,
  fillerDuties: record.fillerDuties,
  duties: group is ServiceGroup ? dutyDays : const {},
);

void main() {
  group('這天沒排招待 (2026-12-06): a row 未填 says the 服事項目 it asks nobody is on', () {
    final service = sunday(rosters: {Day(2026, 10, 4), Day(2026, 10, 11)});
    List<String>? nobodyOn(AttendanceRecord record, Day day, {bool withFillers = true}) => attendanceWeek(
      [(group: service, record: record)],
      sunday: weekOf(day),
      since: since,
      today: today,
      fillersOf: withFillers ? fillersOf : null,
    ).rows.where((r) => r.day == day).single.nobodyOn;

    test('none of the duties it asks has anyone: all it asks', () {
      expect(nobodyOn(const AttendanceRecord(fillerDuties: ['招待', '司事']), Day(2026, 10, 11)), ['招待', '司事']);
    });

    test('a day with a 招待 on it is 未填', () {
      expect(nobodyOn(const AttendanceRecord(fillerDuties: ['招待', '司事']), Day(2026, 10, 4)), isEmpty);
    });

    test('a person asked by name keeps it 未填', () {
      expect(
        nobodyOn(const AttendanceRecord(fillerDuties: ['招待', '司事'], fillers: ['mei']), Day(2026, 10, 11)),
        isEmpty,
      );
    });

    test('someone on a duty it asks that day keeps it 未填', () {
      expect(nobodyOn(const AttendanceRecord(fillerDuties: ['司琴']), Day(2026, 10, 11)), isEmpty);
    });

    test('naming no 服事項目, nothing', () {
      expect(nobodyOn(const AttendanceRecord(), Day(2026, 10, 11)), isEmpty);
    });

    test('filled in, nothing', () {
      final record = AttendanceRecord(
        fillerDuties: const ['招待', '司事'],
        days: {Day(2026, 10, 11): const AttendanceDay.count(80)},
      );
      expect(nobodyOn(record, Day(2026, 10, 11)), isEmpty);
    });

    test('without who fills it in (the rosters not read), nothing', () {
      expect(
        nobodyOn(const AttendanceRecord(fillerDuties: ['招待', '司事']), Day(2026, 10, 11), withFillers: false),
        isEmpty,
      );
    });

    test('a 小組 names none', () {
      final week = attendanceWeek(
        [
          (group: small(joy), record: const AttendanceRecord(fillerDuties: ['招待'])),
        ],
        sunday: weekOf(Day(2026, 10, 9)),
        since: since,
        today: today,
        fillersOf: fillersOf,
      );
      expect(week.rows.single.nobodyOn, isEmpty);
    });
  });

  group('pauses', () {
    test("an older app's pause asks for nothing and leaves nothing 未填; 人數統計 is off", () {
      final record = AttendanceRecord(
        pauses: [AttendancePause(from: Day(2026, 10, 1), until: Day(2026, 11, 1))],
      );
      final day = Day(2026, 10, 9);
      expect(attendanceDays(small(joy), since: since, record: record, today: day), isEmpty);
      expect(attendanceMissing(small(joy), since: since, record: record, today: day), isEmpty);
      expect(record.pauseOn(day), isNotNull);
    });

    test('off for a break, and on: the weeks between stay asked for nothing; one long over goes', () {
      final day = Day(2026, 10, 16);
      final off = AttendanceRecord(
        pauses: [
          AttendancePause(from: Day(2026, 1, 2), until: Day(2026, 2, 6)),
          AttendancePause.off(Day(2026, 10, 9)),
        ],
      );
      expect(attendanceDays(small(joy), since: since, record: off, today: day), [Day(2026, 10, 2)]);
      expect(attendanceMissing(small(joy), since: since, record: off, today: day), isEmpty);

      final on = pausesTurned(off.pauses, on: true, today: day);
      expect(on, [AttendancePause(from: Day(2026, 10, 9), until: day)]);
      expect(
        attendanceDays(
          small(joy),
          since: since,
          record: AttendanceRecord(pauses: on),
          today: day,
        ),
        [
          day,
          Day(2026, 10, 2),
        ],
      );

      expect(pausesTurned(on, on: false, today: day).last, AttendancePause.off(day));
    });

    test('turned off and on the same day, the pause goes', () {
      final record = AttendanceRecord(pauses: [AttendancePause.off(today)]);
      expect(pausesTurned(record.pauses, on: true, today: today), isEmpty);
    });
  });

  group('a 事工 (#74)', () {
    final service = sunday(rosters: {Day(2026, 10, 4), Day(2026, 10, 11)});
    final media = ministryAttendance(const Ministry(id: 'media', name: '多媒體'));
    final kids = ministryAttendance(const Ministry(id: 'kids', name: '兒童主日學'));
    final meal = (
      group: const GatheringGroup('meal'),
      name: '長者共餐',
      meetsOn: (Day _, {MeetingTime? time}) =>
          MeetingTime(weekday: DateTime.saturday, startsOn: Day(2026, 10, 3)).meets(),
    );
    final saturdays = MeetingTime(weekday: DateTime.saturday, startsOn: Day(2026, 10, 3));

    test('meets by the 聚會時間 its record has, in a section of its own after the 其他聚會', () {
      final records = <AttendanceOf>[
        (group: service, record: AttendanceRecord(days: {Day(2026, 10, 4): const AttendanceDay.count(120)})),
        (group: media, record: AttendanceRecord(time: saturdays)),
        (group: kids, record: const AttendanceRecord()),
        (group: meal, record: const AttendanceRecord()),
      ];
      final week = attendanceWeek(records, sunday: Day(2026, 10, 4), since: since, today: today);
      expect(
        [for (final r in week.rows) (r.group.name, r.day)],
        [
          ('主日崇拜', Day(2026, 10, 4)),
          ('多媒體', Day(2026, 10, 10)),
          ('長者共餐', Day(2026, 10, 10)),
        ],
      );
      expect(
        [
          for (final s in week.sections([service, media, kids, meal])) (s.service, s.rows.length),
        ],
        [('sunday', 1), (null, 1), (ministriesSection, 1)],
      );
    });

    test('a 事工 has 人數統計 off until its 聚會時間 is set; the others, until paused', () {
      const saturday = MeetingTime(weekday: DateTime.saturday);
      expect(attendanceOn(kids.group, const AttendanceRecord(), today), isFalse, reason: 'none by default');
      expect(attendanceOn(kids.group, const AttendanceRecord(time: saturday), today), isTrue);
      expect(
        attendanceOn(kids.group, AttendanceRecord(time: saturday, pauses: [AttendancePause.off(today)]), today),
        isFalse,
        reason: 'paused',
      );
      expect(
        attendanceOn(kids.group, const AttendanceRecord(fillers: ['mei']), today),
        isFalse,
        reason: 'one that only named who fills it in (before 2026-12-08) is off too',
      );
      expect(attendanceOn(service.group, const AttendanceRecord(), today), isTrue);
      expect(attendanceOn(meal.group, AttendanceRecord(pauses: [AttendancePause.off(today)]), today), isFalse);
    });

    test('with no 聚會時間, a 事工 is not listed as one still to set, as a 其他聚會 is: most never report', () {
      expect(meetsUnset(kids, today), isFalse);
      final week = attendanceWeek(
        [(group: kids, record: const AttendanceRecord())],
        sunday: weekOf(today),
        since: since,
        today: today,
      );
      expect(week.rows, isEmpty);
    });
  });

  group('人數總覽 (#93, #95): a week', () {
    final service = sunday(rosters: {Day(2026, 10, 4), Day(2026, 10, 11)});
    final pausedPeace = (
      group: small(peace),
      record: AttendanceRecord(
        pauses: [AttendancePause(from: Day(2026, 10, 1), until: Day(2026, 11, 1))],
      ),
    );

    test('a week all filled in says so, a 聯合小組 says with whom, and 沒聚會 is listed', () {
      final records = <AttendanceOf>[
        (group: service, record: AttendanceRecord(days: {Day(2026, 10, 4): const AttendanceDay.count(120)})),
        (
          group: youth(),
          record: AttendanceRecord(
            time: const MeetingTime(),
            days: {Day(2026, 10, 10): const AttendanceDay.none()},
          ),
        ),
        (
          group: small(joy),
          record: AttendanceRecord(
            days: {
              Day(2026, 10, 9): const AttendanceDay.count(30, together: ['small:peace']),
            },
          ),
        ),
        (
          group: small(peace),
          record: AttendanceRecord(days: {Day(2026, 10, 9): const AttendanceDay.joined('small:joy')}),
        ),
      ];
      final week = attendanceWeek(records, sunday: Day(2026, 10, 4), since: since, today: today);
      expect(week.missing, 0);
      expect(week.reported, isTrue);
      expect(
        [for (final r in week.rows) (r.group.name, r.day, r.value)],
        [
          ('主日崇拜', Day(2026, 10, 4), const AttendanceDay.count(120)),
          ('青年崇拜', Day(2026, 10, 10), const AttendanceDay.none()),
          ('喜樂小組', Day(2026, 10, 9), const AttendanceDay.count(30, together: ['small:peace'])),
          ('平安小組', Day(2026, 10, 9), const AttendanceDay.joined('small:joy')),
        ],
      );
      expect(
        attendanceOverviewWeeks(records, since: since, today: today).opens,
        today,
        reason: "today's week",
      );
    });

    test('turns back to the earliest week filled in before 人數統計 came on, 12 weeks at most', () {
      Day first(Day filled, {required Day since}) => attendanceOverviewWeeks(
        [
          (group: small(joy), record: AttendanceRecord(days: {filled: const AttendanceDay.count(9)})),
        ],
        since: since,
        today: today,
      ).first;
      expect(first(Day(2026, 9, 4), since: today), Day(2026, 8, 30));
      expect(first(Day(2026, 10, 9), since: Day(2026, 9, 1)), Day(2026, 8, 30), reason: 'since is earlier');
      expect(first(Day(2026, 7, 10), since: today), Day(2026, 7, 26));
    });

    test('turned on again with nothing since, it opens on this week, not on an older one filled in', () {
      final weeks = attendanceOverviewWeeks(
        [
          (group: small(joy), record: AttendanceRecord(days: {Day(2026, 9, 4): const AttendanceDay.count(9)})),
        ],
        since: today,
        today: today,
      );
      expect((weeks.first, weeks.opens), (Day(2026, 8, 30), today));
    });

    test('a break marked ahead opens no week; this week lists only who still meets in it', () {
      final records = <AttendanceOf>[
        (
          group: service,
          record: AttendanceRecord(
            days: {Day(2026, 10, 4): const AttendanceDay.count(120), today: const AttendanceDay.none()},
          ),
        ),
        (group: small(joy), record: const AttendanceRecord()),
        pausedPeace,
        (group: small(hope), record: const AttendanceRecord()),
      ];
      expect(
        attendanceOverviewWeeks(records, since: since, today: today),
        (first: Day(2026, 9, 27), last: today, opens: Day(2026, 10, 4)),
        reason: "this week's only 沒聚會 is no one filling in",
      );
      final week = attendanceWeek(records, sunday: today, since: since, today: today);
      expect(week.reported, isFalse);
      expect(
        [for (final r in week.rows) (r.group.name, r.day, r.value, r.next)],
        [
          ('主日崇拜', today, const AttendanceDay.none(), null),
          ('喜樂小組', null, null, Day(2026, 10, 16)),
          ('平安小組', Day(2026, 10, 16), null, null),
        ],
        reason: '盼望小組 meets next week; 平安小組 is on a break, its Friday listed as 沒有聚會',
      );
    });

    test("with only today's still to fill in, a week is neither 未填 nor 都填好了, and opens", () {
      final records = <AttendanceOf>[
        (group: service, record: AttendanceRecord(days: {Day(2026, 10, 4): const AttendanceDay.count(120)})),
      ];
      final week = attendanceWeek(records, sunday: today, since: since, today: today);
      expect([for (final r in week.rows) (r.day, r.value)], [(today, null)]);
      expect(week.missing, 0);
      expect(week.waiting, isTrue);
      expect(week.reported, isFalse);
      expect(attendanceOverviewWeeks(records, since: since, today: today).opens, today);
    });

    test('opens on the week before with some still 未填, though today is still to fill in', () {
      final records = <AttendanceOf>[(group: service, record: const AttendanceRecord())];
      expect(attendanceWeek(records, sunday: Day(2026, 10, 4), since: since, today: today).missing, 1);
      expect(attendanceOverviewWeeks(records, since: since, today: today).opens, Day(2026, 10, 4));
    });
  });

  group('人數總覽: 沒有聚會 rows (#86b)', () {
    List<(String, Day?, bool)> listed(List<AttendanceOf> records, Day sunday) => [
      for (final r in attendanceWeek(records, sunday: sunday, since: since, today: today).rows)
        (r.group.name, r.day, r.off),
    ];

    test('改到別天 (#93): a 小組 is asked on the day it moved to, the day it left not listed', () {
      final records = <AttendanceOf>[
        (group: small(peace), record: AttendanceRecord(moves: {Day(2026, 10, 9): Day(2026, 10, 10)})),
      ];
      expect(listed(records, Day(2026, 10, 4)), [('平安小組', Day(2026, 10, 10), false)]);
      expect(
        attendanceMissing(small(peace), since: since, record: records.single.record, today: today),
        [Day(2026, 10, 10), Day(2026, 10, 2)],
      );
    });

    test('改到別天 (#93): a service too, by its rosters', () {
      final records = <AttendanceOf>[
        (
          group: sunday(
            rosters: {Day(2026, 10, 4), Day(2026, 10, 7)},
            off: {Day(2026, 10, 4)},
            movedIn: {Day(2026, 10, 7)},
            movedOut: {Day(2026, 10, 4)},
          ),
          record: const AttendanceRecord(),
        ),
      ];
      expect(listed(records, Day(2026, 10, 4)), [('主日崇拜', Day(2026, 10, 7), false)]);
    });

    test('a service marked 沒有聚會 is listed on its day, greyed, never 未填', () {
      final records = <AttendanceOf>[
        (group: sunday(off: {Day(2026, 10, 4)}), record: const AttendanceRecord()),
      ];
      final week = attendanceWeek(records, sunday: Day(2026, 10, 4), since: since, today: today);
      expect([for (final r in week.rows) (r.day, r.value, r.off)], [(Day(2026, 10, 4), null, true)]);
      expect(week.missing, 0);
      expect(week.met, isFalse);
      expect(week.reported, isFalse);
    });

    test('a 小組 on a pause is listed on its day of each week it covers', () {
      final records = <AttendanceOf>[
        (
          group: small(peace),
          record: AttendanceRecord(
            pauses: [AttendancePause(from: Day(2026, 10, 1), until: Day(2026, 11, 1))],
          ),
        ),
      ];
      expect(listed(records, Day(2026, 10, 4)), [('平安小組', Day(2026, 10, 9), true)]);
      expect(attendanceMissing(small(peace), since: since, record: records.single.record, today: today), isEmpty);
    });

    test('人數統計 off for good lists nothing', () {
      final records = <AttendanceOf>[
        (group: small(peace), record: AttendanceRecord(pauses: [AttendancePause.off(Day(2026, 10, 1))])),
      ];
      expect(listed(records, Day(2026, 10, 4)), isEmpty);
    });

    test('a week an every-other-week 小組 does not meet is listed; the week it does is asked', () {
      final records = <AttendanceOf>[(group: small(hope), record: const AttendanceRecord())];
      expect(listed(records, Day(2026, 10, 25)), [('盼望小組', Day(2026, 10, 28), true)]);
      expect(listed(records, Day(2026, 10, 4)), isEmpty, reason: 'before it began');
      final week = attendanceWeek(records, sunday: Day(2026, 10, 18), since: since, today: Day(2026, 10, 28));
      expect([for (final r in week.rows) (r.day, r.off)], [(Day(2026, 10, 21), false)]);
    });

    test('a day filled in is listed once, as filled in', () {
      final records = <AttendanceOf>[
        (
          group: small(peace),
          record: AttendanceRecord(
            pauses: [AttendancePause(from: Day(2026, 10, 1), until: Day(2026, 11, 1))],
            days: {Day(2026, 10, 9): const AttendanceDay.count(5)},
          ),
        ),
      ];
      final week = attendanceWeek(records, sunday: Day(2026, 10, 4), since: since, today: today);
      expect([for (final r in week.rows) (r.day, r.off)], [(Day(2026, 10, 9), false)]);
    });

    test('a service with no roster before every meeting counted is not listed as off', () {
      final records = <AttendanceOf>[(group: sunday(), record: const AttendanceRecord())];
      expect(listed(records, Day(2026, 10, 4)).where((r) => r.$3), isEmpty);
    });
  });
}
