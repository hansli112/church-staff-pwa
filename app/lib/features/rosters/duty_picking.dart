/// Picking people for a duty, or trading it with another day, and saving
/// it with 復原: from a day's page, an event's, and 安排服事 (#90).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/components.dart';
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/roster_edit.dart';
import '../../domain/roster_news.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../../state/roster_actions.dart';
import '../../state/church_writes.dart';
import '../../state/duty_pick.dart';
import '../common/errors.dart';
import 'format.dart';
import 'future_changes.dart';
import 'people_picker.dart';

/// Opens the picker for [duty] on [roster] and saves what was picked: the
/// day page's, and 安排服事's (#90), whose changes go [via] `plan`.
/// [swapDays]: the days the duty can be traded with, from the picker
/// (#90): 安排服事's shown, or on a day's page the service's. On my own
/// duty it also asks for a cover, or takes the ask back (#92).
Future<void> pickPeople(
  BuildContext context,
  WidgetRef ref,
  Roster roster,
  Duty duty, {
  RosterVia via = RosterVia.app,
  List<Roster> swapDays = const [],
}) async {
  final staff = ref.read(staffProvider).requireValue;
  final members = staff.all;
  final order = ref.read(rosterActionsProvider).orderOf(roster);
  final l10n = L10n.of(context);
  final around = ref.read(rosterActionsProvider).servingAroundOf(roster);
  final unavailable = unavailableOn(roster, ref.read(unavailableDaysProvider).value ?? const {});
  final notes = <String, String>{
    for (final m in members)
      if ([
            if (unavailable[m.uid] case final span?)
              span.note.isEmpty ? l10n.pickerUnavailable : l10n.pickerUnavailableBecause(span.note),
            if (around[m.uid] case final a?) ...[
              if ([
                    for (final d in a.here)
                      if (d != duty.role) d,
                  ]
                  case final elsewhere when elsewhere.isNotEmpty)
                l10n.pickerSameService(elsewhere.join(l10n.listSeparator)),
              if (a.inMonth > 0) l10n.pickerMonthCount(a.inMonth),
              for (final o in a.sameDay) l10n.pickerSameDay('${o.name} ${o.duties.join(l10n.listSeparator)}'),
            ],
          ]
          case final lines when lines.isNotEmpty)
        m.name: lines.join(' · '),
  };
  final unavailableNames = {
    for (final m in members)
      if (unavailable.containsKey(m.uid)) m.name,
  };
  final busyNames = {
    for (final m in members)
      if (around[m.uid]?.here.any((d) => d != duty.role) ?? false) m.name,
  };
  // Read now, not in the sheet's builder: it builds again on every layout
  // (the keyboard, a turn), and this page can be gone by then (a back, a
  // link), its ref with it.
  final actions = ref.read(rosterActionsProvider);
  final guestSuggestions = actions.guestSuggestions(roster.isEvent ? null : roster.type, duty.role);
  final onePerson = actions.takesOnePerson(roster, duty.role);
  final rights = ref.read(dutyPickingProvider).rightsOn(roster, duty.role);
  final absent = !roster.duties.any((d) => d.role == duty.role);
  // 服事交給小組, in the church's order, with how many are in each: a
  // 聚會's own 小組 on its day (and any on the duty already), every 小組 on
  // an event's.
  final groupsOnDuty = {for (final name in duty.people) ?duty.groupOf(name)};
  final groups = <PickerGroup>[
    for (final g in ref.read(smallGroupsProvider).value ?? const <SmallGroupDetails>[])
      if (roster.isEvent || g.service == roster.type || groupsOnDuty.contains(g.id))
        (id: g.id, name: g.name, count: members.where((m) => m.smallGroups.contains(g.id)).length),
  ];
  final result = await showAppSheet<PickerResult>(
    context,
    expand: true,
    builder: (_) => PeoplePicker(
      serviceType: roster.isEvent ? null : roster.type,
      duty: duty.role,
      initial: duty.people,
      initialGuests: {
        for (final name in duty.people)
          if (!duty.uids.containsKey(name) && duty.groupOf(name) == null) name,
      },
      initialGroups: {
        for (final name in duty.people) name: ?duty.groupOf(name),
      },
      smallGroups: groups,
      guestSuggestions: guestSuggestions,
      staff: staff,
      order: order,
      rights: rights,
      // Not on the day: picking puts it back (安排服事's 「—」).
      canRemove: !absent,
      offDay: absent,
      canSwapDay: !absent && swapDays.any((d) => canSwapDuty(duty.role, roster, d)),
      onePerson: onePerson,
      notes: notes,
      busy: busyNames,
      unavailable: unavailableNames,
    ),
  );
  if (result != null && context.mounted) {
    if (result.removeFutureGuest case final name?) {
      await _removeFutureGuest(context, ref, roster.type, duty.role, name);
    } else if (result.swapDay) {
      await pickDayToSwap(context, ref, roster, duty, swapDays, via: via);
    } else {
      await _savePicked(context, ref, roster, duty, result, via, unavailable: unavailableNames);
    }
  }
}

