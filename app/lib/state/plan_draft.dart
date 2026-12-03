/// 安排服事's session (2026-11-24): while the page is open, what is picked,
/// traded and undone there stays on screen only, until 完成 saves it all at
/// once, or 放棄變更 drops it; then whom 通知 would tell, and telling them.
library;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/backend.dart';
import '../domain/models.dart';
import '../domain/roster_news.dart';
import 'roster_actions.dart';

/// One day changed and not saved: as saved ([before], null for a day not
/// saved yet) and as it is now ([after], null for gone).
typedef DraftDay = ({Roster? before, Roster? after});

/// 安排服事 as it is: the days changed and not saved ([days], by roster
/// ID), whether they are being saved now ([saving]), and how many steps
/// can be taken back ([steps]).
class PlanDraftState {
  const PlanDraftState({this.days = const {}, this.saving = false, this.steps = 0});

  final Map<String, DraftDay> days;
  final bool saving;
  final int steps;

  /// Whether a step can be taken back now: not while saving.
  bool get canUndo => steps > 0 && !saving;
}

/// One step taken here: [change] as it was made, the days waiting just
/// before it ([days]), and what takes a 服事順序 it brought back ([order]).
class _Step {
  _Step(this.id, this.change, this.days);

  final int id;
  final RosterChange change;
  final Map<String, DraftDay> days;
  Future<void> Function()? order;
}

/// What 完成 leaves once saved: [people], how many of the 同工 通知 would
/// tell (通知 N 位同工), counted before saving; [tell] sends.
///
/// With [people], [tell] tells them and who oversees the days, saying how
/// many it told, or throws. With none, it tells, quietly, only who oversees
/// the days changed here (functions/src/rosterOversight.ts): it never
/// throws and tells nobody of the 同工. Either is meant to run once the
/// page is gone, and may run again (重試).
typedef PlanFinish = ({int people, Future<PlannedNotice> Function() tell});

/// 安排服事's session: the days it changed and has not saved, by roster
/// ID, held only while the page is open ([hold]); every other page saves at
/// once. It also keeps the days saved here since ([save], for a date or
/// 照片匯入), for 完成 ([finish]) to count.
class PlanDraft extends Notifier<PlanDraftState> {
  bool _holding = false;

  /// Every step taken here since the page opened or last saved, the last on
  /// top: 復原 (the button, ⌘Z, or a toast's) takes the top one back.
  final _steps = <_Step>[];
  int _stepIds = 0;

  /// The steps taken back, so a toast's 復原 for one does nothing twice.
  final _undone = <int>{};

  void _clearSteps() {
    _steps.clear();
    _undone.clear();
  }

  /// Whether 安排服事 is open, its changes waiting here.
  bool get holding => _holding;

  @override
  PlanDraftState build() => const PlanDraftState();

  /// Whether [change] waits here rather than being saved: made in 安排服事
  /// while it is open.
  bool holds(RosterChange change) => _holding && change.via == RosterVia.plan;

  int _holders = 0;

  /// The days saved here since the page opened: each as it was before the
  /// first save and after the last.
  final _savedHere = <String, DraftDay>{};

  /// From now on, 安排服事's changes wait here, until [release]d by every
  /// one that held them ([release] leaves none behind).
  void hold() {
    if (_holders++ == 0) {
      _session++;
      _savedHere.clear();
      _clearSteps();
    }
    _holding = true;
  }

  PlanDraftState _next({Map<String, DraftDay>? days, bool? saving}) =>
      PlanDraftState(days: days ?? state.days, saving: saving ?? state.saving, steps: _steps.length);

  /// Which opening of 安排服事 this is: a save that ends once it has gone,
  /// or opened again, leaves the next one alone.
  int _session = 0;

  /// One 安排服事 gone: once none is left, saved at once again, and
  /// whatever waited dropped.
  void release() {
    if (!ref.mounted || _holders == 0) return;
    if (--_holders > 0) return;
    _holding = false;
    _session++;
    _savedHere.clear();
    _clearSteps();
    state = const PlanDraftState();
  }

