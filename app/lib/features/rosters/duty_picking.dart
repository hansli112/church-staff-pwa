/// Picking people for a duty, or trading it with another day, and saving
/// it with 復原: from a day's page, an event's, and 安排服事 (#90).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/pick_list.dart';
import '../../domain/roster_edit.dart';
import '../../domain/swap_rule.dart';
import '../../domain/roster_news.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../../state/roster_actions.dart';
import '../../state/church_writes.dart';
import '../../state/duty_pick.dart';
import '../common/church_toast.dart';
import '../common/errors.dart';
import 'event_staff.dart';
import 'format.dart';
import 'future_changes.dart';
import 'people_picker.dart';

/// Opens the picker for [duty] on [roster] and saves what was picked: the
/// day page's, and 安排服事's (#90), whose changes go [via] `plan`.
/// [swapDays]: the days the duty can be traded with, from the picker
/// (#90): 安排服事's shown, or on a day's page the service's. On my own
/// duty it also asks for a cover, or takes the ask back (#92).
/// [showUnavailable]: 安排服事's 不能服事的日子, opened over the picker from
/// its last line naming who on the list has not filled theirs in.
Future<void> pickPeople(
  BuildContext context,
  WidgetRef ref,
  Roster roster,
  Duty duty, {
  RosterVia via = RosterVia.app,
  List<Roster> swapDays = const [],
  Future<void> Function()? showUnavailable,
}) async {
  // Read now, not in the sheet's builder: it builds again on every layout
  // (the keyboard, a turn), and this page can be gone by then (a back, a
  // link), its ref with it. One list for the opening, kept across builds.
  final l10n = L10n.of(context);
  final list = _listFor(ref, l10n, roster, duty, swapDays: swapDays, showUnavailable: showUnavailable);
  final fill = _fillAskFor(ref, roster, showUnavailable);
  // Which day it is for, under the duty's name: from a cell of a month,
  // nothing else in the sheet says.
  final day = dayLabel(l10n, roster.day, ref.read(todayProvider));
  final result = await showAppSheet<PickerResult>(
    context,
    expand: true,
    builder: (_) => PeoplePicker(
      list: list,
      day: day,
      onNotFilled: fill == null ? null : showUnavailable,
    ),
  );
  if (result != null && context.mounted) {
    if (result.removeFutureGuest case final name?) {
      await _removeFutureGuest(context, ref, roster.type, duty.role, name);
    } else if (result.swapDay) {
      await pickDayToSwap(context, ref, roster, duty, swapDays, via: via);
    } else {
      await _savePicked(context, ref, roster, duty, result, via, unavailable: list.cannotServe);
    }
  }
}

/// Who has not filled theirs in, for the picker's last line: only where
/// 安排服事 opens 不能服事的日子 ([showUnavailable]), and not for an event.
FillAsk? _fillAskFor(WidgetRef ref, Roster roster, Future<void> Function()? showUnavailable) =>
    showUnavailable == null || roster.isEvent ? null : ref.read(fillAskProvider(roster.type));

/// The 選人清單 for [duty] on [roster], as the picker opens it.
PickList _listFor(
  WidgetRef ref,
  L10n l10n,
  Roster roster,
  Duty duty, {
  List<Roster> swapDays = const [],
  Future<void> Function()? showUnavailable,
}) {
  final actions = ref.read(rosterActionsProvider);
  final unavailableDays = ref.read(unavailableDaysProvider).value ?? const <String, UnavailableDays>{};
  final fill = _fillAskFor(ref, roster, showUnavailable);
  return PickList(
    roster: roster,
    duty: duty,
    staff: ref.read(staffProvider).requireValue,
    order: actions.orderOf(roster),
    rights: ref.read(dutyPickingProvider).rightsOn(roster, duty.role),
    unavailableDays: unavailableDays,
    around: actions.servingAroundOf(roster),
    smallGroups: ref.read(smallGroupsProvider).value ?? const [],
    guestSuggestions: actions.guestSuggestions(roster.isEvent ? null : roster.type, duty.role),
    // An event's 同工 are everyone who comes, whatever it had before.
    onePerson: !(roster.isEvent && isEventStaffDuty(duty.role)) && actions.takesOnePerson(roster, duty.role),
    serviceName: roster.isEvent ? null : ref.read(servicesProvider).value?.byId(roster.type)?.name,
    canSwapDay: swapDays.any((d) => canSwapDuty(duty.role, roster, d)),
    // 「待定」 typed is 先空著, not a name: this language's, and 待定 itself,
    // as an import reads it.
    undecidedWords: {l10n.nobodyYet, l10n.emptySlot, '待定'},
    notFilled: fill == null
        ? const {}
        : notFilledFor(
            fill.pickable,
            unavailableDays,
            fill.through,
            month: roster.day.firstOfMonth,
            today: ref.read(todayProvider),
          ),
  );
}

