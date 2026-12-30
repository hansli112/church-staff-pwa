import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../data/backend.dart';
import '../domain/day.dart';
import '../domain/event_roster.dart';
import '../domain/limits.dart';
import '../domain/models.dart';
import '../domain/name_order.dart';
import '../domain/move_meeting.dart';
import '../domain/roster_edit.dart';
import '../domain/roster_import.dart';
import '../domain/roster_news.dart';
import '../domain/schedule.dart';
import '../domain/service_changes.dart';
import '../domain/serving_around.dart';
import '../domain/shown_roster.dart';
import '../domain/staff_order.dart';
import '../domain/swap_rule.dart';
import 'app_build.dart';
import 'church_writes.dart';
import 'providers.dart';
import 'session.dart';

/// A bulk preview is scoped to the church and account that opened it.
class RosterPreview {
  RosterPreview._(this.plan, this.scope);

  final FutureRosterPlan plan;
  final WriteScope scope;
}

/// 復原 refused because a day it would put back was changed since.
class DaysChangedSince implements Exception {
  const DaysChangedSince();
}

/// Writes for 安排服事表. Each returns a [ChurchWrite], so screens offer
/// 「復原」 instead of asking for confirmation.
///
/// It reads the church's services, saved rosters, members and staff orders
/// as this device has them. A screen that edits a service watches
/// [rosterEditingProvider] for it, which keeps all of them loaded and says
/// when they are; a write before then fails rather than guess.
class RosterActions {
  RosterActions(this._ref);

  final Ref _ref;

  ChurchData get _data => _ref.churchData;

  ChurchWrites get _writes => _ref.read(churchWritesProvider);

  static T _loaded<T>(AsyncValue<T> value, String what) =>
      value.hasValue ? value.requireValue : throw StateError('$what not loaded');

  ServiceSettings get _services => _loaded(_ref.read(servicesProvider), 'services');

  List<Roster> get _saved => _loaded(_ref.read(savedRostersProvider), 'rosters');

  /// Names to IDs: the members', and those of the 同工 without an account.
  Map<String, String> get _nameIds => uniqueNameIds(_loaded(_ref.read(staffProvider), 'members').all);

  StaffOrder _order(String type) => _loaded(_ref.read(staffOrderProvider(type)), 'staff order');

  /// [r]'s staff order: its service's, or for an event's roster that of the
  /// first service ranking each duty.
  StaffOrder orderOf(Roster r) => r.isEvent
      ? eventStaffOrder(_services.services, {for (final s in _services.services) s.id: _order(s.id)})
      : _order(r.type);

  /// [r]'s day as this device sees it now: saved, or the template draft.
  Roster _now(Roster r) {
    for (final s in _saved) {
      if (s.id == r.id) return s;
    }
    final service = _services.byId(r.type);
    return service == null ? r.copyWith(saved: false) : draftRoster(service, r.day);
  }

  /// Puts [role] back to [previous] (or removes it when it did not exist)
  /// on the day as it is now, at its old position.
  Roster _withDutyRestored(Roster now, String role, Duty? previous, int index) {
    final rest = [
      for (final d in now.duties)
        if (d.role != role) d,
    ];
    if (previous == null) return now.copyWith(duties: rest);
    rest.insert(index.clamp(0, rest.length), previous);
    return now.copyWith(duties: rest);
  }

  /// Whether undoing [next] can take the day away again, back to following
  /// its template: it was a draft, untouched since. Not for a 事工's 負責人,
  /// who may not delete a day (#82): they put the duty back instead.
  bool _untouchedDraft(Roster before, Roster next) =>
      !before.saved &&
      _now(before).copyWith(saved: false) == next.copyWith(saved: false) &&
      (before.isEvent
              ? _ref.read(eventArrangesProvider(eventGroupsKey(before.forEvent!.groups)))
              : _ref.read(arrangesProvider(before.type)))
          .all;

  Roster? _persisted(Roster r) => r.saved ? r : null;

