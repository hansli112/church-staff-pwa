import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/backend.dart';
import '../domain/day.dart';
import '../domain/move_meeting.dart';
import '../domain/models.dart';
import '../domain/offering.dart' show Reminded;
import 'attendance.dart';
import 'church_writes.dart';
import 'meeting_times.dart';
import 'providers.dart';
import 'session.dart';

/// A 小組 [AttendanceActions.togetherOptions] offers to have met with.
typedef TogetherOption = ({String key, String name});

/// A group [AttendanceActions.remind] found nobody to ask by name in.
typedef RemindNobody = ({ChurchGroup group, String name});

/// What came of 提醒 ([AttendanceActions.remind]): whether anyone was
/// asked, the groups with nobody to ask by name, those asked too late, when
/// whoever is named may no longer fill it in (奉獻統計), and what failed.
class RemindOutcome {
  const RemindOutcome({required this.sent, required this.nobody, this.late = const [], required this.failed});

  final bool sent;
  final List<RemindNobody> nobody;
  final List<RemindNobody> late;
  final List<Object> failed;

  /// The group whose 負責回報 to set, nobody being asked in it: only when
  /// it is the one such group, and not when all failed.
  RemindNobody? get setup => failed.isNotEmpty && !sent || nobody.length != 1 ? null : nobody.single;
}

/// Asks ([remind], whom it told) for the latest of [unfilled] of each
/// group. Each on its own: one already reminded today does not stop the rest.
Future<RemindOutcome> remindEach(
  Iterable<({RemindNobody who, Day day})> unfilled,
  Future<Reminded> Function(String key, Day day) remind,
) async {
  final latest = <String, ({RemindNobody who, Day day})>{};
  for (final u in unfilled) {
    final was = latest[u.who.group.key];
    if (was == null || was.day.isBefore(u.day)) latest[u.who.group.key] = u;
  }
  final results = await Future.wait([
    for (final MapEntry(:key, :value) in latest.entries)
      remind(key, value.day).then<({RemindNobody who, Reminded? told, Object? error})>(
        (told) => (who: value.who, told: told, error: null),
        onError: (Object e) => (who: value.who, told: null, error: e),
      ),
  ]);
  return RemindOutcome(
    sent: results.any((r) => (r.told?.people ?? 0) > 0),
    nobody: [
      for (final r in results)
        if (r.told case (people: 0, late: false)) r.who,
    ],
    late: [
      for (final r in results)
        if (r.told case (people: 0, late: true)) r.who,
    ],
    failed: [for (final r in results) ?r.error],
  );
}

/// Writes for 人數統計 (#85): filling in a meeting's 人數 (聯合小組, #93),
/// turning it on and off, its 負責回報, adding, ordering, renaming and
/// deleting 其他聚會, 提醒 and 改到別天. Changing 聚會時間 is
/// [meetingTimesProvider]'s. Writes that can be taken back return a [ChurchWrite]; the rest
/// return a Future. What a screen asks, and the toast it shows, stay with
/// the screen.
class AttendanceActions {
  AttendanceActions(this._ref);

  final Ref _ref;

  AttendanceData get _attendance => _ref.churchData.attendance;

  /// The 小組 of [group]'s service that meet on [day] too, to fill in
  /// together with it (聯合小組, #93); none for any but a 小組 of a service,
  /// or before 人數統計 came on.
  ///
  /// Another 小組's meeting moved off or onto [day] is read where I may,
  /// from its record, which is read as nothing when not read in 3 seconds
  /// or refused: a refused listener never listens again.
  ///
  /// Filled in together goes through the backend, which starts while they
  /// type: with any to offer, or one already together ([was]), it is warmed
  /// up here.
  Future<List<TogetherOption>> togetherOptions(AttendanceGroup group, Day day, {AttendanceDay? was}) async {
    final since = _ref.read(churchProvider).value?.attendanceSince;
    Future<Map<Day, Day>> movesOf(SmallGroupDetails g) async {
      if (_ref.read(fillsAttendanceProvider(g.group)) != true) return const {};
      try {
        final record = await _attendance.watch(g.group.key, from: day).first.timeout(const Duration(seconds: 3));
        return record.moves;
      } catch (_) {
        return const {};
      }
    }

    final others = switch (group.group) {
      SmallGroup(:final id, :final service?) when since != null => [
        for (final g in _ref.read(smallGroupsProvider).value ?? const <SmallGroupDetails>[])
          if (g.id != id &&
              g.service == service &&
              attendanceDue(g.meets, since: since, moves: await movesOf(g), day: day))
            (key: g.group.key, name: g.name),
      ],
      _ => const <TogetherOption>[],
    };
    if (others.isNotEmpty || (was?.together.isNotEmpty ?? false)) {
      _ref.read(backendProvider).warmUp(WarmUp.attendanceTogether);
    }
    return others;
  }

  /// Fills in [group]'s 人數 of [day] with [value]; one that names others,
  /// or that was together ([was]) so that those it no longer names are
  /// cleared, is written together through the backend.
  Future<void> fill(AttendanceGroup group, Day day, AttendanceDay value, {AttendanceDay? was}) async {
    final telemetry = _ref.read(telemetryProvider);
    if (value.together.isNotEmpty || (was?.together.isNotEmpty ?? false)) {
      await _attendance.saveTogether(group.group.key, day, value);
    } else {
      await _attendance.save(group.group.key, day, value);
    }
    telemetry.logEvent('attendance_report');
  }

