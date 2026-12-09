import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/dates.dart';
import '../../core/design/components.dart';
import '../../core/design/swipe_pager.dart';
import '../../core/design/tokens.dart';
import '../../data/backend.dart';
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/my_events.dart';
import '../../l10n/app_localizations.dart';
import '../../state/calendar.dart';
import '../../state/providers.dart';
import '../common/calendar_read_notice.dart';
import '../common/time_zones.dart';
import '../rosters/day_block.dart';
import '../rosters/format.dart';
import '../common/saving_indicator.dart';
import 'event_sheet.dart';
import 'month_grid.dart';

export '../../state/calendar.dart' show calendarSettingsProvider;

/// The month on screen, as `YYYY-MM`.
class CalendarMonth extends Notifier<DateTime> {
  @override
  DateTime build() {
    final t = ref.watch(todayProvider);
    return DateTime(t.year, t.month);
  }

  void shift(int months) => state = DateTime(state.year, state.month + months);

  /// [month]'s month, picked from its name.
  void show(DateTime month) => state = DateTime(month.year, month.month);
}

final calendarMonthProvider = NotifierProvider<CalendarMonth, DateTime>(CalendarMonth.new);

/// The month a swipe turns to, named in the title as the finger lets go;
/// the month itself changes once the page settles. Null otherwise.
class _TurningTo extends Notifier<DateTime?> {
  @override
  DateTime? build() {
    ref.watch(calendarMonthProvider);
    return null;
  }

  void turn(DateTime month) => state = month == ref.read(calendarMonthProvider) ? null : month;
}

final _turningToProvider = NotifierProvider<_TurningTo, DateTime?>(_TurningTo.new);

/// Whether the month grid shows above the agenda. Remembered on this device.
class MonthGridShown extends Notifier<bool> {
  static const _key = 'calendar_month_grid';

  @override
  bool build() => ref.read(prefsProvider).getBool(_key) ?? true;

  void toggle() {
    state = !state;
    ref.read(prefsProvider).setBool(_key, state);
  }
}

final monthGridShownProvider = NotifierProvider<MonthGridShown, bool>(MonthGridShown.new);

/// Which events the calendar shows (#84): any of `mine` (跟我有關的), `all`
/// or a service's or 事工's ([ChurchGroup.key]); the union of those ticked.
/// Remembered per church on this device; at first `all` for admins and 行政,
/// who look after the whole church, and `mine` for everyone else.
class CalendarFilter extends Notifier<Set<String>> {
  String? get _church => ref.read(currentChurchIdProvider);
  // The one picked, before it was several: still read, never written.
  String get _legacyKey => 'calendar_filter/$_church';
  String get _key => 'calendar_filters/$_church';

  @override
  Set<String> build() {
    ref.watch(currentChurchIdProvider);
    ref.watch(meProvider.select((m) => m.value?.inGroup(Group.calendarEditors)));
    final prefs = ref.read(prefsProvider);
    final saved = prefs.getStringList(_key) ?? [?prefs.getString(_legacyKey)];
    return saved.isEmpty ? {first} : saved.toSet();
  }

  /// The one this member starts on.
  String get first => (ref.read(meProvider).value?.inGroup(Group.calendarEditors) ?? false) ? 'all' : 'mine';

  void set(Set<String> filters) {
    state = filters;
    ref.read(prefsProvider).setStringList(_key, filters.toList());
  }
}

final calendarFilterProvider = NotifierProvider<CalendarFilter, Set<String>>(CalendarFilter.new);

/// The filters to pick from, with their names: 跟我有關的, 全部, each
/// service's, with its 小組 under it, and each 事工's (with its colour).
/// 全教會 alone is not one: 跟我有關的 has the church's, and it read the same
/// as 全部. A 小組 in no service shows under none, but in 全部 and, for its
/// people, 跟我有關的.
final _calendarFiltersProvider = Provider<List<_FilterOption>?>((ref) {
  final groups = ref.watch(churchGroupsProvider);
  if (groups == null) return null;
  final ministries = ref.watch(ministriesProvider).value;
  final all = groups.all;
  return [
    const _FilterOption('mine', ''),
    const _FilterOption('all', ''),
    for (final g in all)
      if (g.group is ServiceGroup)
        _FilterOption(
          g.group.key,
          g.name,
          children: [
            for (final s in all)
              if (s.group case SmallGroup(:final service) when service == (g.group as ServiceGroup).id)
                _FilterOption(s.group.key, s.name),
          ],
        )
      else if (g.group is MinistryGroup)
        _FilterOption(
          g.group.key,
          g.name,
          color: switch (g.group) {
            MinistryGroup(:final id) => ministries?.colorOf(id),
            _ => null,
          },
        ),
  ];
});