  /// Writes [next] over [before], which differ only in [role]; undo
  /// restores that duty while preserving unrelated edits. [via] as
  /// [RosterChange.via].
  ChurchWrite _dutyWrite(Roster before, Roster next, String role, {RosterVia via = RosterVia.app}) {
    final index = before.duties.indexWhere((d) => d.role == role);
    final previous = index < 0 ? null : before.duties[index];
    final written = next.duties.where((d) => d.role == role).firstOrNull;
    return _writes.rosters(
      RosterChange(before: {before.id: _persisted(before)}, after: {next.id: next}, via: via),
      undo: () {
        final now = _now(before);
        if (now.duties.where((d) => d.role == role).firstOrNull != written) {
          throw const CloudException(CloudErrorCode.conflict);
        }
        // An untouched draft goes back to following its template.
        final restore = _untouchedDraft(before, next) ? null : _withDutyRestored(now, role, previous, index);
        return RosterChange(before: {now.id: _persisted(now)}, after: {now.id: restore}, via: via);
      },
    );
  }

  /// Puts [people] on [role] of [roster]. Made in 安排服事 ([via] `plan`,
  /// #90), nobody is told until 通知同工. [newIds]: 同工 added a moment
  /// ago (新增同工), by name, whom the staff list may not have yet.
  /// [groupIds]: the 小組 picked (服事交給小組), by name.
  ChurchWrite setPeople(
    Roster roster,
    String role,
    List<String> people, {
    Set<String> guestNames = const {},
    List<String>? ranking,
    Map<String, String> newIds = const {},
    Map<String, String> groupIds = const {},
    RosterVia via = RosterVia.app,
  }) {
    final order = orderOf(roster);
    final afterOrder = ranking == null ? order : order.withRanking(role, ranking);
    final next = withPeople(
      roster,
      role,
      people,
      nameIds: {..._nameIds, ...newIds},
      order: afterOrder,
      guestNames: guestNames,
      groupIds: groupIds,
    );
    if (ranking == null || order == afterOrder) return _dutyWrite(roster, next, role, via: via);
    if (roster.isEvent) throw StateError('Event rosters have no staff order');
    final before = <String, Roster?>{roster.id: _persisted(roster)};
    final after = <String, Roster?>{roster.id: next};
    for (final saved in _saved) {
      if (saved.type != roster.type || saved.id == roster.id) continue;
      final sorted = afterOrder.applyTo(saved);
      if (identical(sorted, saved)) continue;
      before[saved.id] = saved;
      after[saved.id] = sorted;
    }
    return _writes.rosters(
      RosterChange(
        before: before,
        after: after,
        via: via,
        staffOrder: (serviceType: roster.type, before: order, after: afterOrder),
      ),
    );
  }

  /// Per uid, what they already serve around [r]'s day (#90): the other
  /// days of its month, the church's last weeks too once read, and
  /// elsewhere on the day; and the weeks running before it they served at
  /// its service (前 N 週都有服事), back as far as is read: [recentWeeks]
  /// before today once those are, else from today.
  Map<String, ServingAround> servingAroundOf(Roster r) {
    final recent = _ref.read(recentRostersProvider).value;
    final today = _ref.read(todayProvider);
    return servingAround(
      r,
      [...?recent, ..._saved],
      nameOf: (o) => o.forEvent?.title ?? _services.byId(o.type)?.name ?? o.type,
      service: r.isEvent ? null : _services.byId(r.type),
      since: recent == null ? today : today.addDays(-7 * recentWeeks),
    );
  }

  /// Reuses only already arranged, unbound names in this service and duty.
  /// Explicit staff order is respected; no order is learned from rosters.
  List<String> guestSuggestions(String? type, String role) {
    final names = <String>{
      for (final r in _saved)
        if (type == null ? r.isEvent : !r.isEvent && r.type == type)
          for (final d in r.duties)
            if (d.role == role)
              for (final name in d.people)
                if (name.trim().isNotEmpty && !d.uids.containsKey(name) && !d.groups.containsKey(name)) name,
    }.toList()..sort(compareNames);
    return type == null ? names : _order(type).sort(role, names);
  }

