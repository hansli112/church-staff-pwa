import 'package:flutter/foundation.dart';

import 'day.dart';
import 'models.dart';

/// Who fills in a group's 人數 (負責回報), in one place: those it sets it
/// for ([Member.fillsAttendance]: its 負責人, 小組長, 行政, …), those it
/// asks by name ([fillers]), and, a service, whoever is on one of the
/// 服事項目 it names ([fillerDuties], 2026-12-06) that day, by its
/// rosters' [duties]. functions/src/attendance.ts onDutyFillers holds the
/// same for the Cloud Functions; testdata/church_rules.json
/// attendanceFillersOn are the rows both run.
@immutable
class AttendanceFillers {
  const AttendanceFillers(this.group, {this.fillers = const [], this.fillerDuties = const [], this.duties});

  final ChurchGroup group;

  /// The uids it asks by name (AttendanceRecord.fillers). Where only
  /// whether I am one is known (myFillsProvider), mine alone: then
  /// [nobodyOn] is not to be asked.
  final List<String> fillers;

  /// The 服事項目 it names (AttendanceRecord.fillerDuties); a service's only.
  final List<String> fillerDuties;

  /// Its rosters' duties, by day; null when they are not read: nobody is
  /// then on a duty, and [nobodyOn] says nothing.
  final Map<Day, List<Duty>>? duties;

  List<String> get _roles => group is ServiceGroup ? fillerDuties : const [];

  /// Whether [me] fills in every day's: who sets it, or one it asks by name.
  bool fillsEveryDay(Member me) => me.fillsAttendance(group, fillers);

  /// The days [uid] is on a 服事項目 it names.
  Set<Day> onDutyDays(String uid) {
    final roles = _roles;
    final duties = this.duties;
    if (roles.isEmpty || duties == null) return const {};
    return {
      for (final MapEntry(key: day, value: d) in duties.entries)
        if (dutyHolders(d, roles).contains(uid)) day,
    };
  }

  /// Whether [uid] is on a 服事項目 it names, [day].
  bool onDutyOn(String uid, Day day) {
    final roles = _roles;
    final d = duties?[day];
    return roles.isNotEmpty && d != null && dutyHolders(d, roles).contains(uid);
  }

  /// Whether [me] fills in [day]'s 人數.
  bool fillsOn(Member me, Day day) => fillsEveryDay(me) || onDutyOn(me.uid, day);

  /// Whether [me] fills in some day's: the page's 補填 and its days.
  bool fillsSomeDay(Member me) => fillsEveryDay(me) || onDutyDays(me.uid).isNotEmpty;

  /// Whether [me] may read its 人數: a service naming a 服事項目 lets every
  /// 同工 read it, on one or not (firestore.rules namesFillerDuties), else
  /// as [Member.readsAttendance].
  bool mayRead(Member me) => _roles.isNotEmpty || me.readsAttendance(group, fillers);

  /// Whether its page is [me]'s to open: who reads it, or is on one of its
  /// 服事項目 some day.
  bool showsAsMine(Member me) => me.readsAttendance(group, fillers) || onDutyDays(me.uid).isNotEmpty;

  /// The 服事項目 it names nobody is on, [day], for a meeting not filled
  /// in ([dutiesWithNobody]): none before the rosters are read.
  List<String> nobodyOn(Day day) {
    final duties = this.duties;
    if (duties == null || group is! ServiceGroup) return const [];
    return dutiesWithNobody(
      AttendanceRecord(fillers: fillers, fillerDuties: fillerDuties),
      duties[day] ?? const [],
    );
  }
}
