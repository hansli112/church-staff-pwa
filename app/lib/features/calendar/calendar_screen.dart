import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
import '../../domain/holidays.dart';
import '../../domain/models.dart';
import '../../domain/my_events.dart';
import '../../l10n/app_localizations.dart';
import '../../state/calendar.dart';
import '../../state/calendar_filter.dart';
import '../../state/church_writes.dart';
import '../../state/holidays.dart';
import '../../state/providers.dart';
import '../common/calendar_read_notice.dart';
import '../common/holidays.dart';
import '../common/time_zones.dart';
import '../rosters/day_block.dart';
import '../rosters/format.dart';
import '../rosters/future_changes.dart';
import '../common/refresh_button.dart';
import '../common/saving_indicator.dart';
import 'calendar_prompt.dart';
import 'event_sheet.dart';
import 'month_grid.dart';

export '../../state/calendar.dart' show calendarSettingsProvider;

/// The month on screen, as `YYYY-MM`.
class CalendarMonth extends Notifier<DateTime> {
  /// The one turned to; null on this month, which goes on with the day.
  DateTime? _turned;

  @override
  DateTime build() {
    final month = _thisMonth(ref.watch(todayProvider));
    if (_turned == month) _turned = null;
    return _turned ?? month;
  }

  static DateTime _thisMonth(Day today) => DateTime(today.year, today.month);

  void shift(int months) => show(DateTime(state.year, state.month + months));

  /// [month]'s month, picked from its name.
  void show(DateTime month) {
    final shown = DateTime(month.year, month.month);
    _turned = shown == _thisMonth(ref.read(todayProvider)) ? null : shown;
    state = shown;
  }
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

/// The line under the month that says what is ticked.
const _summaryHeight = 28.0;

const _tickIconSize = 20.0;

/// 顯示與篩選 rows: 52 high, the dot 24 and 12 before the name, the palette
/// a 44 target at the end.
const _filterRowHeight = 52.0;
const _filterDot = Space.l;
const _filterGap = Space.s + Space.xs;
const _paletteSize = 44.0;

/// Whether [key] is the one filter ticked.
bool _isOnly(Set<String> filter, String key) => filter.length == 1 && filter.single == key;

/// Shows [day] of a link to `/calendar?day=`: its month, read anew, and the
/// day picked, as tapped there; with the grid put away, brought to the day. A day that reads as none leaves 行事曆 as it is.
class DayFromLink extends ConsumerStatefulWidget {
  const DayFromLink({super.key, required this.day, required this.child});

  final String? day;
  final Widget child;

  @override
  ConsumerState<DayFromLink> createState() => _DayFromLinkState();
}

class _DayFromLinkState extends ConsumerState<DayFromLink> {
  /// The day last shown, so a rebuild does not pick it again.
  String? _shown;

  @override
  Widget build(BuildContext context) {
    final day = Day.tryParse(widget.day);
    if (day == null) {
      _shown = null;
    } else if (_shown != widget.day) {
      _shown = widget.day;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(calendarLinkedDayProvider.notifier).open(day);
        ref.read(calendarMonthProvider.notifier).show(day.midnight);
        // Picked with no grid to unpick it on, the rest of the month would
        // look gone.
        if (ref.read(monthGridShownProvider)) ref.read(calendarSelectedDayProvider.notifier).select(day);
        // The same link again, from another notification, shows it again.
        // Pushed over the 通知列表 it stays, for going back there.
        final router = GoRouter.of(context);
        if (router.routerDelegate.currentConfiguration.last is! ImperativeRouteMatch) {
          router.go('/calendar');
        }
      });
    }
    return widget.child;
  }
}