  /// Whether [role] on [r] takes one person: as its service says
  /// (多人服事, Service.manyDuties), or, until an admin sets that, when
  /// nobody had more on it in the last weeks or the days ahead, in [r]'s
  /// service (in events, for an event's roster). Unsure while the last
  /// weeks are not read yet: no.
  bool takesOnePerson(Roster r, String role) {
    if (!r.isEvent) {
      if (_ref.read(servicesProvider).value?.byId(r.type)?.manyDuties case final many?) return !many.contains(role);
    }
    return !_hadSeveral(r, role);
  }

  /// The duties of [service] that take several people as they stand: set,
  /// or seen in the last weeks. What 多人服事 starts from.
  List<String> manyDuties(Service service) =>
      service.manyDuties ??
      [
        for (final d in service.duties)
          if (_hadSeveral(Roster(type: service.id, day: _ref.read(todayProvider)), d)) d,
      ];

  bool _hadSeveral(Roster r, String role) {
    final recent = _ref.read(recentRostersProvider);
    if (!recent.hasValue) return true;
    return [...recent.requireValue, ..._saved, r].any(
      (o) =>
          (r.isEvent ? o.isEvent : !o.isEvent && o.type == r.type) &&
          o.duties.any((d) => d.role == role && d.people.length > 1),
    );
  }

  RosterPreview previewGuestRemoval(String type, String role, String name) => RosterPreview._(
    planGuestRemoval(saved: _saved, type: type, role: role, name: name, today: _ref.read(todayProvider)),
    _writes.scope(),
  );

  RosterPreview previewDutyRename(String type, String from, String to) => RosterPreview._(
    planDutyRename(saved: _saved, type: type, from: from, to: to, today: _ref.read(todayProvider)),
    _writes.scope(),
  );

  RosterPreview previewDutyRemoval(String type, String role, {Set<String>? ids}) => RosterPreview._(
    planDutyRemoval(saved: _saved, type: type, role: role, today: _ref.read(todayProvider), ids: ids),
    _writes.scope(),
  );

  RosterPreview previewEventRename(String type, String from, String to) => RosterPreview._(
    planEventRename(saved: _saved, type: type, from: from, to: to, today: _ref.read(todayProvider)),
    _writes.scope(),
  );

  /// Applies exactly the previewed documents; a newer edit rejects the whole
  /// operation. Undo uses the reverse baseline, never overwriting newer work.
  ChurchWrite applyFuturePreview(RosterPreview preview, {RosterVia via = RosterVia.app}) {
    void stillFuture() {
      final today = _ref.read(todayProvider);
      if (preview.plan.conflicts.isNotEmpty ||
          preview.plan.before.values.any((r) => r == null || !r.day.isAfter(today))) {
        throw const CloudException(CloudErrorCode.conflict);
      }
    }

    preview.scope.check();
    stillFuture();
    final change = RosterChange(before: preview.plan.before, after: preview.plan.after, via: via);
    return _writes.rosters(
      change,
      undo: () {
        stillFuture();
        return change.reversed;
      },
    );
  }

  /// 刪服事項目 with 未來的服事表也移除 (#126): [duty] off [service] and off
  /// [preview]'s days, the two one deletion: with either refused, the other
  /// comes back. Undo puts both back, the days first, and neither once one
  /// of the days was changed since ([DaysChangedSince]).
  ChurchWrite removeServiceDuty(Service service, String duty, RosterPreview preview) {
    final days = applyFuturePreview(preview);
    final setting = _writes.service(service, service.withoutDuty(duty));
    Future<void> both() async {
      (Object, StackTrace)? failed;
      Future<bool> went(ChurchWrite write) => write.done.then(
        (_) => true,
        onError: (Object e, StackTrace s) {
          failed ??= (e, s);
          return false;
        },
      );
      final [daysWent, settingWent] = await Future.wait([went(days), went(setting)]);
      if (failed case (final error, final stack)?) {
        try {
          if (daysWent) await days.undo();
          if (settingWent) await setting.undo();
        } catch (_) {
          // The first refusal is the one to say.
        }
        Error.throwWithStackTrace(error, stack);
      }
    }

    return (
      done: both(),
      undo: () async {
        try {
          await days.undo();
        } on CloudException catch (e) {
          if (e.code != CloudErrorCode.conflict) rethrow;
          throw const DaysChangedSince();
        }
        try {
          await setting.undo();
        } catch (_) {
          await _writes.saveNow(RosterChange(before: preview.plan.before, after: preview.plan.after)).done;
          rethrow;
        }
      },
    );
  }

