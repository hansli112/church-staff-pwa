/// 安排服事's session (2026-11-24): while the page is open, what is picked,
/// traded and undone there stays on screen only, until 完成 saves it all at
/// once, or 放棄變更 drops it; then whom 通知 would tell, and telling them.
library;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/backend.dart';
import '../domain/models.dart';
import '../domain/roster_news.dart';
import 'current_church.dart';
import 'providers.dart' show uidProvider;
import 'roster_actions.dart';

/// One day changed and not saved: as saved ([before], null for a day not
/// saved yet) and as it is now ([after], null for gone).
typedef DraftDay = ({Roster? before, Roster? after});

/// 安排服事 as it is: the days changed and not saved ([days], by roster
/// ID), whether they are being saved now ([saving]), and how many steps
/// can be taken back ([steps]).
class PlanDraftState {
  const PlanDraftState({this.days = const {}, this.saving = false, this.steps = 0, this.parked = false});

  final Map<String, DraftDay> days;
  final bool saving;
  final int steps;

  /// The page is gone and [days] were kept only for the next one (the last
  /// save was refused): not shown on any page, the rosters show what is saved.
  final bool parked;

  /// What the pages show laid over what is saved.
  Map<String, DraftDay> get shown => parked ? const {} : days;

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

  /// Its 服事順序 was not saved, while its days wait all the same.
  bool orderFailed = false;
}

