import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/day.dart';
import '../domain/export.dart';
import '../domain/models.dart';
import 'providers.dart';

/// 回報人數 (#85): which meetings ask for their 人數, and what was filled in.

/// How far back a group's page lists its meetings.
const attendanceWeeks = 12;

/// Group [key]'s pauses and 人數 filled in, from [attendanceFrom] on: as
/// far back as 首頁, 人數總覽 and a group's page look.
final attendanceProvider = StreamProvider.autoDispose.family<AttendanceRecord, String>(
  (ref, key) => openChurch(ref).attendance.watch(key, from: ref.watch(todayProvider.select(attendanceFrom))),
);

/// Group [key]'s pauses and every 人數 filled in, for its 人數 page, where
/// one may fill in a day further back ([attendanceProvider] for the rest).
final attendanceHistoryProvider = StreamProvider.autoDispose.family<AttendanceRecord, String>(
  (ref, key) => openChurch(ref).attendance.watch(key),
);

/// The first day whose 人數 [attendanceProvider] reads: the Sunday
/// [attendanceWeeks] weeks before this week's, before any day a page lists
/// ([attendanceDays], 人數總覽's weeks), and the same all week, so the
/// query changes once a week.
Day attendanceFrom(Day today) => weekOf(today).addDays(-7 * attendanceWeeks);

/// The keys of the groups that asked me to fill in their 人數 (負責回報).
final myFillsProvider = StreamProvider.autoDispose<Set<String>>((ref) => openChurch(ref).attendance.mine());

/// Rosters from [attendanceWeeks] back on: which days a service met.
final _recentRostersProvider = StreamProvider.autoDispose<List<Roster>>((ref) {
  final today = ref.watch(todayProvider);
  return openChurch(ref).rosters(from: today.addDays(-7 * attendanceWeeks));
});

/// A service's rosters' duties, by day, from [rosters]: a day's of all its
/// rosters that are not an 活動. Null before they are read.
Map<Day, List<Duty>>? _dutiesByDay(List<Roster>? rosters, ChurchGroup group) {
  if (rosters == null) return null;
  if (group is! ServiceGroup) return const {};
  final out = <Day, List<Duty>>{};
  for (final r in rosters) {
    if (!r.isEvent && r.type == group.id) (out[r.day] ??= []).addAll(r.duties);
  }
  return out;
}

/// Who fills in a group's 人數 by its [AttendanceRecord] (AttendanceFillers),
/// its duties from the rosters read ([attendanceWeeks] back, as far as a
/// meeting is listed unfilled): none on a duty before they are read.
final attendanceFillersProvider =
    Provider.autoDispose<AttendanceFillers Function(ChurchGroup group, AttendanceRecord record)>(
      (ref) {
        final rosters = ref.watch(_recentRostersProvider).value;
        return (group, record) => AttendanceFillers(
          group,
          fillers: record.fillers,
          fillerDuties: record.fillerDuties,
          duties: _dutiesByDay(rosters, group),
        );
      },
    );

/// The 服事項目 of service [key]'s [record] nobody is on, [day], for a
/// meeting not filled in (AttendanceFillers.nobodyOn). None for a group
/// that is not a service, or before the rosters are read.
final dutiesWithNobodyProvider =
    Provider.autoDispose<List<String> Function(String key, AttendanceRecord record, Day day)>(
      (ref) {
        final fillersOf = ref.watch(attendanceFillersProvider);
        return (key, record, day) => switch (ChurchGroup.parse(key)) {
          final ServiceGroup g => fillersOf(g, record).nobodyOn(day),
          _ => const [],
        };
      },
    );

/// The 服事項目 service [key] names, read alone (not [attendanceProvider],
/// which a 同工 who fills in nothing of it is refused).
final _fillerDutiesProvider = StreamProvider.autoDispose.family<List<String>, String>(
  (ref, key) => openChurch(ref).attendance.watchFillerDuties(key),
);