  ChurchWrite removeDuty(Roster roster, String role, {RosterVia via = RosterVia.app}) =>
      _dutyWrite(roster, withoutDuty(roster, role), role, via: via);

  ChurchWrite addDuty(Roster roster, String role) => setPeople(roster, role, const []);

  /// Adds those of [roles] that [roster] lacks, with nobody yet, in one
  /// write: 沿用 another event's duties. Undo takes back the ones still
  /// empty.
  ChurchWrite addDuties(Roster roster, List<String> roles) {
    final have = {for (final d in roster.duties) d.role};
    final added = [
      for (final r in {...roles})
        if (!have.contains(r)) r,
    ];
    final next = roster.copyWith(
      duties: [
        ...roster.duties,
        for (final r in added) Duty(role: r),
      ],
    );
    return _writes.rosters(
      RosterChange(before: {roster.id: _persisted(roster)}, after: {next.id: next}),
      undo: () {
        final now = _now(roster);
        final restored = _untouchedDraft(roster, next)
            ? null
            : now.copyWith(
                duties: [
                  for (final d in now.duties)
                    if (!added.contains(d.role) || d.people.isNotEmpty) d,
                ],
              );
        return RosterChange(before: {now.id: _persisted(now)}, after: {now.id: restored});
      },
    );
  }

  /// Saves [roster], an event's, as it shows (its duties from the last
  /// time too): its 備註 is kept with it. Nothing once it is saved.
  Future<void> keepEventRoster(Roster roster) {
    if (_saved.any((r) => r.id == roster.id)) return Future<void>.value();
    return _writes.saveNow(RosterChange(before: {roster.id: null}, after: {roster.id: roster})).done;
  }

  /// This day's own order of its duties (2026-12-10): [roles] top down. The
  /// service's own order is kept as none, so a day dragged back to it
  /// follows the service again.
  ChurchWrite setDutyOrder(Roster roster, List<String> roles) {
    final template = _services.byId(roster.type)?.duties;
    final byService = template == null
        ? const <String>[]
        : [
            for (final d in shownRoster(
              roster.copyWith(dutyOrder: const []),
              on: RosterSurface.card,
              template: template,
            ).duties)
              d.role,
          ];
    final order = listEquals(byService, roles) ? const <String>[] : roles;
    if (listEquals(order, roster.dutyOrder)) return (done: Future<void>.value(), undo: () async {});
    final next = roster.copyWith(dutyOrder: order);
    return _writes.rosters(RosterChange(before: {roster.id: _persisted(roster)}, after: {next.id: next}));
  }

  /// 還原成聚會的順序: the day follows the service's order again.
  ChurchWrite resetDutyOrder(Roster roster) => setDutyOrder(roster, const []);

  /// Sets the day's tags (特別活動). A newer day refuses the write.
  ChurchWrite setEvents(Roster roster, List<EventTag> events) {
    final next = roster.copyWith(events: events);
    // Ticking a tag off and on again only moves it to the end: the day
    // stays as it is (a draft stays a draft).
    if (setEquals(events.toSet(), roster.events.toSet())) return (done: Future<void>.value(), undo: () async {});
    return _writes.rosters(RosterChange(before: {roster.id: _persisted(roster)}, after: {next.id: next}));
  }

  /// 這天沒有聚會 ([off]), its people taken off (and told), or 恢復聚會:
  /// its duties back, with nobody on them, and why there was none gone.
  ChurchWrite setNoService(Roster roster, bool off) {
    final next = roster.copyWith(
      noService: off,
      noServiceReason: off ? null : '',
      duties: off ? [for (final d in roster.duties) Duty(role: d.role, people: const [])] : null,
    );
    return _writes.rosters(RosterChange(before: {roster.id: _persisted(roster)}, after: {next.id: next}));
  }

