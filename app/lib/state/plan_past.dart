import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/day.dart';
import '../domain/models.dart';
import '../domain/plan_weeks.dart';
import 'providers.dart';

/// What 安排服事 has read of a service's days gone by, which
/// savedRostersProvider leaves out: the rosters saved before today from
/// [from] (a month's first day) on, and [earlier], the month before that
/// with one saved, null when there is none. Until [ready], neither is
/// known: ‹ waits.
typedef PlanPast = ({List<Roster> rosters, Day from, Day? earlier, bool ready, bool loading});

/// A service's months gone by in 安排服事, read only as ‹ goes back to
/// them: opening reads this month's days gone by, and which month before
/// it has a roster (one roster, not the month); each month further back is
/// read when it is gone to. Read once, not live: a day gone by is only
/// looked at. Starts over on another account or church; the next day, what
/// was gone back to is read again, with the day before now gone by too.
class PlanPastRosters extends Notifier<PlanPast> {
  PlanPastRosters(this.serviceType);

  final String serviceType;

  /// Whose, and in which church, [state] was read.
  Object? _scope;

  /// What was read last.
  PlanPast? _kept;

  @override
  PlanPast build() {
    final scope = (ref.watch(uidProvider), ref.watch(churchDataProvider));
    if (scope != _scope) _kept = null;
    _scope = scope;
    final today = ref.watch(todayProvider);
    if (_kept case final was?) return _readAgain(was, today);
    final month = Day(today.year, today.month, 1);
    final start = (rosters: const <Roster>[], from: month, earlier: null, ready: false, loading: true);
    Future.microtask(() async {
      try {
        await _read(month, from: start);
      } catch (_) {
        // Nothing gone by to show, and ‹ stays at this month; the rest of
        // the page is as before.
        if (ref.mounted && identical(state, start)) {
          state = (rosters: const [], from: month, earlier: null, ready: false, loading: false);
        }
      }
    });
    return start;
  }

  /// [was], read again up to [today]: shown meanwhile, and still if it
  /// cannot be read.
  PlanPast _readAgain(PlanPast was, Day today) {
    final asking = (rosters: was.rosters, from: was.from, earlier: was.earlier, ready: true, loading: true);
    Future.microtask(() async {
      var found = was.rosters;
      try {
        found = _ours(await openChurch(ref).pastRosters(from: was.from, before: today));
      } catch (_) {}
      if (!ref.mounted || !identical(state, asking)) return;
      state = _kept = (rosters: found, from: was.from, earlier: was.earlier, ready: true, loading: false);
    });
    return asking;
  }

  List<Roster> _ours(List<Roster> read) => [
    for (final r in read)
      if (r.type == serviceType && !r.isEvent) r,
  ];

  /// Reads [month], the month before those read with a roster saved, and
  /// the one before it. Throws when it cannot be read.
  Future<void> showEarlier(Day month) async {
    final was = state;
    if (!was.ready || was.loading || was.earlier != month) return;
    final asking = (rosters: was.rosters, from: was.from, earlier: was.earlier, ready: true, loading: true);
    state = asking;
    try {
      await _read(month, from: asking);
    } catch (_) {
      if (ref.mounted && identical(state, asking)) state = was;
      rethrow;
    }
  }

  /// [month]'s rosters of the service saved before today, and the month
  /// before it with one, laid onto [from] unless it started over meanwhile.
  Future<void> _read(Day month, {required PlanPast from}) async {
    final today = ref.read(todayProvider);
    final church = openChurch(ref);
    final end = addMonths(month, 1);
    final before = end.isBefore(today) ? end : today;
    final (read, earlier) = await (
      before.isAfter(month) ? church.pastRosters(from: month, before: before) : Future.value(const <Roster>[]),
      church.rosterBefore(serviceType: serviceType, before: month),
    ).wait;
    if (!ref.mounted || !identical(state, from)) return;
    final found = _ours(read);
    state = _kept = (
      // The same list when none was found: what shows it need not change.
      rosters: found.isEmpty ? from.rosters : [...found, ...from.rosters],
      from: month,
      earlier: earlier == null ? null : Day(earlier.day.year, earlier.day.month, 1),
      ready: true,
      loading: false,
    );
  }
}

final planPastProvider = NotifierProvider.autoDispose.family<PlanPastRosters, PlanPast, String>(PlanPastRosters.new);