/// What 完成 leaves once saved: [people], those of the 同工 通知 would
/// tell (通知 N 位同工), counted before saving; [tell] sends. [off] asks
/// which of them have notifications off (RosterActions.whoIsOff).
///
/// With [people], [tell] tells them and who oversees the days, saying how
/// many it told, or throws. With none, it tells, quietly, only who oversees
/// the days changed here (functions/src/rosterOversight.ts): it never
/// throws and tells nobody of the 同工. Either is meant to run once the
/// page is gone, and may run again (重試).
typedef PlanFinish = ({
  List<PlannedPerson> people,
  Future<Set<String>> Function() off,
  Future<PlannedNotice> Function() tell,
});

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
  PlanDraftState build() {
    // Another church or account: what was kept for the page opened next
    // belongs to the one before. The same notifier builds again, so what
    // it remembers goes too, and a save still running is left alone.
    final scope = (ref.watch(currentChurchIdProvider), ref.watch(uidProvider));
    if (_scope != null && _scope != scope) {
      _refused = false;
      _releasing = false;
      _holding = _holders > 0;
      _savedHere.clear();
      _clearSteps();
      _session++;
    }
    _scope = scope;
    return const PlanDraftState();
  }

  (String?, String?)? _scope;

  /// Whether [change] waits here rather than being saved: made in 安排服事
  /// while it is open.
  bool holds(RosterChange change) => _holding && change.via == RosterVia.plan;

  int _holders = 0;

  /// The page went while [save] was running: it ends the release.
  bool _releasing = false;

  /// The last [save] was refused: what waits stays through [release], to be
  /// saved again from the page opened next ([discard] drops it).
  bool _refused = false;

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
      _releasing = false;
    }
    _holding = true;
    // Kept days wait on the page again; not now, this runs while it builds.
    if (state.parked) {
      Future.microtask(() {
        if (ref.mounted && state.parked) {
          state = PlanDraftState(days: state.days, saving: state.saving, steps: _steps.length);
        }
      });
    }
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
    // Saving: what waits stays under the save; [save] ends the release.
    if (state.saving) {
      _releasing = true;
      return;
    }
    _endRelease();
  }

  /// The last holder is gone and nothing is saving: back to saving at once.
  /// What waits is dropped, unless the last save was refused: it is kept,
  /// out of sight, for the page opened next.
  void _endRelease() {
    _releasing = false;
    _holding = false;
    _session++;
    _savedHere.clear();
    _clearSteps();
    state = _refused && state.days.isNotEmpty ? PlanDraftState(days: state.days, parked: true) : const PlanDraftState();
  }

  /// [change] on top of what waits: each day keeps what is saved, takes
  /// what [change] leaves, and is no change once the two are the same.
  /// Returns the step it makes, for [undoStep] to take back, or null when
  /// nothing changes. [order] takes back a 服事順序 it brought.
  ///
  /// Sent again (重試) after its 服事順序 was not saved ([markOrderFailed]),
  /// its days wait already: it is the step it was. It brings no 服事順序 when
  /// that was saved after all, its answer lost: the step keeps what takes it
  /// back.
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
    if (mapEquals(next, state.days)) {
      final again = _steps
          .where(
            (s) =>
                s.orderFailed &&
                (change.staffOrder == null
                    ? change.after.entries.every((e) => _same(e.value, s.change.after[e.key]))
                    : s.change.staffOrder == change.staffOrder),
          )
          .lastOrNull;
      if (again == null) return null;
      again
        ..order = order ?? again.order
        ..orderFailed = false;
      return again.id;
    }
    final step = _Step(++_stepIds, change, state.days)..order = order;
    _steps.add(step);
    state = _next(days: next);
    return step.id;
  }

  /// The 服事順序 the step [id] brought was not saved.
  void markOrderFailed(int id) => _steps.where((s) => s.id == id).firstOrNull?.orderFailed = true;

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
  /// last; already taken back, nothing to do; under newer steps, gone with
  /// the page or being saved, refused.
  Future<void> undoById(int id) async {
    if (!_holding || state.saving) throw const CloudException(CloudErrorCode.conflict);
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
    _refused = false;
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
    final scope = _scope;
    state = _next(saving: true);
    _refused = false;
    try {
      await ref.read(rosterActionsProvider).savePlanned(change);
    } catch (_) {
      // Another church or account meanwhile: nothing here is of this save.
      if (ref.mounted && _scope == scope) {
        _refused = true;
        state = _next(saving: false);
        // The page went meanwhile (even opened and gone again): what waits
        // stays, to be saved again from the page opened next.
        if (_releasing) _endRelease();
      }
      rethrow;
    }
    if (!ref.mounted || _scope != scope) return;
    // Opened again meanwhile: what was saved is no longer a change of this page.
    if (session != _session) {
      _rebase(change);
      // Opened again and gone again while this ran: the release waits for it.
      if (_releasing) _endRelease();
      return;
    }
    for (final MapEntry(:key, :value) in change.after.entries) {
      final first = _savedHere.containsKey(key) ? _savedHere[key]!.before : change.before[key];
      _savedHere[key] = (before: first, after: value);
    }
    _clearSteps();
    if (_releasing) {
      _endRelease();
      return;
    }
    state = const PlanDraftState();
  }

  /// [saved] went to the backend while the page opened again: its days are
  /// now saved, so a day edited since waits against them.
  void _rebase(RosterChange saved) {
    final days = {...state.days};
    for (final MapEntry(:key, :value) in saved.after.entries) {
      final day = days[key];
      if (day == null) continue;
      if (_same(day.after, value)) {
        days.remove(key);
      } else {
        days[key] = (before: value, after: day.after);
      }
    }
    // Deliberate: undo steps were recorded against days before this save,
    // so they no longer match what the page opened again shows.
    _clearSteps();
    state = PlanDraftState(days: days);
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

  /// Whom 通知 would tell now for [types], nothing saved: for ⋯'s
  /// 「通知 N 位同工」. Read as [finish] reads it.
  List<PlannedPerson> wouldTell(Set<String> types) => _wouldTell(types).people;

  ({List<PlannedPerson> people, Set<String> services}) _wouldTell(Set<String> types) {
    final (:before, :after, :ids) = _toSave();
    final (:people, :waiting) = ref.read(rosterActionsProvider).wouldNotifyPlanned(types, before: before, after: after);
    return (people: people, services: {...waiting, ...ids.keys});
  }

  /// Which of [wouldTell] have notifications off (RosterActions.whoIsOff),
  /// nothing saved yet.
  Future<Set<String>> whoHasNotificationsOff(Set<String> types) {
    final (:people, :services) = _wouldTell(types);
    return ref.read(rosterActionsProvider).whoIsOff([...services], people, to: ref.churchData);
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
    // The church these days are in, told there even when another is open by
    // the time they are saved.
    final church = ref.churchData;
    final (:before, :after, :ids) = _toSave();
    final (:people, :waiting) = actions.wouldNotifyPlanned(types, before: before, after: after);
    final tell = {...waiting, ...ids.keys};
    final session = _session;
    await save();
    if (told && ref.mounted && session == _session) _savedHere.clear();
    if (people.isEmpty) {
      return (people: people, off: () async => const <String>{}, tell: () => _tellOverseers(actions, church, ids));
    }
    return (
      people: people,
      off: () => actions.whoIsOff([...tell], people, to: church, rosterIds: [for (final type in tell) ...?ids[type]]),
      tell: () => _tellPlanned(actions, church, tell, ids),
    );
  }

  static bool _same(Roster? a, Roster? b) => a?.copyWith(saved: true) == b?.copyWith(saved: true);
}

/// Tells the people waiting on [types], one notice each however many of
/// the services they are on: how many, and whether some hear later.
Future<PlannedNotice> _tellPlanned(
  RosterActions actions,
  ChurchData church,
  Set<String> types,
  Map<String, List<String>> rosterIds,
) => actions.notifyPlanned(
  [...types],
  to: church,
  rosterIds: [for (final type in types) ...?rosterIds[type]],
);

/// 通知 for [rosterIds]' services with none of the 同工 to tell: the backend
/// tells who oversees the days, if anything; a failure is not said.
Future<PlannedNotice> _tellOverseers(
  RosterActions actions,
  ChurchData church,
  Map<String, List<String>> rosterIds,
) async {
  if (rosterIds.isEmpty) return (people: 0, later: false);
  try {
    await actions.notifyPlanned(
      [...rosterIds.keys],
      to: church,
      rosterIds: [for (final ids in rosterIds.values) ...ids],
    );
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