  /// 改到別天 (#93): [roster]'s meeting moved to [to], its people and
  /// 特別活動 with it (movedMeeting), told; [to] has no roster yet
  /// (moveRefused).
  ChurchWrite moveDay(Roster roster, Day to) {
    final moved = movedMeeting(roster, to);
    return _writes.rosters(
      RosterChange(
        before: {roster.id: _persisted(roster), moved.to.id: null},
        after: {moved.from.id: moved.from, moved.to.id: moved.to},
      ),
    );
  }

  /// 改回: the meeting [roster] was moved from or to back on its day, with
  /// the people and 特別活動 of the day it moved to, which goes.
  ChurchWrite moveBack(Roster roster) {
    Roster? savedOn(Day day) => _saved.where((r) => !r.isEvent && r.type == roster.type && r.day == day).firstOrNull;
    final (from, to) = switch (roster) {
      Roster(:final movedFrom?) => (savedOn(movedFrom), roster),
      Roster(:final movedTo?) => (roster, savedOn(movedTo)),
      _ => (null, null),
    };
    if (from == null) throw StateError('no day moved from');
    final back = movedBack(from, to);
    return _writes.rosters(
      RosterChange(
        before: {from.id: from, ?to?.id: to},
        after: {back.id: back, ?to?.id: null},
      ),
    );
  }

  /// Why a day with no meeting has none (沒有聚會的原因): trimmed, cut to
  /// [TextLimits.noServiceReason] characters; empty for none.
  ChurchWrite setNoServiceReason(Roster roster, String reason) {
    final next = roster.copyWith(noServiceReason: cutText(reason, TextLimits.noServiceReason));
    if (next == roster) return (done: Future<void>.value(), undo: () async {});
    return _writes.rosters(RosterChange(before: {roster.id: _persisted(roster)}, after: {next.id: next}));
  }

  /// A trade never puts anyone on a day they cannot serve (#169), however
  /// it was started; with their days not loaded yet, nothing is known.
  SwapRule get _swapRule => SwapRule(_ref.read(unavailableDaysProvider).value ?? const <String, UnavailableDays>{});

  /// Swaps two people in [role] in one batch; undo puts both days' [role]
  /// back, also in one batch. Throws [SwapRefused] for a trade the rule
  /// does not allow.
  ChurchWrite swap(String role, SwapSide a, SwapSide b, {RosterVia via = RosterVia.app}) {
    _swapRule.checkPerson(role, a, b);
    final (a2, b2) = swapPeople(role, a, b, nameIds: _nameIds, order: _order(a.roster.type));
    return _pairWrite(role, (a.roster, a2), (b.roster, b2), via: via);
  }

  /// Trades whoever is on [role] on [a] and [b] (canSwapDuty), as
  /// [swap]. Made in 安排服事 ([via] `plan`, #90), nobody is told until
  /// 通知同工.
  ChurchWrite swapDuty(String role, Roster a, Roster b, {RosterVia via = RosterVia.app}) {
    _swapRule.checkDuty(role, a, b);
    final (a2, b2) = withDutySwapped(role, a, b);
    return _pairWrite(role, (a, a2), (b, b2), via: via);
  }

  /// Writes two days that differ only in [role] together; undo puts both
  /// back together, refused once either has changed since.
  ChurchWrite _pairWrite(String role, (Roster, Roster) a, (Roster, Roster) b, {RosterVia via = RosterVia.app}) {
    final (aBefore, a2) = a;
    final (bBefore, b2) = b;
    int indexOf(Roster r) => r.duties.indexWhere((d) => d.role == role);
    Duty? dutyOf(Roster r) => indexOf(r) < 0 ? null : r.duties[indexOf(r)];
    final prevA = dutyOf(aBefore), prevB = dutyOf(bBefore);
    final idxA = indexOf(aBefore), idxB = indexOf(bBefore);
    return _writes.rosters(
      RosterChange(
        before: {aBefore.id: _persisted(aBefore), bBefore.id: _persisted(bBefore)},
        after: {a2.id: a2, b2.id: b2},
        via: via,
      ),
      undo: () {
        final nowA = _now(aBefore), nowB = _now(bBefore);
        if (dutyOf(nowA) != dutyOf(a2) || dutyOf(nowB) != dutyOf(b2)) {
          throw const CloudException(CloudErrorCode.conflict);
        }
        return RosterChange(
          before: {nowA.id: _persisted(nowA), nowB.id: _persisted(nowB)},
          after: {
            nowA.id: _untouchedDraft(aBefore, a2) ? null : _withDutyRestored(nowA, role, prevA, idxA),
            nowB.id: _untouchedDraft(bBefore, b2) ? null : _withDutyRestored(nowB, role, prevB, idxB),
          },
          via: via,
        );
      },
    );
  }