/// The services that ask those on one of their 服事項目 to fill in a day's
/// 人數 (AttendanceRecord.fillerDuties), by key, with what they name and
/// their rosters' duties ([attendanceWeeks] back). Only a service I am on
/// some duty of is read.
final _myDutyFillersProvider = Provider.autoDispose<Map<String, AttendanceFillers>>((ref) {
  final uid = ref.watch(meProvider.select((m) => m.value?.uid));
  if (uid == null) return const {};
  final rosters = ref.watch(_recentRostersProvider).value ?? const <Roster>[];
  final mine = {
    for (final r in rosters)
      if (!r.isEvent && dutyHolders(r.duties, [for (final d in r.duties) d.role]).contains(uid)) r.type,
  };
  final out = <String, AttendanceFillers>{};
  for (final id in mine) {
    final group = ServiceGroup(id);
    final roles = ref.watch(_fillerDutiesProvider(group.key)).value ?? const <String>[];
    if (roles.isEmpty) continue;
    out[group.key] = AttendanceFillers(group, fillerDuties: roles, duties: _dutiesByDay(rosters, group));
  }
  return out;
});

/// The services that ask those on one of their 服事項目 to fill in a day's
/// 人數, and the days of [attendanceWeeks] back I am on one of them.
final myDutyFillsProvider = Provider.autoDispose<Map<String, Set<Day>>>((ref) {
  final uid = ref.watch(meProvider.select((m) => m.value?.uid));
  if (uid == null) return const {};
  return {
    for (final MapEntry(:key, value: f) in ref.watch(_myDutyFillersProvider).entries)
      if (f.onDutyDays(uid) case final days when days.isNotEmpty) key: days,
  };
});

/// Who fills in [group]'s 人數 as far as I know of them: me if it asks me by
/// name ([fills], myFillsProvider), and its 服事項目 if I am on one.
AttendanceFillers _myFillers(Ref ref, Member me, ChurchGroup group, Set<String> fills) {
  final onDuty = ref.watch(_myDutyFillersProvider)[group.key];
  return AttendanceFillers(
    group,
    fillers: [if (fills.contains(group.key)) me.uid],
    fillerDuties: onDuty?.fillerDuties ?? const [],
    duties: onDuty?.duties,
  );
}

/// Whether I fill in [group]'s 人數 on [day]: as [fillsAttendanceProvider],
/// but a 服事項目 it names counts only on the days I am on it; null until read.
final fillsAttendanceOnProvider = Provider.autoDispose.family<bool?, ({ChurchGroup group, Day day})>((ref, at) {
  final me = ref.watch(meProvider).value;
  if (me == null) return null;
  if (me.writesAttendance(at.group)) return true;
  final fills = ref.watch(myFillsProvider).value;
  if (fills == null) return null;
  return _myFillers(ref, me, at.group, fills).fillsOn(me, at.day);
});

/// Whether I fill in [group]'s 人數, as who sets it or one it asked to, or
/// on a 服事項目 it names some day; null until read.
final fillsAttendanceProvider = Provider.autoDispose.family<bool?, ChurchGroup>((ref, group) {
  final me = ref.watch(meProvider).value;
  if (me == null) return null;
  if (me.writesAttendance(group)) return true;
  final fills = ref.watch(myFillsProvider).value;
  if (fills == null) return null;
  return _myFillers(ref, me, group, fills).fillsSomeDay(me);
});

/// A group 回報人數 is about: a service, a 小組 (with its service) or a
/// 其他聚會, its name, and when it meets.
/// A service's [Meets] depend on whether the day has a roster and on its
/// 聚會時間 of its own ([AttendanceRecord.time], [serviceMeets]).
typedef AttendanceGroup = ({ChurchGroup group, String name, Meets Function(Day day, {MeetingTime? time}) meetsOn});

