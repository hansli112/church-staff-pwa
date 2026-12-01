import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

import '../../core/design/components.dart';
import '../../core/design/swipe_pager.dart';
import '../../core/design/tokens.dart';
import '../../data/backend.dart' show PlannedNotice;
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/plan_weeks.dart';
import '../../domain/roster_edit.dart';
import '../../domain/roster_news.dart';
import '../../domain/serving_around.dart';
import '../../l10n/app_localizations.dart';
import '../../state/plan_draft.dart';
import '../../state/plan_past.dart';
import '../../state/providers.dart';
import '../../state/roster_actions.dart';
import '../common/errors.dart';
import '../common/saving_indicator.dart';
import 'duty_picking.dart';
import 'format.dart';
import 'no_service.dart';
import 'roster_image.dart';

/// 安排服事 (#90): one service's days a month at a time, a row a duty I
/// arrange and a column a day, ‹ › (or a swipe, when the days fit) to the
/// month before or after. Tapping a cell picks its people as on the
/// day's page, saved with its 完成; tapping a date opens that day. A cell held
/// lifts, and dropped on another day along its duty's row trades the two
/// (moves them, onto a day with nobody); the picker's 和別週交換 does the
/// same without dragging. Nobody is told until 通知同工, which tells each
/// person once, for all their days.
/// Opens at this month, arranged or not, as the 服事表 tab does (the next,
/// once this one has no day left).
///
/// Only one duty to arrange: a list of its days down the months instead, a
/// row a day, later months joining on as it scrolls.
///
/// [readOnly]: 表格, the same table only to look at, every duty, for whoever
/// does not arrange all of it: from the 服事表 tab, arranging none of it,
/// or 安排服事's ⋯, arranging some. Their own cells are marked; a date
/// still opens its day.
class PlanWeeksScreen extends ConsumerStatefulWidget {
  const PlanWeeksScreen({super.key, required this.serviceType, this.readOnly = false});

  /// The service it opens at, the one the 服事表 tab showed.
  final String serviceType;

  final bool readOnly;

  @override
  ConsumerState<PlanWeeksScreen> createState() => _PlanWeeksScreenState();
}

/// How many months the one duty's list shows at first, and adds as its end
/// nears.
const _monthsAtATime = 3;

/// How fast the table scrolls while a lifted cell is held at its edge, per
/// point past it (as ReorderableList).
const _autoScrollSpeed = 50.0;

/// How much of the next day's column shows when they do not all fit.
const _peek = 0.4;

/// The narrowest a day's column gets: five of them beside the duties' names
/// ([_namesWidth]) on a phone 390pt wide; room for a name of three
/// characters, or the ＋ of a place to fill (_EmptySlot), and the cell's
/// padding.
const _narrowest = Space.xxl + Space.s * 2;

/// The widest a day's column gets for a long name; past it, names are cut
/// short.
const _widest = 120.0;

/// The duties' names at the start of their rows are this wide at least:
/// four characters, longer ones on more lines.
const _namesWidth = 64.0;

/// How long the cells a drop traded stay lit.
const _flashFor = Duration(milliseconds: 700);

class _PlanWeeksScreenState extends ConsumerState<PlanWeeksScreen> with SingleTickerProviderStateMixin {
  late String _type = widget.serviceType;

  int _months = _monthsAtATime;

  /// Leaving by 完成: nothing left to ask about.
  bool _leaving = false;

  /// The services the page switches between: 完成 asks about them all.
  Set<String> _types = const {};

  /// The one duty's list's sideways scroll, for the fade at its edge. A
  /// month's table has its own (_MonthScrolls): while a month turns, two
  /// are on screen.
  final _cells = ScrollController();

  /// The month picked with ‹ › (or the one duty's list starts at, gone
  /// by, with 顯示上個月); null for the one it opens at.
  Day? _month;

  /// The one duty's list's scroll down the days.
  final _rows = ScrollController();

  /// Counted up when a month gone by cannot be read: the months slide back
  /// to where they were.
  int _pagerReset = 0;

  /// The month gone by being read, named over the table till it is.
  Day? _going;

  /// The month a swipe turns to, named over the table as the finger lets
  /// go; it is shown (_showMonth) once the page settles.
  final _turningTo = ValueNotifier<Day?>(null);

  /// How many more months may join on.
  int _room = 0;

  /// Months have joined on since the last build: the table's end is
  /// where it was till it is laid out again.
  bool _joined = false;

  /// Each table as last laid out, by its month (null for the one duty's
  /// list): while a month turns, two are, and a held cell goes by its own.
  final _laid = <Day?, _Laid>{};

  // A cell held: where it would land, found by the cells' places on
  // screen, again as the table scrolls under a still finger.
  _Lift? _lift;
  OverlayEntry? _liftView;
  EdgeDraggingAutoScroller? _scroller;
  final _cellKeys = <String, GlobalKey>{};
  Set<String> _flash = const {};
  Timer? _flashTimer;

  /// The cells' look while one is held or just traded: only they build
  /// again as it changes, not the table.
  final _looks = _Looks();

  /// The cells a held one cannot go to fade together, on one animation;
  /// the last held one's stay on it as they come back.
  late final AnimationController _fading;
  late final Animation<double> _faded;
  _Lift? _lastLift;

  /// Reduce Motion, as the last build had it.
  bool _still = false;
  int? _down;

