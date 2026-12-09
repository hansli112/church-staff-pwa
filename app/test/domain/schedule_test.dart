import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/schedule.dart';

void main() {
  const sunday = Service(
    id: 'sunday',
    name: '主日崇拜',
    weekdays: [DateTime.sunday],
    duties: ['司會', '司琴'],
  );
  final thursday = Day(2026, 10, 1);

  test('fills each week with a draft from the template', () {
    final rosters = upcomingRosters(
      service: sunday,
      saved: const [],
      from: thursday,
      weeks: 3,
    );
    expect(rosters.map((r) => r.day.key), [
      '2026-10-04',
      '2026-10-11',
      '2026-10-18',
    ]);
    expect(rosters.every((r) => !r.saved), isTrue);
    expect(rosters.first.duties.map((d) => d.role), ['司會', '司琴']);
    expect(rosters.first.duties.first.people, isEmpty);
  });

  test('a saved roster replaces the draft for its week', () {
    final saved = Roster(
      type: 'sunday',
      day: Day(2026, 10, 10), // moved to Saturday that week
      duties: const [
        Duty(role: '司會', people: ['王大明']),
      ],
    );
    final rosters = upcomingRosters(
      service: sunday,
      saved: [saved],
      from: thursday,
      weeks: 2,
    );
    expect(rosters.map((r) => r.day.key), ['2026-10-04', '2026-10-10']);
    expect(rosters[1].saved, isTrue);
  });

  test('a day a meeting was moved to (改到別天) takes no week\'s place', () {
    final rosters = upcomingRosters(
      service: sunday,
      saved: [
        Roster(type: 'sunday', day: Day(2026, 10, 11), noService: true, movedTo: Day(2026, 10, 16)),
        Roster(type: 'sunday', day: Day(2026, 10, 16), movedFrom: Day(2026, 10, 11)),
      ],
      from: thursday,
      weeks: 3,
    );
    expect(rosters.map((r) => (r.day.key, r.saved)), [
      ('2026-10-04', false),
      ('2026-10-11', true),
      ('2026-10-16', true),
      ('2026-10-18', false),
    ]);
  });

  test('ignores other services and past days', () {
    final rosters = upcomingRosters(
      service: sunday,
      saved: [
        Roster(type: 'youth', day: Day(2026, 10, 4)),
        Roster(type: 'sunday', day: Day(2026, 9, 27)),
      ],
      from: thursday,
      weeks: 1,
    );
    expect(rosters.single.saved, isFalse);
    expect(rosters.single.day.key, '2026-10-04');
  });

  test('includes today', () {
    final rosters = upcomingRosters(
      service: sunday,
      saved: const [],
      from: Day(2026, 10, 4),
      weeks: 1,
    );
    expect(rosters.single.day.key, '2026-10-04');
  });

  group('a service on several weekdays', () {
    const morning = Service(id: 'morning', name: '晨更', weekdays: [1, 2, 3, 4, 5], duties: ['帶領']);

    test('has a day on each of them', () {
      final rosters = upcomingRosters(service: morning, saved: const [], from: thursday, weeks: 2);
      expect(rosters.map((r) => r.day.key), [
        '2026-10-01',
        '2026-10-02',
        '2026-10-05',
        '2026-10-06',
        '2026-10-07',
        '2026-10-08',
        '2026-10-09',
      ]);
    });

    test('one saved on one of them takes its place alone; one saved off them, none', () {
      final rosters = upcomingRosters(
        service: morning,
        saved: [
          Roster(type: 'morning', day: Day(2026, 10, 6)),
          Roster(type: 'morning', day: Day(2026, 10, 10)), // Saturday, since dropped
        ],
        from: Day(2026, 10, 5),
        weeks: 1,
      );
      expect(rosters.map((r) => (r.day.key, r.saved)), [
        ('2026-10-05', false),
        ('2026-10-06', true),
        ('2026-10-07', false),
        ('2026-10-08', false),
        ('2026-10-09', false),
        ('2026-10-10', true),
      ]);
    });
  });

  group('myServices', () {
    test('finds days only by explicitly bound uid and never by an unbound name', () {
      final rosters = [
        Roster(
          type: 'sunday',
          day: Day(2026, 10, 4),
          duties: const [
            Duty(role: '司會', people: ['王大明'], uids: {'王大明': 'u1'}),
            Duty(role: '司琴', people: ['李小美']),
          ],
        ),
        Roster(
          type: 'sunday',
          day: Day(2026, 10, 11),
          duties: const [
            Duty(role: '司會', people: ['王大明'], uids: {'王大明': 'u2'}),
          ],
        ),
      ];
      final mine = myServices(rosters, uid: 'u1');
      expect(mine.length, 1);
      expect(mine.single.roster.day.key, '2026-10-04');
      expect(mine.single.duties, ['司會']);

      final unbound = myServices(rosters, uid: 'u9');
      expect(unbound, isEmpty);
    });
  });

  test('a service every other week has a draft on its weeks only, counted from startsOn either way', () {
    final prayer = Service(
      id: 'prayer',
      name: '禱告會',
      weekdays: const [DateTime.wednesday],
      every: 2,
      startsOn: Day(2026, 10, 21),
    );
    final rosters = upcomingRosters(service: prayer, saved: const [], from: thursday, weeks: 6);
    expect(rosters.map((r) => r.day.key), ['2026-10-07', '2026-10-21', '2026-11-04']);
    expect(prayer.meetsOn(Day(2026, 10, 14)), isFalse);
    expect(prayer.meetsOn(Day(2026, 10, 15)), isFalse, reason: 'not its weekday');
    expect(prayer.meetsOn(Day(2026, 9, 23)), isTrue);
  });

  test('a service on some weeks of each month: 第 1、3 個週五', () {
    const prayer = Service(id: 'prayer', name: '禱告會', weekdays: [DateTime.friday], monthWeeks: [1, 3]);
    final rosters = upcomingRosters(service: prayer, saved: const [], from: thursday, weeks: 5);
    expect(rosters.map((r) => r.day.key), ['2026-10-02', '2026-10-16']);
  });

  group('meetingDayStep: a day\'s page turned sideways', () {
    final upcoming = [
      for (final r in upcomingRosters(service: sunday, saved: const [], from: thursday, weeks: 3)) r.day,
    ];
    Day? step(Day day, int by) =>
        meetingDayStep(service: sunday, upcoming: upcoming, day: day, by: by, today: thursday);

    test('on to the next meeting, and none past the last one listed', () {
      expect(step(Day(2026, 10, 4), 1), Day(2026, 10, 11));
      expect(step(Day(2026, 10, 18), 1), isNull);
    });

    test('back from the first one ahead to the last one gone, by the weekday it meets on', () {
      expect(step(Day(2026, 10, 11), -1), Day(2026, 10, 4));
      expect(step(Day(2026, 10, 4), -1), Day(2026, 9, 27));
      expect(step(Day(2026, 9, 27), -1), Day(2026, 9, 20));
    });

    test('from a day gone by, on to the first one ahead', () {
      expect(step(Day(2026, 9, 27), 1), Day(2026, 10, 4));
      expect(step(Day(2026, 9, 20), 1), Day(2026, 9, 27));
    });

    test('a day listed off its weekday (moved that week) is a stop like any other', () {
      final moved = [Day(2026, 10, 4), Day(2026, 10, 10), Day(2026, 10, 18)];
      expect(
        meetingDayStep(service: sunday, upcoming: moved, day: Day(2026, 10, 4), by: 1, today: thursday),
        Day(2026, 10, 10),
      );
      expect(
        meetingDayStep(service: sunday, upcoming: moved, day: Day(2026, 10, 18), by: -1, today: thursday),
        Day(2026, 10, 10),
      );
    });

    test('not past how far back it looks', () {
      expect(
        meetingDayStep(service: sunday, upcoming: upcoming, day: Day(2026, 9, 27), by: -1, today: thursday, reach: 3),
        isNull,
      );
    });
  });
}