/// Each 小組's key and its service's, for those in one.
final calendarSmallGroupServiceProvider = Provider<Map<String, String>>((ref) {
  final groups = ref.watch(churchGroupsProvider);
  return {
    for (final g in groups?.all ?? const <NamedGroup>[])
      if (g.group case SmallGroup(:final service?)) g.group.key: ServiceGroup(service).key,
  };
});

class _FilterOption {
  const _FilterOption(this.key, this.name, {this.color, this.children = const []});
  final String key;
  final String name;
  final int? color;

  /// The 小組 of a service, under it.
  final List<_FilterOption> children;

  _FilterOption named(String name) => _FilterOption(key, name, color: color, children: children);
}

/// The line under the month that says what is ticked.
const _summaryHeight = 28.0;

const _tickIconSize = 20.0;

/// The room a tick or a line takes at the start of a menu row.
const _tickWidth = Space.xl;

/// Whether [key] is the one filter ticked.
bool _isOnly(Set<String> filter, String key) => filter.length == 1 && filter.single == key;

/// The filters in effect: those picked that are still offered (a group
/// gone, or a 小組 or 全教會 picked before they left the menu are dropped),
/// in the menu's order; none left shows what this member starts on instead.
final shownCalendarFilterProvider = Provider<Set<String>>((ref) {
  final picked = ref.watch(calendarFilterProvider);
  final filters = ref.watch(_calendarFiltersProvider);
  if (filters == null) return picked;
  final offered = offeredCalendarFilters(picked, [
    for (final f in filters) ...[f.key, for (final c in f.children) c.key],
  ]);
  return offered.isEmpty ? {ref.read(calendarFilterProvider.notifier).first} : offered.toSet();
});

/// Every event's roster, read once: for 跟我有關的 in a month gone by,
/// which the rosters still to come do not cover.
final _eventRostersProvider = FutureProvider<List<Roster>>((ref) {
  ref.watch(churchDataProvider);
  return ref.churchData.eventRosters();
});

/// The events whose roster I am on, by event id: for 跟我有關的. With
/// [past], those gone by as well.
final servedAtProvider = Provider.family<Set<String>, bool>((ref, past) {
  final uid = ref.watch(uidProvider);
  final mine = ref.watch(mySmallGroupsProvider);
  final rosters = [...?ref.watch(savedRostersProvider).value, if (past) ...?ref.watch(_eventRostersProvider).value];
  return uid == null ? const {} : servedAt(rosters, uid, mine);
});

