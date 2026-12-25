import 'package:flutter_test/flutter_test.dart';
import 'package:martha/domain/attendance_stats.dart';
import 'package:martha/domain/day.dart';
import 'package:martha/domain/models.dart';
import 'package:martha/domain/stats_period.dart';

/// 人數統計's chart (2026-12-25): one group at a time, on average, never
/// added up. 2026-12-20 is a Sunday.
void main() {
  final today = Day(2026, 12, 20);

  test('a week is what came that week, Sunday to Saturday; one with nobody told is empty, not 0', () {
    final stats = attendanceStats(
      {
        Day(2026, 12, 20): const AttendanceDay.count(125),
        Day(2026, 12, 13): const AttendanceDay.count(0),
        Day(2026, 12, 6): const AttendanceDay.none(),
        Day(2026, 11, 15): const AttendanceDay.count(99),
        Day(2026, 11, 14): const AttendanceDay.count(500),
      },
      today,
      StatsPeriod.weeks,
    );
    expect(
      [for (final b in stats.buckets) (b.start.key, b.average)],
      [
        ('2026-11-15', 99),
        ('2026-11-22', null),
        ('2026-11-29', null),
        ('2026-12-06', null),
        ('2026-12-13', 0),
        ('2026-12-20', 125),
      ],
    );
    expect(stats.averaged, isFalse, reason: 'one meeting a week');
  });

  test('a month is the average of its meetings: 沒聚會, 未填 and one met with another 小組 are not in it', () {
    final stats = attendanceStats(
      {
        Day(2026, 12, 6): const AttendanceDay.count(120),
        Day(2026, 12, 13): const AttendanceDay.count(131),
        Day(2026, 12, 19): const AttendanceDay.none(),
        Day(2026, 12, 18): const AttendanceDay.joined('small:joy'),
        Day(2026, 11, 1): const AttendanceDay.count(100),
        Day(2025, 12, 31): const AttendanceDay.count(9999),
      },
      today,
      StatsPeriod.months,
    );
    expect(stats.buckets, hasLength(12));
    expect(stats.buckets.last.average, 126, reason: '125.5, to a whole person');
    expect(stats.buckets[10].average, 100);
    expect(stats.buckets.first.start.key, '2026-01-01');
    expect(stats.average, 117, reason: 'of the three meetings, not of the months');
    expect(stats.averaged, isTrue);
  });

  test('新朋友 and 決志 are added up over the bars; nothing told has no average', () {
    final stats = attendanceStats(
      {
        Day(2026, 12, 13): const AttendanceDay.count(130, newcomers: 3, decisions: 1),
        Day(2023, 5, 7): const AttendanceDay.count(90, newcomers: 2),
        Day(2021, 5, 7): const AttendanceDay.count(90, newcomers: 50, decisions: 50),
      },
      today,
      StatsPeriod.years,
    );
    expect((stats.newcomers, stats.decisions, stats.average), (5, 1, 110));
    final none = attendanceStats({}, today, StatsPeriod.years);
    expect((none.average, none.newcomers, none.decisions), (null, 0, 0));
  });
}
