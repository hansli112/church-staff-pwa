import 'attendance_week.dart';
import 'day.dart';
import 'limits.dart';
import 'models.dart';

/// Why a meeting may not be moved to a day (改到別天, #93).
enum MoveRefused {
  /// A day gone by, or the day itself.
  day,

  /// A day it meets anyway, or one it has a roster for, or one a meeting
  /// was moved to or from.
  taken,

  /// A day inside a pause of 回報人數, which asks nothing then.
  paused,
}

/// Why [roster], a service's day, may not be moved to [to], or null when
/// it may: on [today] or after, not a day [service] meets, nor one with a
/// roster of it saved ([saved]). A day moved to already moves back only.
MoveRefused? moveRefused(
  Service service,
  Roster roster,
  Day to, {
  required Day today,
  required Iterable<Roster> saved,
}) {
  if (to.isBefore(today) || to == roster.day) return MoveRefused.day;
  if (service.meetsOn(to) || saved.any((r) => !r.isEvent && r.type == roster.type && r.day == to)) {
    return MoveRefused.taken;
  }
  return null;
}

/// [roster]'s meeting moved to [to] (改到別天, #93): its day has no meeting
/// and names [to], nobody on it; [to] has its duties, people and 特別活動,
/// and names the day it came from.
({Roster from, Roster to}) movedMeeting(Roster roster, Day to) => (
  from: roster.copyWith(
    noService: true,
    noServiceReason: '',
    movedTo: () => to,
    duties: [for (final d in roster.duties) Duty(role: d.role, people: const [])],
    events: const [],
  ),
  to: Roster(
    type: roster.type,
    day: to,
    duties: roster.duties,
    dutyOrder: roster.dutyOrder,
    events: roster.events,
    movedFrom: roster.day,
  ),
);

/// [from], a day whose meeting was moved, with it back (改回): the duties,
/// people and 特別活動 of the day it moved to ([to], gone after), or none
/// once that is gone.
Roster movedBack(Roster from, Roster? to) => from.copyWith(
  noService: false,
  noServiceReason: '',
  movedTo: () => null,
  duties: to?.duties ?? [for (final d in from.duties) Duty(role: d.role, people: const [])],
  dutyOrder: to?.dutyOrder,
  events: to?.events ?? from.events,
);

/// A 小組's, 其他聚會's or 事工's next meetings, from [today] on for
/// [weeks] weeks, that may move (改到別天, #93): ones moved already move
/// back instead.
List<Day> movableMeetings(
  AttendanceGroup group, {
  required Day since,
  required AttendanceRecord record,
  required Day today,
  int weeks = 8,
}) => [
  for (var d = today; d.isBefore(today.addDays(7 * weeks)); d = d.addDays(1))
    if (!record.moves.containsValue(d) && attendanceAskedOn(group, since: since, record: record, day: d)) d,
];

/// Why [group]'s meeting on [from] may not move to [to], or null when it
/// may: on [today] or after, not a day it meets on, nor one a meeting was
/// moved to or from, nor one in a pause.
MoveRefused? groupMoveRefused(
  AttendanceGroup group, {
  required Day since,
  required AttendanceRecord record,
  required Day from,
  required Day to,
  required Day today,
}) {
  if (to.isBefore(today) || to == from) return MoveRefused.day;
  if (record.moves.containsKey(to) ||
      record.moves.containsValue(to) ||
      attendanceAskedOn(group, since: since, record: record, day: to)) {
    return MoveRefused.taken;
  }
  if (record.pauseOn(to) != null) return MoveRefused.paused;
  return null;
}

/// [moves] with [from] moved to [to]: ones older than the 人數 looked back
/// on from [today] dropped, and the oldest past [Limits.attendanceMoves].
Map<Day, Day> movesWith(Map<Day, Day> moves, Day from, Day to, {required Day today}) {
  final back = today.addDays(-7 * attendanceWeeks);
  final kept = [
    for (final e in moves.entries)
      if (!(e.key.isBefore(back) && e.value.isBefore(back))) e,
  ]..sort((a, b) => b.key.compareTo(a.key));
  return {
    from: to,
    for (final e in kept.take(Limits.attendanceMoves - 1)) e.key: e.value,
  };
}
