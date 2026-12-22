import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/design/swipe_pager.dart';
import '../../core/design/tokens.dart';
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/move_meeting.dart';
import '../../domain/schedule.dart';
import '../../domain/shown_roster.dart';
import '../../domain/swap.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../../state/roster_actions.dart';
import '../../state/roster_day.dart';
import 'editable_roster.dart';
import 'event_sheet.dart';
import 'format.dart';
import 'future_changes.dart';
import 'no_service.dart';
import 'roster_card.dart';
import 'roster_note.dart';
import 'swap_asking.dart';
import 'theme_sheet.dart';
import '../common/saving_indicator.dart';

/// One service on one day. Everyone can look; people who may arrange this
/// service's rosters (admin, or roster-editors holding its zone) tap a duty
/// to pick people, a name to swap or remove it, and use the menu for duties
/// and special events. Every change saves once made (the picker's with
/// its 完成) and can be undone.
///
/// The day is named over the page between ‹ ›, which turn to the meeting
/// before or after; a swipe across the page turns it too (SwipePager), a
/// day with no meeting as well. The day turned to is kept
/// (dayPageShownProvider), for 安排服事 to come back on its month.
class RosterDayScreen extends ConsumerStatefulWidget {
  const RosterDayScreen({
    super.key,
    required this.serviceType,
    required this.dayKey,
  });

  final String serviceType;
  final String dayKey;

  @override
  ConsumerState<RosterDayScreen> createState() => _RosterDayScreenState();
}

class _RosterDayScreenState extends ConsumerState<RosterDayScreen> {
  /// The day shown, once its page has settled.
  late Day? _day = Day.tryParse(widget.dayKey);

  /// The day named over the page: as the finger lets go, before the page
  /// settles on it.
  Day? _named;

  @override
  void didUpdateWidget(RosterDayScreen old) {
    super.didUpdateWidget(old);
    // Gone to another day by its link: that one.
    if (widget.dayKey != old.dayKey) {
      _day = Day.tryParse(widget.dayKey);
      _named = null;
    }
  }

  void _show(Day day) {
    setState(() {
      _day = day;
      _named = null;
    });
    ref.read(dayPageShownProvider(widget.serviceType).notifier).show(day);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final type = widget.serviceType;
    final day = _day;
    final service = ref.watch(servicesProvider.select((s) => s.value?.byId(type)));
    if (day == null || service == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final today = ref.watch(todayProvider);
    final upcoming = ref.watch(serviceRostersProvider(type)).value;
    final days = upcoming == null ? null : [for (final r in upcoming) r.day];
    Day? step(Day from, int by) =>
        days == null ? null : meetingDayStep(service: service, upcoming: days, day: from, by: by, today: today);
    final named = _named ?? day;
    final prev = step(named, -1);
    final next = step(named, 1);
    return Scaffold(
      appBar: AppBar(
        title: Text(service.name),
        actions: savingActions(const []),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ‹ 1月3日 週日 ›, as 安排服事 turns its months.
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: l10n.prevMeetingDay,
                icon: const Icon(Symbols.chevron_left_rounded),
                onPressed: prev == null ? null : () => _show(prev),
              ),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 160),
                  child: Text(
                    dayLabel(l10n, named, today),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.headline,
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.nextMeetingDay,
                icon: const Icon(Symbols.chevron_right_rounded),
                onPressed: next == null ? null : () => _show(next),
              ),
            ],
          ),
          Expanded(
            child: SwipePager<Day>(
              page: day,
              step: step,
              onTurn: (to) => setState(() => _named = to),
              onChanged: _show,
              // Each page reads what it shows itself.
              builtFrom: type,
              builder: (context, day) => _DayPage(serviceType: type, day: day),
            ),
          ),
        ],
      ),
    );
  }
}

/// [day]'s page: what is on it, and for who arranges it, what changes it.
class _DayPage extends ConsumerWidget {
  const _DayPage({required this.serviceType, required this.day});

