import 'package:flutter/foundation.dart';

import 'day.dart';
import 'limits.dart';
import 'models.dart';
import 'name_order.dart';

/// 人數統計 (#85): with it on (Church.attendanceSince), the leads of each
/// group fill in how many came to its meetings, and whoever else it asks
/// to. A group is a service, a 小組 or a 其他聚會, by its key
/// (ChurchGroup.key); functions/src/attendance.ts reminds them, by the
/// same rules.

/// When a group meets. A service, unless its 聚會時間 says otherwise: on
/// its [weekday], or any of its [weekdays] when it meets on several, when
/// that day has a roster ([roster], whether it has);
/// with one from [startsOn], by its rosters before then.
/// Else on [weekday], every [every] weeks from [startsOn], a day it met;
/// or, with [monthWeeks], those weeks of each month (第 1、3 個週五), from
/// [startsOn] on.
@immutable
class Meets {
  const Meets({
    this.weekday,
    this.weekdays = const [],
    this.roster,
    this.every = 1,
    this.startsOn,
    this.monthWeeks = const [],
    this.weeks,
    this.off = false,
    this.movedIn = false,
    this.movedOut = false,
  });

  final int? weekday;
  final List<int> weekdays;

  /// 改到別天 (#93): a service's meeting was moved to the day asked about
  /// (its roster has movedFrom), so it meets that day, whatever its weekday.
  final bool movedIn;

  /// 改到別天 (#93): moved away from the day asked about (its roster has
  /// movedTo): it does not meet, nor is it listed 沒聚會.
  final bool movedOut;

  /// Marked 沒有聚會 on the day asked about: a service's day with that on
  /// its roster (人數總覽 lists it, greyed).
  final bool off;

  /// Whether it meets on [day]'s day of the week.
  bool onWeekdayOf(Day day) => weekdays.isNotEmpty ? weekdays.contains(day.weekday) : day.weekday == weekday;

  /// Null for one that meets with or without a roster.
  final bool? roster;
  final int every;
  final Day? startsOn;
  final List<int> monthWeeks;

  /// A service's that meets on fewer weeks than every one: those weeks
  /// only, when not by its rosters.
  final MeetingWeeks? weeks;
}

/// 聚會時間 (人數統計): on [weekday] (1 = Monday … 7 = Sunday) every
/// [every] weeks (1 or 2) from [startsOn], a day it met; or, with
/// [monthWeeks] (1–4), those weeks of each month (第 1、3 個週五) from
/// [startsOn] on. A 小組's or a 其他聚會's; a service's when not by its
/// rosters, its [weekday] the service's.
@immutable
class MeetingTime {
  const MeetingTime({this.weekday, this.every = 1, this.startsOn, this.monthWeeks = const []});

  final int? weekday;
  final int every;
  final Day? startsOn;
  final List<int> monthWeeks;

  /// When it meets, for [attendanceDue]; [weekday] for a service's.
  Meets meets({int? weekday}) =>
      Meets(weekday: weekday ?? this.weekday, every: every, startsOn: startsOn, monthWeeks: monthWeeks);

  @override
  bool operator ==(Object other) =>
      other is MeetingTime &&
      other.weekday == weekday &&
      other.every == every &&
      other.startsOn == startsOn &&
      listEquals(other.monthWeeks, monthWeeks);

  @override
  int get hashCode => Object.hash(weekday, every, startsOn, Object.hashAll(monthWeeks));
}

/// From this day on a service is asked every time it meets, roster or
/// not (2026-11-25: whether a meeting had a roster says nothing of
/// whether it met); before it, as it was: by its rosters, or by a 聚會時間
/// of its own. functions/src/attendance.ts EVERY_MEETING_FROM is the same.
final everyMeetingFrom = Day(2026, 11, 26);

