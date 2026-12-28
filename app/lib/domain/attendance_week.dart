import 'package:flutter/foundation.dart';

import 'day.dart';
import 'models.dart';

export 'day.dart' show weekOf;

/// 人數統計's weeks (#85, #93, #95): which meetings of a group ask for their
/// 人數 and when, its 人數統計 turned on and off, and one week of 人數總覽.
/// Pure: the state layer reads the groups, their records and rosters, and
/// asks these.

/// How far back a group's page lists its meetings.
const attendanceWeeks = 12;

/// The Sunday of the earliest week 人數統計 and 奉獻統計 turn back to.
Day earliestWeekShown(Day today) => weekOf(today).addDays(-7 * (attendanceWeeks - 1));

/// [groups] with each service's 小組 after it, then the rest, the 事工 last.
List<AttendanceGroup> attendanceByService(List<AttendanceGroup> groups) {
  final services = [
    for (final g in groups)
      if (g.group is ServiceGroup) g,
  ];
  final listed = [
    for (final s in services) ...[
      s,
      for (final g in groups)
        if (g.group case SmallGroup(:final service) when service == (s.group as ServiceGroup).id) g,
    ],
  ];
  final rest = [
    for (final g in groups)
      if (!listed.contains(g)) g,
  ];
  return [...listed, ...rest.where((g) => g.group is! MinistryGroup), ...rest.where((g) => g.group is MinistryGroup)];
}

/// A group 人數統計 is about: a service, a 小組 (with its service), a
/// 其他聚會 or a 事工 (#74), its name, and when it meets.
/// A service's [Meets] depend on whether the day has a roster and on its
/// 聚會時間 of its own ([AttendanceRecord.time], [serviceMeets]); a 事工's
/// are its [AttendanceRecord.time] alone, none until set.
typedef AttendanceGroup = ({ChurchGroup group, String name, Meets Function(Day day, {MeetingTime? time}) meetsOn});

/// 事工 [m] as an [AttendanceGroup]: it meets by the 聚會時間 its
/// attendance record has (#74), never without one.
AttendanceGroup ministryAttendance(Ministry m) => (
  group: MinistryGroup(m.id),
  name: m.name,
  meetsOn: (Day _, {MeetingTime? time}) => (time ?? const MeetingTime()).meets(),
);

/// [AttendanceWeek.sections]' section of the 事工, between the services'
/// and the 其他聚會 (null).
const ministriesSection = 'ministry:';

/// The meetings of [group] from [attendanceWeeks] back to today that ask
/// for their 人數, newest first: none with 人數統計 off. Days [record] has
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
      if (record.days.containsKey(d) || attendanceAskedOn(group, since: since, record: record, day: d)) d,
  ];
}

/// Whether [group] meets on [day] and asks for its 人數 then.
bool attendanceAskedOn(
  AttendanceGroup group, {
  required Day since,
  required AttendanceRecord record,
  required Day day,
}) => attendanceDue(
  group.meetsOn(day, time: record.time),
  since: since,
  pauses: record.pauses,
  moves: record.moves,
  day: day,
);

/// Whether 人數總覽 lists [group]'s [day] as 沒有聚會: a day it would meet
/// on its weekday but is not asked, for a service marked 沒有聚會, a pause
/// that ended or covers it, or a week it does not meet (隔週, 第幾個週五).
/// Not one filled in (listed anyway), nor before 人數統計 came on, nor
/// with 人數統計 off for good (a pause with no end), nor a day before it
/// began (a service by its rosters, a 小組 before its first meeting).
bool attendanceOffOn(
  AttendanceGroup group, {
  required Day since,
  required AttendanceRecord record,
  required Day day,
}) {
  if (day.isBefore(since) || record.days.containsKey(day)) return false;
  if (attendanceAskedOn(group, since: since, record: record, day: day)) return false;
  final meets = group.meetsOn(day, time: record.time);
  // 改到別天 (#93): moved, not off.
  if (meets.movedOut || record.moves.containsKey(day) || !meets.onWeekdayOf(day)) return false;
  if (record.pauseOn(day)?.until == AttendancePause.forever) return false;
  if (meets.off) return true;
  final start = meets.startsOn;
  if (meets.roster != null && (start == null || day.isBefore(start))) return false;
  return start == null || !day.isBefore(start);
}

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
    if (attendanceAskedOn(group, since: since, record: record, day: d) && !(record.days[d]?.none ?? false)) return d;
  }
  return null;
}