/// 行事曆: the church's Google Calendar month by month, a month grid above
/// an agenda of the days with events.
class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final settings = ref.watch(calendarSettingsProvider).value;
    final me = ref.watch(meProvider).value;
    final month = ref.watch(calendarMonthProvider);
    // Admins, 行政 and a group's 負責人 make events (#84): whose, they pick.
    // Not until the groups are read, nor with none to give one to.
    final groups = ref.watch(churchGroupsProvider);
    final canEdit =
        me != null && me.makesEvents && (groups?.eventGroupsOf(me).isNotEmpty ?? false) && (settings?.ready ?? false);
    final gridShown = ref.watch(monthGridShownProvider);
    final filter = ref.watch(shownCalendarFilterProvider);
    final filters = [
      for (final f in ref.watch(_calendarFiltersProvider) ?? const <_FilterOption>[])
        switch (f.key) {
          'mine' => f.named(l10n.calFilterMine),
          'all' => f.named(l10n.calFilterAll),
          _ => f,
        },
    ];
    // What is ticked, named in the menu's order: one name, or 「青年團契 等
    // 2 個」 when more than one is. A service ticked is its 小組 too, one name; a 小組
    // alone is named.
    final ticked = [
      for (final f in filters) ...[
        if (filter.contains(f.key)) f.name,
        if (!filter.contains(f.key))
          for (final c in f.children)
            if (filter.contains(c.key)) c.name,
      ],
    ];
    final ready = settings?.ready ?? false;
    final c = AppColors.of(context);
    // Not the filter this member starts on (跟我有關的, or 全部 for those who
    // look after the whole church): the button stands out, so a calendar
    // missing events is not taken for the usual one. Where they start
    // is not marked, as a default sort is not (SAP Fiori's filter bar).
    final narrowed = !_isOnly(filter, ref.read(calendarFilterProvider.notifier).first);
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: Space.m,
        // The month is the title, as on the iPhone's and Google's
        // calendars; 行事曆 is said by the tab below.
        // 行事曆 only where there is no month to show: not while loading.
        title: settings == null || ready ? _MonthTitle(month: month) : Text(l10n.tabCalendar),
        // Said under the month while the filter is not the usual one.
        bottom: ready && narrowed && ticked.isNotEmpty
            ? PreferredSize(
                preferredSize: const Size.fromHeight(_summaryHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.xs),
                  child: Row(
                    children: [
                      Icon(Symbols.filter_list_rounded, size: Space.m, color: c.accent),
                      const SizedBox(width: Space.xs),
                      Expanded(
                        child: Text(
                          ticked.length == 1
                              ? ticked.first
                              : l10n.calFilterSummary(ticked.first, ticked.length, ticked.length - 1),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : null,
        actions: savingActions([
          if (ready)
            PopupMenuButton<Object>(
              tooltip: l10n.calFilter,
              onSelected: (v) => switch (v) {
                _View(:final grid) => grid == gridShown ? null : ref.read(monthGridShownProvider.notifier).toggle(),
                _ => null,
              },
              itemBuilder: (_) => [
                CheckedPopupMenuItem(
                  value: const _View(grid: true),
                  checked: gridShown,
                  child: Text(l10n.calMonthAndList),
                ),
                CheckedPopupMenuItem(
                  value: const _View(grid: false),
                  checked: !gridShown,
                  child: Text(l10n.calHideMonth),
                ),
                const PopupMenuDivider(),
                for (final f in filters) ...[
                  // 全部 stands alone, between lines.
                  if (f.key == 'all') const PopupMenuDivider(),
                  PopupMenuItem<Object>(
                    padding: EdgeInsets.zero,
                    child: f.children.isEmpty ? _FilterRow(option: f) : _ServiceFilter(option: f),
                  ),
                  if (f.key == 'all') const PopupMenuDivider(),
                ],
              ],
              // Said to a screen reader too, not by the colour alone.
              icon: narrowed
                  ? Semantics(
                      value: ticked.join('、'),
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
                        child: Padding(
                          padding: const EdgeInsets.all(Space.xs),
                          child: Icon(Symbols.filter_list_rounded, color: c.accent),
                        ),
                      ),
                    )
                  : const Icon(Symbols.filter_list_rounded),
            ),
          if (canEdit)
            IconButton(
              tooltip: l10n.calNewEvent,
              icon: const Icon(Symbols.add_rounded),
              onPressed: () => editEvent(context, ref, null, month: month, day: ref.read(calendarSelectedDayProvider)),
            ),
        ]),
      ),
      body: switch (settings) {
        null => const DelayedSpinner(),
        CalendarSettings(connected: false) => EmptyState(
          icon: Symbols.calendar_month_rounded,
          message: l10n.calNotConnected,
          actionLabel: (me?.isAdmin ?? false) ? l10n.calConnect : null,
          onAction: () => context.push('/me/calendar'),
        ),
        CalendarSettings(needsReconnect: true) => EmptyState(
          icon: Symbols.calendar_month_rounded,
          message: (me?.isAdmin ?? false) ? l10n.calNeedsReconnect : l10n.calNeedsReconnectStaff,
          actionLabel: (me?.isAdmin ?? false) ? l10n.calReconnect : null,
          onAction: () => context.push('/me/calendar'),
        ),
        CalendarSettings(calendarName: null) => EmptyState(
          icon: Symbols.calendar_month_rounded,
          message: l10n.calNoCalendarYet,
          actionLabel: (me?.isAdmin ?? false) ? l10n.calPickCalendar : null,
          onAction: () => context.push('/me/calendar'),
        ),
        // Swiped anywhere, the month follows the finger, the agenda with
        // it and with the grid folded away; ‹ › on the title's wheels and
        // a screen reader's swipe up and down slide too.
        _ => SwipePager<DateTime>(
          page: month,
          step: (m, by) => DateTime(m.year, m.month + by),
          onTurn: ref.read(_turningToProvider.notifier).turn,
          onChanged: ref.read(calendarMonthProvider.notifier).show,
          builder: (context, m) => _Agenda(month: m, canEdit: canEdit),
          builtFrom: canEdit,
        ),
      },
    );
  }
}