  /// [change] on top of what waits: each day keeps what is saved, takes
  /// what [change] leaves, and is no change once the two are the same.
  /// Returns the step it makes, for [undoStep] to take back, or null when
  /// nothing changes. [order] takes back a 服事順序 it brought.
  int? add(RosterChange change, {Future<void> Function()? order}) {
    final next = {...state.days};
    for (final MapEntry(key: id, value: after) in change.after.entries) {
      final before = next.containsKey(id) ? next[id]!.before : change.before[id];
      if (_same(before, after)) {
        next.remove(id);
      } else {
        next[id] = (before: before, after: after);
      }
    }
    if (mapEquals(next, state.days)) return null;
    final step = _Step(++_stepIds, change, state.days)..order = order;
    _steps.add(step);
    state = _next(days: next);
    return step.id;
  }

  /// Whether the step [id] is the last one, so that it can be taken back.
  bool isLast(int id) => _steps.isNotEmpty && _steps.last.id == id;

  /// Takes back the last step: the days as they were before it, and a
  /// 服事順序 it brought. Returns what it was, for the page to show, or null
  /// with none (or while saving).
  Future<RosterChange?> undoStep() async {
    if (_steps.isEmpty || state.saving) return null;
    final step = _steps.removeLast();
    _undone.add(step.id);
    state = _next(days: step.days);
    await step.order?.call();
    return step.change;
  }

  /// A toast's 復原 for the step [id]: takes it back while it is still the
  /// last; already taken back, nothing to do; under newer steps or gone
  /// with the page, refused.
  Future<void> undoById(int id) async {
    if (!_holding) throw const CloudException(CloudErrorCode.conflict);
    if (!_steps.any((s) => s.id == id)) {
      // Taken back by the button, or saved since: nothing more to take.
      if (_undone.contains(id)) return;
      throw const CloudException(CloudErrorCode.conflict);
    }
    if (!isLast(id)) throw const CloudException(CloudErrorCode.conflict);
    await undoStep();
  }

  /// Everything waiting as one change to save, made in 安排服事; null
  /// with nothing.
  RosterChange? get change => state.days.isEmpty
      ? null
      : RosterChange(
          before: {for (final MapEntry(:key, :value) in state.days.entries) key: value.before},
          after: {for (final MapEntry(:key, :value) in state.days.entries) key: value.after},
          via: RosterVia.plan,
        );

  /// Whatever waits dropped: the days as saved.
  void discard() {
    _clearSteps();
    state = PlanDraftState(saving: state.saving);
  }

  /// What waits saved now, nobody told: kept as saved here, and dropped
  /// from what waits (it shows as saved). Nothing waiting, nothing to do.
  /// Not saved, it still waits, [saving] again false, and this throws.
  /// Not while [saving].
  Future<void> save() async {
    final change = this.change;
    if (change == null) return;
    assert(!state.saving, 'saved twice at once');
    final session = _session;
    state = _next(saving: true);
    try {
      await ref.read(rosterActionsProvider).savePlanned(change);
    } catch (_) {
      if (ref.mounted && session == _session) state = _next(saving: false);
      rethrow;
    }
    // Gone meanwhile ([release]), or opened again: nothing of it to keep.
    if (!ref.mounted || session != _session) return;
    for (final MapEntry(:key, :value) in change.after.entries) {
      final first = _savedHere.containsKey(key) ? _savedHere[key]!.before : change.before[key];
      _savedHere[key] = (before: first, after: value);
    }
    _clearSteps();
    state = const PlanDraftState();
  }

  /// What 完成 would leave told, from what waits and what was saved here
  /// before, as (days before, days after, roster IDs by service).
  ({Map<String, Roster?> before, Map<String, Roster?> after, Map<String, List<String>> ids}) _toSave() {
    final change = this.change;
    // What was saved here before (for a date or 照片匯入) too: the backend
    // may not have read those days yet either.
    final before = {...?change?.before, for (final MapEntry(:key, :value) in _savedHere.entries) key: value.before};
    final after = {for (final MapEntry(:key, :value) in _savedHere.entries) key: value.after, ...?change?.after};
    final ids = <String, List<String>>{};
    for (final r in [...after.values, ...before.values]) {
      if (r == null || r.isEvent) continue;
      final of = ids.putIfAbsent(r.type, () => []);
      if (!of.contains(r.id)) of.add(r.id);
    }
    return (before: before, after: after, ids: ids);
  }

