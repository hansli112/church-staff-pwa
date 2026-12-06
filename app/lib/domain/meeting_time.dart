import 'attendance.dart';
import 'limits.dart';

/// A 小組's 聚會時間 as the backend keeps it, null when it is not one:
/// the weekday 1 to 7, every 1 or 2 weeks (1 with [MeetingTime.monthWeeks],
/// or without a weekday), monthWeeks (the first four, once each, only with
/// a weekday) in order, a [MeetingTime.startsOn] only with a weekday and on
/// it. functions/src/smallGroups.ts meetingTimeFields is the same; both run
/// `meetingTime` in testdata/church_rules.json.
MeetingTime? meetingTimeOf(MeetingTime t) {
  final weekday = t.weekday;
  if (weekday != null && (weekday < 1 || weekday > 7)) return null;
  if (t.every != 1 && t.every != 2) return null;
  if (!_weeksOk(t.monthWeeks) || (t.monthWeeks.isNotEmpty && weekday == null)) return null;
  final start = t.startsOn;
  if (start != null && (weekday == null || start.weekday != weekday)) return null;
  return MeetingTime(
    weekday: weekday,
    every: weekday == null || t.monthWeeks.isNotEmpty ? 1 : t.every,
    startsOn: start,
    monthWeeks: [...t.monthWeeks]..sort(),
  );
}

/// Whether [t] is a 其他聚會's 聚會時間, as firestore.rules keeps
/// gatherings: a weekday 1 to 7 if any, every 1 or 2, monthWeeks the first
/// four, once each, a [MeetingTime.startsOn] only with a weekday and on it
/// (as a 小組's), unless [t] is what it had been ([was]: one kept off its
/// weekday from before may still be renamed) or it is [restored]: deleted
/// and made again as it was by 復原. Not monthWeeks without a weekday (a
/// 小組's must).
bool gatheringTimeOk(MeetingTime t, {MeetingTime? was, bool restored = false}) {
  final weekday = t.weekday;
  if (weekday != null && (weekday < 1 || weekday > 7)) return false;
  final start = t.startsOn;
  if (!restored && t != was && start != null && (weekday == null || start.weekday != weekday)) return false;
  return (t.every == 1 || t.every == 2) && _weeksOk(t.monthWeeks);
}

bool _weeksOk(List<int> weeks) =>
    weeks.length <= Limits.monthWeeks &&
    weeks.toSet().length == weeks.length &&
    weeks.every((w) => w >= 1 && w <= Limits.monthWeeks);