  @override
  void initState() {
    super.initState();
    // Made now: one never used (表格) is still disposed of.
    _fading = AnimationController(vsync: this, duration: const Duration(milliseconds: 150));
    _faded = Tween<double>(begin: 1, end: 0.4).animate(_fading);
    // What is changed here waits for 完成; only to look at, nothing does.
    if (!widget.readOnly) {
      final draft = ref.read(planDraftProvider.notifier)..hold();
      _draft = draft;
    }
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged);
  }

  /// A font has come (on the web, a language's or a name's, after the page
  /// was first drawn): what was measured in the one standing in for it is
  /// measured again, else the rows keep the heights it gave them.
  void _fontsChanged() {
    _measured.clear();
    if (mounted) setState(() {});
  }

  /// Where what is changed here waits for 完成; null only to look at.
  PlanDraft? _draft;

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    _scroller?.stopAutoScroll();
    _liftView
      ?..remove()
      ..dispose();
    _flashTimer?.cancel();
    _cells.dispose();
    _turningTo.dispose();
    _rows.dispose();
    _looks.dispose();
    _fading.dispose();
    // Not saved by 完成: dropped, once the tree is done changing.
    if (_draft case final draft?) Future.microtask(draft.release);
    super.dispose();
  }

  static String _cellId(Roster day, String role) => '${day.id}/$role';

  GlobalKey _keyOf(Roster day, String role) => _cellKeys.putIfAbsent(_cellId(day, role), GlobalKey.new);

  /// Each name in a cell with several, to find the one under a finger.
  final _nameKeys = <String, GlobalKey>{};

  GlobalKey _nameKeyOf(Roster day, String role, String name) =>
      _nameKeys.putIfAbsent('${_cellId(day, role)}/$name', GlobalKey.new);

  /// Of those on [role] on [day], the one shown nearest [at], up or down:
  /// the only one, when they are alone; null with nobody.
  String? _nameAt(Roster day, String role, Offset at) {
    final people = day.duties.where((d) => d.role == role).firstOrNull?.people ?? const <String>[];
    if (people.length <= 1) return people.firstOrNull;
    String? nearest;
    var gap = double.infinity;
    for (final name in _twoNames(people).shown) {
      final shown = _nameKeys['${_cellId(day, role)}/$name']?.currentContext;
      if (shown == null) continue;
      final r = _globalRect(shown);
      final d = at.dy < r.top ? r.top - at.dy : math.max(0.0, at.dy - r.bottom);
      if (d < gap) (gap, nearest) = (d, name);
    }
    return nearest;
  }

  /// [day] as [page]'s table has it now.
  Roster _current(Day? page, Roster day) =>
      (_laid[page]?.shown ?? const <Roster>[]).firstWhere((d) => d.id == day.id, orElse: () => day);

  void _liftStart(Day? page, BuildContext cell, Roster day, String role, LongPressStartDetails d) {
    _liftEnd(drop: false);
    // One person at a time: of several, the one held.
    final person = _nameAt(day, role, d.globalPosition);
    if (person == null) return;
    var lifted = _globalRect(cell);
    if (day.duties.firstWhere((x) => x.role == role).people.length > 1) {
      final name = _globalRect(_nameKeyOf(day, role, person).currentContext!);
      lifted = Rect.fromLTRB(lifted.left, name.top - Space.xs, lifted.right, name.bottom + Space.xs);
    }
    final table = _globalRect(Scrollable.of(cell, axis: Axis.vertical).context);
    final laid = _laid[page] ??= _Laid();
    final lift = _Lift(
      page: page,
      laid: laid,
      pointer: _down,
      from: day,
      role: role,
      person: person,
      size: lifted.size,
      grab: d.globalPosition - lifted.topLeft,
      at: d.globalPosition,
      bounds: Rect.fromLTRB(table.left + laid.pinnedStart, table.top + laid.pinnedTop, table.right, table.bottom),
    );
    Haptics.light();
    _scroller = EdgeDraggingAutoScroller(
      Scrollable.of(cell, axis: laid.liftAxis),
      velocityScalar: _autoScrollSpeed,
      onScrollViewScrolled: () {
        // The cells are where the scroll put them once laid out again.
        WidgetsBinding.instance.addPostFrameCallback((_) => _retarget());
        _autoScroll();
      },
    );
    final view = OverlayEntry(builder: (_) => _LiftedCell(lift: lift));
    _liftView = view;
    Overlay.of(context, rootOverlay: true).insert(view);
    _lift = _lastLift = lift;
    _looks.changed();
    _fade(in_: true);
  }

  void _fade({required bool in_}) {
    if (_still) {
      _fading.value = in_ ? 1 : 0;
    } else {
      in_ ? _fading.forward() : _fading.reverse();
    }
  }

  // The finger that holds a cell is followed here, not by the cell's own
  // long press, which goes if the cell is emptied meanwhile.
  void _onPointer(PointerEvent e) {
    if (e is PointerDownEvent) _down = e.pointer;
    final lift = _lift;
    if (lift == null || e.pointer != lift.pointer) return;
    switch (e) {
      case PointerMoveEvent():
        lift.at = e.position;
        _liftView?.markNeedsBuild();
        _retarget();
        _autoScroll();
      case PointerUpEvent():
        _liftEnd();
      case PointerCancelEvent():
        _liftEnd(drop: false);
      default:
    }
  }

  /// Near either end, the table scrolls on under the finger, and on for as
  /// long as it stays there: down the days of a list, along the days of a
  /// month.
  void _autoScroll() {
    final lift = _lift;
    final scroller = _scroller;
    if (lift == null || scroller == null) return;
    final viewport = scroller.scrollable.position.viewportDimension / 2;
    final at = lift.at;
    final laid = lift.laid;
    // The table's near edge is under what stays put there.
    if (laid.liftAxis == Axis.vertical) {
      final reach = math.min(lift.size.height * 2, viewport);
      scroller.startAutoScrollIfNecessary(
        Rect.fromLTRB(at.dx, at.dy - reach / 2 - laid.pinnedTop, at.dx + 1, at.dy + reach / 2),
      );
    } else {
      final reach = math.min(lift.size.width * 2, viewport);
      scroller.startAutoScrollIfNecessary(
        Rect.fromLTRB(at.dx - reach / 2 - laid.pinnedStart, at.dy, at.dx + reach / 2, at.dy + 1),
      );
    }
  }

  /// Where the one held would go if let go now: the day of their duty under
  /// the finger, trading with whoever there is nearest it, or moving there
  /// to nobody.
  void _retarget() {
    final lift = _lift;
    if (lift == null) return;
    SwapSide? to;
    if (lift.bounds.contains(lift.at)) {
      for (final day in lift.laid.shown) {
        final cell = _cellKeys[_cellId(day, lift.role)]?.currentContext;
        if (cell == null || !_globalRect(cell).contains(lift.at)) continue;
        to = personSwapOn(
          lift.role,
          _current(lift.page, lift.from),
          lift.person,
          day,
          at: _nameAt(day, lift.role, lift.at),
        );
        break;
      }
    }
    if (to?.roster.id == lift.to?.id && to?.person == lift.toPerson) return;
    if (to != null) Haptics.selection();
    lift
      ..to = to?.roster
      ..toPerson = to?.person;
    _looks.changed();
  }

  /// Lets go of the one held: dropped where they would go, they trade
  /// places (or move), and both days light up once they have.
  Future<void> _liftEnd({bool drop = true}) async {
    final lift = _lift;
    if (lift == null) return;
    _scroller?.stopAutoScroll();
    _scroller = null;
    _liftView
      ?..remove()
      ..dispose();
    _liftView = null;
    _lift = null;
    _looks.changed();
    _fade(in_: false);
    if (!drop || lift.to == null) return;
    // As they are now: either may have changed while it was held.
    final (from, to) = (_current(lift.page, lift.from), _current(lift.page, lift.to!));
    final side = personSwapOn(lift.role, from, lift.person, to, at: lift.toPerson);
    if (side == null) return;
    if (!await swapPerson(context, ref, lift.role, SwapSide(from, lift.person), side, via: RosterVia.plan) ||
        !mounted) {
      return;
    }
    _flashTimer?.cancel();
    _flash = {_cellId(from, lift.role), _cellId(to, lift.role)};
    _looks.changed();
    _flashTimer = Timer(_flashFor, () {
      _flash = const {};
      _looks.changed();
    });
  }

  /// The menu, in the order arranging goes: 不能服事的日子 (#91), whose
  /// 通知同工填 asks from [from], the first month being arranged; photo
  /// import, for a roster already on paper; 分享成圖片, once arranged, of
  /// the month [shown]. Below a divider, for who arranges some duties only,
  /// the whole roster to look at (表格). Each says only what it does.
  Widget _menu(L10n l10n, Day from, Day shown) {
    final type = _type;
    final some = !ref.watch(arrangesProvider(type)).all;
    // How far each sent theirs read ahead too, for 不能服事的日子 and the
    // months' sheet to say who has filled them.
    ref.watch(fillAskProvider(type));
    return PopupMenuButton<String>(
      tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
      icon: const Icon(Symbols.more_horiz_rounded),
      onSelected: (v) => switch (v) {
        'unavailable' => _showUnavailable(type, from),
        'photo' => _saveFirst().then((ok) {
          if (ok && mounted) context.push('/rosters/import/$type');
        }),
        'image' => showRosterImage(context, serviceType: type, month: shown),
        'table' => context.push('/rosters/table/$type'),
        _ => null,
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'unavailable', child: Text(l10n.unavailableOverviewTitle)),
        PopupMenuItem(value: 'photo', child: Text(l10n.photoImportAction)),
        PopupMenuItem(value: 'image', child: Text(l10n.rosterShareImage)),
        if (some) ...[
          const PopupMenuDivider(),
          PopupMenuItem(value: 'table', child: Text(l10n.planWholeTable)),
        ],
      ],
    );
  }

  /// 不能服事的日子 (#91), from ⋯: everyone [type] is picked from
  /// (pickableFor), whether asked or not, by who cannot serve from today on,
  /// every stretch however far ahead with its reason, those this service
  /// meets on in bold red; who has not sent theirs through this month; and
  /// who is free. Under them 請同工填不能服事日, greyed with nobody to ask or
  /// while asking, gives way to [_askUnavailable] from [from].
  Future<void> _showUnavailable(String type, Day from) async {
    final ask = await showAppSheet<bool>(
      context,
      backgroundColor: AppColors.of(context).background,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final l10n = L10n.of(context);
          final fill = ref.watch(fillAskProvider(type));
          final today = ref.watch(todayProvider);
          final service = ref.watch(servicesProvider).value?.byId(type);
          final thisMonth = today.firstOfMonth;
          // The days this service meets on, as the table has them.
          final days = service == null
              ? const <Roster>[]
              : [
                  for (final m in planMonths(
                    service: service,
                    saved: ref.watch(savedRostersProvider).value ?? const <Roster>[],
                    today: today,
                    month: thisMonth,
                    months: monthsThroughNextYear(thisMonth, today: today),
                  ))
                    ...m.days,
                ];
          final overview = unavailableOverview(
            fill.pickable,
            ref.watch(unavailableDaysProvider).value ?? const <String, UnavailableDays>{},
            fill.through,
            days,
            today: today,
          );
          Widget offRow(Member m, List<({Day from, Day to, String note, bool clash})> off) {
            final notes = {
              for (final s in off)
                if (s.note.isNotEmpty) s.note,
            };
            final said = _daysOffParts(
              l10n,
              off,
              whole: true,
              notes.isEmpty
                  ? l10n.planAskDaysOff
                  : (days) => l10n.planAskDaysOffBecause(days, notes.join(l10n.listSeparator)),
            );
            return ListRow(title: m.name, subtitle: said.text, subtitleParts: said.parts, chevron: false);
          }

          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetBar(
                  title: l10n.unavailableOverviewTitle,
                  cancel: false,
                  actions: [SecondaryButton(label: l10n.done, onPressed: () => Navigator.pop(context))],
                ),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (overview.off.isNotEmpty)
                          ListSection(
                            header: l10n.unavailableOverviewOff(overview.off.length),
                            children: [for (final (:member, :off) in overview.off) offRow(member, off)],
                          ),
                        if (overview.unsent.isNotEmpty)
                          ListSection(
                            header: l10n.planAskWaiting(overview.unsent.length),
                            children: [
                              for (final m in overview.unsent) ListRow(title: m.name, chevron: false),
                            ],
                          ),
                        if (overview.free.isNotEmpty)
                          ListSection(
                            header: l10n.unavailableOverviewFree(overview.free.length),
                            children: [
                              for (final m in overview.free)
                                ListRow(title: m.name, subtitle: l10n.planAskAllFree, chevron: false),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                // Always in reach, however many are listed.
                Padding(
                  padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.m),
                  child: PrimaryButton(
                    label: l10n.planAskUnavailable,
                    onPressed: fill.asked.isEmpty || _telling ? null : () => Navigator.pop(context, true),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (ask == true && mounted) await _askUnavailable(type, from);
  }

  /// 通知同工填 (#91): which months, the months from [from] (the table's
  /// first) in a grid by year, each 已排好 marked; it opens on the first
  /// not arranged, and a tap after it ends the months. Above them, for the
  /// months picked, how many have not sent theirs through the last, which
  /// opens 誰填了; then, asked first as it cannot be taken back, one push
  /// each to those.
  Future<void> _askUnavailable(String type, Day from) async {
    final l10n = L10n.of(context);
    final today = ref.read(todayProvider);
    final ahead = monthsThroughNextYear(from, today: today);
    final choices = [for (var i = 0; i < ahead; i++) Day(from.year, from.month + i, 1)];
    final service = ref.read(servicesProvider).value?.byId(type);
    final saved = ref.read(savedRostersProvider).value ?? const <Roster>[];
    final arranges = ref.read(arrangesProvider(type));
    final arranged = service == null
        ? const <Day>{}
        : {
            for (final m in planMonths(service: service, saved: saved, today: today, month: from, months: ahead))
              if (monthArranged(m.days, arranges)) m.month,
          };
    final picked = await showAppSheet<(Day, Day)>(
      context,
      builder: (context) => Consumer(
        builder: (context, ref, _) => _AskMonths(
          months: choices,
          arranged: arranged,
          first: choices.firstWhere((m) => !arranged.contains(m), orElse: () => choices.first),
          fill: ref.watch(fillAskProvider(type)).between,
          onRound: (start, end) {
            Navigator.pop(context);
            _showRound(type, start, end);
          },
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final (start, to) = picked;
    final count = ref.read(fillAskProvider(type)).between(start, to).waiting.length;
    final ok = await confirmAction(
      context,
      title: l10n.planAskConfirm(count, monthsLabel(l10n, start, to)),
      action: l10n.planAskSend,
      cancel: l10n.cancel,
    );
    if (!ok || !mounted) return;
    await _tell(() => ref.read(rosterActionsProvider).askUnavailable(type, from: start, to: to));
  }

  /// 通知同工填 or 再通知 on its way: greyed in the menu, so nobody gets
  /// the push twice.
  bool _telling = false;

  /// Sends [tell], once, saying how many it told or why it failed.
  Future<void> _tell(Future<int> Function() tell) async {
    if (_telling) return;
    final l10n = L10n.of(context);
    final toasts = _toasts;
    setState(() => _telling = true);
    try {
      final told = await tell();
      if (toasts.mounted) showToast(toasts, l10n.planNotified(told));
    } catch (e) {
      if (toasts.mounted) showToast(toasts, errorText(l10n, e));
    } finally {
      if (mounted) setState(() => _telling = false);
    }
  }

  /// 誰填了 (#91) for [type]'s months [from] to [to]: who has not sent theirs
  /// through [to] and who has, by name, each with every day of the months
  /// they cannot serve (this service's marked), and how far one who sent
  /// some of them did; 再通知 tells those yet to again.
  Future<void> _showRound(String type, Day from, Day to) async {
    final l10n = L10n.of(context);
    final remind = await showAppSheet<bool>(
      context,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final fill = ref.watch(fillAskProvider(type)).between(from, to);
          // The days asked this service meets on, as the table has them.
          final service = ref.watch(servicesProvider).value?.byId(type);
          final days = service == null
              ? const <Roster>[]
              : [
                  for (final m in planMonths(
                    service: service,
                    saved: ref.watch(savedRostersProvider).value ?? const <Roster>[],
                    today: ref.watch(todayProvider),
                    month: from,
                    months: (to.year - from.year) * 12 + to.month - from.month + 1,
                  ))
                    ...m.days,
                ];
          final everyone = ref.watch(unavailableDaysProvider).value ?? const <String, UnavailableDays>{};
          // Under each name every day of the months asked they marked, on
          // whichever service's day (a day one cannot serve is theirs, not a
          // service's), those this one meets on in bold red; after how far
          // one who sent some did. 都可以 only for one who sent all and
          // marked none.
          ({String text, List<({String text, bool strong})> parts})? daysOff(Member m, {required bool filled}) {
            final off = unavailableInMonths(
              everyone[m.uid] ?? const UnavailableDays(),
              days,
              from: from,
              to: to.lastOfMonth,
            );
            ({String text, List<({String text, bool strong})> parts}) plain(String text) => (
              text: text,
              parts: [(text: text, strong: false)],
            );
            ({String text, List<({String text, bool strong})> parts}) withDays(String Function(String days) template) =>
                _daysOffParts(l10n, off, template);

            if (fill.partly[m.uid] case final through?) {
              final month = monthsLabel(l10n, through, through);
              return off.isEmpty
                  ? plain(l10n.planAskPartly(month))
                  : withDays((days) => l10n.planAskPartlyDaysOff(month, days));
            }
            if (off.isEmpty) return filled ? plain(l10n.planAskAllFree) : null;
            return withDays(l10n.planAskDaysOff);
          }

          Widget row(Member m, {required bool filled}) {
            final off = daysOff(m, filled: filled);
            return ListRow(title: m.name, subtitle: off?.text, subtitleParts: off?.parts, chevron: false);
          }

          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.planAskRoundTitle(monthsLabel(l10n, from, to)),
                          style: AppText.headline,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: Space.s),
                        if (fill.waiting.isNotEmpty)
                          ListSection(
                            header: l10n.planAskWaiting(fill.waiting.length),
                            children: [
                              for (final m in fill.waiting) row(m, filled: false),
                            ],
                          ),
                        if (fill.filled.isNotEmpty)
                          ListSection(
                            header: l10n.planAskFilledHeader(fill.filled.length),
                            children: [
                              for (final m in fill.filled) row(m, filled: true),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                // Always in reach, however many have filled theirs.
                if (fill.waiting.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.m),
                    child: PrimaryButton(
                      label: l10n.planAskRemind(fill.waiting.length),
                      onPressed: () => Navigator.pop(context, true),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
    if (remind != true || !mounted) return;
    await _tell(() => ref.read(rosterActionsProvider).remindUnavailable(type, from: from, to: to));
  }

  /// [off] set in where [template] has its days, a stretch each
  /// ([_offLabel]), those that [clash] strong. [whole]: each stretch, and
  /// what comes after them (「不行：出差」), kept on one line ([_keepWhole]);
  /// lines break between stretches, after 「、」.
  static ({String text, List<({String text, bool strong})> parts}) _daysOffParts(
    L10n l10n,
    List<({Day from, Day to, String note, bool clash})> off,
    String Function(String days) template, {
    bool whole = false,
  }) {
    const mark = '\u0000';
    final [before, after] = template(mark).split(mark);
    String keep(String text) => whole ? _keepWhole(text) : text;
    final parts = [
      (text: before, strong: false),
      for (final (i, s) in off.indexed) ...[
        if (i > 0) (text: l10n.listSeparator, strong: false),
        (text: keep(_offLabel(l10n, s.from, s.to)), strong: s.clash),
      ],
      (text: keep(after), strong: false),
    ];
    return (text: parts.map((p) => p.text).join(), parts: parts);
  }

  /// [text] with an invisible WORD JOINER (U+2060) between each two
  /// characters that are not spaces: no line breaks inside it but at a
  /// space (「Can't serve」, 「Wed, 12/23」). One longer than a line still
  /// breaks where it must.
  static String _keepWhole(String text) {
    final out = StringBuffer();
    String? previous;
    for (final c in text.characters) {
      if (previous != null && previous.trim().isNotEmpty && c.trim().isNotEmpty) out.write('\u2060');
      out.write(c);
      previous = c;
    }
    return out.toString();
  }

  /// A stretch one cannot serve, as 誰填了 says it: 1/2（六）, or
  /// 1/26（一）–1/28（三）; its reason only where people are picked and on
  /// 不能服事的日子.
  static String _offLabel(L10n l10n, Day from, Day to) {
    // The one-letter weekday (六, 土) where no two of the week's are alike;
    // else (S, T in English) the short one.
    final short = DateFormat.E();
    final weekday = short.dateSymbols.STANDALONENARROWWEEKDAYS.toSet().length == 7 ? DateFormat('ccccc') : short;
    String date(Day d) => l10n.planAskDayWeekday(DateFormat.Md().format(d.midnight), weekday.format(d.midnight));
    return from == to ? date(from) : '${date(from)}–${date(to)}';
  }

  /// 完成: what was changed here saved, then, with anyone to tell (put on
  /// or taken off here, now or before, and not told yet), 通知 N 位同工？
  /// Back either way; 通知 tells them behind it, a failure said where it
  /// went, with 重試. 先不要 tells nobody: they hear with a later 完成, or
  /// not. With none of the 同工 to tell, it asks nothing and goes, who
  /// oversees the days told behind it ([PlanDraft.finish]).
  /// Not saved (offline, or a day someone else changed meanwhile), it
  /// stays, everything still on it, and says why.
  Future<void> _finish() async {
    // A second tap while the page goes would go back from the one behind.
    final draft = _draft;
    if (draft == null || _leaving || ref.read(planDraftProvider).saving) return;
    final toasts = _toasts;
    final PlanFinish finish;
    try {
      finish = await draft.finish(_types);
    } catch (e) {
      _saveFailed(e);
      return;
    }
    if (!mounted) return;
    // Back pressed while saving: 完成 goes anyway, once asked.
    _leaveWhenSaved = false;
    final l10n = L10n.of(context);
    if (finish.people == 0) {
      unawaited(finish.tell());
      _leaving = true;
      context.pop();
      return;
    }
    final tell = await askChoice(
      context,
      title: l10n.planNotifyAsk(finish.people),
      yes: l10n.planNotifyNow,
      no: l10n.planNotNow,
    );
    // Tapped beside it: neither, so it stays, saved; 完成 asks again.
    if (!mounted || tell == null) return;
    void send() => unawaited(_toastTold(toasts, finish.tell, onRetry: send));
    _leaving = true;
    if (tell) send();
    context.pop();
  }

  /// Back pressed while saving for a date or 照片匯入: gone once saved,
  /// instead of opening it.
  bool _leaveWhenSaved = false;

  /// What waited here not saved: said, and back no longer waits for it.
  void _saveFailed(Object e) {
    _leaveWhenSaved = false;
    if (mounted) showToast(context, saveErrorText(L10n.of(context), e));
  }

  /// Leaving with changes not saved: asked first, 放棄變更 drops them.
  /// While they are being saved, nothing to drop: gone once they are
  /// (完成 goes then anyway).
  Future<void> _askToLeave() async {
    if (ref.read(planDraftProvider).saving) {
      _leaveWhenSaved = true;
      return;
    }
    if (!await confirmDiscard(context) || !mounted) return;
    _draft?.discard();
    context.pop();
  }

  /// What was changed here saved now, nobody told yet: before the day's
  /// own page or 照片匯入, which save at once, open on it. Back pressed
  /// meanwhile, gone instead.
  Future<bool> _saveFirst() async {
    final draft = _draft;
    if (draft == null) return mounted;
    if (ref.read(planDraftProvider).saving) return false;
    try {
      await draft.save();
    } catch (e) {
      _saveFailed(e);
      return false;
    }
    if (!mounted) return false;
    if (_leaveWhenSaved) {
      _leaveWhenSaved = false;
      context.pop();
      return false;
    }
    return true;
  }

  /// [day]'s own page, what was changed here saved first.
  Future<void> _openDay(Roster day) async {
    if (await _saveFirst() && mounted) unawaited(context.push('/rosters/${day.type}/${day.day.key}'));
  }

  /// Where toasts go, still there once this page is gone.
  BuildContext get _toasts => Navigator.of(context, rootNavigator: true).context;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    _still = MediaQuery.disableAnimationsOf(context);
    final today = ref.watch(todayProvider);
    final thisMonth = Day(today.year, today.month, 1);
    final settings = ref.watch(servicesProvider).value;
    final me = ref.watch(meProvider).value;
    final view = widget.readOnly;
    final mine = [
      for (final s in me?.rosterServices(settings?.services ?? const []) ?? const <Service>[])
        if (view || me!.arranges(s.id).any) s,
    ];
    final service = settings?.byId(_type);
    final arranges = view ? const Arranges.all() : ref.watch(arrangesProvider(_type));
    // Only to look at, it waits for nothing but the days.
    final ready = view || ref.watch(rosterEditingProvider(_type));
    // The others it switches to, read while it is open: switching shows
    // their table at once, not a blank page first.
    if (!view) {
      for (final s in mine) {
        ref.watch(rosterEditingProvider(s.id));
      }
    }
    final saved = ref.watch(savedRostersProvider).value;
    // Every service the page switches between, what waits watched so
    // 完成 knows whom it would tell.
    _types = view ? const {} : {_type, for (final s in mine) s.id};
    for (final type in _types) {
      ref.watch(plannedWaitingProvider(type));
    }
    if (!view) ref.watch(pendingMembersProvider);
    final unsaved = !view && ref.watch(planDraftProvider.select((d) => d.days.isNotEmpty));
    final saving = !view && ref.watch(planDraftProvider.select((d) => d.saving));

    // A read failed with nothing to show: said, with 重試, not an empty table.
    final failed = view
        ? [ref.watch(servicesProvider), ref.watch(savedRostersProvider)].any((v) => v.hasError && !v.hasValue)
        : ref.watch(rosterEditingErrorProvider(_type)) != null;

    Widget body;
    List<String> duties = const [];
    // The month shown, for 分享成圖片 to open at.
    var shown = thisMonth;
    if (failed) {
      body = ErrorRetry(
        message: l10n.loadFailed,
        onRetry: () => readEditingAgain(ref, type: _type),
      );
    } else if (service == null || saved == null || !ready || !arranges.any) {
      body = const SizedBox.shrink();
    } else {
      // Through next December, so all of next year can be arranged; and
      // the months gone by ‹ has read (planPastProvider), watched only for
      // what shows: not built again as the page slides in when they are
      // read with nothing to add.
      final past = ref.watch(
        planPastProvider(
          _type,
        ).select((p) => (rosters: p.rosters, from: p.from, earlier: p.ready && !p.loading ? p.earlier : null)),
      );
      final most = monthsThroughNextYear(thisMonth, today: today);
      final read = monthsThrough(past.from, thisMonth) - 1;
      final all = planMonths(
        service: service,
        saved: [...past.rosters, ...saved],
        today: today,
        month: past.from,
        months: read + most,
      );
      // A list or a table by the duties to arrange from today on.
      duties = planDuties(service, [for (final m in all) ...m.days.where((d) => !d.day.isBefore(today))], arranges);
      // Every day saved ahead, not only the month shown: the columns keep
      // their width from month to month.
      final ahead = [
        for (final r in saved)
          if (!r.isEvent && r.type == _type && !r.day.isBefore(today)) r,
      ];
      final earlier = past.earlier;
      if (duties.length > 1) {
        final months = [for (final m in all) m.month];
        final at = planMonthShown(all, _month, today: today);
        shown = at ?? thisMonth;
        List<Roster> daysOf(Day month) => [
          for (final m in all)
            if (m.month == month) ...m.days,
        ];
        // 和別週交換 reaches from today to two months after the one shown.
        final reach = addMonths(shown, 3);
        final swapDays = [
          for (final m in all)
            if (m.month.isBefore(reach)) ...m.days.where((d) => !d.day.isBefore(today)),
        ];
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _monthBar(l10n, months, at, earlier),
            Expanded(
              child: at == null
                  ? _monthTable(context, null, const [], const [], ahead, swapDays)
                  // ‹ › slide the month, and a swipe across a table that
                  // fits (PagerSwipe in _grid): back to a month gone by
                  // too, which is read once it settles (_showMonth), till
                  // then a spinner. Each month its own columns, a month gone
                  // by what it had, worked out for the month built: the one
                  // beside shows while it turns. Named over the table as
                  // the finger lets go.
                  : SwipePager<Day>(
                      key: ValueKey((_type, _pagerReset)),
                      page: at,
                      step: (month, by) =>
                          by < 0 ? planMonthBack(months, month, earlier: earlier) : planMonthStep(months, month, by),
                      onTurn: (month) => _turningTo.value = month == at ? null : month,
                      onChanged: (month) => unawaited(_showMonth(month)),
                      swipe: false,
                      builder: (context, month) {
                        if (!months.contains(month)) return const Center(child: CircularProgressIndicator.adaptive());
                        final days = daysOf(month);
                        return _monthTable(
                          context,
                          month,
                          days,
                          planMonthDuties(service, days, arranges, today: today),
                          // A month gone by's names too, as wide as they need.
                          [...ahead, ...days.where((d) => d.day.isBefore(today))],
                          swapDays,
                        );
                      },
                    ),
            ),
          ],
        );
      } else {
        body = _list(context, all, today, thisMonth, most, duties, ahead, earlier);
      }
    }

    return PopScope(
      // Changed and not saved: asked before going.
      canPop: !unsaved || _leaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_askToLeave());
      },
      // White, as a table is: the empty cells' dashes show on it.
      child: Scaffold(
        backgroundColor: c.surface,
        appBar: AppBar(
          backgroundColor: c.surface,
          // One duty: named here, in place of a column's name.
          title: Text(switch (duties) {
            _ when view => l10n.tabRosters,
            [final one] => l10n.planWeeksTitleOne(one),
            _ => l10n.planWeeksTitle,
          }),
          actions: view
              ? [
                  if (service != null)
                    IconButton(
                      tooltip: l10n.rosterShareImage,
                      icon: const Icon(Symbols.ios_share_rounded),
                      onPressed: () => showRosterImage(context, serviceType: _type, month: shown, everyDuty: true),
                    ),
                ]
              : savingActions([
                  if (service != null && arranges.any) _menu(l10n, thisMonth, shown),
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.5,
                    child: TextButton(
                      onPressed: saving ? null : _finish,
                      child: Text(l10n.done),
                    ),
                  ),
                ]),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (mine.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.s),
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [for (final s in mine) ButtonSegment(value: s.id, label: Text(s.name, maxLines: 1))],
                  selected: {_type},
                  onSelectionChanged: (v) {
                    _turningTo.value = null;
                    // The month looked at stays (_month): the other's table
                    // opens at it when it has days then.
                    setState(() {
                      _type = v.first;
                      _months = _monthsAtATime;
                    });
                  },
                ),
              ),
            Expanded(
              child: Listener(
                onPointerDown: _onPointer,
                onPointerMove: _onPointer,
                onPointerUp: _onPointer,
                onPointerCancel: _onPointer,
                child: body,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The one duty's days down the months: as many as fill the screen twice
  /// over at first, more joining on as its end nears.
  Widget _list(
    BuildContext context,
    List<PlanMonth> all,
    Day today,
    Day thisMonth,
    int most,
    List<String> duties,
    List<Roster> ahead,
    Day? earlier,
  ) {
    // From the month it opens at, or one gone by 顯示上個月 went back to;
    // not one ahead another service's table was at.
    final gone = _month != null && _month!.isBefore(thisMonth) ? _month : null;
    final start = planMonthShown(all, gone, today: today) ?? thisMonth;
    List<PlanMonth> through(int count) => [
      for (final m in all)
        if (!m.month.isBefore(start) && m.month.isBefore(addMonths(thisMonth, count))) m,
    ];
    var months = through(_months);
    // Opening, enough months to fill the screen twice over: fewer, and
    // the first layout joins more on, building the table again while
    // the page still slides in.
    final fill = MediaQuery.sizeOf(context).height * 2;
    double tall(List<PlanMonth> ms) =>
        ms.length * _monthHeight(context) + ms.fold(0, (n, m) => n + m.days.length) * _rowHeight(context);
    while (_months < most && tall(months) < fill) {
      _months = math.min(most, _months + _monthsAtATime);
      months = through(_months);
    }
    _room = math.max(0, most - _months);
    _joined = false;
    final back = planMonthBack([for (final m in all) m.month], start, earlier: earlier);
    return _table(context, months, duties, ahead, onEarlier: back == null ? null : () => unawaited(_showMonth(back)));
  }

  /// Who is on [role] on [day] but marked it as a day they cannot serve
  /// (#91), by name.
  Set<String> _unavailableNames(Roster day, String role, Map<String, UnavailableDays> everyone) {
    final duty = day.duties.where((d) => d.role == role).firstOrNull;
    if (duty == null || everyone.isEmpty) return const {};
    final unavailable = unavailableOn(day, everyone);
    return {
      for (final name in duty.people)
        if (unavailable.containsKey(duty.uids[name])) name,
    };
  }

  /// Widths measured, by text and look: the names barely change between
  /// builds, and a build may come with every move of a held cell.
  final _measured = <(String, TextStyle, double, int), double>{};

  /// How wide each column is at least, the same for all: the widest of
  /// [heads] (the duties' names, on two lines as the head draws them; a
  /// month's dates have none), and of the people on [duties] on [days] as
  /// [_People] draws them ([_twoNames]) on [lines] lines, leaving out the
  /// longest tenth of those: they take more lines instead (a day a row, are
  /// cut short). Each breaks only at a space, a word kept whole. Measured in the
  /// language shown, so short names (李美玉) fit more columns than long ones
  /// (Christopher Lee); no column is wider than [_widest], nor narrower
  /// than [least].
  double _columnWidth(
    BuildContext context, {
    required Iterable<String> heads,
    required Set<String> duties,
    required Iterable<Roster> days,
    int lines = 1,
    double least = _narrowest,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    final dutyStyle = AppText.footnote.copyWith(fontWeight: FontWeight.w600);
    const nameStyle = AppText.subheadline;
    final ruler = _Ruler(context);
    // As the cells break them: at a space, each word whole.
    double measure(String text, TextStyle style, int lines) =>
        _measured[(text, style, scaler.scale(14), lines)] ??= ruler.narrowest(text, style, lines: lines).ceilToDouble();

    var widest = 0.0;
    for (final head in heads) {
      widest = math.max(widest, measure(head, dutyStyle, 2));
    }
    // The names alone: a [_Count] after one makes do in its own cell
    // ([_DutyCell.counts]), widening no column.
    final names = <double>[
      for (final day in days)
        for (final d in day.duties)
          if (duties.contains(d.role))
            for (final name in _twoNames(d.people).shown) measure(name, nameStyle, lines),
    ]..sort();
    // As wide as most of them: the longest tenth are cut short rather than
    // every column widened for them.
    if (names.isNotEmpty) widest = math.max(widest, names[names.length - 1 - names.length ~/ 10]);
    ruler.dispose();
    if (_measured.length > 2000) _measured.clear();
    // As the cells pad, with a pixel to spare.
    // The dates fit their line however large the text, past [_widest] too.
    final low = math.max(least, _narrowest);
    return (widest + Space.s * 2 + 1).clamp(low, math.max(low, _widest));
  }

  /// A day's row: two lines of names; a day's number and two lines under
  /// it.
  static double _rowHeight(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context);
    return [
      Space.minTap(Theme.of(context).platform) + Space.s,
      scale.scale(15) * 1.3 * 2 + Space.m,
      _DateCell.heightAt(scale),
    ].reduce(math.max);
  }

  /// A month's name's row.
  static double _monthHeight(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(17) * 1.3 + Space.m + Space.s;

  /// The table: the duties' names stay at the top and the dates at the
  /// start, the rest scrolls both ways; each month starts under its name.
  /// Only the cells on screen are built, however many months there are.
  /// [onEarlier]: 顯示上個月 over it, to the month gone by before, as the
  /// 服事表 tab's 之前的服事表.
  Widget _table(
    BuildContext context,
    List<PlanMonth> months,
    List<String> duties,
    List<Roster> everyArranged, {
    VoidCallback? onEarlier,
  }) {
    final c = AppColors.of(context);
    final scale = MediaQuery.textScalerOf(context);
    final today = ref.watch(todayProvider);
    final rowHeight = _rowHeight(context);
    final monthHeight = _monthHeight(context);
    final line = BorderSide(color: c.separator, width: 0.5);

    final everyone = widget.readOnly
        ? const <String, UnavailableDays>{}
        : ref.watch(unavailableDaysProvider).value ?? const <String, UnavailableDays>{};
    final me = ref.watch(uidProvider);
    final days = [for (final m in months) ...m.days];
    // Those a held cell or 和別週交換 may go to: none gone by.
    final laid = _laid[null] ??= _Laid();
    final shown = laid.shown = [
      for (final d in days)
        if (!d.day.isBefore(today)) d,
    ];
    // Their names grey, as the days.
    final gone = {
      for (final m in months)
        if (m.days.every((d) => d.day.isBefore(today))) m.month,
    };
    // A month's name (its first day) or a day, under the duties' names.
    final rows = <Object>[
      for (final m in months) ...[m.month, ...m.days],
    ];
    final named = duties.length > 1;
    // The duties' names' row, over the months.
    final head = named ? 1 : 0;
    final namesHeight = laid.pinnedTop = named ? scale.scale(13) * 1.3 * 2 + Space.s * 2 : 0;
    final dateWidth = laid.pinnedStart = _DateCell.widthFor(context, days);
    laid.liftAxis = Axis.vertical;
    final columnWidth = _columnWidth(context, heads: duties, duties: duties.toSet(), days: everyArranged);

    Widget cellAt(TableVicinity at) {
      final role = at.column == 0 ? null : duties[at.column - 1];
      if (named && at.row == 0) {
        return DecoratedBox(
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(bottom: line),
          ),
          child: role == null
              ? const SizedBox.expand()
              : Container(
                  padding: const EdgeInsets.symmetric(horizontal: Space.s),
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    role,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.footnote.copyWith(color: c.secondaryLabel, fontWeight: FontWeight.w600),
                  ),
                ),
        );
      }
      switch (rows[at.row - head]) {
        case final Day month:
          if (role != null) return const SizedBox.shrink();
          // Across the row from the dates, over the duties' empty cells.
          return ColoredBox(
            color: c.surface,
            child: OverflowBox(
              minWidth: 0,
              maxWidth: double.infinity,
              minHeight: 0,
              alignment: AlignmentDirectional.bottomStart,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(Space.m, 0, Space.m, Space.s),
                child: Semantics(
                  header: true,
                  child: Text(
                    DateFormat.yMMMM().format(month.midnight),
                    style: AppText.headline.copyWith(color: gone.contains(month) ? c.secondaryLabel : null),
                  ),
                ),
              ),
            ),
          );
        case final Roster day when role == null:
          // Over the cells scrolled under it, with its own ink.
          return Material(
            color: c.surface,
            child: _DateCell(
              roster: day,
              today: today,
              border: line,
              onTap: () => _openDay(day),
            ),
          );
        case final Roster day when day.noService:
          // 沒有聚會 across the row, from the first duty's cell, on the
          // table's own white: the cells after it paint nothing over it.
          // Nothing to pick or drop on; tapping opens the day, where it is
          // undone.
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _openDay(day),
            child: DecoratedBox(
              decoration: BoxDecoration(border: Border(bottom: line)),
              child: role != duties.first
                  ? const SizedBox.expand()
                  : Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Space.s),
                        child: Text(
                          noServiceLine(L10n.of(context), day.offReason),
                          softWrap: false,
                          overflow: TextOverflow.visible,
                          style: AppText.subheadline.copyWith(color: c.secondaryLabel),
                        ),
                      ),
                    ),
            ),
          );
        case final Roster day when widget.readOnly || day.day.isBefore(today):
          return _ViewCell(roster: day, role: role!, today: today, border: line, me: me);
        case final Roster day:
          return _DutyCell(
            key: _keyOf(day, role!),
            roster: day,
            role: role,
            today: today,
            border: line,
            looks: _looks,
            fade: _faded,
            nameKey: (name) => _nameKeyOf(day, role, name),
            // While someone is held, only the days they can go to stay.
            faded: () {
              final lift = _lift ?? _lastLift;
              return lift != null && (lift.role != role || !canSwapPersonTo(role, lift.from, lift.person, day));
            },
            lit: () {
              final lift = _lift;
              return lift?.to?.id == day.id && lift?.role == role || _flash.contains(_cellId(day, role));
            },
            unavailable: _unavailableNames(day, role, everyone),
            counts: _countsOn(day, role),
            onTap: (duty) => pickPeople(context, ref, day, duty, via: RosterVia.plan, swapDays: shown),
            onLift: (cell, d) => _liftStart(null, cell, day, role, d),
            alone: duties.length == 1,
            onSwap: shown.any((d) => canSwapDuty(role, day, d))
                ? (duty) => pickDayToSwap(context, ref, day, duty, shown, via: RosterVia.plan)
                : null,
          );
        default:
          throw StateError('A row is a month or a day.');
      }
    }

    final table = LayoutBuilder(
      builder: (context, box) {
        // All the duties when they fit; when not, the last one shown is
        // cut short of half, so the table says it goes on sideways.
        final room = box.maxWidth - dateWidth;
        final fits = duties.isNotEmpty && room / duties.length >= columnWidth;
        final whole = (room / columnWidth - _peek).floor().clamp(1, math.max(1, duties.length));
        final cellWidth = duties.isEmpty ? 0.0 : (fits ? room / duties.length : room / (whole + _peek));
        final table = NotificationListener<Notification>(
          onNotification: _nearEnd,
          // Unclipped within, a month's name runs on past the dates; the
          // dates and the duties' names cover what scrolls under them.
          child: ClipRect(
            child: TableView.builder(
              key: PageStorageKey('plan-$_type'),
              verticalDetails: ScrollableDetails.vertical(controller: _rows),
              horizontalDetails: ScrollableDetails.horizontal(controller: _cells),
              clipBehavior: Clip.none,
              // Built as they scroll in, a row ahead: opening builds little
              // more than shows (the default 250 takes half again as long
              // to open), and a screen reader still reaches the next row.
              // scrollCacheExtent, which it points to, is not in 0.5.5 yet.
              // ignore: deprecated_member_use
              cacheExtent: rowHeight,
              pinnedRowCount: head,
              pinnedColumnCount: 1,
              rowCount: rows.length + head,
              columnCount: duties.length + 1,
              rowBuilder: (i) {
                final row = i - head;
                return TableSpan(
                  extent: FixedTableSpanExtent(switch (row) {
                    < 0 => namesHeight,
                    _ when rows[row] is Day => monthHeight,
                    _ => rowHeight,
                  }),
                  padding: row == rows.length - 1 ? const TableSpanPadding(trailing: Space.xl) : null,
                );
              },
              columnBuilder: (i) => TableSpan(extent: FixedTableSpanExtent(i == 0 ? dateWidth : cellWidth)),
              cellBuilder: (context, at) => TableViewCell(child: cellAt(at)),
            ),
          ),
        );
        // The cut column fades out at the edge while there is more that way.
        return _edgeFade(context, table, cells: _cells, cut: !fits && duties.isNotEmpty);
      },
    );
    if (onEarlier == null) return table;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(Space.xs, 0, Space.m, Space.xs),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: onEarlier,
              icon: const Icon(Symbols.keyboard_arrow_up_rounded),
              label: Text(L10n.of(context).planShowPreviousMonth),
            ),
          ),
        ),
        Expanded(child: table),
      ],
    );
  }

  /// ‹ 2026年12月 ›, as 分享成圖片 has it: the months with days of [months],
  /// [at] shown; before the first, [earlier], the month gone by before
  /// them with a roster; nothing after the last.
  Widget _monthBar(L10n l10n, List<Day> months, Day? shown, Day? earlier) => ValueListenableBuilder(
    valueListenable: _turningTo,
    builder: (context, turningTo, _) {
      final at = turningTo ?? shown;
      final prev = at == null ? null : planMonthBack(months, at, earlier: earlier);
      final next = at == null ? null : planMonthStep(months, at, 1);
      return _monthRow(l10n, at, prev, next);
    },
  );

  Widget _monthRow(L10n l10n, Day? at, Day? prev, Day? next) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: l10n.calPrevMonth,
          icon: const Icon(Symbols.chevron_left_rounded),
          onPressed: prev == null || _going != null ? null : () => unawaited(_showMonth(prev)),
        ),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 160),
            child: Text(
              switch (_going ?? at) {
                null => '',
                final month => DateFormat.yMMMM().format(month.midnight),
              },
              textAlign: TextAlign.center,
              maxLines: 1,
              style: AppText.headline,
            ),
          ),
        ),
        IconButton(
          tooltip: l10n.calNextMonth,
          icon: const Icon(Symbols.chevron_right_rounded),
          onPressed: next == null || _going != null ? null : () => unawaited(_showMonth(next)),
        ),
      ],
    );
  }

  /// [month] shown, from its first day: one gone by not read yet is read
  /// first, named over the table meanwhile. A swipe has already turned to
  /// it, a spinner till it is read; ‹ slides once it is. Not read, the
  /// months go back to where they were.
  Future<void> _showMonth(Day month) async {
    _turningTo.value = null;
    final past = planPastProvider(_type);
    if (month.isBefore(ref.read(past).from)) {
      setState(() => _going = month);
      try {
        await ref.read(past.notifier).showEarlier(month);
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _going = null;
          _pagerReset++;
        });
        showToast(context, L10n.of(context).loadFailed);
        return;
      }
      if (!mounted) return;
    }
    setState(() {
      _going = null;
      _month = month;
    });
    if (_cells.hasClients) _cells.jumpTo(0);
  }

  /// [month]'s table (null: none to show) with its own scrolls.
  Widget _monthTable(
    BuildContext context,
    Day? month,
    List<Roster> days,
    List<String> duties,
    List<Roster> everyArranged,
    List<Roster> swapDays,
  ) => _MonthScrolls(
    builder: (context, scrolls) => _grid(context, scrolls, days, duties, everyArranged, swapDays, month),
  );

  /// A month of the table, the fewer of its days and duties across
  /// ([planDutyRows]): a duty a row, its name at the start and the dates at
  /// the top, or a day a row, its date at the start and the duties' names at
  /// the top. The rest scrolls both ways when it does not fit; when what is
  /// across fits, a swipe changes the month. [swapDays], those 和別週交換
  /// offers.
  Widget _grid(
    BuildContext context,
    _MonthScrollsState scrolls,
    List<Roster> days,
    List<String> duties,
    List<Roster> everyArranged,
    List<Roster> swapDays,
    Day? month,
  ) {
    final c = AppColors.of(context);
    final today = ref.watch(todayProvider);
    final line = BorderSide(color: c.separator, width: 0.5);
    final everyone = widget.readOnly
        ? const <String, UnavailableDays>{}
        : ref.watch(unavailableDaysProvider).value ?? const <String, UnavailableDays>{};
    final me = ref.watch(uidProvider);
    final platform = Theme.of(context).platform;
    // This month's own, not the one beside it while it turns.
    final laid = _laid[month] ??= _Laid();
    laid.shown = [
      for (final d in days)
        if (!d.day.isBefore(today)) d,
    ];
    final byDuty = planDutyRows(duties: duties.length, days: days.length);
    // Turned the other way: the rows are other things, from the top.
    if (scrolls.byDuty != null && scrolls.byDuty != byDuty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scrolls.rows.hasClients) scrolls.rows.jumpTo(0);
      });
    }
    scrolls.byDuty = byDuty;
    laid.liftAxis = byDuty ? Axis.horizontal : Axis.vertical;

    final ruler = _Ruler(context);
    final dateWidth = _DayHead.widthFor(ruler, days);
    // Four characters of a duty's name a line at least, and its longest
    // word whole (賛美リード, Offering); longer names on more lines, broken
    // at their spaces.
    final startWidth = laid.pinnedStart = byDuty
        ? math.min(
            _widest,
            [
              _namesWidth,
              for (final name in ['服事項目', ...duties])
                ruler.narrowest(name, _dutyNameStyle, lines: name.length) + Space.s + Space.xs,
            ].reduce(math.max).ceilToDouble(),
          )
        : dateWidth;
    final wanted = _columnWidth(
      context,
      heads: byDuty ? const [] : duties,
      duties: duties.toSet(),
      days: everyArranged,
      lines: 2,
      least: byDuty ? dateWidth : _narrowest,
    );
    ruler.dispose();
    final across = byDuty ? days.length : duties.length;
    final down = byDuty ? duties.length : days.length;
    // Laid out once, the heights measured at the columns' width.
    return LayoutBuilder(
      builder: (context, box) {
        final cols = planColumns(room: box.maxWidth - startWidth, wanted: wanted, count: across, peek: _peek);
        final cellWidth = cols.width;
        final ruler = _Ruler(context);
        final padding = _cellPadding(top: !byDuty, lines: 2);
        final nameWidth = cellWidth - padding.horizontal;
        // Each name as it is drawn, broken at its spaces to fit, by its
        // look; and each duty's name, at the start of its row or the top of
        // its column.
        final wrapped = <(String, bool, bool), String>{};
        // The one looking, in bold (表格): it may wrap sooner.
        bool bold(Roster day, Duty duty, String name) =>
            widget.readOnly && me != null && !day.day.isBefore(today) && duty.uids[name] == me;
        // On more duties that day, a day to arrange: a [_Count] after the
        // name, in the cell's end padding as far as it goes; the name has
        // the rest, cut short past it ([_People.spare]).
        final countRoom = nameWidth + _Count.spare - _Count.widthAt(MediaQuery.textScalerOf(context));
        bool counted(Roster day, String role, String name) =>
            !widget.readOnly && !day.day.isBefore(today) && _countsOn(day, role).containsKey(name);
        TextStyle look(bool bold) =>
            bold ? AppText.subheadline.copyWith(fontWeight: FontWeight.w700) : AppText.subheadline;
        String shownName(String name, bool bold, bool counted) =>
            wrapped[(name, bold, counted)] ??= ruler.wrap(name, look(bold), counted ? countRoom : nameWidth);
        final dutyNames = {
          for (final role in duties)
            role: byDuty
                ? ruler.wrap(role, _dutyNameStyle, startWidth - Space.s - Space.xs)
                : ruler.wrap(role, _headStyle, cellWidth - Space.s * 2),
        };
        // How tall who is on [role] that day is, as [_People] draws them:
        // each name, the space between them, the count, the cell's padding.
        double people(Roster day, String role) {
          final duty = day.duties.where((d) => d.role == role).firstOrNull;
          // 沒有聚會 runs on over its row, or is one block down its column:
          // no row taller for it.
          if (day.noService) return 0;
          if (duty == null) return 0;
          final (:shown, :more) = _twoNames(duty.people);
          // The line under the cell is inside it too.
          var h = padding.vertical + line.width + _nameGap * (shown.length - 1);
          for (final name in shown) {
            final b = bold(day, duty, name);
            final k = counted(day, role, name);
            final shownAs = shownName(name, b, k);
            h += k
                ? ruler.size(shownAs, look(b), maxWidth: countRoom, maxLines: _lineCount(shownAs)).height
                : ruler.size(shownAs, look(b), maxWidth: nameWidth).height;
          }
          if (more > 0) h += ruler.size('+$more', AppText.subheadline).height;
          return h;
        }

        final least = Space.minTap(platform) + Space.s;
        final headHeight = laid.pinnedTop = byDuty
            ? _DayHead.heightFor(ruler, days, cellWidth)
            : (duties
                          .map((r) => ruler.size(dutyNames[r]!, _headStyle, maxWidth: cellWidth - Space.s * 2).height)
                          .fold(0.0, math.max) +
                      Space.s * 2 +
                      1)
                  .ceilToDouble();
        // Each row as tall as its tallest cell, or what starts it.
        final rowHeights = byDuty
            ? [
                for (final role in duties)
                  [
                    least,
                    ruler.size(dutyNames[role]!, _dutyNameStyle, maxWidth: startWidth - Space.s - Space.xs).height +
                        Space.m,
                    for (final day in days) people(day, role),
                  ].reduce(math.max).ceilToDouble(),
              ]
            : [
                for (final day in days)
                  [
                    least,
                    _DayHead.heightFor(ruler, [day], dateWidth),
                    for (final role in duties) people(day, role),
                  ].reduce(math.max).ceilToDouble(),
              ];
        ruler.dispose();
        String Function(String) shownOn(Roster day, String role) {
          final duty = day.duties.where((d) => d.role == role).firstOrNull;
          return (name) => wrapped[(name, duty != null && bold(day, duty, name), counted(day, role, name))] ?? name;
        }

        Widget cellAt(TableVicinity at) {
          if (at.row == 0 && at.column == 0) {
            return DecoratedBox(
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(bottom: line),
              ),
            );
          }
          if (at.row == 0 && byDuty || at.column == 0 && !byDuty) {
            final day = days[(byDuty ? at.column : at.row) - 1];
            // Over the cells scrolled under it, with its own ink.
            return Material(
              color: c.surface,
              child: _DayHead(roster: day, today: today, border: line, onTap: () => _openDay(day)),
            );
          }
          if (at.row == 0) {
            return Container(
              padding: const EdgeInsets.all(Space.s),
              alignment: AlignmentDirectional.topStart,
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(bottom: line),
              ),
              child: Text(dutyNames[duties[at.column - 1]]!, style: _headStyle.copyWith(color: c.secondaryLabel)),
            );
          }
          if (at.column == 0) {
            return Container(
              padding: const EdgeInsetsDirectional.only(start: Space.s, end: Space.xs),
              alignment: AlignmentDirectional.centerStart,
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(bottom: line),
              ),
              child: Text(dutyNames[duties[at.row - 1]]!, style: _dutyNameStyle.copyWith(color: c.secondaryLabel)),
            );
          }
          final (day, role) = byDuty
              ? (days[at.column - 1], duties[at.row - 1])
              : (days[at.row - 1], duties[at.column - 1]);
          if (day.noService) {
            // A day a row: 沒有聚會 and why in the day's first cell, at its
            // top, running on over the rest of its row. (A day a column is
            // one block, merged in [cellBuilder].) Nothing to pick or drop
            // on; tapping opens the day, where it is undone.
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openDay(day),
              child: Container(
                padding: padding,
                alignment: AlignmentDirectional.topStart,
                decoration: BoxDecoration(border: Border(bottom: line)),
                child: role != duties.first
                    ? null
                    : Text(
                        noServiceLine(L10n.of(context), day.offReason),
                        softWrap: false,
                        overflow: TextOverflow.visible,
                        style: _noServiceStyle.copyWith(color: c.secondaryLabel),
                      ),
              ),
            );
          }
          if (widget.readOnly || day.day.isBefore(today)) {
            return _ViewCell(
              roster: day,
              role: role,
              today: today,
              border: line,
              me: me,
              lines: 2,
              top: !byDuty,
              shownAs: shownOn(day, role),
            );
          }
          return _DutyCell(
            key: _keyOf(day, role),
            roster: day,
            role: role,
            today: today,
            border: line,
            looks: _looks,
            fade: _faded,
            lines: 2,
            top: !byDuty,
            shownAs: shownOn(day, role),
            nameKey: (name) => _nameKeyOf(day, role, name),
            // While someone is held, only the days of their duty they can
            // go to stay.
            faded: () {
              final lift = _lift ?? _lastLift;
              return lift != null && (lift.role != role || !canSwapPersonTo(role, lift.from, lift.person, day));
            },
            lit: () {
              final lift = _lift;
              return lift?.to?.id == day.id && lift?.role == role || _flash.contains(_cellId(day, role));
            },
            unavailable: _unavailableNames(day, role, everyone),
            counts: _countsOn(day, role),
            onTap: (duty) => pickPeople(context, ref, day, duty, via: RosterVia.plan, swapDays: swapDays),
            onLift: (cell, d) => _liftStart(month, cell, day, role, d),
            alone: false,
            onSwap: swapDays.any((d) => canSwapDuty(role, day, d))
                ? (duty) => pickDayToSwap(context, ref, day, duty, swapDays, via: RosterVia.plan)
                : null,
          );
        }

        Widget table = ClipRect(
          child: TableView.builder(
            // Each month's scroll kept for it.
            key: PageStorageKey('plan-$_type-$month'),
            verticalDetails: ScrollableDetails.vertical(controller: scrolls.rows),
            // All across fit: nothing to scroll sideways, and a swipe
            // changes the month instead.
            horizontalDetails: ScrollableDetails.horizontal(
              controller: scrolls.cells,
              physics: cols.fits ? const NeverScrollableScrollPhysics() : null,
            ),
            // A row ahead built, for a screen reader to reach.
            // ignore: deprecated_member_use
            cacheExtent: least,
            pinnedRowCount: 1,
            pinnedColumnCount: 1,
            rowCount: down + 1,
            columnCount: across + 1,
            rowBuilder: (i) => TableSpan(
              extent: FixedTableSpanExtent(i == 0 ? headHeight : rowHeights[i - 1]),
              padding: i == down ? const TableSpanPadding(trailing: Space.xl) : null,
            ),
            columnBuilder: (i) => TableSpan(extent: FixedTableSpanExtent(i == 0 ? startWidth : cellWidth)),
            cellBuilder: (context, at) => switch (byDuty && at.row > 0 && at.column > 0 ? days[at.column - 1] : null) {
              // A day a column with no meeting: one block from its first
              // duty's row to its last, its rows no taller for it.
              final day? when day.noService => TableViewCell(
                rowMergeStart: 1,
                rowMergeSpan: down,
                child: NoServiceBlock(reason: day.offReason ?? '', onTap: () => _openDay(day)),
              ),
              _ => TableViewCell(child: cellAt(at)),
            },
          ),
        );
        if (cols.fits && month != null) table = PagerSwipe(child: table);
        return _edgeFade(context, table, cells: scrolls.cells, cut: !cols.fits);
      },
    );
  }

  /// [table] with its last column fading out at the edge while it is [cut]
  /// and there is more that way. Always in a Stack, the fade clear when
  /// they all fit: switching to a table that fits would otherwise move the
  /// table, building a second one while the first still holds the scroll,
  /// and the fade reading it then failed (a grey strip down the edge in
  /// release).
  Widget _edgeFade(BuildContext context, Widget table, {required ScrollController cells, required bool cut}) {
    final c = AppColors.of(context);
    return Stack(
      children: [
        table,
        PositionedDirectional(
          top: 0,
          bottom: 0,
          end: 0,
          width: Space.l,
          child: IgnorePointer(
            child: ListenableBuilder(
              listenable: cells,
              builder: (context, _) => AnimatedOpacity(
                opacity: switch (cells.positions.toList()) {
                  _ when !cut => 0,
                  [final ScrollPosition at] when at.hasContentDimensions => at.extentAfter > 1 ? 1 : 0,
                  _ => 1,
                },
                // Gone at once on a table that fits, not fading out over it.
                duration: cut ? const Duration(milliseconds: 150) : Duration.zero,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.centerStart,
                      end: AlignmentDirectional.centerEnd,
                      colors: [c.surface.withValues(alpha: 0), c.surface],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Near the table's end, the next months join on, through the same month
  /// next year.
  bool _nearEnd(Notification n) {
    final metrics = switch (n) {
      ScrollUpdateNotification(:final metrics) || ScrollMetricsNotification(:final metrics) => metrics,
      _ => null,
    };
    if (metrics == null || metrics.axis != Axis.vertical || _room == 0 || _joined) return false;
    if (metrics.extentAfter < metrics.viewportDimension) {
      _joined = true;
      setState(() => _months += math.min(_monthsAtATime, _room));
    }
    return false;
  }
}

/// Two lines of a date: both of two, or past two the first and how many
/// more on the second: a second name and a count do not fit one line of a
/// narrow column.
({List<T> shown, int more}) _twoOrCount<T>(List<T> all) =>
    all.length <= 2 ? (shown: all, more: 0) : (shown: [all.first], more: all.length - 1);

/// Under a date in the table, a day with a 每週主題: the theme first,
/// plain; alone, on up to two lines; with tags, one, and the tags the
/// next: the first in its color, and how many more. [tag] draws one.
List<Widget> _themeLines(
  BuildContext context,
  String theme,
  List<EventTag> tags,
  Widget Function(EventTag) tag,
) {
  final style = AppText.caption;
  if (tags.isEmpty) return [DayTheme(theme, style: style, maxLines: 2)];
  return [
    DayTheme(theme, style: style),
    if (tags.length == 1)
      tag(tags.single)
    else
      Row(
        children: [
          Flexible(child: tag(tags.first)),
          Text(
            ' +${tags.length - 1}',
            maxLines: 1,
            style: style.copyWith(fontWeight: FontWeight.w600, color: AppColors.of(context).secondaryLabel),
          ),
        ],
      ),
  ];
}

/// Who a cell names: everyone up to two, past two the first two and how
/// many more. A drag moves one person, so a cell shows two to hold.
({List<String> shown, int more}) _twoNames(List<String> all) =>
    all.length <= 2 ? (shown: all, more: 0) : (shown: all.take(2).toList(), more: all.length - 2);

/// A duty's name over its column along a day's row.
final _headStyle = AppText.footnote.copyWith(fontWeight: FontWeight.w600);

/// A day at the start of its row, as a calendar has it under its month:
/// the day's number, then its weekday or its 特別活動, each a line in its
/// color, as many as [_twoOrCount] says. Tapping it opens the day, where
/// they are in full.
class _DateCell extends StatelessWidget {
  static const dayStyle = AppText.title3;
  static const weekdayStyle = AppText.caption;
  static final eventStyle = AppText.caption.copyWith(fontWeight: FontWeight.w600);

  /// Measured for how much of a 特別活動's name a line shows: most are
  /// four characters or so, the rest are cut short.
  static const eventRuler = '特別活動';

  /// The same for every day, however long their 特別活動: the room is the
  /// duties'. Wide enough for the day's number, the weekdays of [days] and
  /// [eventRuler], up to 140 at the largest text.
  static double widthFor(BuildContext context, Iterable<Roster> days) {
    final base = DefaultTextStyle.of(context).style;
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    double widthOf(String text, TextStyle style) {
      painter
        ..text = TextSpan(text: text, style: base.merge(style))
        ..layout();
      return painter.width;
    }

    final labels = <(String, TextStyle)>{
      ('30', dayStyle),
      (eventRuler, eventStyle),
      for (final day in days) (DateFormat.E().format(day.day.midnight), weekdayStyle),
    };
    var widest = 0.0;
    for (final (text, style) in labels) {
      widest = math.max(widest, widthOf(text, style));
    }
    painter.dispose();
    return math.min(140, (Space.m + widest + Space.xs).ceilToDouble());
  }

  /// The day's number is set tighter than [dayStyle]'s own.
  static const dayHeight = 1.1;

  /// How tall the day's number and two lines under it are, at [scale], with
  /// the row's line under them.
  static double heightAt(TextScaler scale) =>
      scale.scale(dayStyle.fontSize!) * dayHeight + scale.scale(eventStyle.fontSize!) * eventStyle.height! * 2 + 1;

  const _DateCell({
    required this.roster,
    required this.today,
    required this.border,
    required this.onTap,
  });

  final Roster roster;
  final Day today;
  final BorderSide border;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final day = roster.day;
    final events = roster.events.tags;
    final theme = roster.events.theme;
    Text event(EventTag tag, {int lines = 1}) => Text(
      tag.name,
      maxLines: lines,
      overflow: TextOverflow.ellipsis,
      style: eventStyle.copyWith(color: EventColors.of(context, tag.color ?? 0).fg),
    );
    return Semantics(
      button: true,
      label: l10n.planOpenDay(dayLabel(l10n, day, today)),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsetsDirectional.only(start: Space.m),
          padding: const EdgeInsetsDirectional.only(end: Space.xs),
          decoration: BoxDecoration(border: Border(bottom: border)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${day.day}',
                maxLines: 1,
                style: dayStyle.copyWith(
                  color: roster.noService || day.isBefore(today)
                      ? c.secondaryLabel
                      : day == today
                      ? c.accent
                      : c.label,
                  height: dayHeight,
                ),
              ),
              if (theme != null)
                ..._themeLines(context, theme, events, event)
              else if (events.isEmpty)
                Text(
                  DateFormat.E().format(day.midnight),
                  maxLines: 1,
                  style: weekdayStyle.copyWith(color: c.secondaryLabel),
                )
              else if (_twoOrCount(events) case (:final shown, :final more)) ...[
                // One alone may take both lines.
                for (final tag in shown) event(tag, lines: shown.length == 1 ? 2 : 1),
                if (more > 0) Text('+$more', maxLines: 1, style: eventStyle.copyWith(color: c.secondaryLabel)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Between two people in a month's cell.
const _nameGap = 6.0;

/// How many lines [text] is, at its breaks.
int _lineCount(String text) => '\n'.allMatches(text).length + 1;

/// Who of [day]'s [role] is on two duties or more at it ([dutiesAtOnce]):
/// name → how many.
Map<String, int> _countsOn(Roster day, String role) {
  final duty = day.duties.where((d) => d.role == role).firstOrNull;
  if (duty == null || duty.people.isEmpty) return const {};
  final at = dutiesAtOnce(day);
  if (at.isEmpty) return const {};
  return {
    for (final name in duty.people) name: ?at[duty.uids[name]],
  };
}

/// How many duties someone has at the day's 聚會, two or more ([_countsOn]):
/// a small grey circle right after their name, [_Count.gap] from it. Only
/// on 安排服事, and nothing is held back for it.
class _Count extends StatelessWidget {
  const _Count(this.count);

  final int count;

  static const gap = 3.0;

  /// How much of the cell's end padding it may take: a name with it fits
  /// a column as wide as the names alone ([_columnWidth]) more often.
  static const spare = Space.s;

  /// As wide and tall as it is at [scaler], one digit in it.
  static double sizeAt(TextScaler scaler) => math.max(16, scaler.scale(11) * 16 / 11);

  /// What it takes beside a name, [gap] with it.
  static double widthAt(TextScaler scaler) => gap + sizeAt(scaler);

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final size = sizeAt(MediaQuery.textScalerOf(context));
    return Container(
      constraints: BoxConstraints(minWidth: size, minHeight: size, maxHeight: size),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(size / 2)),
      child: Text(
        '$count',
        maxLines: 1,
        textHeightBehavior: const TextHeightBehavior(applyHeightToFirstAscent: false, applyHeightToLastDescent: false),
        style: TextStyle(fontSize: 11, height: 1, fontWeight: FontWeight.w600, color: c.secondaryLabel),
      ),
    );
  }
}

/// Around who is in a cell: along a month (more than one [lines]), the
/// same all round; on the one duty's list, less below and, but at the
/// [top], above.
EdgeInsets _cellPadding({required bool top, required int lines}) => lines > 1
    ? const EdgeInsets.all(Space.s)
    : EdgeInsets.fromLTRB(Space.s, top ? Space.s : Space.xs, Space.s, Space.xs);

/// 沒有聚會 in a month's table.
const _noServiceStyle = AppText.footnote;

/// A duty's name at the start of its row along a month.
const _dutyNameStyle = TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w600);

/// Measures text as a [Text] in [context] lays it out: the same style
/// (bold where the phone asks for bold text), scale, locale, line height
/// and width basis as a [Text] takes from where it is, so what is
/// measured is what is drawn.
class _Ruler {
  _Ruler(BuildContext context) : this._(DefaultTextStyle.of(context), context);

  _Ruler._(DefaultTextStyle defaults, BuildContext context)
    : _base = defaults.style,
      _bold = MediaQuery.boldTextOf(context),
      _painter = TextPainter(
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
        textWidthBasis: defaults.textWidthBasis,
        textHeightBehavior: defaults.textHeightBehavior ?? DefaultTextHeightBehavior.maybeOf(context),
      );

  final TextStyle _base;
  final bool _bold;
  final TextPainter _painter;

  TextStyle _style(TextStyle style) {
    final merged = _base.merge(style);
    return _bold ? merged.merge(const TextStyle(fontWeight: FontWeight.bold)) : merged;
  }

  Size size(String text, TextStyle style, {double maxWidth = double.infinity, int? maxLines}) {
    _painter
      ..text = TextSpan(text: text, style: _style(style))
      ..maxLines = maxLines
      ..layout(maxWidth: math.max(0, maxWidth));
    return _painter.size;
  }

  /// [text] in lines no wider than [width], broken only where it has a
  /// space (佐藤／美咲, Worship／Leader), never inside a word: the breaks
  /// are new lines in what it returns. A word alone too wide for a line is
  /// left to break where it must when drawn.
  String wrap(String text, TextStyle style, double width) {
    final words = text.split(' ').where((w) => w.isNotEmpty).toList();
    if (words.length < 2 || size(text, style).width <= width) return text;
    final lines = <String>[];
    var line = words.first;
    for (final word in words.skip(1)) {
      final longer = '$line $word';
      if (size(longer, style).width <= width) {
        line = longer;
      } else {
        lines.add(line);
        line = word;
      }
    }
    return [...lines, line].join('\n');
  }

  /// The narrowest [text] fits at on [lines] lines or fewer with no word
  /// broken: a word alone, its own width.
  double narrowest(String text, TextStyle style, {int lines = 2}) {
    final words = text.split(' ').where((w) => w.isNotEmpty).toList();
    final whole = size(text, style).width;
    if (lines < 2 || words.length < 2) return whole;
    var best = whole;
    for (var k = 1; k < words.length; k++) {
      final first = size(words.take(k).join(' '), style).width;
      final rest = narrowest(words.skip(k).join(' '), style, lines: lines - 1);
      best = math.min(best, math.max(first, rest));
    }
    return best;
  }

  void dispose() => _painter.dispose();
}

/// A day at the top of its column along a month: the day's number and its
/// weekday on one line at the top, whatever is under them, then its
/// 特別活動, each a line in its color, as many as [_twoOrCount] says.
/// Every day's as tall as the tallest ([heightFor]), so the dates stay on
/// one line across. Tapping it opens the day, where they are in full.
class _DayHead extends StatelessWidget {
  static const dayStyle = AppText.headline;
  static const weekdayStyle = AppText.caption;
  static final eventStyle = AppText.caption.copyWith(fontWeight: FontWeight.w600);

  /// Between the day's number and its weekday.
  static const gap = 3.0;

  static const padding = EdgeInsetsDirectional.fromSTEB(Space.s, Space.s, Space.xs, Space.s);

  /// The narrowest a day's column can be for the longest of [days]' dates
  /// and weekdays to fit their line.
  static double widthFor(_Ruler ruler, Iterable<Roster> days) {
    final weekday = {
      for (final day in days) ruler.size(DateFormat.E().format(day.day.midnight), weekdayStyle).width,
    }.fold(0.0, math.max);
    return (ruler.size('30', dayStyle).width + gap + weekday + padding.horizontal).ceilToDouble();
  }

  /// How tall the heads of [days] are, [width] wide: the date's line and
  /// the most lines of 特別活動 under any of them.
  static double heightFor(_Ruler ruler, Iterable<Roster> days, double width) {
    final room = width - padding.horizontal;
    var events = 0.0;
    for (final day in days) {
      final h = switch ((day.events.theme, day.events.tags)) {
        // A 每週主題 alone may take both lines; with tags, one, theirs the other.
        (final theme?, []) => ruler.size(theme, AppText.caption, maxWidth: room, maxLines: 2).height,
        (_?, _) => ruler.size('+', AppText.caption).height + ruler.size('+', eventStyle).height,
        (null, final tags) => switch (_twoOrCount(tags)) {
          (shown: [], more: _) => 0.0,
          // One alone may take both lines.
          (shown: [final one], more: 0) => ruler.size(one.name, eventStyle, maxWidth: room, maxLines: 2).height,
          _ => ruler.size('+', eventStyle).height * 2,
        },
      };
      events = math.max(events, h);
    }
    final date = math.max(ruler.size('30', dayStyle).height, ruler.size('日', weekdayStyle).height);
    return (padding.vertical + date + events + 1).ceilToDouble();
  }

  const _DayHead({required this.roster, required this.today, required this.border, required this.onTap});

  final Roster roster;
  final Day today;
  final BorderSide border;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final day = roster.day;
    final events = roster.events.tags;
    final theme = roster.events.theme;
    Text event(EventTag tag, {int lines = 1}) => Text(
      tag.name,
      maxLines: lines,
      overflow: TextOverflow.ellipsis,
      style: eventStyle.copyWith(color: EventColors.of(context, tag.color ?? 0).fg),
    );
    return Semantics(
      button: true,
      label: l10n.planOpenDay(dayLabel(l10n, day, today)),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: padding,
          alignment: AlignmentDirectional.topStart,
          decoration: BoxDecoration(border: Border(bottom: border)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${day.day}',
                    maxLines: 1,
                    style: dayStyle.copyWith(
                      color: roster.noService || day.isBefore(today)
                          ? c.secondaryLabel
                          : day == today
                          ? c.accent
                          : c.label,
                    ),
                  ),
                  const SizedBox(width: gap),
                  Flexible(
                    child: Text(
                      DateFormat.E().format(day.midnight),
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      softWrap: false,
                      style: weekdayStyle.copyWith(color: c.secondaryLabel),
                    ),
                  ),
                ],
              ),
              if (theme != null)
                ..._themeLines(context, theme, events, event)
              else if (_twoOrCount(events) case (:final shown, :final more)) ...[
                // One alone may take both lines; with a count under it, one.
                for (final tag in shown) event(tag, lines: shown.length == 1 && more == 0 ? 2 : 1),
                if (more > 0) Text('+$more', maxLines: 1, style: eventStyle.copyWith(color: c.secondaryLabel)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Who is on [role] that day. Tapping picks them; held, they lift to be
/// dropped on another day. Nobody yet shows a dashed ＋, a place to fill
/// rather than a word repeated down the table. A day without the duty
/// shows a dash and is changed on the day's own page.
class _DutyCell extends StatelessWidget {
  const _DutyCell({
    super.key,
    required this.roster,
    required this.role,
    required this.today,
    required this.border,
    required this.looks,
    required this.fade,
    required this.faded,
    required this.lit,
    required this.onTap,
    required this.onLift,
    required this.alone,
    required this.onSwap,
    this.unavailable = const {},
    this.counts = const {},
    this.lines = 1,
    this.top = false,
    this.nameKey,
    this.shownAs,
  });

  final Roster roster;

  /// Who is on it and on more duties at the day's 聚會, and how many
  /// ([_countsOn]).
  final Map<String, int> counts;

  /// How many lines a name may take: two along a month's narrow columns.
  final int lines;

  /// Each name as a month's table measured it, broken at its spaces
  /// ([_Ruler.wrap]), on as many lines as that takes; null, cut short
  /// past [lines].
  final String Function(String name)? shownAs;

  /// At the top of the cell, level with the date starting a day's row;
  /// else down its middle.
  final bool top;

  /// Each of several names' key, to find the one held or dropped on.
  final GlobalKey Function(String name)? nameKey;

  /// Who is on it but marked the day as one they cannot serve (#91): their
  /// names are greyed.
  final Set<String> unavailable;
  final String role;
  final Day today;
  final BorderSide border;

  /// Tells when [faded] or [lit] may have changed.
  final Listenable looks;

  /// How faded cells show, the same for them all.
  final Animation<double> fade;

  /// Somewhere a held cell cannot go, or the last one held could not.
  final bool Function() faded;

  /// Where a held cell would go, or just traded.
  final bool Function() lit;
  final ValueChanged<Duty> onTap;

  /// Held: the screen follows the finger from here.
  final void Function(BuildContext cell, LongPressStartDetails details) onLift;

  /// 和別週交換, for screen readers in place of dragging; null when no
  /// other day can trade.
  final ValueChanged<Duty>? onSwap;

  /// The only duty shown: a list of days, not a table, with no duty's
  /// name above to line up under.
  final bool alone;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final duty = roster.duties.where((d) => d.role == role).firstOrNull;
    final people = duty?.people ?? const <String>[];
    // Read out whole, though only two show.
    final text = duty == null
        ? '—'
        : (people.isEmpty
              ? l10n.nobodyYet
              : [
                  for (final n in people)
                    [
                      n,
                      if (unavailable.contains(n)) l10n.pickerUnavailable,
                      if (counts[n] case final count?) l10n.planDutiesThatDay(count),
                    ].join(', '),
                ].join(l10n.listSeparator));
    return Semantics(
      button: true,
      label: '$role, ${dayLabel(l10n, roster.day, today)}',
      value: text,
      customSemanticsActions: {
        if (onSwap case final swap? when duty != null)
          CustomSemanticsAction(label: l10n.pickerSwapDay): () => swap(duty),
      },
      excludeSemantics: true,
      child: GestureDetector(
        onLongPressStart: people.isEmpty ? null : (d) => onLift(context, d),
        child: _CellLook(
          looks: looks,
          faded: faded,
          lit: lit,
          builder: (context, faded, lit, content) => FadeTransition(
            opacity: faded ? fade : kAlwaysCompleteAnimation,
            child: InkWell(
              // A duty taken off the day: tapped, it is put back.
              onTap: () => onTap(duty ?? Duty(role: role)),
              child: Container(
                // A [_Count] may take the end's padding ([_People.spare]).
                padding: switch (_cellPadding(top: top, lines: lines)) {
                  final p when counts.isEmpty => p,
                  final p => EdgeInsetsDirectional.fromSTEB(p.left, p.top, p.right - _Count.spare, p.bottom),
                },
                alignment: switch (duty) {
                  null when top => Alignment.topCenter,
                  null => Alignment.center,
                  _ when top => AlignmentDirectional.topStart,
                  _ => AlignmentDirectional.centerStart,
                },
                decoration: BoxDecoration(
                  color: lit == 0 ? null : Color.lerp(c.accentSoft.withValues(alpha: 0), c.accentSoft, lit),
                  border: Border(bottom: border),
                ),
                child: content,
              ),
            ),
          ),
          child: duty == null
              ? Text('—', style: AppText.subheadline.copyWith(color: c.tertiaryLabel))
              : people.isEmpty
              ? _EmptySlot(wide: alone)
              : _People(
                  people,
                  unavailable: unavailable,
                  counts: counts,
                  spare: counts.isEmpty ? 0 : _Count.spare,
                  lines: lines,
                  shownAs: shownAs,
                  keyOf: people.length > 1 ? nameKey : null,
                ),
        ),
      ),
    );
  }
}

/// Who is on [role] that day, only to look at (表格): 待定 for nobody yet,
/// and marked when [me] is on it. A day gone by, in 安排服事 too: greyed,
/// as the 服事表 tab has it, nobody shown as nothing.
class _ViewCell extends StatelessWidget {
  const _ViewCell({
    required this.roster,
    required this.role,
    required this.today,
    required this.border,
    required this.me,
    this.lines = 1,
    this.top = false,
    this.shownAs,
  });

  final Roster roster;
  final String role;
  final Day today;
  final BorderSide border;
  final String? me;

  /// As [_DutyCell.lines].
  final int lines;

  /// As [_DutyCell.shownAs].
  final String Function(String name)? shownAs;

  /// As [_DutyCell.top].
  final bool top;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final duty = roster.duties.where((d) => d.role == role).firstOrNull;
    final people = duty?.people ?? const <String>[];
    final gone = roster.day.isBefore(today);
    final mine = {
      for (final n in people)
        if (!gone && me != null && duty!.uids[n] == me) n,
    };
    return Semantics(
      label: '$role, ${dayLabel(l10n, roster.day, today)}',
      value: duty == null ? '—' : (people.isEmpty ? l10n.nobodyYet : people.join(l10n.listSeparator)),
      selected: mine.isNotEmpty,
      excludeSemantics: true,
      child: Container(
        padding: _cellPadding(top: top, lines: lines),
        alignment: top ? AlignmentDirectional.topStart : AlignmentDirectional.centerStart,
        decoration: BoxDecoration(
          color: mine.isEmpty ? null : c.accentSoft,
          border: Border(bottom: border),
        ),
        child: switch (duty) {
          null => Text('—', style: AppText.subheadline.copyWith(color: c.tertiaryLabel)),
          _ when people.isEmpty && gone => null,
          _ when people.isEmpty => Text(l10n.nobodyYet, style: AppText.subheadline.copyWith(color: c.secondaryLabel)),
          _ => _People(people, own: mine, lines: lines, grey: gone, shownAs: shownAs),
        },
      ),
    );
  }
}

/// A duty nobody is on yet: a dashed box with a ＋, as an open place. At
/// the start of the cell, under the duty's name, as names are: a column
/// cut at the screen's edge still shows both. [wide]: across the row, the
/// only duty shown, with no name above it; else as wide as the cell has
/// room for, up to a ＋'s box.
class _EmptySlot extends StatelessWidget {
  const _EmptySlot({required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: wide ? double.infinity : Space.xxl + Space.s),
      child: CustomPaint(
        // tertiaryLabel: 3:1 or better, as a control's edge needs.
        painter: _Dashes(c.tertiaryLabel),
        child: SizedBox(
          height: Space.minTap(Theme.of(context).platform) - Space.s,
          width: double.infinity,
          child: Icon(Symbols.add_rounded, size: 20, color: c.tertiaryLabel),
        ),
      ),
    );
  }
}

class _Dashes extends CustomPainter {
  const _Dashes(this.color);

  final Color color;

  // Every empty cell is the same size: its dashes are measured out once.
  static final _paths = <Size, Path>{};

  static Path _dashed(Size size) {
    final box = RRect.fromRectAndRadius((Offset.zero & size).deflate(0.5), const Radius.circular(Radii.s));
    final dashes = Path();
    for (final metric in (Path()..addRRect(box)).computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 7) {
        dashes.addPath(metric.extractPath(at, math.min(at + 4, metric.length)), Offset.zero);
      }
    }
    return dashes;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    if (_paths.length > 8 && !_paths.containsKey(size)) _paths.clear();
    canvas.drawPath(_paths.putIfAbsent(size, () => _dashed(size)), paint);
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}

/// A person a line, each cut short past [lines] lines (on the one duty's
/// list, one; along a month's narrow columns, a name too long for one
/// wraps onto a second); past two people, as [_twoNames] says, the count
/// after the second on the list and under it along a month.
class _People extends StatelessWidget {
  const _People(
    this.people, {
    this.unavailable = const {},
    this.own = const {},
    this.lines = 1,
    this.keyOf,
    this.grey = false,
    this.shownAs,
    this.counts = const {},
    this.spare = 0,
  });

  final List<String> people;

  /// Those of [people] on two duties or more at the day's 聚會, and how
  /// many ([_countsOn]): a [_Count] after the name, kept when it is cut
  /// short.
  final Map<String, int> counts;

  /// The cell's end padding given to [counts]' [_Count]s ([_Count.spare]):
  /// the other names keep off it.
  final double spare;

  /// As [_DutyCell.shownAs]: with it, a little space between the names, to
  /// tell one from the next when either takes two lines.
  final String Function(String name)? shownAs;

  /// All of them greyed: a day gone by.
  final bool grey;
  final int lines;

  /// Each name's key, to find it on screen.
  final GlobalKey Function(String name)? keyOf;

  /// Those of [people] who are the one looking (表格): in bold, in the
  /// accent.
  final Set<String> own;

  /// Those of [people] greyed: they marked the day as one they cannot
  /// serve (#91).
  final Set<String> unavailable;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final style = AppText.subheadline.copyWith(color: grey ? c.secondaryLabel : c.label);
    final wrap = shownAs;
    Widget text(String name) {
      final shown = wrap?.call(name) ?? name;
      // With a [_Count], as many lines as it was measured to, cut short
      // past them rather than broken inside a word.
      final cut = wrap == null || counts.containsKey(name);
      return Text(
        shown,
        key: keyOf?.call(name),
        maxLines: wrap == null ? lines : (cut ? _lineCount(shown) : null),
        softWrap: wrap != null || lines > 1,
        overflow: cut ? TextOverflow.ellipsis : null,
        style: switch (name) {
          _ when own.contains(name) => style.copyWith(color: c.accent, fontWeight: FontWeight.w700),
          _ when unavailable.contains(name) => style.copyWith(color: c.secondaryLabel),
          _ => style,
        },
      );
    }

    // Level with the name's first line.
    final scaler = MediaQuery.textScalerOf(context);
    final countTop = math.max(0.0, (scaler.scale(style.fontSize!) * style.height! - _Count.sizeAt(scaler)) / 2);
    Widget line(String name) => switch (counts[name]) {
      final n? => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(child: text(name)),
          const SizedBox(width: _Count.gap),
          Padding(
            padding: EdgeInsets.only(top: countTop),
            child: _Count(n),
          ),
        ],
      ),
      // Kept off the end padding a [_Count] beside it may take.
      null when spare > 0 => Padding(
        padding: EdgeInsetsDirectional.only(end: spare),
        child: text(name),
      ),
      null => text(name),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_twoNames(people) case (:final shown, :final more))
          for (final (i, name) in shown.indexed)
            if (more > 0 && i == shown.length - 1 && lines == 1)
              // One line a name (the one duty's list): the count after the
              // second, the row's two lines kept.
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: line(name)),
                  const SizedBox(width: Space.xs),
                  Text('+$more', maxLines: 1, style: style.copyWith(color: c.secondaryLabel)),
                ],
              )
            else ...[
              if (wrap != null && i > 0) const SizedBox(height: _nameGap),
              line(name),
              if (more > 0 && i == shown.length - 1)
                Text('+$more', maxLines: 1, style: style.copyWith(color: c.secondaryLabel)),
            ],
      ],
    );
  }
}

