/// 每人排了幾次: in the months picked, how many days each person serves,
/// across every service and event, most first. Read off what each day's
/// roster shows ([shownRoster]), so who counts is who the roster lists.
library;

import 'day.dart';
import 'models.dart';
import 'plan_weeks.dart' show addMonths;
import 'serving_around.dart' show longRunWeeks;
import 'shown_roster.dart';

/// One person's count in [serveCounts].
class ServeCount {
  const ServeCount({
    required this.name,
    required this.days,
    required this.duties,
    required this.twiceDays,
    required this.mostADay,
    required this.weeks,
  });

  /// As the last day they serve shows it.
  final String name;

  /// The days they serve on, each once however many duties.
  final int days;

  /// The duties they hold, every one on every day.
  final int duties;

  /// The days they hold two duties or more on (會前禱告 and 奉獻教導,
  /// usually one person's): a fact, not a fault.
  final int twiceDays;

  /// The most duties they hold on one day.
  final int mostADay;

  /// The longest run of weeks, Monday to Sunday, each with a day served.
  final int weeks;

  /// Serving [longRunWeeks] weeks in a row or more.
  bool get longRun => weeks >= longRunWeeks;

  @override
  String toString() => '$name: $days days, $duties duties, $twiceDays twice, $weeks weeks';
}

/// Who serves in [rosters] from the first of [from]'s month through the
/// end of [to]'s, most days first, then most duties, then as first seen.
/// A person by account, else by the name typed; a 小組 given a duty is not
/// one. A day with no meeting counts nothing; an event's roster counts on
/// its first day. Not a service deleted from [services]: its rosters stay
/// saved, out of sight.
List<ServeCount> serveCounts(
  Iterable<Roster> rosters, {
  required ServiceSettings services,
  required Day from,
  required Day to,
}) {
  final start = from.firstOfMonth;
  final end = addMonths(to.firstOfMonth, 1);
  final people = <String, _Tally>{};
  final inOrder = [
    for (final r in rosters)
      if (!r.day.isBefore(start) && r.day.isBefore(end) && services.shows(r)) r,
  ]..sort((a, b) => a.day.compareTo(b.day));
  for (final roster in inOrder) {
    for (final duty in shownRoster(roster, on: RosterSurface.picture).duties) {
      for (final shown in duty.people) {
        final name = shown.name;
        if (name.isEmpty || duty.duty.groupOf(name) != null) continue;
        final uid = duty.duty.uids[name];
        final key = uid != null && uid.isNotEmpty ? 'uid:$uid' : 'name:$name';
        (people[key] ??= _Tally()).add(name, roster.day);
      }
    }
  }
  final counts = [for (final t in people.values) t.count()];
  final order = {for (final (i, c) in counts.indexed) c: i};
  return counts..sort((a, b) {
    final byDays = b.days.compareTo(a.days);
    if (byDays != 0) return byDays;
    final byDuties = b.duties.compareTo(a.duties);
    return byDuties != 0 ? byDuties : order[a]!.compareTo(order[b]!);
  });
}

/// The months 每人排了幾次 offers: the month [shown] and the two after it,
/// from this month (of [today]) on, as days gone by are not read.
List<Day> serveCountMonths(Day shown, {required Day today}) {
  final thisMonth = today.firstOfMonth;
  final first = shown.firstOfMonth.isBefore(thisMonth) ? thisMonth : shown.firstOfMonth;
  return [for (var i = 0; i < 3; i++) addMonths(first, i)];
}

class _Tally {
  String name = '';
  final perDay = <Day, int>{};

  void add(String name, Day day) {
    this.name = name;
    perDay[day] = (perDay[day] ?? 0) + 1;
  }

  ServeCount count() {
    final weeks = {for (final d in perDay.keys) d.weekStart}.toList()..sort();
    var longest = 0;
    var run = 0;
    Day? last;
    for (final w in weeks) {
      run = last != null && last.daysUntil(w) == 7 ? run + 1 : 1;
      if (run > longest) longest = run;
      last = w;
    }
    return ServeCount(
      name: name,
      days: perDay.length,
      duties: perDay.values.fold(0, (a, b) => a + b),
      twiceDays: perDay.values.where((n) => n > 1).length,
      mostADay: perDay.values.fold(0, (a, b) => a > b ? a : b),
      weeks: longest,
    );
  }
}