  /// 通知同工 in 安排服事 (#90): tells everyone whose days of [types]
  /// changed there since, one push each however many of them it spans.
  Future<PlannedNotice> notifyPlanned(
    List<String> types, {
    required ChurchData to,
    List<String> rosterIds = const [],
  }) async {
    final notice = await to.notifyPlanned(types, rosterIds: rosterIds);
    // The rosters going out to the staff (GA4).
    if (notice.people > 0) _ref.read(telemetryProvider).logEvent('roster_notify', {'people': notice.people});
    return notice;
  }

  /// Which of [people] have notifications off (#341), to say before telling
  /// them; [rosterIds] as [notifyPlanned]'s. Never fails: nobody while the
  /// operator has it off, offline, or without an answer in 8 seconds, and
  /// they are told as they always were.
  Future<Set<String>> whoIsOff(
    List<String> types,
    List<PlannedPerson> people, {
    required ChurchData to,
    List<String> rosterIds = const [],
  }) async {
    if (people.isEmpty || !_ref.read(showNotificationsOffProvider)) return const {};
    try {
      return await to
          .notificationsOff(types, [for (final p in people) p.id], rosterIds: rosterIds)
          .timeout(const Duration(seconds: 8));
    } catch (e, stack) {
      if (e is! CloudException && e is! TimeoutException) _ref.read(telemetryProvider).recordError(e, stack);
      return const {};
    }
  }

  /// 安排服事's 完成, before saving (#90): whom [notifyPlanned] would tell
  /// ([people]), for [types] once the days are saved [before] → [after]
  /// (plannedToTell): the 同工 whose duties I arrange changed. Counted from
  /// what the app has, since the backend may not have read the days yet;
  /// [waiting], the services with changes already waiting to be told.
  /// Read as loaded, not waited for: plannedWaitingProvider of each of
  /// [types], the members, the pending ones and the days are to be watched
  /// by the caller already.
  ({List<PlannedPerson> people, Set<String> waiting}) wouldNotifyPlanned(
    Set<String> types, {
    required Map<String, Roster?> before,
    required Map<String, Roster?> after,
  }) {
    final waits = {for (final type in types) type: _ref.read(plannedWaitingProvider(type)).value ?? const []};
    final waiting = {
      for (final MapEntry(:key, :value) in waits.entries)
        if (value.isNotEmpty) key,
    };
    final me = _ref.read(meProvider).value;
    if (me == null) return (people: const <PlannedPerson>[], waiting: waiting);
    final members = _ref.read(membersProvider).value ?? const <Member>[];
    final pending = _ref.read(pendingMembersProvider).value ?? const <PendingMember>[];
    final groupMembers = <String, Set<String>>{};
    for (final m in members) {
      for (final g in m.smallGroups) {
        (groupMembers[g] ??= {}).add(m.uid);
      }
    }
    final ids = plannedToTell(
      before: before,
      after: after,
      waiting: [for (final w in waits.values) ...w],
      saved: _ref.read(savedRostersProvider).value ?? const [],
      groupMembers: groupMembers,
      arranges: (type) => _ref.read(arrangesProvider(type)),
      // Of the 同工 without an account, those whose family hears of them
      // count, unless only I would.
      unreachable: {
        for (final p in pending)
          if (p.heardBy.difference({me.uid}).isEmpty) p.id,
      },
      me: me.uid,
      today: _ref.read(todayProvider),
    );
    final names = {for (final m in members) m.uid: m.name, for (final p in pending) p.id: p.name};
    return (people: [for (final id in ids) (id: id, name: names[id] ?? id)], waiting: waiting);
  }