/// Tells the cells their look may have changed.
class _Looks extends ChangeNotifier {
  void changed() => notifyListeners();
}

/// A cell's look, built again only when [faded] or [lit] turn as [looks]
/// changes: held cells retarget on every move, and only two cells light.
/// Lit, it brightens over a moment, [builder]'s `lit` going from 0 to 1;
/// only a cell that lights makes an animation for it.
class _CellLook extends StatefulWidget {
  const _CellLook({
    required this.looks,
    required this.faded,
    required this.lit,
    required this.builder,
    required this.child,
  });

  final Listenable looks;
  final bool Function() faded;
  final bool Function() lit;
  final Widget Function(BuildContext context, bool faded, double lit, Widget child) builder;
  final Widget child;

  @override
  State<_CellLook> createState() => _CellLookState();
}

class _CellLookState extends State<_CellLook> with SingleTickerProviderStateMixin {
  late bool _faded = widget.faded();
  late bool _lit = widget.lit();
  AnimationController? _lighting;
  bool _still = false;

  void _light(bool lit) {
    final lighting = _lighting ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      value: _lit ? 1 : 0,
    )..addListener(() => setState(() {}));
    if (_still) {
      lighting.value = lit ? 1 : 0;
    } else {
      lit ? lighting.forward() : lighting.reverse();
    }
  }

  @override
  void initState() {
    super.initState();
    widget.looks.addListener(_changed);
  }

  @override
  void didUpdateWidget(_CellLook old) {
    super.didUpdateWidget(old);
    if (old.looks != widget.looks) {
      old.looks.removeListener(_changed);
      widget.looks.addListener(_changed);
    }
    _faded = widget.faded();
    final lit = widget.lit();
    if (lit != _lit) _light(lit);
    _lit = lit;
  }

  @override
  void dispose() {
    widget.looks.removeListener(_changed);
    _lighting?.dispose();
    super.dispose();
  }

  void _changed() {
    final (faded, lit) = (widget.faded(), widget.lit());
    if (faded != _faded || lit != _lit) {
      if (lit != _lit) _light(lit);
      setState(() {
        _faded = faded;
        _lit = lit;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    _still = MediaQuery.disableAnimationsOf(context);
    return widget.builder(context, _faded, _lighting?.value ?? (_lit ? 1 : 0), widget.child);
  }
}

/// Someone held (#90): [person], on [role] on [from], lifted from [grab]
/// within their [size], under the finger at [at]; [to] the day they would
/// go to, trading with [toPerson] there, or to nobody. [bounds]: where the
/// table's cells show on screen.
class _Lift {
  _Lift({
    required this.page,
    required this.laid,
    required this.pointer,
    required this.from,
    required this.role,
    required this.person,
    required this.size,
    required this.grab,
    required this.at,
    required this.bounds,
  });

  /// The table it is in: its month, null for the one duty's list.
  final Day? page;

  /// That table as last laid out.
  final _Laid laid;

  /// The finger holding it.
  final int? pointer;
  final Roster from;
  final String role;
  final String person;
  final Size size;
  final Offset grab;
  final Rect bounds;
  Offset at;
  Roster? to;
  String? toPerson;
}

/// A table as last laid out, for a cell held in it: the days it may go
/// to (none gone by), what of it stays put as the rest scrolls under it
/// (the width at its start, the height at its top), and which way it
/// scrolls under the cell: down the one duty's days, or along a duty's row
/// of days.
class _Laid {
  List<Roster> shown = const [];
  double pinnedStart = 0;
  double pinnedTop = 0;
  Axis liftAxis = Axis.vertical;
}

/// A month's table's own scrolls, kept while it shows, and whether it last
/// ran a duty a row ([planDutyRows]).
class _MonthScrolls extends StatefulWidget {
  const _MonthScrolls({required this.builder});

  final Widget Function(BuildContext context, _MonthScrollsState scrolls) builder;

  @override
  State<_MonthScrolls> createState() => _MonthScrollsState();
}

class _MonthScrollsState extends State<_MonthScrolls> {
  final rows = ScrollController();
  final cells = ScrollController();
  bool? byDuty;

  @override
  void dispose() {
    rows.dispose();
    cells.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, this);
}

/// The one held, raised over the page and following the finger from
/// where they were held.
class _LiftedCell extends StatelessWidget {
  const _LiftedCell({required this.lift});

  final _Lift lift;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final topLeft = overlay.globalToLocal(lift.at - lift.grab);
    return Positioned(
      left: topLeft.dx,
      top: topLeft.dy,
      child: IgnorePointer(
        child: Material(
          color: c.surfaceRaised,
          elevation: 8,
          borderRadius: BorderRadius.circular(Radii.s),
          child: Container(
            width: lift.size.width,
            height: lift.size.height,
            padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: Space.xs),
            alignment: AlignmentDirectional.centerStart,
            child: _People([lift.person]),
          ),
        ),
      ),
    );
  }
}