/// 之後都不排: [name], arranged this once, off [role] on the days ahead
/// of [type], once the preview says which.
Future<void> _removeFutureGuest(BuildContext context, WidgetRef ref, String type, String role, String name) async {
  final actions = ref.read(rosterActionsProvider);
  final preview = actions.previewGuestRemoval(type, role, name);
  final apply = await showFutureRosterPreview(
    context,
    title: L10n.of(context).rosterRemoveFutureGuestTitle(name),
    preview: preview,
    today: ref.read(todayProvider),
  );
  if (!apply || !context.mounted) return;
  await runWithUndo(
    context,
    L10n.of(context).rosterFutureGuestRemoved(preview.plan.before.length),
    () => actions.applyFuturePreview(preview),
  );
}

/// 和別週交換: which of [days] to trade [duty] on [roster] with, then
/// traded. With several on it, which of them first: that one trades
/// places with someone there.
Future<void> pickDayToSwap(
  BuildContext context,
  WidgetRef ref,
  Roster roster,
  Duty duty,
  List<Roster> days, {
  required RosterVia via,
}) async {
  final l10n = L10n.of(context);
  if (duty.people.length > 1) return _swapOne(context, ref, roster, duty, days, via: via);
  String? onIt(Roster d) {
    final people = d.duties.firstWhere((x) => x.role == duty.role).people;
    return people.isEmpty ? null : people.join(l10n.listSeparator);
  }

  final targets = [
    for (final d in days)
      if (canSwapDuty(duty.role, roster, d)) SwapSide(d, onIt(d)),
  ];
  final today = ref.read(todayProvider);
  final target = await showAppSheet<SwapSide>(
    context,
    expand: targets.length > 6,
    builder: (context) => SwapSheet(title: l10n.swapWith(duty.role), targets: targets, today: today),
  );
  if (target == null || !context.mounted) return;
  await swapDutyDays(context, ref, duty.role, roster, target.roster, via: via);
}

/// One of the several on [duty] traded with someone on another of [days].
Future<void> _swapOne(
  BuildContext context,
  WidgetRef ref,
  Roster roster,
  Duty duty,
  List<Roster> days, {
  required RosterVia via,
}) async {
  final l10n = L10n.of(context);
  final person = await showAppSheet<String>(
    context,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        child: ListSection(
          header: l10n.swapWhich,
          children: [for (final p in duty.people) ListRow(title: p, onTap: () => Navigator.pop(context, p))],
        ),
      ),
    ),
  );
  if (person == null || !context.mounted) return;
  final targets = swapTargets(days, roster, duty.role, person);
  final today = ref.read(todayProvider);
  final target = await showAppSheet<SwapSide>(
    context,
    expand: targets.length > 6,
    builder: (context) => SwapSheet(title: l10n.swapWith(duty.role), targets: targets, today: today),
  );
  if (target == null || !context.mounted) return;
  await swapPerson(context, ref, duty.role, SwapSide(roster, person), target, via: via);
}

/// [from]'s person on [role] trades places with [to]'s, or moves there
/// when [to] has nobody, saying so with 復原. Whether it went through.
Future<bool> swapPerson(
  BuildContext context,
  WidgetRef ref,
  String role,
  SwapSide from,
  SwapSide to, {
  required RosterVia via,
}) {
  final l10n = L10n.of(context);
  final person = from.person!;
  return runWithUndo(
    context,
    to.person == null
        ? l10n.moved(person, dayLabel(l10n, to.roster.day, ref.read(todayProvider)))
        : l10n.swapped(person, to.person!),
    () => ref.read(rosterActionsProvider).swap(role, from, to, via: via),
  );
}

