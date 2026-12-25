import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;

import '../domain/day.dart';
import '../domain/export.dart';
import '../domain/attendance_week.dart';
import '../domain/models.dart';
import '../domain/stats_period.dart';
import 'providers.dart';
import 'read.dart';

export '../domain/attendance_week.dart';

/// 回報人數 (#85): which meetings ask for their 人數, and what was filled in.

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
final attendanceRostersProvider = StreamProvider.autoDispose<List<Roster>>((ref) {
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
        final rosters = ref.watch(attendanceRostersProvider).value;
        return (group, record) => AttendanceFillers(
          group,
          fillers: record.fillers,
          fillerDuties: record.fillerDuties,
          duties: _dutiesByDay(rosters, group),
        );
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
/// some duty of is read. Null until they are read.
final _myDutyFillersProvider = Provider.autoDispose<Map<String, AttendanceFillers>?>((ref) {
  final meState = ref.watch(meProvider);
  final uid = meState.value?.uid;
  final rostersState = ref.watch(attendanceRostersProvider);
  if (uid == null) return isRead(meState) ? const {} : null;
  final rosters = rostersState.value ?? const <Roster>[];
  var pending = !isRead(rostersState);
  final out = <String, AttendanceFillers>{};
  for (final id in _servicesIAmOnDutyOf(rosters, uid)) {
    final group = ServiceGroup(id);
    final rolesState = ref.watch(_fillerDutiesProvider(group.key));
    if (!isRead(rolesState)) pending = true;
    final roles = rolesState.value ?? const <String>[];
    if (roles.isEmpty) continue;
    out[group.key] = AttendanceFillers(group, fillerDuties: roles, duties: _dutiesByDay(rosters, group));
  }
  return pending ? null : out;
});

/// The IDs of the services whose recent [rosters] have [uid] on a duty.
Set<String> _servicesIAmOnDutyOf(List<Roster> rosters, String uid) => {
  for (final r in rosters)
    if (!r.isEvent && dutyHolders(r.duties, [for (final d in r.duties) d.role]).contains(uid)) r.type,
};

/// The services that ask those on one of their 服事項目 to fill in a day's
/// 人數, and the days of [attendanceWeeks] back I am on one of them. Null
/// until read.
final myDutyFillsProvider = Provider.autoDispose<Map<String, Set<Day>>?>((ref) {
  final uid = ref.watch(meProvider.select((m) => m.value?.uid));
  final fillers = ref.watch(_myDutyFillersProvider);
  if (fillers == null) return null;
  if (uid == null) return const {};
  return {
    for (final MapEntry(:key, value: f) in fillers.entries)
      if (f.onDutyDays(uid) case final days when days.isNotEmpty) key: days,
  };
});

/// Who fills in [group]'s 人數 as far as I know of them: me if it asks me by
/// name ([fills], myFillsProvider), and its 服事項目 if I am on one.
AttendanceFillers _myFillers(Ref ref, Member me, ChurchGroup group, Set<String> fills) {
  final onDuty = ref.watch(_myDutyFillersProvider)?[group.key];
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

/// The groups of the church that meet (its services, 小組 by when they
/// meet, 其他聚會, and 事工 by the 聚會時間 their records have, #74), in
/// that order, as [AttendanceGroup]s; a service meets as [serviceMeets]
/// says. Null until what they are made of is read; one that cannot be read
/// is none of them, and does not hold it up.
final attendanceGroupsProvider = Provider.autoDispose<List<AttendanceGroup>?>((ref) {
  final services = ref.watch(servicesProvider);
  final smallGroups = ref.watch(smallGroupsProvider);
  final gatherings = ref.watch(gatheringsProvider);
  final ministries = ref.watch(ministriesProvider);
  final rosters = ref.watch(attendanceRostersProvider);
  if (![services, smallGroups, gatherings, ministries, rosters].every(isRead)) return null;
  return attendanceGroupsOf(
    services: services.value?.services ?? const <Service>[],
    smallGroups: smallGroups.value ?? const <SmallGroupDetails>[],
    gatherings: gatherings.value ?? const <Gathering>[],
    ministries: ministries.value?.ministries ?? const <Ministry>[],
    rosters: rosters.value ?? const <Roster>[],
  );
});

/// [services], [smallGroups], [gatherings] and [ministries] as
/// [AttendanceGroup]s, in that order, a service meeting on the days of
/// [rosters] it has.
List<AttendanceGroup> attendanceGroupsOf({
  required List<Service> services,
  required List<SmallGroupDetails> smallGroups,
  required List<Gathering> gatherings,
  List<Ministry> ministries = const [],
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
  // 改到別天 (#93): meeting on the day it moved to, not the one it left.
  final movedIn = {
    for (final r in rosters)
      if (!r.isEvent && r.movedFrom != null) (r.type, r.day),
  };
  final movedOut = {
    for (final r in rosters)
      if (!r.isEvent && r.noService && r.movedTo != null) (r.type, r.day),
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
          movedIn: movedIn.contains((s.id, day)),
          movedOut: movedOut.contains((s.id, day)),
          time: time,
          weeks: s.weeks,
        ),
      ),
    for (final g in smallGroups.inMeetingOrder([for (final s in services) s.id]))
      (group: g.group, name: g.name, meetsOn: (Day _, {MeetingTime? time}) => g.meets),
    for (final g in gatherings)
      (group: GatheringGroup(g.id), name: g.name, meetsOn: (Day _, {MeetingTime? time}) => g.time.meets()),
    for (final m in ministries) ministryAttendance(m),
  ];
}

/// Every [AttendanceDue] of the groups I am reminded of
/// (Member.remindedAttendance, and those that asked me to fill theirs in),
/// for 首頁. Null until what it takes is read, side by side from this
/// phone's copy, so 首頁 shows it with my days, not a moment after: the
/// groups, who asks me, and the 人數 of each group that does. One that
/// cannot be read does not hold it up.
final attendanceDueProvider = Provider.autoDispose<List<AttendanceDue>?>((ref) {
  final meState = ref.watch(meProvider);
  final church = ref.watch(churchProvider);
  final me = meState.value;
  final since = church.value?.attendanceSince;
  if (me == null || since == null) return isRead(meState) && isRead(church) ? const [] : null;
  final today = ref.watch(todayProvider);
  final fillsState = ref.watch(myFillsProvider);
  final fills = fillsState.value ?? const <String>{};
  final mine = {...me.remindedAttendance, ...fills};
  // The days I am on a 服事項目 it names, where that is all I am asked.
  final onDuty = ref.watch(myDutyFillsProvider);
  // Watched either way, so they are read side by side with the rest.
  final groups = ref.watch(attendanceGroupsProvider);
  if (!isRead(fillsState) || onDuty == null) return null;
  // Asked nothing: not held up by the groups.
  if (mine.isEmpty && onDuty.isEmpty) return const [];
  if (groups == null) return null;
  var pending = false;
  final out = <AttendanceDue>[];
  for (final g in groups) {
    if (!mine.contains(g.group.key) && !onDuty.containsKey(g.group.key)) continue;
    final record = ref.watch(attendanceProvider(g.group.key));
    if (!isRead(record)) pending = true;
    if (record.value case final record?) {
      for (final day in attendanceMissing(g, since: since, record: record, today: today)) {
        // A 負責人 taken off its 負責回報 (leadsOff) is not asked, but by name or on a duty.
        if (me.remindedOf(g.group.key, [if (fills.contains(g.group.key)) me.uid], record.leadsOff) ||
            (onDuty[g.group.key]?.contains(day) ?? false)) {
          out.add((group: g, day: day));
        }
      }
    }
  }
  return pending ? null : out;
});

/// For admins and 行政 on 首頁: the week 回報人數 opens on, so the page
/// says the same: how many are still 未填 in it, or that today's is still
/// to fill in. Data null for whoever does not oversee it, with it off, or
/// when it cannot be read; loading until read, side by side with the rest
/// of 首頁 (see [attendanceDueProvider]).
final attendanceHomeWeekProvider = Provider.autoDispose<AsyncValue<AttendanceWeek?>>((ref) {
  final meState = ref.watch(meProvider);
  final church = ref.watch(churchProvider);
  final me = meState.value;
  final since = church.value?.attendanceSince;
  if (me == null || since == null) {
    return isRead(meState) && isRead(church) ? const AsyncData(null) : const AsyncLoading();
  }
  if (!me.overseesAttendance) return const AsyncData(null);
  final range = ref.watch(attendanceOverviewWeeksProvider);
  if (range == null) return const AsyncLoading();
  return AsyncData(ref.watch(attendanceOverviewProvider(range.opens)));
});

/// The groups 人數總覽 lists for me with their 人數: those I fill in or see
/// ([MemberPowers.readsAttendance]): every one, for admins and 行政; a
/// service's and its 小組', for its 負責人; for a 牧者 what
/// [MemberPowers.seesAttendance] allows (#95). Null until all are read; one that cannot be read is
/// left out, and does not hold it up.
final _overviewRecordsProvider = Provider.autoDispose<List<AttendanceOf>?>((ref) {
  final meState = ref.watch(meProvider);
  final me = meState.value;
  if (me == null) return isRead(meState) ? const [] : null;
  if (!me.seesAttendanceOverview) return const [];
  final groups = ref.watch(attendanceGroupsProvider);
  if (groups == null) return null;
  final out = <AttendanceOf>[];
  var pending = false;
  for (final g in groups) {
    if (!me.readsAttendance(g.group)) continue;
    final state = ref.watch(attendanceProvider(g.group.key));
    switch (state.value) {
      case final record?:
        out.add((group: g, record: record));
      case null:
        if (!isRead(state)) pending = true;
    }
  }
  return pending ? null : out;
});

/// Group [key]'s 人數 from [from] on: as far back as a chart by the month or
/// year goes, read only for the group and the period it shows.
final attendanceSinceProvider = StreamProvider.autoDispose.family<AttendanceRecord, ({String key, Day from})>(
  (ref, a) => openChurch(ref).attendance.watch(a.key, from: a.from),
);

/// The groups 人數統計's chart is of, one at a time: those 人數總覽 lists
/// for me, less the 事工 that never took their 人數. Null until read.
final attendanceStatsGroupsProvider = Provider.autoDispose<List<AttendanceGroup>?>((ref) {
  final today = ref.watch(todayProvider);
  if (ref.watch(churchProvider.select((c) => c.value?.attendanceSince)) == null) return const [];
  final records = ref.watch(_overviewRecordsProvider);
  if (records == null) return null;
  return [
    for (final (:group, :record) in records)
      if (record.days.isNotEmpty || group.group is! MinistryGroup || attendanceOn(group.group, record, today)) group,
  ];
});

/// The record 人數統計's chart of [key] is made of: for the weeks, what the
/// other pages read already ([attendanceProvider]).
ProviderBase<AsyncValue<AttendanceRecord>> attendanceStatsRecordProvider(
  String key,
  StatsPeriod period,
  Day today,
) => period == StatsPeriod.weeks
    ? attendanceProvider(key)
    : attendanceSinceProvider((key: key, from: statsFrom(today, period)));

/// The weeks 人數總覽 turns through (attendanceOverviewWeeks); null until
/// read.
final attendanceOverviewWeeksProvider = Provider.autoDispose<({Day first, Day last, Day opens})?>((ref) {
  final since = ref.watch(churchProvider.select((c) => c.value?.attendanceSince));
  final records = ref.watch(_overviewRecordsProvider);
  if (since == null || records == null) return null;
  return attendanceOverviewWeeks(records, since: since, today: ref.watch(todayProvider));
});

/// The week of 人數總覽 from [sunday] (#95); null until read.
final attendanceOverviewProvider = Provider.autoDispose.family<AttendanceWeek?, Day>((ref, sunday) {
  final since = ref.watch(churchProvider.select((c) => c.value?.attendanceSince));
  final records = ref.watch(_overviewRecordsProvider);
  if (since == null || records == null) return null;
  return attendanceWeek(
    records,
    sunday: sunday,
    since: since,
    today: ref.watch(todayProvider),
    fillersOf: ref.watch(attendanceFillersProvider),
  );
});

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
        if (record.days[d] != null || !d.isBefore(asked) && attendanceAskedOn(g, since: since, record: record, day: d))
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
  final (services, smallGroups, gatherings, ministries) = (
    ref.read(servicesProvider.future),
    ref.read(smallGroupsProvider.future),
    ref.read(gatheringsProvider.future),
    ref.read(ministriesProvider.future),
  );
  final (settings, small, others, works, rosters) = await (
    services,
    smallGroups,
    gatherings,
    ministries,
    data.pastRosters(from: since, before: today.addDays(1)),
  ).wait;
  final groups = attendanceGroupsOf(
    services: settings.services,
    smallGroups: small,
    gatherings: others,
    ministries: works.ministries,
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