  final String serviceType;
  final Day day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final service = ref.watch(servicesProvider.select((s) => s.value?.byId(serviceType)));
    final page = ref.watch(rosterDayProvider((serviceType, day)));
    if (service == null || page == null) return const SizedBox.shrink();
    if (!page.hasValue) {
      return page.hasError
          ? ErrorRetry(
              message: l10n.loadFailed,
              onRetry: () => day.isBefore(ref.read(todayProvider))
                  ? ref.invalidate(pastRosterProvider((serviceType, day)))
                  : ref.invalidate(savedRostersProvider),
            )
          : const SizedBox.shrink();
    }
    final RosterDay(:roster, :past, arranges: led, :addable, :canEdit, :wholeDay, :addsOwn, :ownDuties) =
        page.requireValue;
    final today = ref.watch(todayProvider);
    // From the day's tags, or 「＋ 特別活動」, for who changes the whole day.
    final editEvents = wholeDay ? () => _editEvents(context, ref, roster, service) : null;
    // From the 每週主題's line, or 「＋ 主題」, for the same people.
    final editTheme = wholeDay ? () => _editTheme(context, ref, roster) : null;
    // 改到別天 (#93): the other day of a meeting moved, and whether it may
    // be moved back, for who changes the whole day, neither day gone by.
    final movedWith = roster.movedTo ?? roster.movedFrom;
    final movesBack = canEdit && wholeDay && movedWith != null && !past && !movedWith.isBefore(today);