/// 行事曆: the church's events month by month, with or without a Google
/// calendar connected, a month grid above an agenda of the days with events.
class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final settings = ref.watch(calendarSettingsProvider);
    final settingsRead = ref.watch(calendarSettingsReadProvider);
    final me = ref.watch(meProvider).value;
    final month = ref.watch(calendarMonthProvider);
    final today = ref.watch(todayProvider);
    // Admins, 行政 and a group's 負責人 make events (#84): whose, they pick.
    // Not until the groups are read, nor with none to give one to.
    final groups = ref.watch(churchGroupsProvider);
    final canEdit =
        me != null &&
        me.makesEvents(ref.watch(currentServiceIdsProvider)) &&
        (groups?.eventGroupsOf(me).isNotEmpty ?? false) &&
        settingsRead;
    final gridShown = ref.watch(monthGridShownProvider);
    final holidaysShown = ref.watch(holidaysShownProvider);
    final country = ref.watch(holidayCountryProvider);
    final filter = ref.watch(shownCalendarFilterProvider);
    final filters = [
      for (final f in ref.watch(calendarFilterOptionsProvider) ?? const <CalendarFilterOption>[])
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
        if (calendarFilterTicked(filter, f.key)) f.name,
        if (!calendarFilterTicked(filter, f.key))
          for (final c in f.children)
            if (calendarFilterTicked(filter, c.key)) c.name,
      ],
    ];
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
        title: _MonthTitle(month: month),
        // Said under the month while the filter is not the usual one.
        bottom: settingsRead && narrowed && ticked.isNotEmpty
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
          // Back to this month, today in view; only from another month.
          if (settingsRead && month != DateTime(today.year, today.month))
            TextButton(
              onPressed: () => ref.read(calendarMonthProvider.notifier).show(DateTime(today.year, today.month)),
              child: Text(l10n.today),
            ),
          if (settingsRead) RefreshButton(onRefresh: () => _reloadMonth(ref, month)),
          if (settingsRead)
            PopupMenuButton<Object>(
              tooltip: l10n.calFilter,
              onSelected: (v) => switch (v) {
                _View(:final grid) => grid == gridShown ? null : ref.read(monthGridShownProvider.notifier).toggle(),
                _Holidays.national => ref.read(holidaysShownProvider.notifier).setNational(!holidaysShown.national),
                _Holidays.feasts => ref.read(holidaysShownProvider.notifier).setFeasts(!holidaysShown.feasts),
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
                // Each person's own, not a filter: apart, below them.
                const PopupMenuDivider(height: Space.s),
                if (country != null)
                  CheckedPopupMenuItem(
                    value: _Holidays.national,
                    checked: holidaysShown.national,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(l10n.calNationalHolidays),
                        Text(
                          countryName(l10n, country),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.secondaryLabel),
                        ),
                      ],
                    ),
                  ),
                CheckedPopupMenuItem(
                  value: _Holidays.feasts,
                  checked: holidaysShown.feasts,
                  child: Text(l10n.calFeasts),
                ),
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
        AsyncValue(hasValue: false, hasError: true, isLoading: false) => ErrorRetry(
          message: l10n.loadFailed,
          onRetry: () => ref.invalidate(calendarSettingsProvider),
        ),
        AsyncValue(hasValue: false) => const DelayedSpinner(),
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

/// The dot at the start of a 顯示與篩選 row: its color, and its tick. Ticked,
/// it is filled with a check; not, a ring; [some], a ring with a line
/// (部分選取). [index] is the 聚會's or 事工's color; none is the accent.
class CalendarFilterTick extends StatelessWidget {
  const CalendarFilterTick({super.key, required this.on, this.index, this.some = false});

  final bool on;
  final bool some;
  final int? index;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final own = index == null ? null : EventColors.of(context, index!);
    final ring = own?.fg ?? c.secondaryLabel;
    final fill = on ? own?.fg ?? c.accent : null;
    final mark = on ? own?.bg ?? c.onAccent : ring;
    return ExcludeSemantics(
      child: Container(
        width: _filterDot,
        height: _filterDot,
        decoration: BoxDecoration(
          color: fill,
          shape: BoxShape.circle,
          border: Border.all(color: fill ?? ring, width: 2),
        ),
        child: on
            ? Icon(Symbols.check_rounded, size: _tickIconSize - 4, color: mark)
            : some
            ? Icon(Symbols.remove_rounded, size: _tickIconSize - 4, color: mark)
            : null,
      ),
    );
  }
}

/// The color [key] has now, so a row follows a recolor while the menu is up.
int? _liveColor(WidgetRef ref, String key) {
  for (final f in ref.watch(calendarFilterOptionsProvider) ?? const <CalendarFilterOption>[]) {
    if (f.key == key) return f.color;
  }
  return null;
}