/// When a service meeting on [weekdays] meets on a day, [roster] whether
/// that day has one, [noService] whether it is marked 沒有聚會: every time
/// it meets, on its [weekdays] and its weeks ([weeks], Service.weeks:
/// every other, or some of each month), but not on a 沒有聚會; and on a
/// day off its weeks it still has a roster for (one saved before it
/// changed). Before [everyMeetingFrom], by its rosters, or every week from
/// a 聚會時間 of every week of its own ([time], AttendanceRecord.time:
/// 每週都填人數, #93) when that began first.
/// functions/src/attendance.ts serviceMeets is the same
/// (testdata/church_rules.json, serviceMeets).
Meets serviceMeets(
  List<int> weekdays, {
  required bool roster,
  bool noService = false,
  bool movedIn = false,
  bool movedOut = false,
  MeetingTime? time,
  MeetingWeeks? weeks,
}) {
  if (movedOut) return Meets(weekdays: weekdays, movedOut: true);
  if (movedIn) return Meets(weekdays: weekdays, movedIn: true);
  if (noService) return Meets(weekdays: weekdays, roster: false, off: true);
  final repeats = weeks != null && (weeks.every == 2 || weeks.monthWeeks.isNotEmpty);
  final everyWeek = time != null && time.every == 1 && time.monthWeeks.isEmpty;
  // Null: every time it meets, from always.
  final Day? from = switch (time?.startsOn) {
    _ when !everyWeek => everyMeetingFrom,
    null => null,
    final began => began.isBefore(everyMeetingFrom) ? began : everyMeetingFrom,
  };
  return Meets(
    weekdays: weekdays,
    startsOn: from,
    roster: from == null ? null : roster,
    weeks: repeats && !roster ? weeks : null,
  );
}

/// A 其他聚會 (churches/{cid}/gatherings/{id}): a group whose 人數 are
/// asked for and nothing else, like 禱告會 or 長者共餐, by [time]; those
/// asked to fill them in are its [AttendanceRecord.fillers].
@immutable
class Gathering {
  const Gathering({required this.id, required this.name, this.time = const MeetingTime(), this.order});

  /// Empty for one not made yet.
  final String id;
  final String name;
  final MeetingTime time;

  /// Where it is among the 其他聚會, as dragged (orderGatherings); null for
  /// one never placed, after them (byOrder). Saving one keeps it.
  final int? order;

  /// What [byOrder] sorts it by.
  Place get place => (order: order, name: name);

  Gathering copyWith({String? name, MeetingTime? time, int? Function()? order}) => Gathering(
    id: id,
    name: name ?? this.name,
    time: time ?? this.time,
    order: order == null ? this.order : order(),
  );

  @override
  bool operator ==(Object other) =>
      other is Gathering && other.id == id && other.name == name && other.time == time && other.order == order;

  @override
  int get hashCode => Object.hash(id, name, time, order);
}

/// Where a 小組 or a 其他聚會 is in its list: [order] as dragged, null for
/// one never placed.
typedef Place = ({int? order, String name});

/// How the church lists its 小組 and its 其他聚會: in the order dragged,
/// those never placed after them, by name.
int byOrder(Place a, Place b) => switch ((a.order, b.order)) {
  (final x?, final y?) when x != y => x.compareTo(y),
  (_?, null) => -1,
  (null, _?) => 1,
  _ => compareNames(a.name, b.name),
};

/// One of a group's pauses: no meeting is asked for from [from] until,
/// not including, [until]. Kept once over, so the weeks it covered never
/// turn 未填. A group's 人數統計 turned off is one open to [forever];
/// turned on again, it ends that day. Older apps set some to a day
/// (暫停到某一天).
@immutable
class AttendancePause {
  const AttendancePause({required this.from, required this.until});

  /// Turned off from [from], until turned on again.
  AttendancePause.off(this.from) : until = forever;

  /// The end of a pause with none.
  static final forever = Day(9999, 12, 31);

  final Day from;
  final Day until;

  bool covers(Day day) => !day.isBefore(from) && day.isBefore(until);

  @override
  bool operator ==(Object other) => other is AttendancePause && other.from == from && other.until == until;

  @override
  int get hashCode => Object.hash(from, until);
}