/// [pauses] with what they pause (人數統計, a service's 奉獻統計) turned on
/// ([on]) or off from [today]: off, a pause from today on; on, the one covering today ends
/// today, or goes, begun today. The weeks it was off stay asked for
/// nothing; those ended before any page looks ([attendanceWeeks]) go,
/// so turning it off and on never fills the list.
List<AttendancePause> pausesTurned(List<AttendancePause> pauses, {required bool on, required Day today}) {
  final kept = [
    for (final p in pauses)
      if (!p.until.isBefore(today.addDays(-7 * (attendanceWeeks + 1)))) p,
  ];
  return on
      ? [
          for (final p in kept)
            if (!p.covers(today)) p else if (p.from.isBefore(today)) AttendancePause(from: p.from, until: today),
        ]
      : [...kept, AttendancePause.off(today)];
}

/// Whether [group]'s 人數統計 is on today (the switch on its 人數 page): not
/// paused, and a 事工, which meets none by default (2026-12-08), only once
/// its 聚會時間 is set; one with no weekday asks for nothing, so it shows
/// off, as does one that only named who fills it in.
bool attendanceOn(ChurchGroup group, AttendanceRecord record, Day today) =>
    record.pauseOn(today) == null && (group is! MinistryGroup || record.time?.weekday != null);

/// Whether [group] is a 小組 or a 其他聚會 whose 聚會時間 is not set yet.
/// Not a 事工: most never report, and one does once its 聚會時間 is set.
bool meetsUnset(AttendanceGroup group, Day today) =>
    group.group is! ServiceGroup && group.group is! MinistryGroup && group.meetsOn(today).weekday == null;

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

/// A row of 人數總覽 (#93): a group's meeting on [day], and what it has
/// (null: 未填), with the 服事項目 it names nobody is on then ([nobodyOn]:
/// 這天沒排招待, AttendanceFillers.nobodyOn); or, this week, a group that
/// has not met in it, with no [day], and its [next] meeting (null: a 小組
/// with no 聚會時間). An [off] row is a day it does not meet and nothing
/// is asked (attendanceOffOn): 沒有聚會, greyed, nothing to fill in, never
/// 未填.
typedef AttendanceRow = ({
  AttendanceGroup group,
  Day? day,
  AttendanceDay? value,
  Day? next,
  List<String> nobodyOn,
  bool off,
});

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
  /// its 小組', as [groups] has them; then the 其他聚會, with no service;
  /// the 事工 ([ministriesSection]) last (2026-12-13).
  List<({String? service, List<AttendanceRow> rows})> sections(List<AttendanceGroup> groups) {
    String? serviceOf(AttendanceRow r) => switch (r.group.group) {
      ServiceGroup(:final id) => id,
      SmallGroup(:final service) => service,
      MinistryGroup() => ministriesSection,
      _ => null,
    };
    final order = [
      for (final g in groups)
        if (g.group case ServiceGroup(:final id)) id,
    ];
    final keys = {...order.where((id) => rows.any((r) => serviceOf(r) == id)), ...rows.map(serviceOf)};
    final sorted = [
      ...keys.whereType<String>().where((k) => k != ministriesSection),
      if (keys.contains(null)) null,
      if (keys.contains(ministriesSection)) ministriesSection,
    ];
    return [
      for (final key in sorted) (service: key, rows: [...rows.where((r) => serviceOf(r) == key)]),
    ];
  }

  /// How many of its meetings are 未填: not today's, still to fill in.
  int get missing => rows.where((r) => r.day != null && !r.off && r.day != today && r.value == null).length;

  /// Whether a meeting today is still to fill in.
  bool get waiting => rows.any((r) => r.day == today && !r.off && r.value == null);

  /// Whether a meeting of it is listed, filled in or not.
  bool get met => rows.any((r) => r.day != null && !r.off);

  /// Whether a meeting of it was filled in or is 未填: not 沒聚會 marked
  /// ahead, for a break, nor today's still to fill in.
  bool get reported => rows.any(
    (r) => switch ((r.day, r.value)) {
      _ when r.off => false,
      (null, _) => false,
      (_, final v?) => !v.none,
      (final day?, null) => day != today,
    },
  );
}