/// Whether [name] on [duty] can be taken off the duty's list from where
/// they are held: the picker's swipe, without the picker.
///
/// Not before the staff are loaded: nobody to take off yet.
bool canTakeOffList(WidgetRef ref, L10n l10n, Roster roster, Duty duty, String name) =>
    ref.read(staffProvider).hasValue && _listFor(ref, l10n, roster, duty).offersUnlist(name);

/// [name] off [duty]'s list, as swiping them off in the picker does: still
/// on the day, 「已從…名單移除…」 with 復原.
Future<void> takeOffDutyList(
  BuildContext context,
  WidgetRef ref,
  Roster roster,
  Duty duty,
  String name,
  RosterVia via,
) async {
  if (!ref.read(staffProvider).hasValue) return;
  final list = _listFor(ref, L10n.of(context), roster, duty);
  if (!list.offersUnlist(name)) return;
  list.unlist(name);
  await _savePicked(
    context,
    ref,
    roster,
    duty,
    PickerResult.of(list),
    via,
  );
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
  final unavailable = ref.read(unavailableDaysProvider).value ?? const <String, UnavailableDays>{};
  final target = await showAppSheet<SwapSide>(
    context,
    expand: targets.length > 6,
    builder: (context) => SwapSheet(
      title: l10n.swapWith(duty.role),
      targets: targets,
      today: today,
      away: (t) => SwapRule(unavailable).awayOnDuty(duty.role, roster, t.roster),
    ),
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
  final unavailable = ref.read(unavailableDaysProvider).value ?? const <String, UnavailableDays>{};
  final target = await showAppSheet<SwapSide>(
    context,
    expand: targets.length > 6,
    builder: (context) => SwapSheet(
      title: l10n.swapWith(duty.role),
      targets: targets,
      today: today,
      away: (t) => SwapRule(unavailable).awayOnPerson(duty.role, SwapSide(roster, person), t),
    ),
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
  return saveWithUndo(
    context,
    to.person == null
        ? l10n.moved(person, dayLabel(l10n, to.roster.day, ref.read(todayProvider)))
        : l10n.swapped(person, to.person!),
    (read) => read(rosterActionsProvider).swap(role, from, to, via: via),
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
  return saveWithUndo(
    context,
    b.isEmpty
        ? l10n.moved(a, dayLabel(l10n, to.day, ref.read(todayProvider)))
        : a.isEmpty
        ? l10n.moved(b, dayLabel(l10n, from.day, ref.read(todayProvider)))
        : l10n.swapped(a, b),
    (read) => read(rosterActionsProvider).swapDuty(role, from, to, via: via),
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
  final scope = ref.read(churchWritesProvider).scope();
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
  if (!context.mounted || !scope.holds) return;
  if (save.day case final day?) {
    await _savePick(context, day, duty, result, save.peopleChanged, unavailable);
  }
  // Taken off the list alone: say so, with a way back. With the day
  // changed too, the day's 復原 comes first.
  if (save.undoTakeOff == null || save.peopleChanged || !context.mounted) return;
  showChurchToast(
    scope,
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

/// 「王牧師 10月4日不行」: who a trade would put on a day they cannot serve
/// (#169), and that day; with the reason they gave, when [why] and there
/// is one.
String swapAwayText(L10n l10n, List<SwapAway> away, {bool why = true}) => [
  for (final a in away)
    if (why && a.note.isNotEmpty)
      l10n.swapAwayBecause(a.name, DateFormat.MMMd().format(a.day.midnight), a.note)
    else
      l10n.swapAway(a.name, DateFormat.MMMd().format(a.day.midnight)),
].join(l10n.dotSeparator);

/// Which day to move or trade a duty to: [targets], each with who is on
/// it there. One that [away] says would put someone on a day they cannot
/// serve (#169) is grey, says who and which day, and is not taken; those
/// come after the rest, as 這天不行 does in 選人.
class SwapSheet extends StatelessWidget {
  const SwapSheet({
    super.key,
    required this.title,
    required this.targets,
    required this.today,
    this.away,
  });

  final String title;
  final List<SwapSide> targets;
  final Day today;
  final List<SwapAway> Function(SwapSide)? away;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    if (targets.isEmpty) {
      return SafeArea(
        child: SizedBox(height: 200, child: EmptyState(message: l10n.swapNone)),
      );
    }
    final each = [for (final t in targets) (t, away?.call(t) ?? const <SwapAway>[])];
    final open = [
      for (final e in each)
        if (e.$2.isEmpty) e,
    ];
    final shut = [
      for (final e in each)
        if (e.$2.isNotEmpty) e,
    ];
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          ListSection(
            header: title,
            children: [
              for (final (t, away) in [...open, ...shut])
                if (away.isEmpty)
                  ListRow(
                    title: t.person ?? l10n.emptySlot,
                    value: dayLabel(l10n, t.roster.day, today),
                    onTap: () => Navigator.pop(context, t),
                  )
                else
                  ColoredBox(
                    color: c.fill,
                    child: ListRow(
                      title: t.person ?? l10n.emptySlot,
                      value: dayLabel(l10n, t.roster.day, today),
                      subtitle: swapAwayText(l10n, away),
                      dimmed: true,
                    ),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}
