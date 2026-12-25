import 'package:flutter/foundation.dart';

import 'day.dart';
import 'models.dart';
import 'stats_period.dart';

/// One bar of 人數統計: the week, month or year from [start], and how many
/// came to a meeting of it on average; null with none filled in, which is
/// not 0.
typedef AttendanceBucket = ({Day start, int? average});

/// One group's 人數 over the last weeks, months or years. On average, never
/// added up: the same people come each time. 新朋友 and 決志 are added up.
@immutable
class AttendanceStats {
  const AttendanceStats({
    required this.buckets,
    required this.averaged,
    required this.average,
    required this.newcomers,
    required this.decisions,
  });

  final List<AttendanceBucket> buckets;

  /// Whether one of [buckets] had more than one meeting.
  final bool averaged;

  /// Of every meeting in [buckets]; null with none filled in.
  final int? average;
  final int newcomers;
  final int decisions;
}

/// [days], a group's 人數 as filled in, over the [period] to the one [today]
/// is in. Only a meeting with a count of its own is in the averages: not
/// 沒聚會, nor one counted with another 小組, nor 未填.
AttendanceStats attendanceStats(Map<Day, AttendanceDay> days, Day today, StatsPeriod period) {
  final buckets = statsBuckets(
    [
      for (final MapEntry(:key, :value) in days.entries)
        if (value.count != null) (key, value),
    ],
    today,
    period,
  );
  final all = [for (final b in buckets) ...b.values];
  int sum(Iterable<AttendanceDay> of, int? Function(AttendanceDay) what) => of.fold(0, (a, d) => a + (what(d) ?? 0));
  int? average(List<AttendanceDay> of) => of.isEmpty ? null : (sum(of, (d) => d.count) / of.length).round();
  return AttendanceStats(
    buckets: [for (final b in buckets) (start: b.start, average: average(b.values))],
    averaged: buckets.any((b) => b.values.length > 1),
    average: average(all),
    newcomers: sum(all, (d) => d.newcomers),
    decisions: sum(all, (d) => d.decisions),
  );
}