/// A group and its 人數 filled in.
typedef AttendanceOf = ({AttendanceGroup group, AttendanceRecord record});

/// The week of [records] from [sunday]: what [AttendanceWeek] lists, in
/// the order of [records], so the same each week; a group's meetings by
/// day. A meeting today is listed 未填 till filled in; this week, one yet
/// to meet is listed as when it next meets. None for a service with no
/// roster ahead, nor, but those filled in, for a group an older app paused.
/// A meeting 未填 says the 服事項目 nobody is on by [fillersOf] (none
/// without).
AttendanceWeek attendanceWeek(
  List<AttendanceOf> records, {
  required Day sunday,
  required Day since,
  required Day today,
  AttendanceFillers Function(ChurchGroup group, AttendanceRecord record)? fillersOf,
}) {
  final rows = <AttendanceRow>[];
  for (final (group: g, :record) in records) {
    var listed = false;
    final first = rows.length;
    for (var d = sunday; d.isBefore(sunday.addDays(7)) && !d.isAfter(today); d = d.addDays(1)) {
      final value = record.days[d];
      if (value == null && !attendanceAskedOn(g, since: since, record: record, day: d)) continue;
      final nobodyOn = value == null ? fillersOf?.call(g.group, record).nobodyOn(d) : null;
      rows.add((group: g, day: d, value: value, next: null, nobodyOn: nobodyOn ?? const [], off: false));
      listed = true;
    }
    // A day it does not meet, listed greyed: a break, a week off, 沒有聚會.
    for (var d = sunday; d.isBefore(sunday.addDays(7)); d = d.addDays(1)) {
      if (attendanceOffOn(g, since: since, record: record, day: d)) {
        rows.add((group: g, day: d, value: null, next: null, nobodyOn: const [], off: true));
      }
    }
    // Its days in order, the ones off among the rest.
    rows.setRange(first, rows.length, [...rows.sublist(first)]..sort((a, b) => a.day!.compareTo(b.day!)));
    if (listed || sunday != weekOf(today) || record.pauseOn(today) != null) continue;
    // Only what is still to meet this week: one that does not (隔週, no
    // roster, 這次沒聚會) is not listed.
    if (nextAttendanceDay(g, since: since, record: record, today: today) case final next?) {
      if (next.isBefore(sunday.addDays(7))) {
        rows.add((group: g, day: null, value: null, next: next, nobodyOn: const [], off: false));
      }
    } else if (meetsUnset(g, today)) {
      rows.add((group: g, day: null, value: null, next: null, nobodyOn: const [], off: false));
    }
  }
  return AttendanceWeek(sunday, rows, today: today);
}

/// The weeks 人數總覽 turns through (#95), by their Sundays: from the earlier
/// of the one 人數統計 came on in ([since]) and the earliest filled in, at
/// most [attendanceWeeks] back, whose rosters are read, to this one. It opens
/// on the latest with anything filled in or 未填, so not on a Monday's week
/// of nothing yet; or on this one with a meeting today still to fill in,
/// unless the week before still has some 未填; never on one before [since]'s,
/// which are only turned back to.
({Day first, Day last, Day opens}) attendanceOverviewWeeks(
  List<AttendanceOf> records, {
  required Day since,
  required Day today,
}) {
  final last = weekOf(today);
  final back = earliestWeekShown(today);
  final earliest = records.expand((r) => r.record.days.keys).fold(since, (a, d) => d.isBefore(a) ? d : a);
  final first = weekOf(earliest).isBefore(back) ? back : weekOf(earliest);
  final opensFrom = weekOf(since).isBefore(back) ? back : weekOf(since);
  for (var w = last; !w.isBefore(opensFrom); w = w.addDays(-7)) {
    final week = attendanceWeek(records, sunday: w, since: since, today: today);
    if (week.reported) return (first: first, last: last, opens: w);
    if (w == last &&
        week.waiting &&
        attendanceWeek(records, sunday: w.addDays(-7), since: since, today: today).missing == 0) {
      return (first: first, last: last, opens: w);
    }
  }
  return (first: first, last: last, opens: last);
}