  /// Whom 通知 would tell now for [types], by name, nothing saved: for ⋯'s
  /// 「通知 N 位同工」. Read as [finish] reads it.
  List<String> wouldTell(Set<String> types) {
    final (:before, :after, ids: _) = _toSave();
    return ref.read(rosterActionsProvider).wouldNotifyPlanned(types, before: before, after: after).names;
  }

  /// 完成, or ⋯'s 通知, for the services the page switches between
  /// ([types]): whom 通知 would tell counted first
  /// (RosterActions.wouldNotifyPlanned), then what waits [save]d, throwing
  /// as it does. Counted before saving, from what the app has: the backend
  /// may not have read the days just saved, nor those saved here before
  /// (docs/design.md). Nobody is told until [PlanFinish.tell]. What waits
  /// to be told is read as loaded: the page keeps plannedWaitingProvider of
  /// each of [types] (and the members, the pending ones and the days)
  /// watched while open. With [told], what was saved here is no longer
  /// counted after: ⋯'s 通知 stays on the page, and tells them now.
  Future<PlanFinish> finish(Set<String> types, {bool told = false}) async {
    final actions = ref.read(rosterActionsProvider);
    final (:before, :after, :ids) = _toSave();
    final (:names, :waiting) = actions.wouldNotifyPlanned(types, before: before, after: after);
    final people = names.length;
    final tell = {...waiting, ...ids.keys};
    final session = _session;
    await save();
    if (told && ref.mounted && session == _session) _savedHere.clear();
    if (people == 0) return (people: 0, tell: () => _tellOverseers(actions, ids));
    return (people: people, tell: () => _tellPlanned(actions, tell, ids));
  }

  static bool _same(Roster? a, Roster? b) => a?.copyWith(saved: true) == b?.copyWith(saved: true);
}

/// Tells the people waiting on [types], one notice each: how many, and
/// whether some hear later.
Future<PlannedNotice> _tellPlanned(
  RosterActions actions,
  Set<String> types,
  Map<String, List<String>> rosterIds,
) async {
  // Side by side: each may wait for the backend to read its days.
  final told = await Future.wait([
    for (final type in types) actions.notifyPlanned(type, rosterIds: rosterIds[type] ?? const []),
  ]);
  return (people: told.fold(0, (n, r) => n + r.people), later: told.any((r) => r.later));
}

/// 通知 for [rosterIds]' services with none of the 同工 to tell: the backend
/// tells who oversees the days, if anything; a failure is not said.
Future<PlannedNotice> _tellOverseers(RosterActions actions, Map<String, List<String>> rosterIds) async {
  try {
    await Future.wait([
      for (final MapEntry(:key, :value) in rosterIds.entries) actions.notifyPlanned(key, rosterIds: value),
    ]);
  } catch (_) {
    // Quiet: the 同工 heard nothing either way.
  }
  return (people: 0, later: false);
}

final planDraftProvider = NotifierProvider<PlanDraft, PlanDraftState>(PlanDraft.new);

/// [saved] with what waits in [draft] in place of the days it changed.
List<Roster> withDraft(List<Roster> saved, Map<String, DraftDay> draft) {
  if (draft.isEmpty) return saved;
  final ids = {for (final r in saved) r.id};
  final added = [
    for (final MapEntry(key: id, value: d) in draft.entries)
      if (!ids.contains(id) && d.after != null) d.after!.copyWith(saved: true),
  ];
  final out = [
    for (final r in saved)
      if (draft[r.id] case final d?) ?d.after?.copyWith(saved: true) else r,
    ...added,
  ];
  // In day order, as saved: days not saved before among them.
  if (added.isNotEmpty) out.sort((a, b) => a.day.compareTo(b.day));
  return out;
}
