import 'package:flutter/foundation.dart';

import 'day.dart';

/// What a 統計 page's bars turn over: the last weeks (Sunday to Saturday,
/// 2026-12-25), months or years, a bar each, the one today is in last.
enum StatsPeriod {
  weeks(6),
  months(12),
  years(5);

  const StatsPeriod(this.count);

  /// How many of them.
  final int count;
}

/// Where the first of [period] starts: a Sunday, a first of the month or a
/// January 1st.
Day statsFrom(Day today, StatsPeriod period) => switch (period) {
  StatsPeriod.weeks => weekOf(today).addDays(-7 * (period.count - 1)),
  StatsPeriod.months => _monthsAfter(today, 1 - period.count),
  StatsPeriod.years => Day(today.year - (period.count - 1), 1, 1),
};

Day _monthsAfter(Day day, int months) {
  final index = day.year * 12 + (day.month - 1) + months;
  return Day(index ~/ 12, index % 12 + 1, 1);
}

/// [days] put in the weeks, months or years of [period] they are in, each
/// with its first day, the first first; a day before them all, or after
/// [today], is in none.
List<StatsBucket<T>> statsBuckets<T>(Iterable<(Day, T)> days, Day today, StatsPeriod period) {
  final from = statsFrom(today, period);
  final buckets = [
    for (var i = 0; i < period.count; i++)
      StatsBucket<T>(switch (period) {
        StatsPeriod.weeks => from.addDays(7 * i),
        StatsPeriod.months => _monthsAfter(from, i),
        StatsPeriod.years => Day(from.year + i, 1, 1),
      }, []),
  ];
  for (final (day, value) in days) {
    if (day.isBefore(from) || day.isAfter(today)) continue;
    buckets.lastWhere((b) => !b.start.isAfter(day)).values.add(value);
  }
  return buckets;
}

/// One bar's week, month or year, from its first day, and what is in it.
@immutable
class StatsBucket<T> {
  const StatsBucket(this.start, this.values);

  final Day start;
  final List<T> values;
}