/// The groups of the church that meet (its services, 小組 by when they
/// meet, and 其他聚會), in that order, as [AttendanceGroup]s; a service
/// meets as [serviceMeets] says.
final attendanceGroupsProvider = Provider.autoDispose<List<AttendanceGroup>>(
  (ref) => attendanceGroupsOf(
    services: ref.watch(servicesProvider).value?.services ?? const <Service>[],
    smallGroups: ref.watch(smallGroupsProvider).value ?? const <SmallGroupDetails>[],
    gatherings: ref.watch(gatheringsProvider).value ?? const <Gathering>[],
    rosters: ref.watch(_recentRostersProvider).value ?? const <Roster>[],
  ),
);

/// [services], [smallGroups] and [gatherings] as [AttendanceGroup]s, in
/// that order, a service meeting on the days of [rosters] it has.
List<AttendanceGroup> attendanceGroupsOf({
  required List<Service> services,
  required List<SmallGroupDetails> smallGroups,
  required List<Gathering> gatherings,
  required Iterable<Roster> rosters,
}) {
  final held = {
    for (final r in rosters)
      if (!r.isEvent) (r.type, r.day),
  };
  // 沒有聚會: no 人數 to fill in.
  final off = {
    for (final r in rosters)
      if (!r.isEvent && r.noService) (r.type, r.day),
  };
  return [
    for (final s in services)
      (
        group: ServiceGroup(s.id),
        name: s.name,
        meetsOn: (Day day, {MeetingTime? time}) => serviceMeets(
          s.weekdays,
          roster: held.contains((s.id, day)),
          noService: off.contains((s.id, day)),
          time: time,
          weeks: s.weeks,
        ),
      ),
    for (final g in smallGroups.inMeetingOrder([for (final s in services) s.id]))
      (group: g.group, name: g.name, meetsOn: (Day _, {MeetingTime? time}) => g.meets),
    for (final g in gatherings)
      (group: GatheringGroup(g.id), name: g.name, meetsOn: (Day _, {MeetingTime? time}) => g.time.meets()),
  ];
}

/// The meetings of [group] from [attendanceWeeks] back to today that ask
/// for their 人數, newest first: none with 回報人數 off. Days [record] has
/// 人數 for are listed too, though the group no longer meets on them. A
/// service with a 聚會時間 of its own ([AttendanceRecord.time]) meets by
/// it, roster or not.
List<Day> attendanceDays(
  AttendanceGroup group, {
  required Day? since,
  AttendanceRecord record = const AttendanceRecord(),
  required Day today,
}) {
  if (since == null) return const [];
  final from = today.addDays(-7 * attendanceWeeks);
  return [
    for (var d = today; !d.isBefore(from); d = d.addDays(-1))
      if (record.days.containsKey(d) || _due(group, since: since, record: record, day: d)) d,
  ];
}

/// Whether [group] meets on [day] and asks for its 人數 then.
bool _due(AttendanceGroup group, {required Day since, required AttendanceRecord record, required Day day}) =>
    attendanceDue(
      group.meetsOn(day, time: record.time),
      since: since,
      pauses: record.pauses,
      day: day,
    );

/// [group]'s next meeting that asks for its 人數, from [today] on, within
/// [attendanceWeeks], not one marked 這次沒聚會 ahead; null if none is known
/// (a 小組 with no 聚會時間, a service with no roster ahead).
Day? nextAttendanceDay(
  AttendanceGroup group, {
  required Day? since,
  AttendanceRecord record = const AttendanceRecord(),
  required Day today,
}) {
  if (since == null) return null;
  for (var d = today; d.isBefore(today.addDays(7 * attendanceWeeks)); d = d.addDays(1)) {
    if (_due(group, since: since, record: record, day: d) && !(record.days[d]?.none ?? false)) return d;
  }
  return null;
}