Rect _globalRect(BuildContext context) {
  final box = context.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Sends [tell] (PlanFinish.tell) and says how many it told in a toast
/// from [toasts]; a failure is said with 重試 ([onRetry]).
Future<void> _toastTold(
  BuildContext toasts,
  Future<PlannedNotice> Function() tell, {
  required VoidCallback onRetry,
}) async {
  final l10n = L10n.of(toasts);
  try {
    final told = await tell();
    if (toasts.mounted && told.people > 0) {
      showToast(toasts, told.later ? l10n.planNotifiedLater(told.people) : l10n.planNotified(told.people));
    }
  } catch (e) {
    if (toasts.mounted) showToast(toasts, errorText(l10n, e), onRetry: onRetry);
  }
}

/// 要問哪幾個月 (#91): [months] in a grid by year, [arranged] ones marked
/// 已排好, [first] picked to start. A tap on or after the start ends the
/// months there; before it, or once they have an end, starts them anew.
/// The button says the months and pops them. [round], the last ask, opens
/// it ([onRound]).
class _AskMonths extends StatefulWidget {
  const _AskMonths({
    required this.months,
    required this.arranged,
    required this.first,
    required this.fill,
    required this.onRound,
  });

  final List<Day> months;
  final Set<Day> arranged;
  final Day first;

  /// 誰填了 for the months picked.
  final UnavailableFill Function(Day from, Day to) fill;

  /// Opens 誰填了 for the months picked.
  final void Function(Day from, Day to) onRound;

  @override
  State<_AskMonths> createState() => _AskMonthsState();
}

class _AskMonthsState extends State<_AskMonths> {
  late Day _start = widget.first;
  Day? _end;

  void _tap(Day month) {
    setState(() {
      if (_end == null && !month.isBefore(_start)) {
        _end = month;
      } else {
        _start = month;
        _end = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final end = _end ?? _start;
    final months = monthsLabel(l10n, _start, end);
    final waiting = widget.fill(_start, end).waiting.length;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.planAskWhich, style: AppText.headline, textAlign: TextAlign.center),
          Padding(
            padding: const EdgeInsets.only(top: Space.xs, bottom: Space.s),
            child: Text(
              l10n.planAskPick,
              style: AppText.footnote.copyWith(color: c.secondaryLabel),
              textAlign: TextAlign.center,
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListSection(
                    children: [
                      ListRow(
                        title: waiting == 0 ? l10n.planAskRoundDone(months) : l10n.planAskRound(months, waiting),
                        onTap: () => widget.onRound(_start, end),
                      ),
                    ],
                  ),
                  for (final year in {for (final m in widget.months) m.year})
                    _MonthGrid(
                      year: year,
                      months: [
                        for (final m in widget.months)
                          if (m.year == year) m,
                      ],
                      start: _start,
                      end: _end,
                      arranged: widget.arranged,
                      onPick: _tap,
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.s),
            child: PrimaryButton(
              label: l10n.planAskNotifyMonths(months),
              // Nobody yet to send them: nobody to tell.
              onPressed: waiting == 0 ? null : () => Navigator.pop(context, (_start, end)),
            ),
          ),
        ],
      ),
    );
  }
}

/// One year's [months] of [_AskMonths], four to a row: [start] to [end]
/// filled, those between tinted; under a month 開始, 結束 or 已排好.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.year,
    required this.months,
    required this.start,
    required this.end,
    required this.arranged,
    required this.onPick,
  });

  final int year;
  final List<Day> months;
  final Day start;
  final Day? end;
  final Set<Day> arranged;
  final ValueChanged<Day> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final year = DateFormat.y().format(DateTime(this.year));
    final last = end ?? start;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.s),
            child: Text(year, style: AppText.footnote.copyWith(color: c.secondaryLabel)),
          ),
          DecoratedBox(
            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(Radii.m)),
            child: Padding(
              padding: const EdgeInsets.all(Space.m - Space.xs),
              child: LayoutBuilder(
                builder: (context, box) {
                  final width = (box.maxWidth - 3 * Space.s) / 4;
                  return Wrap(
                    spacing: Space.s,
                    runSpacing: Space.s,
                    children: [
                      for (final month in months)
                        () {
                          final edge = month == start || month == end;
                          final inside = month.isAfter(start) && month.isBefore(last);
                          final note = month == start
                              ? l10n.planAskStart
                              : month == end
                              ? l10n.planAskEnd
                              : arranged.contains(month)
                              ? l10n.planMonthArranged
                              : null;
                          // 已排好 and not picked: outlined and grey, as asked less.
                          final done = !edge && !inside && arranged.contains(month);
                          final ink = edge
                              ? c.onAccent
                              : inside
                              ? c.accent
                              : done
                              ? c.secondaryLabel
                              : c.label;
                          final shape = RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(Radii.s + 2),
                            side: done ? BorderSide(color: c.separator) : BorderSide.none,
                          );
                          return SizedBox(
                            width: width,
                            height: Space.minTap(Theme.of(context).platform) + Space.s,
                            child: Semantics(
                              button: true,
                              selected: edge || inside,
                              label: [DateFormat.yMMMM().format(month.midnight), ?note].join(', '),
                              excludeSemantics: true,
                              child: Material(
                                color: edge
                                    ? c.accent
                                    : inside
                                    ? c.accentSoft
                                    : done
                                    ? c.surface
                                    : c.background,
                                shape: shape,
                                child: InkWell(
                                  customBorder: shape,
                                  onTap: () => onPick(month),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        DateFormat.MMM().format(month.midnight),
                                        style: AppText.body.copyWith(
                                          color: ink,
                                          fontWeight: edge ? FontWeight.w600 : null,
                                        ),
                                        maxLines: 1,
                                      ),
                                      if (note != null)
                                        Text(
                                          note,
                                          style: AppText.caption2.copyWith(color: ink),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }(),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