/// A filter's row in the menu, ticked or not. A tap ticks it and leaves the
/// menu open, to tick on: the popup closes only for a tap on its own item,
/// and this row, inside it, takes the tap first.
class _FilterRow extends ConsumerWidget {
  const _FilterRow({required this.option, this.indent = false, this.wrap = false});

  final _FilterOption option;

  /// A 小組, one step in under its service.
  final bool indent;

  /// A long name goes on to a second line, not cut short.
  final bool wrap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(shownCalendarFilterProvider);
    final smallOf = ref.watch(calendarSmallGroupServiceProvider);
    final parent = smallOf[option.key];
    final checked = shown.contains(option.key) || (parent != null && shown.contains(parent));
    return Semantics(
      checked: checked,
      child: InkWell(
        onTap: () => _toggle(ref, option.key),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
          child: Padding(
            padding: EdgeInsets.fromLTRB(indent ? Space.xl : Space.m, 0, Space.m, 0),
            child: Row(
              children: [
                _tick(checked ? _Tick.on : _Tick.off),
                Flexible(
                  child: wrap
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: Space.s),
                          child: Text(option.name),
                        )
                      : Text(option.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                // A 事工 shows the color its events have on the calendar.
                if (option.color case final c?) ...[const SizedBox(width: Space.s), ColorSwatchDot(c)],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _toggle(WidgetRef ref, String key) => ref
    .read(calendarFilterProvider.notifier)
    .set(
      toggleCalendarFilter(
        ref.read(shownCalendarFilterProvider),
        key,
        smallGroupService: ref.read(calendarSmallGroupServiceProvider),
        fallback: ref.read(calendarFilterProvider.notifier).first,
      ),
    );

enum _Tick { off, on, some }

Widget _tick(_Tick t) => SizedBox(
  width: _tickWidth,
  child: switch (t) {
    _Tick.on => const Icon(Symbols.check_rounded, size: _tickIconSize),
    _Tick.some => const Icon(Symbols.remove_rounded, size: _tickIconSize),
    _Tick.off => null,
  },
);

/// A service with 小組 under it: the row ticks it (and them), 「含 N 個小組」
/// and the arrow at its end open them, in a step, to tick one alone. Folded
/// at first; a 小組 ticked alone shows it as 部分選取, a line, not a tick.
class _ServiceFilter extends ConsumerStatefulWidget {
  const _ServiceFilter({required this.option});

  final _FilterOption option;

  @override
  ConsumerState<_ServiceFilter> createState() => _ServiceFilterState();
}

class _ServiceFilterState extends ConsumerState<_ServiceFilter> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final option = widget.option;
    final shown = ref.watch(shownCalendarFilterProvider);
    final tick = shown.contains(option.key)
        ? _Tick.on
        : option.children.any((c) => shown.contains(c.key))
        ? _Tick.some
        : _Tick.off;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          checked: tick == _Tick.on,
          mixed: tick == _Tick.some,
          child: InkWell(
            onTap: () => _toggle(ref, option.key),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
              child: Padding(
                padding: const EdgeInsets.only(left: Space.m),
                child: Row(
                  children: [
                    _tick(tick),
                    Flexible(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: Space.s),
                        child: Text(option.name),
                      ),
                    ),
                    // Its own target, so the row's tap is the tick.
                    InkWell(
                      onTap: () => setState(() => _open = !_open),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
                        child: Padding(
                          padding: const EdgeInsets.only(left: Space.s, right: Space.s),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                l10n.calFilterSmallGroups(option.children.length),
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: AppColors.of(context).secondaryLabel,
                                ),
                              ),
                              Icon(
                                _open ? Symbols.expand_less_rounded : Symbols.expand_more_rounded,
                                size: _tickIconSize,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_open)
          for (final c in option.children) _FilterRow(option: c, indent: true, wrap: true),
      ],
    );
  }
}

/// The day picked on the month grid, if any: the agenda shows its events
/// only, and a new event starts on it. Cleared when the month changes and
/// when the month grid is shown or folded away.
class CalendarSelectedDay extends Notifier<Day?> {
  @override
  Day? build() {
    ref.watch(calendarMonthProvider);
    ref.watch(monthGridShownProvider);
    return null;
  }

  void select(Day? day) => state = day;
}

final calendarSelectedDayProvider = NotifierProvider<CalendarSelectedDay, Day?>(CalendarSelectedDay.new);

class _Agenda extends ConsumerStatefulWidget {
  const _Agenda({required this.month, required this.canEdit});

  final DateTime month;
  final bool canEdit;

  @override
  ConsumerState<_Agenda> createState() => _AgendaState();
}

class _AgendaState extends ConsumerState<_Agenda> {
  final _scroll = ScrollController();

  /// The picked day's section, brought into view when the day is picked.
  final _pickedDay = GlobalKey();

  /// This month's first row of today or after (an event still on today,
  /// begun before it, too), brought up when the month opens.
  final _todayRow = GlobalKey();

  /// Whether this month was brought to [_todayRow] since it opened.
  bool _scrolledToToday = false;

  /// The month whose neighbours were last read ahead.
  DateTime? _readAheadOf;

  /// Whether this month shows: one the pager built ahead, out of sight,
  /// reads its neighbours only once it comes in, as before it was built
  /// only then.
  ValueListenable<bool>? _showing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final showing = TickerMode.getNotifier(context);
    if (showing == _showing) return;
    _showing?.removeListener(_readAhead);
    _showing = showing..addListener(_readAhead);
  }

  void _readAhead() {
    final month = widget.month;
    if (_readAheadOf == month || !(_showing?.value ?? true)) return;
    _readAheadOf = month;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) readAhead(ref, month);
    });
  }