/// Trades whoever is on [role] on [from] and [to] (canSwapDuty), saying
/// so with 復原: moved, when [to] had nobody. Whether it went through.
Future<bool> swapDutyDays(
  BuildContext context,
  WidgetRef ref,
  String role,
  Roster from,
  Roster to, {
  required RosterVia via,
}) {
  final l10n = L10n.of(context);
  String names(Roster r) => r.duties.firstWhere((d) => d.role == role).people.join(l10n.listSeparator);
  final (a, b) = (names(from), names(to));
  return runWithUndo(
    context,
    b.isEmpty
        ? l10n.moved(a, dayLabel(l10n, to.day, ref.read(todayProvider)))
        : a.isEmpty
        ? l10n.moved(b, dayLabel(l10n, from.day, ref.read(todayProvider)))
        : l10n.swapped(a, b),
    () => ref.read(rosterActionsProvider).swapDuty(role, from, to, via: via),
  );
}

/// Duties with 同工 typed in being added, as `rosterId/role`: the day
/// waits for them, so the duty's row spins and opens nothing meanwhile.
final addingStaffProvider = NotifierProvider<AddingStaff, Set<String>>(AddingStaff.new);

class AddingStaff extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  Future<T> during<T>(String key, Future<T> Function() work) async {
    state = {...state, key};
    try {
      return await work();
    } finally {
      if (ref.mounted) state = {...state}..remove(key);
    }
  }
}

/// Whether 同工 typed in for [role] on [roster] are being added.
bool addingStaffTo(WidgetRef ref, Roster roster, String role) =>
    ref.watch(addingStaffProvider).contains('${roster.id}/$role');

Future<void> _savePicked(
  BuildContext context,
  WidgetRef ref,
  Roster roster,
  Duty duty,
  PickerResult result,
  RosterVia via, {
  Set<String> unavailable = const {},
}) async {
  final l10n = L10n.of(context);
  if (result.removeDuty) {
    final actions = ref.read(rosterActionsProvider);
    await runWithUndo(context, l10n.dutyRemoved(duty.role), () => actions.removeDuty(roster, duty.role, via: via));
    return;
  }
  final DutyPickSave save;
  try {
    final picking = ref.read(dutyPickingProvider);
    Future<DutyPickSave> saving() => picking.save(roster, duty, result, via: via);
    save = result.newStaff.isEmpty
        ? await saving()
        : await ref.read(addingStaffProvider.notifier).during('${roster.id}/${duty.role}', saving);
  } on StaffNotAdded catch (e) {
    if (context.mounted) showToast(context, nameErrorText(l10n, e.error, e.name));
    return;
  }
  // Not waited for: they show at once. One that fails says so.
  unawaited(
    save.lists.then(
      (_) {},
      onError: (Object error) {
        if (context.mounted) showToast(context, errorText(l10n, error));
      },
    ),
  );
  if (!context.mounted) return;
  if (save.day case final day?) {
    await _savePick(context, day, duty, result, save.peopleChanged, unavailable);
  }
  // Taken off the list alone: say so, with a way back. With the day
  // changed too, the day's 復原 comes first.
  if (save.undoTakeOff == null || save.peopleChanged || !context.mounted) return;
  showToast(
    context,
    l10n.dutyListRemoved(duty.role, {for (final m in result.takeOffList) m.name}.join(l10n.listSeparator)),
    onUndo: save.undoTakeOff,
  );
}

Future<void> _savePick(
  BuildContext context,
  ChurchWrite Function() day,
  Duty duty,
  DutyPick pick,
  bool changed,
  Set<String> unavailable,
) async {
  final l10n = L10n.of(context);
  // Picked though they marked the day as one they cannot serve: said, so
  // it is not missed (#91).
  final unavailablePicked = [
    for (final name in pick.people)
      if (unavailable.contains(name) && !duty.people.contains(name)) name,
  ];
  await runWithUndo(
    context,
    !changed
        ? l10n.orderSaved
        : unavailablePicked.isEmpty
        ? l10n.dutyUpdated(duty.role)
        : l10n.dutyUpdatedUnavailable(duty.role, unavailablePicked.join(l10n.listSeparator)),
    day,
  );
}

/// Which day to move or trade a duty to: [targets], each with who is on
/// it there.
class SwapSheet extends StatelessWidget {
  const SwapSheet({
    super.key,
    required this.title,
    required this.targets,
    required this.today,
  });

  final String title;
  final List<SwapSide> targets;
  final Day today;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    if (targets.isEmpty) {
      return SafeArea(
        child: SizedBox(height: 200, child: EmptyState(message: l10n.swapNone)),
      );
    }
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          ListSection(
            header: title,
            children: [
              for (final t in targets)
                ListRow(
                  title: t.person ?? l10n.emptySlot,
                  value: dayLabel(l10n, t.roster.day, today),
                  onTap: () => Navigator.pop(context, t),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