/// 顏色 at the end of a row, for whoever may change it (editsGroupColor):
/// the ten colors in a sheet, one tap recolors the calendar for the whole
/// church, the menu closes and 復原 waits at the bottom.
class _PaletteButton extends ConsumerWidget {
  const _PaletteButton({required this.option, required this.color});

  final CalendarFilterOption option;
  final int color;

  Future<void> _recolor(BuildContext context, WidgetRef ref) async {
    // The menu closes with the pick; the toast outlives it.
    final feedback = Navigator.of(context, rootNavigator: true).context;
    final picked = await showColorSheet(context, current: color);
    if (picked == null || picked == color || !feedback.mounted) return;
    final l10n = L10n.of(feedback);
    final writes = ref.read(churchWritesProvider);
    final write = switch (ChurchGroup.parse(option.key)) {
      ServiceGroup(:final id) => switch (ref.read(servicesProvider).value?.byId(id)) {
        final service? => () => writes.service(service, service.copyWith(color: picked)),
        null => null,
      },
      MinistryGroup(:final id) => () => writes.ministryColor(id, before: color, after: picked),
      _ => null,
    };
    if (write == null) return;
    if (context.mounted) Navigator.of(context).pop();
    await runWithUndo(feedback, l10n.calFilterColorChanged(option.name, eventColorName(l10n, picked)), write);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => SizedBox.square(
    dimension: _paletteSize,
    child: IconButton(
      tooltip: L10n.of(context).eventColor,
      padding: EdgeInsets.zero,
      icon: const Icon(Symbols.palette_rounded, size: _tickIconSize),
      onPressed: () => _recolor(context, ref),
    ),
  );
}

/// Whether this member sees [option]'s palette: it has a color, and they
/// may change it.
bool _mayRecolor(WidgetRef ref, CalendarFilterOption option) {
  final me = ref.watch(meProvider).value;
  final group = ChurchGroup.parse(option.key);
  return me != null && group != null && option.color != null && me.editsGroupColor(group);
}

/// A filter's row in the menu, ticked or not. A tap ticks it and leaves the
/// menu open, to tick on: the popup closes only for a tap on its own item,
/// and this row, inside it, takes the tap first.
class _FilterRow extends ConsumerWidget {
  const _FilterRow({required this.option, this.indent = false, this.wrap = false});

  final CalendarFilterOption option;

  /// A 小組, one step in under its service.
  final bool indent;