/// [record]'s pauses with its 回報人數 turned on ([on]) or off from
/// [today]: off, a pause from today on; on, the one covering today ends
/// today, or goes, begun today. The weeks it was off stay asked for
/// nothing; those ended before any page looks ([attendanceWeeks]) go,
/// so turning it off and on never fills the list.
List<AttendancePause> pausesTurned(AttendanceRecord record, {required bool on, required Day today}) {
  final kept = [
    for (final p in record.pauses)
      if (!p.until.isBefore(today.addDays(-7 * (attendanceWeeks + 1)))) p,
  ];
  return on
      ? [
          for (final p in kept)
            if (!p.covers(today)) p else if (p.from.isBefore(today)) AttendancePause(from: p.from, until: today),
        ]
      : [...kept, AttendancePause.off(today)];
}

/// Whether [group] is a 小組 or a 其他聚會 whose 聚會時間 is not set yet.
bool meetsUnset(AttendanceGroup group, Day today) =>
    group.group is! ServiceGroup && group.meetsOn(today).weekday == null;

/// [group]'s latest meeting that asks for its 人數, or one filled in;
/// today's once filled in, else each morning would show 未填 (#95).
Day? latestAttendanceDay(
  AttendanceGroup group, {
  required Day since,
  required AttendanceRecord record,
  required Day today,
}) => attendanceDays(
  group,
  since: since,
  record: record,
  today: today,
).where((d) => d != today || record.days.containsKey(d)).firstOrNull;

/// How far back 首頁 asks for the 人數 still not filled in, today too.
const attendanceDueDays = 14;

/// A meeting that waits for its 人數 on 首頁, for one reminded of its
/// group's: each of the last [attendanceDueDays] days still without, until
/// filled in.
typedef AttendanceDue = ({AttendanceGroup group, Day day});

/// The meetings of [record]'s [group] from [attendanceDueDays] back to
/// [today] still without their 人數, newest first; today's with them.
List<Day> attendanceMissing(
  AttendanceGroup group, {
  required Day since,
  required AttendanceRecord record,
  required Day today,
}) => [
  for (final d in attendanceDays(
    group,
    since: since,
    record: record.copyWith(days: const {}),
    today: today,
  ))
    if (!d.isBefore(today.addDays(1 - attendanceDueDays)) && !record.days.containsKey(d)) d,
];

/// Every [AttendanceDue] of the groups I am reminded of
/// (Member.remindedAttendance, and those that asked me to fill theirs in),
/// for 首頁.
final attendanceDueProvider = Provider.autoDispose<List<AttendanceDue>>((ref) {
  final since = ref.watch(churchProvider.select((c) => c.value?.attendanceSince));
  final me = ref.watch(meProvider).value;
  if (since == null || me == null) return const [];
  final today = ref.watch(todayProvider);
  final mine = {...me.remindedAttendance, ...?ref.watch(myFillsProvider).value};
  // The days I am on a 服事項目 it names, where that is all I am asked.
  final onDuty = ref.watch(myDutyFillsProvider);
  // Nobody else reads the weeks of rosters it takes.
  if (mine.isEmpty && onDuty.isEmpty) return const [];
  return [
    for (final g in ref.watch(attendanceGroupsProvider))
      if (mine.contains(g.group.key) || onDuty.containsKey(g.group.key))
        if (ref.watch(attendanceProvider(g.group.key)).value case final record?)
          for (final day in attendanceMissing(g, since: since, record: record, today: today))
            if (mine.contains(g.group.key) || onDuty[g.group.key]!.contains(day)) (group: g, day: day),
  ];
});