/// Whether a group that [meets] so meets on [day] and is asked its 人數: not
/// before [since] (人數統計 turned on), nor while one of [pauses] covers it
/// (testdata/church_rules.json, attendanceDue).
bool attendanceDue(
  Meets meets, {
  required Day since,
  List<AttendancePause> pauses = const [],
  Map<Day, Day> moves = const {},
  required Day day,
}) {
  if (day.isBefore(since) || pauses.any((p) => p.covers(day))) return false;
  // 改到別天 (#93): [moves] a 小組's or 其他聚會's, from: to; a service's
  // by its rosters (Meets.movedIn, Meets.movedOut).
  if (meets.movedOut || moves.containsKey(day)) return false;
  if (meets.movedIn || moves.containsValue(day)) return true;
  if (!meets.onWeekdayOf(day)) return false;
  final start = meets.startsOn;
  // A service by its rosters, or, on a 聚會時間 of its own, before it began.
  if (meets.roster != null && (start == null || day.isBefore(start))) return meets.roster!;
  if (start != null && day.isBefore(start)) return false;
  if (meets.weeks case final weeks? when !onMeetingWeeks(weeks, day)) return false;
  if (meets.monthWeeks.isNotEmpty) return meets.monthWeeks.contains(weekOfMonth(day));
  if (start == null) return meets.every != 2;
  return (start.daysUntil(day) ~/ 7) % (meets.every == 2 ? 2 : 1) == 0;
}

/// One meeting's 人數: [count] who came, with a [note]; or [none], 這次沒聚會;
/// or, a 小組 that met with another (聯合小組, #93), [withGroup], the key of
/// the one whose 人數 they are. The one filled in names the others it met
/// with, [together]. Of the [count], how many were [newcomers] (新朋友) and
/// how many made a [decisions] (決志), if told: only numbers, no names, none
/// above [count].
@immutable
class AttendanceDay {
  const AttendanceDay.count(
    int this.count, {
    this.note = '',
    this.together = const [],
    this.newcomers,
    this.decisions,
  }) : none = false,
       withGroup = null;
  const AttendanceDay.none({this.together = const []})
    : count = null,
      note = '',
      none = true,
      withGroup = null,
      newcomers = null,
      decisions = null;
  const AttendanceDay.joined(String this.withGroup)
    : count = null,
      note = '',
      none = false,
      together = const [],
      newcomers = null,
      decisions = null;

  final int? count;
  final String note;
  final bool none;
  final List<String> together;
  final String? withGroup;

  /// 新朋友 of the [count], null if not told.
  final int? newcomers;

  /// 決志 of the [count], null if not told.
  final int? decisions;

  @override
  bool operator ==(Object other) =>
      other is AttendanceDay &&
      other.count == count &&
      other.newcomers == newcomers &&
      other.decisions == decisions &&
      other.note == note &&
      other.none == none &&
      other.withGroup == withGroup &&
      listEquals(other.together, together);

  @override
  int get hashCode => Object.hash(count, note, none, withGroup, newcomers, decisions, Object.hashAll(together));
}

/// Whether [newcomers] and [decisions], each if told, fit in [count]: not
/// below 0, nor above it (新朋友 and 決志 are of the people counted).
bool attendanceExtrasFit(int count, {int? newcomers, int? decisions}) =>
    [newcomers, decisions].every((n) => n == null || (n >= 0 && n <= count));

/// Whether [day] may be saved as a meeting's 人數: 這次沒聚會, or a count
/// from 0 to [Limits.attendanceCount] with a note within
/// [TextLimits.attendanceNote] and its 新朋友 and 決志 within it
/// ([attendanceExtrasFit]). functions/src/attendance.ts attendanceDayOf is
/// the same (testdata/attendance_day.json).
bool validAttendanceDay(AttendanceDay day) {
  if (day.none) return true;
  final count = day.count;
  return count != null &&
      count >= 0 &&
      count <= Limits.attendanceCount &&
      withinTextLimit(day.note, TextLimits.attendanceNote) &&
      attendanceExtrasFit(count, newcomers: day.newcomers, decisions: day.decisions);
}