    // Whoever changes the whole day drags its duties into the day's own
    // order (2026-12-10); a sliver, so the page scrolls at its edge.
    final reorder = canEdit && wholeDay && !past && !roster.noService && !roster.isEvent;
    // A 事工's 負責人 types one in too, or picks one the church has used, and
    // leads it (2026-12-10).
    final onAddDuty = wholeDay || addsOwn || addable.isNotEmpty
        ? () => _addDuty(context, ref, roster, [...addable, ...ownDuties], any: wholeDay || addsOwn)
        : null;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!past && !roster.noService) DayAsks(roster: roster),
              if (roster.noService) ...[
                _NoService(
                  reason: offReasonOf(l10n, shownRoster(roster, on: RosterSurface.card)),
                ),
                if (roster.movedTo != null) ...[
                  if (movesBack) ListSection(children: [_moveBackRow(context, ref, roster)]),
                ] else if (canEdit && wholeDay && !past)
                  ListSection(
                    children: [
                      ListRow(
                        title: l10n.noServiceReason,
                        value: roster.noServiceReason.isEmpty ? null : roster.noServiceReason,
                        onTap: () => _reason(context, ref, roster),
                      ),
                      ListRow(
                        title: l10n.restoreService,
                        tinted: true,
                        onTap: () => saveWithUndo(
                          context,
                          l10n.restoreService,
                          (read) => read(rosterActionsProvider).setNoService(roster, false),
                        ),
                      ),
                    ],
                  ),
              ] else if (!canEdit && !addsOwn)
                RosterDayView(
                  roster: roster,
                  themeStyle: AppText.body,
                  highlightUid: ref.watch(uidProvider),
                  // Mine to ask about where [canAskOnDay].
                  onMyDuty: !canAskOnDay(roster, today)
                      ? null
                      : (duty) => showMyDutyMenu(context, ref, roster, duty.role),
                  asked: {
                    for (final r in ref.watch(myOpenSwapRequestsProvider).value ?? const <SwapRequest>[])
                      if (r.rosterId == roster.id) r.duty: myOpenAskTag(l10n, r),
                  },
                )
              else if (!reorder)
                EditableRoster(
                  roster: roster,
                  arranges: led,
                  onEditEvents: editEvents,
                  onEditTheme: editTheme,
                  onAddDuty: onAddDuty,
                ),
            ],
          ),
        ),
        if (reorder)
          ReorderableRoster(
            roster: roster,
            arranges: led,
            onEditEvents: editEvents,
            onEditTheme: editTheme,
            onAddDuty: onAddDuty,
          ),
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The day a meeting was moved to says where from.
              if (roster.movedFrom case final from? when !roster.noService)
                ListSection(
                  children: [
                    ListRow(title: l10n.movedFrom(DateFormat.MMMd().format(from.midnight))),
                    if (movesBack) _moveBackRow(context, ref, roster),
                  ],
                )
              // Whoever changes the whole day moves its meeting to another day,
              // or says it has none.
              else if (reorder)
                ListSection(
                  children: [
                    ListRow(
                      title: l10n.moveDay,
                      onTap: () => _moveDay(context, ref, roster, service),
                    ),
                    ListRow(
                      title: l10n.noServiceDay,
                      destructive: true,
                      onTap: () => _noService(context, ref, roster),
                    ),
                  ],
                ),
              RosterNoteSection(rosterId: roster.id, canEdit: canEdit),
              const SizedBox(height: Space.xl),
            ],
          ),
        ),
      ],
    );
  }

  /// 這天沒有聚會: everyone on it taken off and told, asked first when
  /// anyone is; 復原 puts them back.
  Future<void> _noService(BuildContext context, WidgetRef ref, Roster roster) async {
    final l10n = L10n.of(context);
    final date = DateFormat.MMMd().format(roster.day.midnight);
    final people = {
      for (final d in roster.duties)
        for (final p in d.people) p,
    }.length;
    if (people > 0 &&
        !await confirmAction(
          context,
          title: l10n.noServiceAsk(date),
          message: l10n.noServiceTold(people),
          action: l10n.noService,
          cancel: l10n.cancel,
          destructive: true,
        )) {
      return;
    }
    if (!context.mounted) return;
    await saveWithUndo(
      context,
      l10n.noServiceDone(date),
      (read) => read(rosterActionsProvider).setNoService(roster, true),
    );
  }

  /// 改到別天 (#93): a day picked, from today on; one it meets on or has a
  /// roster for refused. Everyone on it goes with it, asked first when
  /// anyone is, as they are told; 復原 moves it back.
  Future<void> _moveDay(BuildContext context, WidgetRef ref, Roster roster, Service service) async {
    final l10n = L10n.of(context);
    final today = ref.read(todayProvider);
    final picked = await pickDay(
      context,
      title: l10n.moveDay,
      initial: roster.day.addDays(1).midnight,
      first: today.midnight,
      last: DateTime.utc(today.year + 1, today.month, today.day),
    );
    if (picked == null || !context.mounted) return;
    final to = Day(picked.year, picked.month, picked.day);
    if (to == roster.day) return;
    final date = DateFormat.MMMd().format(to.midnight);
    switch (moveRefused(service, roster, to, today: today, saved: ref.read(savedRostersProvider).value ?? const [])) {
      case MoveRefused.taken:
        showToast(context, l10n.moveDayTaken(date));
        return;
      case MoveRefused.day || MoveRefused.paused:
        return;
      case null:
    }
    final people = {
      for (final d in roster.duties)
        for (final p in d.people) p,
    }.length;
    if (people > 0 &&
        !await confirmAction(
          context,
          title: l10n.moveDayAsk(DateFormat.MMMEd().format(to.midnight)),
          message: l10n.noServiceTold(people),
          action: l10n.moveTo(date),
          cancel: l10n.cancel,
        )) {
      return;
    }
    if (!context.mounted) return;
    await saveWithUndo(
      context,
      l10n.movedTo(date),
      (read) => read(rosterActionsProvider).moveDay(roster, to),
    );
  }

  /// 改回: the meeting back on the day it was moved from, with 復原.
  Widget _moveBackRow(BuildContext context, WidgetRef ref, Roster roster) {
    final l10n = L10n.of(context);
    final home = roster.movedFrom ?? roster.day;
    return ListRow(
      title: l10n.moveBack,
      tinted: true,
      onTap: () => saveWithUndo(
        context,
        l10n.movedBack(DateFormat.MMMd().format(home.midnight)),
        (read) => read(rosterActionsProvider).moveBack(roster),
      ),
    );
  }

  /// 沒有聚會的原因, written in its sheet; emptied, none.
  Future<void> _reason(BuildContext context, WidgetRef ref, Roster roster) async {
    final l10n = L10n.of(context);
    final typed = await showAppSheet<String>(
      context,
      builder: (context) => NoServiceReasonSheet(initial: roster.noServiceReason),
    );
    if (typed == null || !context.mounted || typed.trim() == roster.noServiceReason) return;
    await saveWithUndo(
      context,
      l10n.saved,
      (read) => read(rosterActionsProvider).setNoServiceReason(roster, typed),
    );
  }

  /// Adds a duty to [roster]: one of [suggestions], or, with [any], one
  /// typed in.
  Future<void> _addDuty(
    BuildContext context,
    WidgetRef ref,
    Roster roster,
    List<String> suggestions, {
    required bool any,
  }) async {
    final l10n = L10n.of(context);
    final present = {for (final d in roster.duties) d.role};
    final role = await showAppSheet<String>(
      context,
      builder: (context) => AddDutySheet(suggestions: suggestions, typed: any),
    );
    if (role == null || role.trim().isEmpty || present.contains(role.trim())) {
      return;
    }
    if (!any && !suggestions.contains(role.trim())) return;
    if (!context.mounted) return;
    await saveWithUndo(
      context,
      l10n.dutyUpdated(role.trim()),
      (read) => read(rosterActionsProvider).addDuty(roster, role.trim()),
    );
  }

  Future<void> _editEvents(
    BuildContext context,
    WidgetRef ref,
    Roster roster,
    Service service,
  ) async {
    final l10n = L10n.of(context);
    final picked = await showAppSheet<List<EventTag>>(
      context,
      builder: (context) => EventSheet(
        options: service.events,
        selected: [
          for (final e in roster.events)
            if (!e.isTheme) e,
        ],
      ),
    );
    if (picked == null || !context.mounted) return;
    // The 每週主題 is not the sheet's: it stays, first.
    final events = withTheme(picked, themeOf(roster.events));
    // Ticking a tag off and on again only moves it to the end.
    if (setEquals(events.toSet(), roster.events.toSet())) return;
    await saveWithUndo(
      context,
      l10n.eventsUpdated,
      (read) => read(rosterActionsProvider).setEvents(roster, events),
    );
  }

  /// The 每週主題, written in its sheet; emptied or 刪除主題, none.
  Future<void> _editTheme(BuildContext context, WidgetRef ref, Roster roster) async {
    final l10n = L10n.of(context);
    final before = themeOf(roster.events);
    final typed = await showAppSheet<String>(
      context,
      builder: (context) => ThemeSheet(
        title: l10n.themeOf(DateFormat.MMMd().format(roster.day.midnight)),
        initial: before,
      ),
    );
    if (typed == null || !context.mounted || typed.trim() == before) return;
    await saveWithUndo(
      context,
      typed.trim().isEmpty ? l10n.themeDeleted : l10n.themeUpdated,
      (read) => read(rosterActionsProvider).setEvents(roster, withTheme(roster.events, typed)),
    );
  }
}

/// A day with no meeting: 沒有聚會 where its duties were, why under it.
class _NoService extends StatelessWidget {
  const _NoService({required this.reason});

  final String? reason;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.all(Space.m),
      child: DecoratedBox(
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(Radii.m)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.l),
          child: Column(
            children: [
              Icon(Symbols.event_busy_rounded, size: 32, color: c.secondaryLabel),
              const SizedBox(height: 6),
              Text(L10n.of(context).noService, style: AppText.headline),
              if (reason case final reason?) ...[
                const SizedBox(height: 2),
                Text(
                  reason,
                  textAlign: TextAlign.center,
                  style: AppText.subheadline.copyWith(color: c.secondaryLabel),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