/// Whether what 首頁 says of 人數 has been read: 填寫人數 for the groups I
/// am reminded of or asked to fill in, and for admins and 行政 回報人數's
/// 未填 of every group they fill in. Read side by side from this phone's
/// copy, so 首頁 shows them with my days, not a moment later; one that
/// cannot be read does not hold it up. Nothing to wait for with 回報人數
/// off, or for whom it asks nothing.
final attendanceHomeReadProvider = Provider.autoDispose<bool>((ref) {
  bool read(AsyncValue<Object?> v) => (v.hasValue || v.hasError) && !v.isReloading;
  final me = ref.watch(meProvider).value;
  final since = ref.watch(churchProvider.select((c) => c.value?.attendanceSince));
  if (me == null || since == null) return true;
  final fills = ref.watch(myFillsProvider);
  final mine = {...me.remindedAttendance, ...?fills.value, ...ref.watch(myDutyFillsProvider).keys};
  // Only for whom 首頁 has something of 人數 to show.
  if (read(fills) && mine.isEmpty && !me.overseesAttendance) return true;
  final reads = [
    fills,
    ref.watch(_recentRostersProvider),
    ref.watch(smallGroupsProvider),
    ref.watch(gatheringsProvider),
    for (final key in {
      ...mine,
      if (me.overseesAttendance)
        for (final g in ref.watch(attendanceGroupsProvider))
          if (me.writesAttendance(g.group)) g.group.key,
    })
      ref.watch(attendanceProvider(key)),
  ];
  return reads.every(read);
});

/// For admins and 行政 on 首頁: the week 回報人數 opens on, so the page
/// says the same: how many are still 未填 in it, or that today's is still
/// to fill in. Null for whoever does not oversee it, with it off, or until
/// read.
final attendanceHomeWeekProvider = Provider.autoDispose<AttendanceWeek?>((ref) {
  final me = ref.watch(meProvider).value;
  if (me == null || !me.overseesAttendance) return null;
  final since = ref.watch(churchProvider.select((c) => c.value?.attendanceSince));
  if (since == null) return null;
  final range = ref.watch(attendanceOverviewWeeksProvider);
  if (range == null) return null;
  return ref.watch(attendanceOverviewProvider(range.opens));
});

/// The Sunday of [day]'s week: 人數總覽 shows a week, Sunday to Saturday,
/// as a bulletin on Sunday reports the week just gone (#95).
Day weekOf(Day day) => day.addDays(-(day.weekday % 7));

/// A row of 人數總覽 (#93): a group's meeting on [day], and what it has
/// (null: 未填); or, this week, a group that has not met in it, with no
/// [day], and its [next] meeting (null: a 小組 with no 聚會時間).
typedef AttendanceRow = ({AttendanceGroup group, Day? day, AttendanceDay? value, Day? next});

/// One week of 人數總覽 (#95), from [sunday]: the meetings in it, and this
/// week the groups yet to meet in it, each group in the church's order
/// (attendanceGroupsProvider): a service before its 小組. Not added up:
/// people come to more than one, a service and their 小組, or two services.
@immutable
class AttendanceWeek {
  const AttendanceWeek(this.sunday, this.rows, {required this.today});

  final Day sunday;
  final List<AttendanceRow> rows;

  /// Its meetings today are not yet 未填, as on 首頁 (attendanceHomeWeekProvider).
  final Day today;

  /// Its rows by the service they are of, the service's own first, then
  /// its 小組', as [groups] has them; the 其他聚會 last, with no service.
  List<({String? service, List<AttendanceRow> rows})> sections(List<AttendanceGroup> groups) {
    String? serviceOf(AttendanceRow r) => switch (r.group.group) {
      ServiceGroup(:final id) => id,
      SmallGroup(:final service) => service,
      _ => null,
    };
    final order = [
      for (final g in groups)
        if (g.group case ServiceGroup(:final id)) id,
    ];
    final keys = {...order.where((id) => rows.any((r) => serviceOf(r) == id)), ...rows.map(serviceOf)};
    final sorted = [...keys.whereType<String>(), if (keys.contains(null)) null];
    return [
      for (final key in sorted) (service: key, rows: [...rows.where((r) => serviceOf(r) == key)]),
    ];
  }