  /// 安排服事's 完成: [change], what waited there, saved now.
  Future<void> savePlanned(RosterChange change) => _writes.saveNow(change).done;

  /// 通知同工填 (#91) for [type], the months of [from] to [to]: how many it told.
  Future<int> askUnavailable(String type, {required Day from, required Day to}) async {
    final told = await _data.askUnavailable(type, from: from, to: to);
    _ref.read(telemetryProvider).logEvent('unavailable_ask', {'people': told});
    return told;
  }

  /// 再通知 (#91) for [type], from 誰填了 for the months of [from] to [to]:
  /// those on the lists who have not sent theirs through [to]. How many.
  Future<int> remindUnavailable(String type, {required Day from, required Day to}) async {
    final told = await _data.remindUnavailable(type, from: from, to: to);
    _ref.read(telemetryProvider).logEvent('unavailable_remind', {'people': told});
    return told;
  }

  /// Gives [member] the duty, so the picker lists them first next time.
  Future<void> grantDuty(Member member, String type, String role) => _data.grantDuty(member.uid, type, role);

  /// Takes the duty off [member]: the picker lists them with everyone else.
  Future<void> revokeDuty(Member member, String type, String role) => _data.revokeDuty(member.uid, type, role);

  /// What importing [rows] into [type] would do, against the rosters as
  /// they are now. Everything it depends on is read through [read], so a
  /// provider can pass its `ref.watch` and be planned again when any of it
  /// changes; by default it is read once, now.
  ImportPlan previewImport(
    String type,
    ImportRows rows, {
    ImportMode mode = ImportMode.merge,
    Map<String, ImportPersonChoice> people = const {},
    Set<ImportItem> keep = const {},
    Set<Day> applyOff = const {},
    Set<ImportItem> scheduled = const {},
    ImportRows? asRead,
    T Function<T>(ProviderListenable<T>)? read,
  }) {
    final get = read ?? _ref.read;
    return planImport(
      rows: rows,
      service: _loaded(get(servicesProvider), 'services').byId(type) ?? (throw StateError('No service $type')),
      members: _loaded(get(staffProvider), 'members').all,
      saved: _loaded(get(savedRostersProvider), 'rosters'),
      order: _loaded(get(staffOrderProvider(type)), 'staff order'),
      today: get(todayProvider),
      mode: mode,
      people: people,
      keep: keep,
      applyOff: applyOff,
      scheduled: scheduled,
      // Someone who arranges only some duties takes no duty off a day: the
      // backend refuses them a new day without their own.
      dropBlank: get(arrangesProvider(type)).all,
      read: asRead,
    );
  }

  /// Imports [rows] into [type], planned again now so edits made since the
  /// preview are not overwritten, and the staff order the plan grew. Undo
  /// puts back each imported day whole, as it was before the import (an
  /// edit made to it since is lost), and the staff order.
  ChurchWrite applyImport(
    String type,
    ImportRows rows, {
    ImportMode mode = ImportMode.merge,
    Map<String, ImportPersonChoice> people = const {},
    Set<ImportItem> keep = const {},
    Set<Day> applyOff = const {},
    Set<ImportItem> scheduled = const {},
    ImportRows? asRead,
    ImportPlan? preview,
  }) {
    final plan = previewImport(
      type,
      rows,
      mode: mode,
      people: people,
      keep: keep,
      applyOff: applyOff,
      scheduled: scheduled,
      asRead: asRead,
    );
    if (!plan.canApply) throw const CloudException(CloudErrorCode.unknown, reason: CloudReason.unparseable);
    final scope = _writes.scope();
    void validate() {
      scope.check();
      final member = _ref.read(meProvider).value;
      if (scope.uid == null ||
          !_ref.read(churchOpenProvider) ||
          member == null ||
          !_ref.read(arrangesProvider(type)).any) {
        throw const CloudException(CloudErrorCode.permissionDenied);
      }
    }

    validate();
    final before = {for (final e in plan.changes.entries) e.key: e.value.before};
    final after = {for (final e in plan.changes.entries) e.key: e.value.after};
    final order = _order(type);
    if (preview != null &&
        (!mapEquals({for (final e in preview.changes.entries) e.key: e.value.before}, before) ||
            !mapEquals({for (final e in preview.changes.entries) e.key: e.value.after}, after) ||
            preview.order.changesTo(plan.order).isNotEmpty)) {
      throw const CloudException(CloudErrorCode.conflict);
    }
    // The staff order is the whole service's: not a 事工 leader's to change.
    final changedOrder = order.changesTo(plan.order).isNotEmpty && _ref.read(arrangesProvider(type)).all;
    final change = RosterChange(
      before: before,
      after: after,
      via: RosterVia.import,
      staffOrder: changedOrder ? (serviceType: type, before: order, after: plan.order) : null,
    );
    return _writes.rosters(
      change,
      undo: () {
        validate();
        return change.reversed;
      },
    );
  }
}