  /// This month opens on [_todayRow]: what is past is above, scrolled
  /// away. Once, when its events are first shown; not on a small screen,
  /// whose grid scrolls with the rows and would go out of view.
  void _scrollToToday() {
    _scrolledToToday = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _todayRow.currentContext;
      if (!mounted || row == null) return;
      Scrollable.ensureVisible(row);
    });
  }

  @override
  void dispose() {
    _showing?.removeListener(_readAhead);
    _scroll.dispose();
    super.dispose();
  }

  /// Shows only [day]'s events below the month, their heading brought to
  /// the top (past the grid, when the grid scrolls with them); the same day
  /// again, the whole month.
  void _select(Day day) {
    final picked = ref.read(calendarSelectedDayProvider) == day ? null : day;
    ref.read(calendarSelectedDayProvider.notifier).select(picked);
    if (picked == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final section = _pickedDay.currentContext;
      if (!mounted || section == null) return;
      Scrollable.ensureVisible(
        section,
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  /// Room the agenda keeps below a month grid that stays put, at the usual
  /// text size; it grows with the text. With less (a small phone, a phone
  /// on its side, very large text) the month scrolls with the agenda
  /// instead. Decided for a six-week month, so it is the same every month.
  static const _agendaMinHeight = 200.0;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final month = widget.month;
    final shownMonth = Day(month.year, month.month, 1);
    final canEdit = widget.canEdit;
    final events = ref.watch(calendarEventsProvider(monthKey(month)));
    _readAhead();
    final readStatus = ref.watch(calendarReadStatusProvider(monthKey(month)));
    final today = ref.watch(todayProvider);
    // A month beside the one shown, as it turns, has none picked.
    final picked = ref.watch(calendarSelectedDayProvider);
    final selected = picked != null && picked.year == month.year && picked.month == month.month ? picked : null;
    final gridShown = ref.watch(monthGridShownProvider);
    final me = ref.watch(meProvider).value;
    final filter = ref.watch(shownCalendarFilterProvider);
    final servedAt = ref.watch(
      servedAtProvider(filter.contains('mine') && month.isBefore(DateTime(today.year, today.month))),
    );
    final smallOf = ref.watch(calendarSmallGroupServiceProvider);
    final churchGroups = ref.watch(churchGroupsProvider);
    final loaded = [
      for (final e in events.value ?? const <CalendarEvent>[])
        if (calendarShows(filter, e, me, servedAt, smallGroupService: smallOf)) e,
    ];
    final ministries = ref.watch(ministriesProvider).value ?? const MinistrySettings();
    final grid = MonthGrid(
      month: shownMonth,
      today: today,
      events: loaded,
      selected: selected,
      onSelect: _select,
      // Held, a day starts a new event: only for those who may add one.
      onLongPress: canEdit ? (d) => editEvent(context, ref, null, month: month, day: d) : null,
      ministries: ministries,
    );

    Widget row(CalendarEvent e, {Key? key, Widget? leading}) {
      final place = e.location?.trim() ?? '';
      return ListRow(
        key: key,
        leading: leading,
        title: e.title,
        // When, always under the title, then where: one place for the time
        // whether it is one day or several (2026-11-19, the time beside a
        // day's event and under a span read as two layouts). One line: the
        // rest of a long address is on the event's page.
        subtitle: [
          eventWhen(l10n, e),
          // A 小組's event says which: the list does not say whose it is.
          for (final g in e.groups)
            if (churchGroups?.byKey(g)?.group is SmallGroup) ?churchGroups?.byKey(g)?.name,
          if (place.isNotEmpty) place,
        ].join(l10n.dotSeparator),
        subtitleLines: 1,
        // Opens the event either way: to edit, or to read. A new one shows
        // while it is saved, and opens once it has an id.
        chevron: true,
        onTap: e.id == null
            ? null
            : () {
                final edits = canEdit && (me?.editsEvent(e) ?? false);
                // Google's own (a birthday) only reads: it is changed there.
                if (edits && !e.googleOnly) {
                  editEvent(context, ref, e, month: month);
                } else {
                  showEventDetail(context, e, editInGoogle: edits);
                }
              },
      );
    }

    final List<Widget> agenda;
    if (selected != null) {
      // One day picked: its events only, every one that covers it.
      final onDay = [
        for (final e in loaded)
          if (e.daysWithin(selected, selected) != null) e,
      ];
      agenda = [
        ListSection(
          key: _pickedDay,
          header: dayLabel(l10n, selected, today),
          children: [
            for (final e in onDay) row(e),
            if (onDay.isEmpty) _NothingOn(l10n.calNoEventsThatDay),
            if (canEdit)
              ListRow(
                leading: const Icon(Symbols.add_rounded),
                title: l10n.calNewEvent,
                onTap: () => editEvent(context, ref, null, month: month, day: selected),
              ),
          ],
        ),
      ];
    } else {
      // Each event under its first day in this month.
      final byDay = <Day, List<CalendarEvent>>{};
      for (final e in loaded) {
        final listed = e.daysWithin(shownMonth, shownMonth.lastOfMonth)?.first;
        if (listed != null) byDay.putIfAbsent(listed, () => []).add(e);
      }
      // One list, the day beside its first event as on the 服事表 tab: a
      // heading and a card a day made a month of one-event days long.
      final days = byDay.keys.toList()..sort();
      final todayRow = days
          .where((d) => byDay[d]!.any((e) => e.daysWithin(today, shownMonth.lastOfMonth) != null))
          .firstOrNull;
      agenda = [
        ListSection(
          children: [
            for (final d in days)
              for (final (i, e) in byDay[d]!.indexed)
                row(
                  e,
                  key: i == 0 && d == todayRow ? _todayRow : null,
                  leading: i == 0
                      ? dayBlock(
                          d,
                          today,
                          color: ministries.colorOfGroups(e.groups),
                          colors: ministries.colorsOfGroups(e.groups),
                        )
                      : const SizedBox(width: DateBlock.minWidth),
                ),
          ],
        ),
      ];
    }
    // In place of the agenda, centred in the room left: loading, an error,
    // or a month with nothing on (a picked day says so itself).
    final Widget? instead = events.when(
      skipLoadingOnReload: true,
      loading: () => const DelayedSpinner(),
      error: (e, _) => ErrorRetry(
        message: e is CloudException && e.reason == CloudReason.reconnect
            ? l10n.calNeedsReconnectStaff
            : l10n.loadFailed,
        onRetry: () => ref.invalidate(calendarEventsProvider(monthKey(month))),
      ),
      data: (all) {
        if (loaded.isNotEmpty || selected != null) return null;
        // Events this month, but none under the filter: say which, and
        // the way to the rest (2026-12-06, 「全教會活動」「清除篩選」 read
        // as another filter or a reset). Nothing at all is the plain one.
        final names = [
          for (final f in filter)
            switch (f) {
              'all' => null,
              'mine' => l10n.calFilterMine,
              _ => ref.watch(churchGroupsProvider)?.byKey(f)?.name,
            },
        ];
        final name = names.contains(null) ? null : names.first;
        if (name != null && all.isNotEmpty) {
          return EmptyState(
            message: switch (filter.length) {
              1 when _isOnly(filter, 'mine') => l10n.calNoEventsMine,
              1 => l10n.calNoEventsFiltered(name),
              // Not the whole list of what is ticked in quotes.
              _ => l10n.calNoEvents,
            },
            actionLabel: l10n.calShowAllEvents,
            onAction: () => ref.read(calendarFilterProvider.notifier).set({'all'}),
          );
        }
        return EmptyState(message: l10n.calNoEvents);
      },
    );
    final notices = [CalendarReadNotice(status: readStatus), const ChurchClockNotice()];
    final divider = Divider(height: 0.5, thickness: 0.5, color: AppColors.of(context).separator);

    return LayoutBuilder(
      builder: (context, constraints) {
        final pinned =
            constraints.maxHeight - MonthGrid.tallest(context) >=
            MediaQuery.textScalerOf(context).scale(_agendaMinHeight);
        final thisMonth = month == DateTime(today.year, today.month);
        if (!_scrolledToToday && pinned && thisMonth && selected == null && events.hasValue) _scrollToToday();
        return Column(
          children: [
            if (pinned) ...[
              _Folding(
                shown: gridShown,
                child: Column(children: [grid, divider]),
              ),
              // Above the rows, not scrolled away with what is past.
              ...notices,
            ],
            Expanded(
              child: RefreshIndicator.adaptive(
                onRefresh: () => ref.refresh(calendarEventsProvider(monthKey(month)).future),
                child: CustomScrollView(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    if (!pinned) ...notices.map((n) => SliverToBoxAdapter(child: n)),
                    if (!pinned)
                      SliverToBoxAdapter(
                        child: _Folding(shown: gridShown, child: grid),
                      ),
                    if (instead != null)
                      SliverFillRemaining(hasScrollBody: false, child: Center(child: instead))
                    else
                      SliverPadding(
                        padding: const EdgeInsets.only(bottom: Space.xl),
                        sliver: SliverList.list(children: agenda),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A choice in the calendar's menu: the month grid above the agenda, or
/// the agenda alone.
class _View {
  const _View({required this.grid});

  final bool grid;
}

/// The month on screen, as the screen's title: its name large, the year
/// beside it. Tapped, wheels pick another; 這個月 comes back to today's.
/// With a screen reader, swiping up and down goes month by month.
class _MonthTitle extends ConsumerWidget {
  const _MonthTitle({required this.month});

  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final month = ref.watch(_turningToProvider) ?? this.month;
    final months = ref.read(calendarMonthProvider.notifier);
    final style = AppText.title2.copyWith(fontWeight: FontWeight.w700);
    Future<void> pick() async {
      final picked = await showAppSheet<DateTime>(
        context,
        builder: (_) => _MonthSheet(month: month, today: ref.read(todayProvider)),
      );
      if (picked != null) months.show(picked);
    }

    return Semantics(
      button: true,
      label: DateFormat.yMMMM().format(month),
      hint: l10n.calPickMonth,
      onIncrease: () => months.shift(1),
      onDecrease: () => months.shift(-1),
      // Its own tap: the gesture's below is left out with the words.
      onTap: pick,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: pick,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: Space.minTap(Theme.of(context).platform)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: DateFormat.MMMM().format(month)),
                      const TextSpan(text: ' '),
                      TextSpan(
                        text: '${month.year}',
                        style: TextStyle(fontWeight: FontWeight.w400, color: c.secondaryLabel),
                      ),
                    ],
                  ),
                  style: style,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(Symbols.expand_more_rounded, color: c.accent),
            ],
          ),
        ),
      ),
    );
  }
}

/// Wheels for the month and year, as the iPhone has them; 完成 shows the
/// month turned to, 這個月 today's.
class _MonthSheet extends StatefulWidget {
  const _MonthSheet({required this.month, required this.today});

  final DateTime month;
  final Day today;

  @override
  State<_MonthSheet> createState() => _MonthSheetState();
}

class _MonthSheetState extends State<_MonthSheet> {
  late DateTime _month = widget.month;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetBar(
            title: l10n.calPickMonth,
            leading: SecondaryButton(
              label: l10n.calThisMonth,
              onPressed: () => Navigator.pop(context, DateTime(widget.today.year, widget.today.month)),
            ),
            actions: [SecondaryButton(label: l10n.done, onPressed: () => Navigator.pop(context, _month))],
          ),
          SizedBox(
            // The iPhone's own wheels' height.
            height: 216,
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.monthYear,
              initialDateTime: DateTime(widget.month.year, widget.month.month),
              // A few years back and on, and wherever a swipe has gone.
              minimumYear: min(widget.today.year - 3, widget.month.year),
              maximumYear: max(widget.today.year + 2, widget.month.year),
              onDateTimeChanged: (d) => _month = DateTime(d.year, d.month),
            ),
          ),
        ],
      ),
    );
  }
}