  /// How many of its meetings are 未填: not today's, still to fill in.
  int get missing => rows.where((r) => r.day != null && r.day != today && r.value == null).length;

  /// Whether a meeting today is still to fill in.
  bool get waiting => rows.any((r) => r.day == today && r.value == null);

  /// Whether a meeting of it is listed, filled in or not.
  bool get met => rows.any((r) => r.day != null);

  /// Whether a meeting of it was filled in or is 未填: not 沒聚會 marked
  /// ahead, for a break, nor today's still to fill in.
  bool get reported => rows.any(
    (r) => switch ((r.day, r.value)) {
      (null, _) => false,
      (_, final v?) => !v.none,
      (final day?, null) => day != today,
    },
  );
}

/// A group and its 人數 filled in.
typedef AttendanceOf = ({AttendanceGroup group, AttendanceRecord record});

/// The groups 人數總覽 lists for me with their 人數: every one, for admins,
/// 行政 and a whole church's 牧者; a service's and its 小組', for its
/// 負責人 and 牧者 (#95). Null until all are read.
final _overviewRecordsProvider = Provider.autoDispose<List<AttendanceOf>?>((ref) {
  final me = ref.watch(meProvider).value;
  if (me == null || !me.seesAttendanceOverview) return const [];
  final out = <AttendanceOf>[];
  var read = true;
  for (final g in ref.watch(attendanceGroupsProvider)) {
    if (!me.readsAttendance(g.group)) continue;
    switch (ref.watch(attendanceProvider(g.group.key)).value) {
      case final record?:
        out.add((group: g, record: record));
      case null:
        read = false;
    }
  }
  return read ? out : null;
});

/// The weeks 人數總覽 turns through (#95): from the one 回報人數 came on in,
/// at most [attendanceWeeks] back, whose rosters are read, to this one; it
/// opens on the latest with anything filled in or 未填, so not on a
/// Monday's week of nothing yet; or on this one with a meeting today still
/// to fill in, unless the week before still has some 未填. Null until read.
final attendanceOverviewWeeksProvider = Provider.autoDispose<({Day first, Day last, Day opens})?>((ref) {
  final since = ref.watch(churchProvider.select((c) => c.value?.attendanceSince));
  final records = ref.watch(_overviewRecordsProvider);
  if (since == null || records == null) return null;
  final today = ref.watch(todayProvider);
  final last = weekOf(today);
  final back = weekOf(today.addDays(-7 * (attendanceWeeks - 1)));
  final first = weekOf(since).isBefore(back) ? back : weekOf(since);
  for (var w = last; !w.isBefore(first); w = w.addDays(-7)) {
    final week = attendanceWeek(records, sunday: w, since: since, today: today);
    if (week.reported) return (first: first, last: last, opens: w);
    if (w == last &&
        week.waiting &&
        attendanceWeek(records, sunday: w.addDays(-7), since: since, today: today).missing == 0) {
      return (first: first, last: last, opens: w);
    }
  }
  return (first: first, last: last, opens: last);
});

/// The week of 人數總覽 from [sunday] (#95); null until read.
final attendanceOverviewProvider = Provider.autoDispose.family<AttendanceWeek?, Day>((ref, sunday) {
  final since = ref.watch(churchProvider.select((c) => c.value?.attendanceSince));
  final records = ref.watch(_overviewRecordsProvider);
  if (since == null || records == null) return null;
  return attendanceWeek(records, sunday: sunday, since: since, today: ref.watch(todayProvider));
});