  /// Whether turning [group]'s 人數統計 [on] first needs a 聚會時間: a 事工
  /// with none, which stays off until one is picked.
  bool turnNeedsTime(ChurchGroup group, AttendanceRecord record, {required bool on}) =>
      on && group is MinistryGroup && record.time?.weekday == null;

  /// Turns [group]'s 人數統計 [on] or off. A 事工 with no 聚會時間 needs
  /// [picked] (see [turnNeedsTime]) and stays off without one: on without
  /// one asks for nothing. Its 聚會時間 stays through an off and on.
  Future<void> turn(
    ChurchGroup group,
    AttendanceRecord record, {
    required bool on,
    MeetingTime? picked,
  }) async {
    // Read before waiting: I may be in another church once the time is set.
    final attendance = _attendance;
    final today = _ref.read(todayProvider);
    if (turnNeedsTime(group, record, on: on)) {
      if (picked?.weekday == null) return;
      await _ref.read(meetingTimesProvider).set(group, picked);
      if (record.pauseOn(today) == null) return;
    }
    await attendance.savePauses(group.key, pausesTurned(record.pauses, on: on, today: today));
  }

  /// Sets who else fills in [group]'s 人數, and for a service the 服事項目
  /// whose people do.
  Future<void> saveFillers(
    ChurchGroup group,
    List<String> people, {
    List<String> duties = const [],
    List<String>? leadsOff,
  }) => _attendance.saveFillers(group.key, people, duties: duties, leadsOff: leadsOff);

  /// 提醒: whoever fills in each group 未填 in [week] (not today's) is
  /// asked for its latest, a group once a day. Only groups I fill in: a
  /// whole church's 牧者 asks for no 其他聚會's.
  Future<RemindOutcome> remind(AttendanceWeek week) async {
    final me = _ref.read(meProvider).value;
    if (me == null) return const RemindOutcome(sent: false, nobody: [], failed: []);
    return remindEach([
      for (final r in week.rows)
        if (r.day case final day?
            when day != week.today && !r.off && r.value == null && me.writesAttendance(r.group.group))
          (who: (group: r.group.group, name: r.group.name), day: day),
    ], (key, day) async => (people: await _attendance.remind(key, day), late: false));
  }

  /// Turns 人數統計 on for the whole church, from the Sunday of today's week,
  /// so that week's meetings are all asked for (#316), or off.
  Future<void> turnChurch({required bool on}) =>
      _ref.churchData.save(ChurchFields(attendanceSince: (on ? weekOf(_ref.read(todayProvider)) : null,)));

  /// Adds a 其他聚會 named [name]; its ID.
  Future<String> addGathering(String name) => _attendance.saveGathering(Gathering(id: '', name: name));

  /// Puts the 其他聚會 in [ids]' order.
  Future<void> orderGatherings(List<String> ids) => _attendance.orderGatherings(ids);

  /// Renames [gathering], a 其他聚會.
  Future<void> renameGathering(Gathering gathering, String name) =>
      _attendance.saveGathering(gathering.copyWith(name: name)).then((_) {});

  /// Deletes [gathering], a 其他聚會: its 人數 and who fills them in stay.
  /// Undo makes it again.
  ChurchWrite deleteGathering(Gathering gathering) => (
    done: _attendance.deleteGathering(gathering.id),
    undo: () => _attendance.saveGathering(gathering).then((_) {}),
  );

  /// Which of [group]'s next meetings may move (改到別天, #93).
  List<Day> movable(AttendanceGroup group, AttendanceRecord record) => movableMeetings(
    group,
    since: _since,
    record: record,
    today: _ref.read(todayProvider),
  );

  /// Why [group]'s meeting on [from] may not move to [to], or null.
  MoveRefused? moveRefused(AttendanceGroup group, AttendanceRecord record, Day from, Day to) => groupMoveRefused(
    group,
    since: _since,
    record: record,
    from: from,
    to: to,
    today: _ref.read(todayProvider),
  );

  /// Moves [group]'s meeting of [from] to [to], which [moveRefused] let
  /// by; undo puts back the moves [record] had. Either is refused
  /// ([CloudErrorCode.conflict]) once the group's moves changed meanwhile.
  ChurchWrite moveMeeting(AttendanceGroup group, AttendanceRecord record, Day from, Day to) =>
      _saveMoves(group, record.moves, movesWith(record.moves, from, to, today: _ref.read(todayProvider)));

  /// 改回: the meeting moved from [from] back on it.
  ChurchWrite moveBack(AttendanceGroup group, AttendanceRecord record, Day from) =>
      _saveMoves(group, record.moves, {...record.moves}..remove(from));

  ChurchWrite _saveMoves(AttendanceGroup group, Map<Day, Day> before, Map<Day, Day> after) {
    final key = group.group.key;
    final attendance = _attendance;
    return (
      done: attendance.saveMoves(key, after, before: before),
      undo: () => attendance.saveMoves(key, before, before: after),
    );
  }

  Day get _since => _ref.read(churchProvider).value?.attendanceSince ?? (throw StateError('人數統計 not on'));
}

final attendanceActionsProvider = Provider<AttendanceActions>(AttendanceActions.new);
