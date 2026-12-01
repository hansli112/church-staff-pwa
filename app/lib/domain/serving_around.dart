import 'day.dart';
import 'models.dart';

/// From how many weeks in a row serving is said: under a name in the
/// picker (前 N 週都有服事) and in 每人排了幾次 (連續 N 週). One number for
/// both, so the two never disagree on what is a lot.
const longRunWeeks = 4;

/// What someone already serves around a day, for the picker (#90): their
/// other duties in its own service, how many other services and events in
/// its month, anywhere in the church, and what else on that day.
class ServingAround {
  const ServingAround({this.here = const [], this.inMonth = 0, this.sameDay = const [], this.weeksRunning = 0});

  /// Their duties on the roster itself.
  final List<String> here;

  /// The services and events in the month they serve, the roster itself
  /// not counted: a service's day, or an event counted on its first day.
  /// Two duties at one count once; two services on one day, twice.
  final int inMonth;

  /// Elsewhere on the day: each service's or event's name and their duties
  /// there.
  final List<({String name, List<String> duties})> sameDay;

  /// How many weeks running, up to the day, they served at its service:
  /// each week before it it met in, back to one they did not or to the
  /// days read. 沒有聚會 weeks are passed over.
  final int weeksRunning;

  bool get isEmpty => here.isEmpty && inMonth == 0 && sameDay.isEmpty && weeksRunning == 0;
}

/// Per uid, what they serve around [roster]'s day on [rosters] (the
/// church's, every service and event; one listed twice counts once), and on
/// [roster] itself. [nameOf] names a service's day or an event. [service]:
/// the day's, for [ServingAround.weeksRunning], counted back no further
/// than [since], the first day [rosters] were read from.
Map<String, ServingAround> servingAround(
  Roster roster,
  Iterable<Roster> rosters, {
  required String Function(Roster) nameOf,
  Service? service,
  Day? since,
}) {
  final day = roster.day;
  final inMonth = <String, int>{};
  final sameDay = <String, List<({String name, List<String> duties})>>{};
  final here = <String, List<String>>{
    for (final uid in _uidsOn(roster)) uid: roster.dutiesOf(uid: uid),
  };
  final seen = {roster.id};
  for (final r in rosters) {
    if (!seen.add(r.id)) continue;
    final uids = _uidsOn(r);
    final onDay = !day.isBefore(r.day) && !r.lastDay.isBefore(day);
    final thisMonth = r.day.year == day.year && r.day.month == day.month;
    for (final uid in uids) {
      if (thisMonth) inMonth[uid] = (inMonth[uid] ?? 0) + 1;
      if (onDay) (sameDay[uid] ??= []).add((name: nameOf(r), duties: r.dutiesOf(uid: uid)));
    }
  }
  final running = service == null || roster.isEvent
      ? const <String, int>{}
      : _weeksRunning(roster, rosters, service, since);
  return {
    for (final uid in {...here.keys, ...inMonth.keys, ...sameDay.keys, ...running.keys})
      uid: ServingAround(
        here: here[uid] ?? const [],
        inMonth: inMonth[uid] ?? 0,
        sameDay: sameDay[uid] ?? const [],
        weeksRunning: running[uid] ?? 0,
      ),
  };
}

/// Per uid, the weeks running before [roster]'s day they served at
/// [service]: each 7 days back from it that it met in (a day it meets on
/// by its 聚會時間, or one saved), back to one they were on none of. A
/// week whose days all had 沒有聚會, or with none, is passed over; a day it
/// meets on with nothing saved had nobody. Stops at a day before [since],
/// not read.
Map<String, int> _weeksRunning(Roster roster, Iterable<Roster> rosters, Service service, Day? since) {
  final days = <Day, Roster>{
    for (final r in rosters)
      if (!r.isEvent && r.type == service.id && r.day.isBefore(roster.day)) r.day: r,
  };
  final earliest = since ?? (days.keys.isEmpty ? roster.day : days.keys.reduce((a, b) => a.isBefore(b) ? a : b));
  final counts = <String, int>{};
  // Still counting: everyone at first, then those on every week so far.
  Set<String>? going;
  for (var end = roster.day; going == null || going.isNotEmpty; end = end.addDays(-7)) {
    final start = end.addDays(-7);
    final met = <Day>[
      for (var d = start; d.isBefore(end); d = d.addDays(1))
        if (service.meetsOn(d) || days.containsKey(d)) d,
    ];
    if (met.any((d) => d.isBefore(earliest))) break;
    final held = [
      for (final d in met)
        if (!(days[d]?.noService ?? false)) d,
    ];
    if (held.isEmpty) {
      // Nothing earlier to read: done.
      if (start.isBefore(earliest)) break;
      continue;
    }
    final served = {
      for (final d in held) ...?(days[d] == null ? null : _uidsOn(days[d]!)),
    };
    going = going == null ? served : going.intersection(served);
    for (final uid in going) {
      counts[uid] = (counts[uid] ?? 0) + 1;
    }
  }
  return counts;
}

/// Who is on [r], by uid: those still listed on their duty.
Set<String> _uidsOn(Roster r) => {
  for (final d in r.duties)
    for (final e in d.uids.entries)
      if (d.people.contains(e.key)) e.value,
};