/// The week of [records] from [sunday]: what [AttendanceWeek] lists, in
/// the order of [records], so the same each week; a group's meetings by
/// day. A meeting today is listed 未填 till filled in; this week, one yet
/// to meet is listed as when it next meets. None for a service with no
/// roster ahead, nor, but those filled in, for a group an older app paused.
AttendanceWeek attendanceWeek(
  List<AttendanceOf> records, {
  required Day sunday,
  required Day since,
  required Day today,
}) {
  final rows = <AttendanceRow>[];
  for (final (group: g, :record) in records) {
    var listed = false;
    for (var d = sunday; d.isBefore(sunday.addDays(7)) && !d.isAfter(today); d = d.addDays(1)) {
      final value = record.days[d];
      if (value == null && !_due(g, since: since, record: record, day: d)) continue;
      rows.add((group: g, day: d, value: value, next: null));
      listed = true;
    }
    if (listed || sunday != weekOf(today) || record.pauseOn(today) != null) continue;
    // Only what is still to meet this week: one that does not (隔週, no
    // roster, 這次沒聚會) is not listed.
    if (nextAttendanceDay(g, since: since, record: record, today: today) case final next?) {
      if (next.isBefore(sunday.addDays(7))) rows.add((group: g, day: null, value: null, next: next));
    } else if (meetsUnset(g, today)) {
      rows.add((group: g, day: null, value: null, next: null));
    }
  }
  return AttendanceWeek(sunday, rows, today: today);
}

/// 聚會人數.csv's meetings (匯出): those of [records] from the day
/// 回報人數 came on ([since]), or the first filled in, to [today], oldest
/// first, a day's in the order of [records]: each filled in, and, within
/// [attendanceWeeks], each that asked for its 人數, 未填 till filled in,
/// today's too. [nameOf] names
/// the 小組 one met with.
List<AttendanceLine> attendanceLines(
  List<AttendanceOf> records, {
  required Day since,
  required Day today,
  required String Function(String key) nameOf,
}) {
  // 未填 only as far back as the pages list them: before, a pause may be
  // gone (pausesTurned) and a 小組 may have met on another day.
  final asked = today.addDays(-7 * attendanceWeeks);
  var from = since;
  for (final (group: _, :record) in records) {
    for (final d in record.days.keys) {
      if (d.isBefore(from)) from = d;
    }
  }
  return [
    for (var d = from; !d.isAfter(today); d = d.addDays(1))
      for (final (group: g, :record) in records)
        if (record.days[d] != null || !d.isBefore(asked) && _due(g, since: since, record: record, day: d))
          (
            day: d,
            group: g.name,
            value: record.days[d],
            withName: switch (record.days[d]?.withGroup) {
              final key? => nameOf(key),
              null => null,
            },
          ),
  ];
}

/// Reads, once, the 人數 of every group 人數總覽 lists for me and makes
/// [attendanceLines] of them, the days each service met by all its
/// rosters since; null with 回報人數 off.
Future<List<AttendanceLine>?> loadAttendanceLines(WidgetRef ref) async {
  final since = ref.read(churchProvider).value?.attendanceSince;
  final me = ref.read(meProvider).value;
  if (since == null || me == null) return null;
  final today = ref.read(todayProvider);
  final data = ref.churchData;
  final (services, smallGroups, gatherings) = (
    ref.read(servicesProvider.future),
    ref.read(smallGroupsProvider.future),
    ref.read(gatheringsProvider.future),
  );
  final (settings, small, others, rosters) = await (
    services,
    smallGroups,
    gatherings,
    data.pastRosters(from: since, before: today.addDays(1)),
  ).wait;
  final groups = attendanceGroupsOf(
    services: settings.services,
    smallGroups: small,
    gatherings: others,
    rosters: rosters,
  );
  final mine = [
    for (final g in groups)
      if (me.writesAttendance(g.group)) g,
  ];
  final records = await Future.wait([for (final g in mine) data.attendance.watch(g.group.key).first]);
  final names = {for (final g in groups) g.group.key: g.name};
  return attendanceLines(
    [for (final (i, g) in mine.indexed) (group: g, record: records[i])],
    since: since,
    today: today,
    nameOf: (key) => names[key] ?? key.split(':').last,
  );
}
