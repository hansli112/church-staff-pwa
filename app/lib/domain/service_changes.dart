import 'package:flutter/foundation.dart';

import 'day.dart';
import 'limits.dart';
import 'models.dart';

/// The changes an admin makes to a service's duties and 特別活動
/// (ServiceEdits), each as the service after it.
extension ServiceChanges on Service {
  /// With duty [name] last; as it is when it has it.
  Service withDuty(String name) => duties.contains(name) ? this : copyWith(duties: [...duties, name]);

  /// Without duty [name], nor its 多人服事. Arranged days and the 同工's
  /// lists keep it.
  Service withoutDuty(String name) => copyWith(
    duties: [
      for (final d in duties)
        if (d != name) d,
    ],
    manyDuties: manyDuties == null
        ? null
        : [
            for (final d in manyDuties!)
              if (d != name) d,
          ],
  );

  /// The keys of a service in settings/services that [after] holds
  /// differently: what editService checks the caller may change
  /// (testdata/church_rules.json serviceDutyEditing). functions/src/serviceSettings.ts
  /// changedKeys holds every key it has, `enabled` too, which a [Service]
  /// has not: testdata/callables.json editService has a row for each.
  Set<String> changesTo(Service after) => {
    if (name != after.name) 'name',
    if (weekdays.first != after.weekdays.first) 'weekday',
    if (weekdays.length > 1 || after.weekdays.length > 1)
      if (!listEquals(weekdays, after.weekdays)) 'weekdays',
    if (every != after.every) 'every',
    if (startsOn != after.startsOn) 'startsOn',
    if (!listEquals(monthWeeks, after.monthWeeks)) 'monthWeeks',
    if (!listEquals(duties, after.duties)) 'duties',
    if (!listEquals(events, after.events)) 'events',
    if (!listEquals(manyDuties, after.manyDuties)) 'manyDuties',
    if (color != after.color) 'color',
  };

  /// With duty [from] named [to] in its place, its 多人服事 with it
  /// (validDutyRename).
  Service withDutyRenamed(String from, String to) => copyWith(
    duties: [for (final d in duties) d == from ? to : d],
    manyDuties: manyDuties == null ? null : [for (final d in manyDuties!) d == from ? to : d],
  );

  /// With 多人服事 for duty [duty] on or off ([many]), set for every duty at
  /// once: the others as they stand ([now], RosterActions.manyDuties).
  Service withMany(String duty, bool many, {required List<String> now}) => copyWith(
    manyDuties: [
      for (final d in duties)
        if (d == duty ? many : now.contains(d)) d,
    ],
  );

  /// With 特別活動 [name] last, in the next of the ten colors; as it is
  /// when it has one so named.
  Service withEvent(String name) => events.any((e) => e.name == name)
      ? this
      : copyWith(
          events: [
            ...events,
            EventTag(name: name, color: events.length % Ministry.colorCount),
          ],
        );

  /// Without 特別活動 [name]; arranged days keep it.
  Service withoutEvent(String name) => copyWith(
    events: [
      for (final e in events)
        if (e.name != name) e,
    ],
  );

  /// With 特別活動 [from] named [to], its color and place kept.
  Service withEventRenamed(String from, String to) => copyWith(
    events: [for (final e in events) e.name == from ? EventTag(name: to, color: e.color) : e],
  );

  /// With 特別活動 [name] in [color].
  Service withEventColor(String name, int color) => copyWith(
    events: [for (final e in events) e.name == name ? EventTag(name: e.name, color: color) : e],
  );
}

/// Whether [service] may be saved as it is (testdata/church_rules.json,
/// serviceShape; functions/src/serviceSettings.ts validServiceShape): no
/// duty or 特別活動 name twice, each 特別活動 and the service itself in one
/// of the ten colors, and 多人服事 only of its duties, each once.
bool validServiceShape(Service service) {
  final duties = service.duties;
  final names = [for (final e in service.events) e.name];
  final many = service.manyDuties;
  return duties.toSet().length == duties.length &&
      names.toSet().length == names.length &&
      service.events.every(
        (e) => switch (e.color) {
          final c? => c >= 0 && c < Ministry.colorCount,
          null => false,
        },
      ) &&
      (many == null || (many.toSet().length == many.length && many.every(duties.contains))) &&
      (service.color == null || (service.color! >= 0 && service.color! < Ministry.colorCount));
}

/// Whether [service]'s 聚會時間 may be saved (testdata/church_rules.json,
/// serviceTime; functions/src/serviceSettings.ts validServiceTime): every
/// week on its weekdays; or on one weekday, every other week from a day
/// on it, or on some weeks (1–4, in order) of each month.
bool validServiceTime(Service service) {
  final Service(:weekdays, :every, :startsOn, :monthWeeks) = service;
  if (every != 1 && every != 2) return false;
  if ((every == 2) != (startsOn != null)) return false;
  if (startsOn != null && (weekdays.length != 1 || startsOn.weekday != weekdays.single)) return false;
  if (monthWeeks.isEmpty) return true;
  return weekdays.length == 1 &&
      every == 1 &&
      monthWeeks.indexed.every(
        (e) => e.$2 >= 1 && e.$2 <= Limits.monthWeeks && (e.$1 == 0 || e.$2 > monthWeeks[e.$1 - 1]),
      );
}

/// The duties and 特別活動 still on [service]'s rosters after [today] that
/// it no longer has: what 同步未來服事表 can bring in line.
({List<String> duties, List<String> events}) staleOnRosters(Service service, List<Roster> rosters, Day today) {
  final ahead = [
    for (final r in rosters)
      if (r.type == service.id && r.day.isAfter(today)) r,
  ];
  return (
    duties: {
      for (final r in ahead)
        for (final d in r.duties)
          if (!service.duties.contains(d.role)) d.role,
    }.toList()..sort(),
    events: {
      for (final r in ahead)
        for (final e in r.events)
          if (!service.events.any((option) => option.name == e.name)) e.name,
    }.toList()..sort(),
  );
}