/// The 服事項目 of [record] to say nobody is on, for a day it has no 人數:
/// all it names ([AttendanceRecord.fillerDuties]) when nobody else was asked
/// ([AttendanceRecord.fillers]) and none of them has anyone on [duties],
/// that day's roster; else none (未填 stands).
List<String> dutiesWithNobody(AttendanceRecord record, List<Duty> duties) {
  if (record.fillerDuties.isEmpty || record.fillers.isNotEmpty) return const [];
  final staffed = duties.any((d) => record.fillerDuties.contains(d.role) && d.people.isNotEmpty);
  return staffed ? const [] : record.fillerDuties;
}

/// The uids on the duties named [roles] of a roster's [duties], as
/// functions/src/rosters.ts holdersOf (testdata/church_rules.json,
/// dutyFillers): a name still in the duty's people and bound to a uid, not
/// one a 小組 holds.
Set<String> dutyHolders(List<Duty> duties, List<String> roles) => {
  for (final d in duties)
    if (roles.contains(d.role))
      for (final MapEntry(key: name, value: uid) in d.uids.entries)
        if (uid.isNotEmpty && d.people.contains(name)) uid,
};

/// A group's 人數統計: its pauses, the 人數 of each meeting filled in, who
/// else fills them in ([fillers], uids: 負責回報), and, a service, its
/// 聚會時間 when not by its rosters ([time]; every week was 每週都填人數,
/// #93). A service may name 服事項目 too ([fillerDuties], 2026-12-06):
/// whoever is on one that day fills in that day's. A 負責人 taken off its
/// 負責回報 ([leadsOff], uids, 2026-12-13) is not reminded of it, and 首頁 does
/// not ask them, though they still fill it in.
@immutable
class AttendanceRecord {
  const AttendanceRecord({
    this.pauses = const [],
    this.days = const {},
    this.time,
    this.fillers = const [],
    this.fillerDuties = const [],
    this.leadsOff = const [],
    this.moves = const {},
  });

  final List<AttendancePause> pauses;

  /// 改到別天 (#93): a 小組's, 其他聚會's or 事工's meetings moved, from:
  /// to (a service's are on its rosters, Roster.movedTo).
  final Map<Day, Day> moves;
  final Map<Day, AttendanceDay> days;
  final MeetingTime? time;
  final List<String> fillers;
  final List<String> fillerDuties;
  final List<String> leadsOff;

  /// The pause [day] is in, if any.
  AttendancePause? pauseOn(Day day) => pauses.where((p) => p.covers(day)).firstOrNull;

  AttendanceRecord copyWith({
    List<AttendancePause>? pauses,
    Map<Day, AttendanceDay>? days,
    MeetingTime? Function()? time,
    List<String>? fillers,
    List<String>? fillerDuties,
    List<String>? leadsOff,
    Map<Day, Day>? moves,
  }) => AttendanceRecord(
    pauses: pauses ?? this.pauses,
    days: days ?? this.days,
    time: time == null ? this.time : time(),
    fillers: fillers ?? this.fillers,
    fillerDuties: fillerDuties ?? this.fillerDuties,
    leadsOff: leadsOff ?? this.leadsOff,
    moves: moves ?? this.moves,
  );

  @override
  bool operator ==(Object other) =>
      other is AttendanceRecord &&
      listEquals(other.pauses, pauses) &&
      mapEquals(other.days, days) &&
      other.time == time &&
      listEquals(other.fillers, fillers) &&
      listEquals(other.fillerDuties, fillerDuties) &&
      listEquals(other.leadsOff, leadsOff) &&
      mapEquals(other.moves, moves);

  @override
  int get hashCode => Object.hash(
    time,
    Object.hashAll(fillers),
    Object.hashAll(fillerDuties),
    Object.hashAll(leadsOff),
    Object.hashAll(pauses),
    Object.hashAllUnordered(days.entries.map((e) => Object.hash(e.key, e.value))),
    Object.hashAllUnordered(moves.entries.map((e) => Object.hash(e.key, e.value))),
  );
}