  /// A long name goes on to a second line, not cut short.
  final bool wrap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(shownCalendarFilterProvider);
    final smallOf = ref.watch(calendarSmallGroupServiceProvider);
    final checked = calendarFilterTicked(shown, option.key, parent: smallOf[option.key]);
    final color = _liveColor(ref, option.key);
    final palette = color != null && _mayRecolor(ref, option);
    return Semantics(
      checked: checked,
      child: InkWell(
        onTap: () => _toggle(ref, option.key),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _filterRowHeight),
          child: Padding(
            padding: EdgeInsets.fromLTRB(indent ? Space.xl : Space.m, 0, palette ? Space.xs : Space.m, 0),
            child: Row(
              children: [
                CalendarFilterTick(on: checked, index: color),
                const SizedBox(width: _filterGap),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: wrap ? Space.s : 0),
                    child: wrap ? Text(option.name) : Text(option.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                if (palette) _PaletteButton(option: option, color: color),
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
        everything: {
          for (final f in ref.read(calendarFilterOptionsProvider) ?? const <CalendarFilterOption>[])
            if (f.key != 'mine' && f.key != 'all') f.key,
        },
      ),
    );

/// A service with 小組 under it: the row ticks it (and them), 「含 N 個小組」
/// under its name opens them, in a step, to tick one alone. Folded at
/// first; a 小組 ticked alone shows it as 部分選取, a line, not a tick.
class _ServiceFilter extends ConsumerStatefulWidget {
  const _ServiceFilter({required this.option});

  final CalendarFilterOption option;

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
    final on = calendarFilterTicked(shown, option.key);
    final some = !on && option.children.any((c) => shown.contains(c.key));
    final color = _liveColor(ref, option.key);
    final palette = color != null && _mayRecolor(ref, option);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          checked: on,
          mixed: some,
          child: InkWell(
            onTap: () => _toggle(ref, option.key),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _filterRowHeight),
              child: Padding(
                padding: EdgeInsets.only(left: Space.m, right: palette ? Space.xs : Space.m),
                child: Row(
                  children: [
                    CalendarFilterTick(on: on, some: some, index: color),
                    const SizedBox(width: _filterGap),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: Space.xs),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(option.name),
                            // Its own target, so the row's tap is the tick.
                            InkWell(
                              onTap: () => setState(() => _open = !_open),
                              child: Container(
                                constraints: const BoxConstraints(minHeight: _paletteSize),
                                alignment: Alignment.centerLeft,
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
                          ],
                        ),
                      ),
                    ),
                    if (palette) _PaletteButton(option: option, color: color),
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

  /// The row brought up: this month's first of today or after (an event
  /// still on today, begun before it, too) when the month opens, or that of
  /// the day a link asked for.
  final _topRow = GlobalKey();

  /// Whether this month was brought to [_topRow] since it opened.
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

  /// This month opens on [_topRow]: what is past is above, scrolled
  /// away. Once, when its events are first shown; not on a small screen,
  /// whose grid scrolls with the rows and would go out of view.
  void _scrollToToday() {
    _scrolledToToday = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _topRow.currentContext;
      if (!mounted || row == null) return;
      _bringUp(row);
    });
  }

  /// The day a link asked for is read: shown, and with [scroll] brought up.
  void _showLinked({required bool scroll}) {
    if (scroll) _scrolledToToday = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_topRow.currentContext case final row? when scroll) _bringUp(row);
      ref.read(calendarLinkedDayProvider.notifier).shown();
    });
  }

  /// Room added below the rows so that [_bringUp] can reach a row's edge
  /// past where they end.
  double _room = 0;

  /// Scrolls [target] to the top, under the card that stays. Where the list
  /// ends before that, it stops at the first row's edge at or past the end
  /// instead, with [_room] added to reach it: no row is cut in two at the
  /// top, and [target] is not pushed off the bottom. Where all the rows are
  /// in view as they are, it does not scroll. Scrolling by hand is left alone.
  void _bringUp(BuildContext target, {Duration duration = Duration.zero, Curve curve = Curves.linear}) {
    final position = _scroll.position;
    double offsetOf(RenderObject box) => RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
    var offset = offsetOf(target.findRenderObject()!);
    final end = position.maxScrollExtent - _room;
    var room = 0.0;
    if (offset > end) {
      // Past the end by no more than the margin below the rows.
      if (end <= Space.xl) {
        offset = 0;
      } else {
        var first = true;
        void visit(Element element) {
          // The card that stays is not scrolled.
          if (element.widget is PinnedHeaderSliver) return;
          if (isCalendarRow(element.widget)) {
            final edge = offsetOf(element.renderObject!);
            // Above the list's first row is only its margin.
            if (!first && edge >= end && edge < offset) offset = edge;
            first = false;
          }
          element.visitChildren(visit);
        }

        position.context.notificationContext?.visitChildElements(visit);
        room = offset - end;
      }
    }
    void move() {
      final to = offset.clamp(position.minScrollExtent, position.maxScrollExtent);
      if (duration == Duration.zero) {
        position.jumpTo(to);
      } else {
        position.animateTo(to, duration: duration, curve: curve);
      }
    }

    if (room == _room) return move();
    setState(() => _room = room);
    // Once the list is that much longer.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) move();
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
    // What was added was for the rows shown until now.
    if (_room != 0) setState(() => _room = 0);
    if (picked == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final section = _pickedDay.currentContext;
      if (!mounted || section == null) return;
      _bringUp(
        section,
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  /// Room the agenda keeps below a month grid that stays put, at the usual
  /// text size; it grows with the text. With less (a small phone, a phone
  /// on its side, very large text) the month scrolls with the agenda
  /// instead. Decided for a six-week month, so events never change it; a
  /// month's holidays, known ahead, do. [CalendarPromptCard] is within it,
  /// a row or two still in view below: the month stays when it is put away.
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
    final asked = ref.watch(calendarLinkedDayProvider);
    final linked = asked != null && asked.day.year == month.year && asked.day.month == month.month ? asked : null;
    final reading = linked?.reading ?? false;
    final me = ref.watch(meProvider).value;
    final filter = ref.watch(shownCalendarFilterProvider);
    final churchGroups = ref.watch(churchGroupsProvider);
    final loaded = calendarShownEvents(ref.watch, month).value ?? const <CalendarEvent>[];
    final colors = watchGroupColors(ref);
    final holidays = ref.watch(shownHolidaysProvider(shownMonth));
    final grid = MonthGrid(
      month: shownMonth,
      today: today,
      events: loaded,
      selected: selected,
      onSelect: _select,
      // Held, a day starts a new event: only for those who may add one.
      onLongPress: canEdit ? (d) => editEvent(context, ref, null, month: month, day: d) : null,
      colors: colors,
      holidays: holidays,
    );

    // A holiday in the list: only read, nothing to open. A feast's days
    // wrap rather than lose their end on a narrow phone.
    Widget holidayRow(Holiday h, {Key? key, Widget? leading}) => ListRow(
      key: key,
      leading: leading,
      title: holidayName(context, h),
      titleColor: h is NationalHoliday ? AppColors.of(context).holiday : null,
      subtitle: holidaySubtitle(l10n, h),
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
          // Whose it is (a 聚會, 事工 or 小組), so the color is not the only
          // cue (2026-12-13); the whole church's says nothing.
          for (final g in e.groups) ?churchGroups?.byKey(g)?.name,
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
      final holidaysOnDay = [
        for (final h in holidays)
          if (h.covers(selected)) h,
      ];
      agenda = [
        ListSection(
          key: _pickedDay,
          header: dayLabel(l10n, selected, today),
          children: [
            // The day's holidays first, as at the top of a day on the
            // iPhone's and Google's calendars.
            for (final h in holidaysOnDay) holidayRow(h),
            for (final e in onDay) row(e),
            // Not said while it may only not be read yet.
            if (onDay.isEmpty && !reading) _NothingOn(l10n.calNoEventsThatDay),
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
      // Each holiday and event under its first day in this month, the
      // day's holidays first.
      final byDay = <Day, List<_Listed>>{};
      for (final h in holidays) {
        final listed = h.daysWithin(shownMonth, shownMonth.lastOfMonth)?.first;
        if (listed != null) byDay.putIfAbsent(listed, () => []).add(_ListedHoliday(h));
      }
      for (final e in loaded) {
        final listed = e.daysWithin(shownMonth, shownMonth.lastOfMonth)?.first;
        if (listed != null) byDay.putIfAbsent(listed, () => []).add(_ListedEvent(e));
      }
      // One list, the day beside its first event as on the 服事表 tab: a
      // heading and a card a day made a month of one-event days long.
      final days = byDay.keys.toList()..sort();
      // With the grid put away, a linked day is shown by scrolling to it.
      final from = linked != null && !gridShown ? linked.day : today;
      final topRow =
          days
              .where(
                (d) => byDay[d]!.any(
                  (x) => switch (x) {
                    _ListedHoliday(:final h) => h.daysWithin(from, shownMonth.lastOfMonth) != null,
                    _ListedEvent(:final e) => e.daysWithin(from, shownMonth.lastOfMonth) != null,
                  },
                ),
              )
              .firstOrNull ??
          // Nothing on a linked day or after: the month's last.
          (from == today ? null : days.lastOrNull);
      agenda = [
        ListSection(
          children: [
            for (final d in days)
              for (final (i, x) in byDay[d]!.indexed)
                switch (x) {
                  _ListedHoliday(:final h) => holidayRow(
                    h,
                    key: i == 0 && d == topRow ? _topRow : null,
                    leading: i == 0 ? dayBlock(d, today) : const SizedBox(width: DateBlock.minWidth),
                  ),
                  _ListedEvent(:final e) => row(
                    e,
                    key: i == 0 && d == topRow ? _topRow : null,
                    leading: i == 0
                        ? dayBlock(
                            d,
                            today,
                            color: colors.colorOfGroups(e.groups),
                            colors: colors.colorsOfGroups(e.groups),
                          )
                        : const SizedBox(width: DateBlock.minWidth),
                  ),
                },
          ],
        ),
      ];
    }
    // In place of the agenda, centred in the room left: loading, an error,
    // or a month with nothing on (a picked day says so itself). The
    // month's holidays are no events: then it is above them, in view
    // under the grid, and they under it.
    var nothingOn = false;
    final Widget? instead = events.when(
      skipLoadingOnReload: true,
      loading: () => const DelayedSpinner(),
      error: (e, _) => ErrorRetry(
        // An admin is told how by the card ([CalendarPromptCard]).
        message: e is CloudException && e.reason == CloudReason.reconnect && !(me?.isAdmin ?? false)
            ? l10n.calNeedsReconnectStaff
            : l10n.loadFailed,
        onRetry: () => ref.invalidate(calendarEventsProvider(monthKey(month))),
      ),
      data: (all) {
        if (loaded.isNotEmpty || selected != null) return null;
        if (reading) return const DelayedSpinner();
        nothingOn = true;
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
    final prompt = ref.watch(calendarPromptProvider);
    final card = prompt == null ? null : CalendarPromptCard(prompt);
    final divider = Divider(height: 0.5, thickness: 0.5, color: AppColors.of(context).separator);

    return LayoutBuilder(
      builder: (context, constraints) {
        final pinned =
            constraints.maxHeight - MonthGrid.tallest(context) >=
            MediaQuery.textScalerOf(context).scale(_agendaMinHeight);
        final cardStays = pinned && MediaQuery.textScalerOf(context).scale(1) <= 1.15;
        final thisMonth = month == DateTime(today.year, today.month);
        if (linked != null && !linked.reading && events.hasValue) {
          _showLinked(scroll: !gridShown && !nothingOn);
        } else if (linked == null &&
            !_scrolledToToday &&
            pinned &&
            (card == null || cardStays) &&
            thisMonth &&
            selected == null &&
            events.hasValue &&
            !nothingOn) {
          _scrollToToday();
        }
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
                onRefresh: () => _reloadMonth(ref, month),
                child: CustomScrollView(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    if (!pinned) ...notices.map((n) => SliverToBoxAdapter(child: n)),
                    if (!pinned)
                      SliverToBoxAdapter(
                        child: _Folding(shown: gridShown, child: grid),
                      ),
                    // Not scrolled away with what is past either; in large
                    // words it would leave the rows no room, and scrolls.
                    if (card != null)
                      cardStays
                          ? PinnedHeaderSliver(
                              child: ColoredBox(color: Theme.of(context).scaffoldBackgroundColor, child: card),
                            )
                          : SliverToBoxAdapter(child: card),
                    if (instead != null && !(nothingOn && holidays.isNotEmpty))
                      SliverFillRemaining(hasScrollBody: false, child: Center(child: instead))
                    else ...[
                      if (instead != null) SliverToBoxAdapter(child: instead),
                      SliverPadding(
                        padding: EdgeInsets.only(bottom: Space.xl + _room),
                        sliver: SliverList.list(children: agenda),
                      ),
                    ],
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

/// Whether [widget] is a row the calendar's list may stop at: one of the
/// list, or a week of the grid that scrolls with it.
@visibleForTesting
bool isCalendarRow(Widget widget) => widget is ListRow || widget is _NothingOn || MonthGrid.isWeek(widget);

/// A row of the month's list: a holiday or an event.
sealed class _Listed {
  const _Listed();
}

class _ListedHoliday extends _Listed {
  const _ListedHoliday(this.h);
  final Holiday h;
}

class _ListedEvent extends _Listed {
  const _ListedEvent(this.e);
  final CalendarEvent e;
}

/// The holidays a row of the calendar's menu shows or hides.
enum _Holidays { national, feasts }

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

/// Reads [month]'s events again: the pull-down and 網頁's 重新整理. A failed
/// read shows in the list itself, so it is not thrown at the one who asked.
Future<void> _reloadMonth(WidgetRef ref, DateTime month) =>
    ref.refresh(calendarEventsProvider(monthKey(month)).future).then<void>((_) {}, onError: (_) {});