/// Whether everything [RosterActions] reads for an event's roster is
/// loaded: every service's staff order too. Watching it keeps them loaded,
/// and the last weeks' rosters, which editing does without until read.
final eventEditingProvider = Provider.autoDispose<bool>((ref) {
  ref.watch(recentRostersProvider);
  ref.watch(unavailableDaysProvider);
  final services = ref.watch(servicesProvider);
  final loaded = [
    services,
    ref.watch(savedRostersProvider),
    ref.watch(staffProvider),
    for (final s in services.value?.services ?? const <Service>[]) ref.watch(staffOrderProvider(s.id)),
  ];
  return services.hasValue && loaded.every((v) => v.hasValue);
});

/// Whether everything [RosterActions] reads for service [type] is loaded.
/// A screen that edits the service watches this, which also keeps it
/// loaded: Riverpod pauses what nobody watches. The last weeks' rosters
/// too, but editing does without them until read.
final rosterEditingProvider = Provider.autoDispose.family<bool, String>((ref, type) {
  ref.watch(recentRostersProvider);
  // Kept loaded for the swap rule, which waits for nothing: with their
  // days unknown a trade is as 選人 is.
  ref.watch(unavailableDaysProvider);
  final loaded = [
    ref.watch(servicesProvider),
    ref.watch(savedRostersProvider),
    ref.watch(staffProvider),
    ref.watch(staffOrderProvider(type)),
  ];
  return loaded.every((v) => v.hasValue);
});

/// The first read [rosterEditingProvider] waits on for service [type] that
/// failed with nothing to show, or null: editing then stays off until
/// [readEditingAgain].
final rosterEditingErrorProvider = Provider.autoDispose.family<Object?, String>(
  (ref, type) => _failed([
    ref.watch(servicesProvider),
    ref.watch(savedRostersProvider),
    ref.watch(staffProvider),
    ref.watch(staffOrderProvider(type)),
  ]),
);

/// Like [rosterEditingErrorProvider], for [eventEditingProvider].
final eventEditingErrorProvider = Provider.autoDispose<Object?>((ref) {
  final services = ref.watch(servicesProvider);
  return _failed([
    services,
    ref.watch(savedRostersProvider),
    ref.watch(staffProvider),
    for (final s in services.value?.services ?? const <Service>[]) ref.watch(staffOrderProvider(s.id)),
  ]);
});

Object? _failed(List<AsyncValue<Object?>> reads) => reads.where((v) => v.hasError && !v.hasValue).firstOrNull?.error;

/// Reads again what editing failed to read ([rosterEditingErrorProvider]):
/// for service [type], or, with none, an event's roster (every service).
void readEditingAgain(WidgetRef ref, {String? type}) {
  bool failed(AsyncValue<Object?> v) => v.hasError && !v.hasValue;
  if (failed(ref.read(servicesProvider))) ref.invalidate(servicesProvider);
  if (failed(ref.read(savedRostersProvider))) ref.invalidate(savedRostersProvider);
  if (failed(ref.read(membersProvider))) ref.invalidate(membersProvider);
  final types = type != null
      ? [type]
      : [for (final s in ref.read(servicesProvider).value?.services ?? const <Service>[]) s.id];
  for (final t in types) {
    if (failed(ref.read(staffOrderProvider(t)))) ref.invalidate(staffOrderProvider(t));
  }
}

final rosterActionsProvider = Provider<RosterActions>(RosterActions.new);