/// A picked day with no event: said in the secondary colour, so it does
/// not read as an event of that name.
class _NothingOn extends StatelessWidget {
  const _NothingOn(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: Space.minTap(Theme.of(context).platform)),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(text, style: AppText.body.copyWith(color: AppColors.of(context).secondaryLabel)),
      ),
    ),
  );
}

/// The month grid folding open and shut under the month's name, as the
/// button above it shows or hides it: from wherever it is, so pressing again
/// mid-way turns it back. While it folds away it takes no taps. At once when
/// the phone asks for less motion.
class _Folding extends StatefulWidget {
  const _Folding({required this.shown, required this.child});

  final bool shown;
  final Widget child;

  @override
  State<_Folding> createState() => _FoldingState();
}

class _FoldingState extends State<_Folding> with SingleTickerProviderStateMixin {
  late final _open = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
    value: widget.shown ? 1 : 0,
  );
  late final _eased = CurvedAnimation(parent: _open, curve: Curves.easeInOut);

  @override
  void didUpdateWidget(_Folding old) {
    super.didUpdateWidget(old);
    if (old.shown == widget.shown) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _open.value = widget.shown ? 1 : 0;
    } else {
      widget.shown ? _open.forward() : _open.reverse();
    }
  }

  @override
  void dispose() {
    _eased.dispose();
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _open,
    builder: (context, child) => _open.isDismissed
        ? const SizedBox(width: double.infinity)
        : SizeTransition(
            sizeFactor: _eased,
            axisAlignment: -1,
            child: FadeTransition(opacity: _eased, child: child),
          ),
    child: IgnorePointer(ignoring: !widget.shown, child: widget.child),
  );
}

/// When [e] is, under its title: 09:00 – 11:00, 整天, or over several
/// days the days, with the times when it has them.
String eventWhen(L10n l10n, CalendarEvent e) {
  final time = DateFormat.Hm();
  if (e.lastDay == e.day) {
    return e.allDay ? l10n.calAllDay : '${time.format(e.start)} – ${time.format(e.end)}';
  }
  final day = shortMonthDay(l10n);
  if (e.allDay) return '${day.format(e.start)} – ${day.format(e.lastDay.midnight)}';
  return '${day.format(e.start)} ${time.format(e.start)} – ${day.format(e.end)} ${time.format(e.end)}';
}
