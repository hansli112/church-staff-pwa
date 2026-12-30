import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart'
    show LogicalKeyboardKey, HardwareKeyboard, KeyEvent, KeyDownEvent, KeyRepeatEvent;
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
import '../../domain/plan_window.dart';
import '../../domain/roster_edit.dart';
import '../../domain/swap_rule.dart';
import '../../domain/roster_news.dart';
import '../../domain/shown_roster.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_build.dart';
import '../../state/church_writes.dart';
import '../../state/plan_draft.dart';
import '../../state/plan_past.dart';
import '../../state/providers.dart';
import '../../state/roster_actions.dart';
import '../../state/roster_day.dart';
import '../common/church_toast.dart';
import '../common/errors.dart';
import '../common/saving_indicator.dart';
import 'duty_picking.dart';
import 'duty_removal.dart';
import 'empty_slot.dart';
import 'format.dart';
import 'future_changes.dart';
import 'no_service.dart';
import 'plan_layout.dart';
import 'share_roster_sheet.dart';
import 'serve_counts_sheet.dart';
import 'unavailable_overview.dart';
import 'service_switcher.dart';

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

/// How fast the table scrolls while a lifted cell is held at its edge, per
/// point past it (as ReorderableList).
const _autoScrollSpeed = 50.0;

/// How much of the next day's column shows when they do not all fit.
const _peek = 0.4;

/// How long the cells a drop traded stay lit.
const _flashFor = Duration(milliseconds: 700);

class _PlanWeeksScreenState extends ConsumerState<PlanWeeksScreen> with SingleTickerProviderStateMixin {
  late String _type = widget.serviceType;

  /// Which months it has, which it shows, where ‹ › go.
  final _window = PlanWindow();

  /// Leaving by 完成: nothing left to ask about.
  bool _leaving = false;

  /// The services the page switches between: 完成 asks about them all.
  Set<String> _types = const {};

  /// The one duty's list's sideways scroll, for the fade at its edge. A
  /// month's table has its own (_MonthScrolls): while a month turns, two
  /// are on screen.
  final _cells = ScrollController();

  /// The one duty's list's scroll down the days.
  final _rows = ScrollController();

  /// The month a swipe turns to, named over the table as the finger lets
  /// go; it is shown (_showMonth) once the page settles.
  final _turningTo = ValueNotifier<Day?>(null);

  /// Each table as last laid out, by its month (null for the one duty's
  /// list): while a month turns, two are, and a held cell goes by its own.
  final _laid = <Day?, _Laid>{};

  // A cell held: where it would land, found by the cells' places on
  // screen, again as the table scrolls under a still finger.
  _Lift? _lift;
  OverlayEntry? _liftView;

  /// One let go where a trade cannot go (#169), on its way back, till it
  /// is.
  OverlayEntry? _returning;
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
    if (!widget.readOnly) HardwareKeyboard.instance.addHandler(_onKey);
  }

  /// A font has come (on the web, a language's or a name's, after the page
  /// was first drawn): what was measured in the one standing in for it is
  /// measured again, else the rows keep the heights it gave them.
  void _fontsChanged() {
    _widths.clear();
    if (mounted) setState(() {});
  }

  /// Where what is changed here waits for 完成; null only to look at.
  PlanDraft? _draft;

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    HardwareKeyboard.instance.removeHandler(_onKey);
    _scroller?.stopAutoScroll();
    _liftView
      ?..remove()
      ..dispose();
    _endReturn();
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
    for (final name in twoNames(people).shown) {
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

  /// Where [person] on [role] on [day] is held from: the cell, or of
  /// several, their line of it. Null when it is not on screen.
  Rect? _liftedRect(BuildContext? cell, Roster day, String role, String person) {
    if (cell == null || !cell.mounted) return null;
    final whole = _globalRect(cell);
    if ((day.duties.where((x) => x.role == role).firstOrNull?.people.length ?? 0) <= 1) return whole;
    final at = _nameKeys['${_cellId(day, role)}/$person']?.currentContext;
    if (at == null || !at.mounted) return whole;
    final name = _globalRect(at);
    return Rect.fromLTRB(whole.left, name.top - Space.xs, whole.right, name.bottom + Space.xs);
  }

  void _endReturn() {
    _returning
      ?..remove()
      ..dispose();
    _returning = null;
  }

  /// Everyone's 不能服事的日子 known, by uid: a trade that puts someone on
  /// a day they cannot serve is not made by dragging (#169).
  SwapRule get _swapRule => SwapRule(ref.read(unavailableDaysProvider).value ?? const <String, UnavailableDays>{});

  void _liftStart(
    Day? page,
    BuildContext cell,
    Roster day,
    String role,
    List<Roster> swapDays,
    LongPressStartDetails d,
  ) {
    _liftEnd(drop: false);
    _endReturn();
    // One person at a time: of several, the one held.
    final person = _nameAt(day, role, d.globalPosition);
    if (person == null) return;
    final lifted = _liftedRect(cell, day, role, person)!;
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
      swapDays: swapDays,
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
        if ((e.position - lift.start).distance > kTouchSlop) lift.moved = true;
        _liftView?.markNeedsBuild();
        _retarget();
        _autoScroll();
      case PointerUpEvent():
        // Held and let go where it was: not a move, its menu.
        if (!lift.moved) {
          _liftEnd(drop: false);
          unawaited(_holdMenu(lift, e.position));
        } else {
          _liftEnd();
        }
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
    SwapDrop? drop;
    if (lift.bounds.contains(lift.at)) {
      for (final day in lift.laid.shown) {
        final cell = _cellKeys[_cellId(day, lift.role)]?.currentContext;
        if (cell == null || !_globalRect(cell).contains(lift.at)) continue;
        drop = _swapRule.drop(
          lift.role,
          _current(lift.page, lift.from),
          lift.person,
          day,
          at: _nameAt(day, lift.role, lift.at),
        );
        break;
      }
    }
    final to = drop?.side;
    if (to?.roster.id == lift.to?.id && to?.person == lift.toPerson) return;
    // Somewhere it would put someone on a day they cannot serve: not lit,
    // and said over the one held (#169).
    final away = drop?.away ?? const <SwapAway>[];
    if (to != null && away.isEmpty) Haptics.selection();
    lift
      ..to = to?.roster
      ..toPerson = to?.person
      ..away = away;
    _liftView?.markNeedsBuild();
    _looks.changed();
  }

  /// Lets go of the one held: dropped where they would go, they trade
  /// places (or move), and both days light up once they have.
  Future<void> _liftEnd({bool drop = true}) async {
    final lift = _lift;
    if (lift == null) return;
    _scroller?.stopAutoScroll();
    _scroller = null;
    final view = _liftView;
    _liftView = null;
    _lift = null;
    _looks.changed();
    _fade(in_: false);
    // As they are now: either may have changed while it was held.
    final from = _current(lift.page, lift.from);
    final to = drop && lift.to != null ? _current(lift.page, lift.to!) : null;
    final landing = to == null ? null : _swapRule.drop(lift.role, from, lift.person, to, at: lift.toPerson);
    final side = landing?.side;
    final away = landing?.away ?? const <SwapAway>[];
    if (away.isNotEmpty) {
      // Let go where they cannot go (#169): back where it was held from,
      // and why nothing changed.
      _returnHome(view, lift, from);
      final l10n = L10n.of(context);
      showToast(context, l10n.swapNotDone(swapAwayText(l10n, away, why: false)));
      return;
    }
    view
      ?..remove()
      ..dispose();
    if (side == null || to == null) return;
    if (!await swapPerson(context, ref, lift.role, SwapSide(from, lift.person), side, via: RosterVia.plan) ||
        !mounted) {
      return;
    }
    _flashCells({_cellId(from, lift.role), _cellId(to, lift.role)});
  }

  /// 換人 and 移出名單, over the one held and let go in place.
  Future<void> _holdMenu(_Lift lift, Offset at) async {
    final day = _current(lift.page, lift.from);
    final duty = day.duties.where((d) => d.role == lift.role).firstOrNull;
    if (duty == null || !duty.people.contains(lift.person)) return;
    final l10n = L10n.of(context);
    final canUnlist = canTakeOffList(ref, day, duty, lift.person);
    final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(at & const Size(1, 1), Offset.zero & overlay.size),
      items: [
        _menuItem('swap', Symbols.swap_horiz_rounded, l10n.holdReplacePerson),
        if (canUnlist) _menuItem('unlist', Symbols.person_remove_rounded, l10n.pickerOffList(duty.role)),
      ],
    );
    if (!mounted) return;
    switch (choice) {
      case 'swap':
        await _pick(day, duty, lift.swapDays);
      case 'unlist':
        await takeOffDutyList(context, ref, day, duty, lift.person, RosterVia.plan);
    }
  }

  /// [cells] light up for a moment: just traded, or just taken back.
  void _flashCells(Set<String> cells) {
    _flashTimer?.cancel();
    _flash = cells;
    _looks.changed();
    _flashTimer = Timer(_flashFor, () {
      _flash = const {};
      _looks.changed();
    });
  }

  /// The month the table shows, null in a list of one duty.
  Day? _tableMonth;

  /// 復原, from its button or ⌘Z: the last step taken back, the table
  /// turned to its month if it is on another, those cells lit, 已復原 said.
  Future<void> _undo() async {
    final draft = _draft;
    if (draft == null || _lift != null) return;
    final change = await draft.undoStep();
    if (change == null || !mounted) return;
    final cells = <String>{};
    Day? month;
    for (final MapEntry(key: id, value: now) in change.after.entries) {
      final was = change.before[id];
      final day = (now ?? was)?.day;
      if (day == null) continue;
      month ??= day.firstOfMonth;
      List<Duty> dutiesOf(Roster? r) => r?.duties ?? const [];
      for (final role in {...dutiesOf(now).map((d) => d.role), ...dutiesOf(was).map((d) => d.role)}) {
        List<String> people(Roster? r) => dutiesOf(r).where((d) => d.role == role).firstOrNull?.people ?? const [];
        if (!listEquals(people(now), people(was))) cells.add('$id/$role');
      }
    }
    if (month != null && _tableMonth != null && _tableMonth != month) {
      await _showMonth(month);
      if (!mounted) return;
    }
    _flashCells(cells);
    showToast(context, L10n.of(context).undoDone);
  }

  /// ⌘Z (Ctrl+Z off Apple's): one step back, except where it is for
  /// something else: typed in, or another page or sheet open over this.
  ///
  /// Listens to the keyboard itself, not through focus: once a sheet has
  /// closed, focus is no longer on this page's own.
  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    if (event.logicalKey != LogicalKeyboardKey.keyZ || !mounted) return false;
    final keys = HardwareKeyboard.instance;
    final apple = const {TargetPlatform.iOS, TargetPlatform.macOS}.contains(Theme.of(context).platform);
    if ((apple ? !keys.isMetaPressed : !keys.isControlPressed) || keys.isShiftPressed || keys.isAltPressed) {
      return false;
    }
    if (openAppSheets.value > 0 || ModalRoute.of(context)?.isCurrent != true) return false;
    if (FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>() != null) {
      return false;
    }
    if (!ref.read(planDraftProvider).canUndo) return true;
    unawaited(_undo());
    return true;
  }

  /// 完成 in words, or a tick where the words are too wide or [cuts] the
  /// title short; and how wide it is.
  (Widget, double) _doneButton(
    L10n l10n, {
    required bool Function(double width) cuts,
    required VoidCallback? onPressed,
  }) {
    var style = TextButtonTheme.of(context).style?.textStyle?.resolve(const {});
    if (MediaQuery.boldTextOf(context)) style = style?.copyWith(fontWeight: FontWeight.bold);
    final word = TextPainter(
      text: TextSpan(text: l10n.done, style: style),
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: _doneMaxScale),
      textDirection: Directionality.of(context),
    )..layout();
    // With the button's padding either side.
    final wide = math.max(kMinInteractiveDimension, word.width + _donePadding);
    word.dispose();
    if (wide > _doneMaxWidth || cuts(wide)) {
      final tick = IconButton(tooltip: l10n.done, icon: const Icon(Symbols.check_rounded), onPressed: onPressed);
      return (tick, kMinInteractiveDimension);
    }
    final button = MediaQuery.withClampedTextScaling(
      maxScaleFactor: _doneMaxScale,
      child: TextButton(onPressed: onPressed, child: Text(l10n.done)),
    );
    return (button, wide);
  }

  static const _doneMaxScale = 1.5;
  static const _doneMaxWidth = 80.0;

  /// A TextButton's own, both sides.
  static const _donePadding = 24.0;

  /// 復原 beside the back button: grey, not hidden, with nothing to take back.
  Widget _undoButton(L10n l10n, {required bool enabled}) {
    final apple = const {TargetPlatform.iOS, TargetPlatform.macOS}.contains(Theme.of(context).platform);
    return Tooltip(
      message: l10n.planUndoTip(apple ? '⌘Z' : 'Ctrl+Z'),
      excludeFromSemantics: true,
      child: IconButton(
        icon: Icon(Symbols.undo_rounded, semanticLabel: l10n.undo),
        onPressed: enabled ? _undo : null,
      ),
    );
  }

  /// [view], the one held, goes back over where it was held from on
  /// [from], then goes; at once with Reduce Motion, or with it gone from
  /// the screen meanwhile.
  void _returnHome(OverlayEntry? view, _Lift lift, Roster from) {
    if (view == null) return;
    final home = _liftedRect(_cellKeys[_cellId(from, lift.role)]?.currentContext, from, lift.role, lift.person);
    if (_still || home == null) {
      view
        ..remove()
        ..dispose();
      return;
    }
    _endReturn();
    _returning = view;
    lift
      ..away = const []
      ..home = home.topLeft + lift.grab
      ..onHome = () {
        if (_returning == view) _endReturn();
      };
    view.markNeedsBuild();
  }

  /// One item of [_menu]: its icon, then what it does; [accent] for the one
  /// that tells people.
  PopupMenuItem<String> _menuItem(String value, IconData icon, String text, {bool accent = false}) {
    final colors = AppColors.of(context);
    final color = accent ? colors.accent : null;
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 22, color: color ?? colors.secondaryLabel),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }

  /// The menu, in the order arranging goes: first, while any of the 同工
  /// put on or taken off is not told yet, 通知 N 位同工 ([_notifyNow]);
  /// 不能服事的日子 (#91), whose
  /// 通知同工填 asks from [from], the first month being arranged; 排了幾次
  /// from the month [shown] (showServeCounts); photo
  /// import, for a roster already on paper; 分享服事表, once arranged, its
  /// picture of the month [shown]. Below a divider, for who arranges some duties only,
  /// the whole roster to look at (表格). Each has an icon and says only what
  /// it does; dividers set apart telling, what to look at before arranging,
  /// and import and sharing.
  Widget _menu(L10n l10n, Day from, Day shown) {
    final type = _type;
    final some = !ref.watch(arrangesProvider(type)).all;
    // How far each sent theirs read ahead too, for 不能服事的日子 and the
    // months' sheet to say who has filled them.
    ref.watch(fillAskProvider(type));
    return PopupMenuButton<String>(
      tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
      icon: const Icon(Symbols.more_horiz_rounded),
      onOpened: _askWhoIsOff,
      onSelected: (v) => switch (v) {
        'notify' => _notifyNow(),
        'unavailable' => _unavailable.show(type, from),
        'counts' => showServeCounts(context, shown: shown),
        'photo' => _saveFirst().then((ok) {
          if (ok && mounted) context.push('/rosters/import/$type');
        }),
        'share' => showShareRoster(context, serviceType: type, month: shown),
        'table' => context.push('/rosters/table/$type'),
        'remove' => _removeDuty(),
        _ => null,
      },
      itemBuilder: (_) => [
        if (_draft?.wouldTell(_types).length case final people? when people > 0) ...[
          _menuItem('notify', Symbols.send_rounded, l10n.planNotifyAction(people), accent: true),
          const PopupMenuDivider(),
        ],
        _menuItem('unavailable', Symbols.event_busy_rounded, l10n.unavailableOverviewTitle),
        _menuItem('counts', Symbols.bar_chart_rounded, l10n.serveCountsTitle),
        const PopupMenuDivider(),
        _menuItem('photo', Symbols.photo_camera_rounded, l10n.photoImportAction),
        _menuItem('share', Symbols.ios_share_rounded, l10n.shareRosterTitle),
        if (some) ...[
          const PopupMenuDivider(),
          _menuItem('table', Symbols.table_rows_rounded, l10n.planWholeTable),
        ],
        const PopupMenuDivider(),
        _menuItem('remove', Symbols.delete_rounded, l10n.planRemoveDuty),
      ],
    );
  }

  /// ⋯'s 移除服事項目 (#126): a duty and the days picked, then off them,
  /// waiting for 完成 as everything here does.
  Future<void> _removeDuty() async {
    final type = _type;
    final picked = await showRemoveDutySheet(context, serviceType: type);
    if (picked == null || !mounted) return;
    final actions = ref.read(rosterActionsProvider);
    final preview = actions.previewDutyRemoval(type, picked.role, ids: picked.ids);
    if (preview.plan.isEmpty) return;
    await runWithUndo(
      context,
      L10n.of(context).planRemovedFromDays(preview.plan.before.length, picked.role),
      () => actions.applyFuturePreview(preview, via: RosterVia.plan),
    );
  }

  /// 完成: what was changed here saved, and back, asking nothing. With
  /// any of the 同工 to tell (put on or taken off here, now or before, and
  /// not told yet), 「已儲存」 offers 通知 N 位同工: tapped, it tells them
  /// behind it, a failure said where it went, with 重試; with any of them
  /// having notifications off (#341), it asks first, as ⋯ does. Which is
  /// looked up from the save on, and waited for 2 seconds at most: without
  /// an answer they are just told. Left, nobody is
  /// told (⋯ or a later 完成 offers it again). With none of the 同工 to
  /// tell, who oversees the days is told behind it ([PlanDraft.finish]).
  ///
  /// Back at once, the save behind it: the server's answer is not waited
  /// for. Not saved (offline, or a day someone else changed meanwhile),
  /// it says why on the page it went back to; what was changed is kept,
  /// and shows again when 安排服事 is opened (#189b).
  Future<void> _finish() async {
    // A second tap while the page goes would go back from the one behind.
    final draft = _draft;
    if (draft == null || _leaving || ref.read(planDraftProvider).saving) return;
    final toasts = _toasts;
    final l10n = L10n.of(context);
    final scope = ref.read(churchWritesProvider).scope();
    final saving = draft.finish(_types);
    // Back pressed while saving: 完成 goes anyway.
    _leaveWhenSaved = false;
    _leaving = true;
    context.pop();
    final PlanFinish finish;
    try {
      finish = await saving;
    } catch (e) {
      // Not _saveFailed: this page is already gone, so the toast goes on
      // the page behind and nothing here is left to unlock.
      if (toasts.mounted) showToast(toasts, saveErrorText(l10n, e));
      return;
    }
    if (finish.people.isEmpty) {
      if (scope.sameAccount) unawaited(finish.tell());
      return;
    }
    final asked = scope.sameAccount ? finish.off() : Future.value(const <String>{});
    void send() => unawaited(_toastTold(scope, toasts, finish.tell, onRetry: send));
    // Not in the frame that starts going back: the slide's first frames
    // are only the slide (#189b).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!toasts.mounted) return;
      showChurchToast(
        scope,
        toasts,
        l10n.saved,
        action: (
          label: l10n.planNotifyAction(finish.people.length),
          onPressed: () async {
            final off = await asked.timeout(const Duration(seconds: 2), onTimeout: () => const {});
            // Gone to another church meanwhile: tapped already, so just told.
            if (off.isNotEmpty && toasts.mounted && scope.holds) {
              if (await _askNotify(toasts, finish.people, Future.value(off)) != true) return;
            }
            send();
          },
        ),
      );
    });
  }

  /// Who had notifications off as ⋯ opened, and of whom that was asked.
  ({List<PlannedPerson> people, Future<Set<String>> off})? _whoIsOff;

  /// Asked as ⋯ opens with 通知 N 位同工 in it, so [_notifyNow]'s box mostly
  /// has the answer as it comes up.
  void _askWhoIsOff() {
    final draft = _draft;
    if (draft == null || _leaving) return;
    final people = draft.wouldTell(_types);
    _whoIsOff = people.isEmpty ? null : (people: people, off: draft.whoHasNotificationsOff(_types));
  }

  /// ⋯'s 通知 N 位同工: asked first, their names under it ([_askNotify]);
  /// 通知 saves what waits and tells them, staying here. 取消 saves nothing.
  Future<void> _notifyNow() async {
    final draft = _draft;
    if (draft == null || _leaving || ref.read(planDraftProvider).saving) return;
    final people = draft.wouldTell(_types);
    if (people.isEmpty) return;
    final asked = _whoIsOff;
    final off = asked != null && listEquals(asked.people, people) ? asked.off : draft.whoHasNotificationsOff(_types);
    final ok = await _askNotify(context, people, off);
    if (ok != true || !mounted) return;
    final toasts = _toasts;
    final scope = ref.read(churchWritesProvider).scope();
    final PlanFinish finish;
    _savingHere = true;
    try {
      finish = await draft.finish(_types, told: true);
    } catch (e) {
      _savingHere = false;
      _saveFailed(e);
      return;
    }
    _savingHere = false;
    if (mounted && _leaveWhenSaved) {
      _leaveWhenSaved = false;
      context.pop();
    }
    void send() => unawaited(_toastTold(scope, toasts, finish.tell, onRetry: send));
    send();
  }

  /// Back pressed while saving for a date or 照片匯入: gone once saved,
  /// instead of opening it.
  bool _leaveWhenSaved = false;

  /// A save this page started is running. One started by a page before
  /// this one has nothing here to leave for: back asks as usual.
  bool _savingHere = false;

  /// What waited here not saved: said, and back no longer waits for it.
  void _saveFailed(Object e) {
    _leaveWhenSaved = false;
    if (mounted) showToast(context, saveErrorText(L10n.of(context), e));
  }

  /// Leaving with changes not saved: asked first, 放棄變更 drops them.
  /// While they are being saved, nothing to drop: gone once they are
  /// (完成 goes then anyway).
  Future<void> _askToLeave() async {
    if (_savingHere) {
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
    _savingHere = true;
    try {
      await draft.save();
    } catch (e) {
      _savingHere = false;
      _saveFailed(e);
      return false;
    }
    _savingHere = false;
    if (!mounted) return false;
    if (_leaveWhenSaved) {
      _leaveWhenSaved = false;
      context.pop();
      return false;
    }
    return true;
  }

  /// [day]'s own page, what was changed here saved first. Turned there to
  /// another month's day, back here on that month.
  Future<void> _openDay(Roster day) async {
    if (!await _saveFirst() || !mounted) return;
    final shown = dayPageShownProvider(day.type);
    ref.invalidate(shown);
    await context.push('/rosters/${day.type}/${day.day.key}');
    final last = mounted ? ref.read(shown) : null;
    if (last != null && last.firstOfMonth != day.day.firstOfMonth) await _showMonth(last.firstOfMonth);
  }

  /// Where toasts go, still there once this page is gone.
  BuildContext get _toasts => Navigator.of(context, rootNavigator: true).context;

  /// 不能服事的日子, from ⋯ and the picker.
  late final _unavailable = UnavailableOverview(context, ref);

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
    final canUndo = !view && ref.watch(planDraftProvider.select((d) => d.canUndo));

    // A read failed with nothing to show: said, with 重試, not an empty table.
    final failed = view
        ? [ref.watch(servicesProvider), ref.watch(savedRostersProvider)].any((v) => v.hasError && !v.hasValue)
        : ref.watch(rosterEditingErrorProvider(_type)) != null;

    Widget body;
    List<String> duties = const [];
    // The month shown, for 分享成圖片 to open at.
    var shown = thisMonth;
    _tableMonth = null;
    if (failed) {
      body = ErrorRetry(
        message: l10n.loadFailed,
        onRetry: () => readEditingAgain(ref, type: _type),
      );
    } else if (service == null || saved == null || !ready || !arranges.any) {
      body = const SizedBox.shrink();
    } else {
      // The months gone by ‹ has read (planPastProvider), watched only for
      // what shows: not built again as the page slides in when they are
      // read with nothing to add.
      final past = ref.watch(
        planPastProvider(
          _type,
        ).select((p) => (rosters: p.rosters, from: p.from, earlier: p.ready && !p.loading ? p.earlier : null)),
      );
      final window = _window.view(
        service: service,
        saved: saved,
        past: past.rosters,
        readFrom: past.from,
        earlier: past.earlier,
        today: today,
        arranges: arranges,
      );
      duties = window.duties;
      // Every day saved ahead, not only the month shown: the columns keep
      // their width from month to month.
      final ahead = [
        for (final r in saved)
          if (!r.isEvent && r.type == _type && !r.day.isBefore(today)) r,
      ];
      if (window.isTable) {
        final months = window.months;
        final at = window.month;
        shown = window.shown;
        _tableMonth = window.month;
        final swapDays = window.swapDays;
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _monthBar(l10n, window),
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
                      key: ValueKey((_type, _window.resets)),
                      page: at,
                      step: window.turn,
                      onTurn: (month) => _turningTo.value = month == at ? null : month,
                      onChanged: (month) => unawaited(_showMonth(month)),
                      swipe: false,
                      builder: (context, month) {
                        if (!months.contains(month)) return const Center(child: CircularProgressIndicator.adaptive());
                        final days = window.daysOf(month);
                        return _monthTable(
                          context,
                          month,
                          days,
                          window.dutiesOf(month),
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
        body = _list(context, window, ahead);
      }
    }

    final arranging = !view && service != null && arranges.any;
    // One duty: named here, in place of a column's name.
    final title = switch (duties) {
      _ when view => l10n.tabRosters,
      [final one] => l10n.planWeeksTitleOne(one),
      _ => l10n.planWeeksTitle,
    };
    // Services whose names do not fit a segmented control: the one shown is
    // the title, what the page is under it (#310).
    final screen = MediaQuery.sizeOf(context).width - MediaQuery.paddingOf(context).horizontal;
    final titled = mine.any((s) => s.id == _type) && ServiceTitle.replaces(context, mine, screen);
    // Either side of the title as wide as the other, so it stands in the
    // middle of the screen however long it is: room for two buttons, or
    // ⋯ and 完成 where wider.
    double sideFor(double done) =>
        math.max(2 * kMinInteractiveDimension, (arranging ? kMinInteractiveDimension : 0) + done);
    final titleWidth = titled
        ? ServiceTitle.widthOf(context, service!.name, caption: title)
        : textSize(context, title, Theme.of(context).appBarTheme.titleTextStyle, maxScale: appBarTitleMaxScale).width;
    // Words wider than the tick's room cut a title that needs theirs.
    bool cuts(double done) =>
        sideFor(done) > sideFor(kMinInteractiveDimension) && titleWidth > screen - 2 * sideFor(done);
    final (done, doneWidth) = view ? (null, 0.0) : _doneButton(l10n, cuts: cuts, onPressed: saving ? null : _finish);
    final side = sideFor(doneWidth);
    final barHeight = titled ? ServiceTitle.barHeight(context, service!.name, screen - 2 * side, caption: title) : null;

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
          centerTitle: true,
          // None: the buttons have their own room inside, and the title all it can.
          titleSpacing: 0,
          toolbarHeight: barHeight,
          leadingWidth: side,
          automaticallyImplyLeading: false,
          leading: Row(
            children: [
              if (ModalRoute.of(context)?.impliesAppBarDismissal ?? false) const BackButton(),
              if (arranging) _undoButton(l10n, enabled: canUndo),
            ],
          ),
          title: titled
              ? ServiceTitle(services: mine, selected: service!, onSelected: _switchTo, caption: title)
              : Text(title, textAlign: TextAlign.center), // cut short, centred still
          actions: [
            SizedBox(
              width: side,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: view
                    ? [
                        if (service != null) ...[
                          IconButton(
                            tooltip: l10n.shareRosterTitle,
                            icon: const Icon(Symbols.ios_share_rounded),
                            onPressed: () =>
                                showShareRoster(context, serviceType: _type, month: shown, everyDuty: true),
                          ),
                        ],
                      ]
                    : savingActions([if (arranging) _menu(l10n, thisMonth, shown), done!]),
              ),
            ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (mine.length > 1 && !titled) ServiceSegments(services: mine, selected: _type, onSelected: _switchTo),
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

  /// Another service's days in place of these. The month looked at stays:
  /// the other's table opens at it when it has days then.
  void _switchTo(String type) {
    _turningTo.value = null;
    setState(() {
      _type = type;
      _window.switched();
    });
  }

  /// The one duty's days down the months: as many as fill the screen twice
  /// over at first, more joining on as its end nears.
  Widget _list(BuildContext context, PlanMonthsView window, List<Roster> ahead) {
    // Opening, enough months to fill the screen twice over.
    final fill = MediaQuery.sizeOf(context).height * 2;
    double tall(List<PlanMonth> ms) =>
        ms.length * DayListLayout.monthHeight(MediaQuery.textScalerOf(context)) +
        ms.fold(0, (n, m) => n + m.days.length) * _rowHeight(context);
    final months = _window.list(window, fills: (ms) => tall(ms) >= fill);
    final back = window.listBack;
    return _table(
      context,
      months,
      window.duties,
      ahead,
      onEarlier: back == null ? null : () => unawaited(_showMonth(back)),
    );
  }

  /// What each day shows in the table, worked out once a build: a day
  /// gone by its names alone ([RosterSurface.gone]); in 表格 my own
  /// ([RosterSurface.table]); a day to arrange, how many duties and who
  /// cannot serve it ([RosterSurface.arranging]), everyone's 不能服事的日子.
  ShownRoster Function(Roster day) _shownDays(Day today) {
    final everyone = widget.readOnly
        ? const <String, UnavailableDays>{}
        : ref.watch(unavailableDaysProvider).value ?? const <String, UnavailableDays>{};
    final me = ref.watch(uidProvider);
    final shown = Map<Roster, ShownRoster>.identity();
    return (day) => shown[day] ??= shownRoster(
      day,
      on: day.day.isBefore(today)
          ? RosterSurface.gone
          : widget.readOnly
          ? RosterSurface.table
          : RosterSurface.arranging,
      unavailable: everyone,
      me: me,
    );
  }

  /// How wide the columns are at least, kept from build to build.
  final _widths = ColumnWidths();

  /// [ColumnWidths.wanted], measured as the cells draw.
  double _columnWidth(
    BuildContext context, {
    required Iterable<String> heads,
    required Set<String> duties,
    required Iterable<Roster> days,
    int lines = 1,
    double least = ColumnWidths.narrowest,
  }) {
    final ruler = TextRuler.of(context);
    final width = _widths.wanted(ruler, heads: heads, duties: duties, days: days, lines: lines, least: least);
    ruler.dispose();
    return width;
  }

  /// [role] on [day] in either table, [shown] as the day shows: only to
  /// look at in 表格 or on a day gone by; else to pick, hold and trade, with
  /// [swapDays] those 和別週交換 offers. [page]: the month's table it is in,
  /// null for the one duty's list. [people]: who is in it as laid out.
  Widget _dutyCell(
    BuildContext context, {
    required Day? page,
    required Roster day,
    required String role,
    required ShownRoster shown,
    required PeopleLayout people,
    required List<Roster> swapDays,
    required Day today,
    required BorderSide border,
    bool top = false,
    bool alone = false,
  }) {
    if (widget.readOnly || day.day.isBefore(today)) {
      return _ViewCell(
        roster: day,
        role: role,
        shown: shown.duty(role),
        people: people,
        today: today,
        border: border,
        top: top,
      );
    }
    return _DutyCell(
      key: _keyOf(day, role),
      roster: day,
      role: role,
      shown: shown.duty(role),
      people: people,
      today: today,
      border: border,
      looks: _looks,
      fade: _faded,
      top: top,
      nameKey: (name) => _nameKeyOf(day, role, name),
      // While someone is held, only the days of their duty they can go to
      // stay.
      faded: () {
        final lift = _lift ?? _lastLift;
        return lift != null && (lift.role != role || !_swapRule.canPersonSwapTo(role, lift.from, lift.person, day));
      },
      lit: () {
        final lift = _lift;
        return lift?.to?.id == day.id && lift?.role == role && lift!.away.isEmpty ||
            _flash.contains(_cellId(day, role));
      },
      onTap: (duty) => _pick(day, duty, swapDays),
      onLift: (cell, d) => _liftStart(page, cell, day, role, swapDays, d),
      alone: alone,
      onSwap: swapDays.any((d) => canSwapDuty(role, day, d))
          ? (duty) => pickDayToSwap(context, ref, day, duty, swapDays, via: RosterVia.plan)
          : null,
      canUnlist: (duty, name) => canTakeOffList(ref, day, duty, name),
      onUnlist: (duty, name) => takeOffDutyList(context, ref, day, duty, name, RosterVia.plan),
    );
  }

  /// The picker for [duty] on [day], as a cell's tap opens it: its last
  /// line opens 不能服事的日子 over it.
  Future<void> _pick(Roster day, Duty duty, List<Roster> swapDays) {
    final type = _type;
    return pickPeople(
      context,
      ref,
      day,
      duty,
      via: RosterVia.plan,
      swapDays: swapDays,
      showUnavailable: () => _unavailable.show(type, ref.read(todayProvider).firstOfMonth),
    );
  }

  /// A day's row down the one duty's list.
  static double _rowHeight(BuildContext context) =>
      DayListLayout.rowHeight(MediaQuery.textScalerOf(context), Theme.of(context).platform);

  /// The one duty's list (or none's): the dates stay at the start, the rest
  /// scrolls both ways; each month starts under its name. Only the cells on
  /// screen are built, however many months there are. [onEarlier]: 顯示上個月
  /// over it, to the month gone by before, as the 服事表 tab's 之前的服事表.
  Widget _table(
    BuildContext context,
    List<PlanMonth> months,
    List<String> duties,
    List<Roster> everyArranged, {
    VoidCallback? onEarlier,
  }) {
    final c = AppColors.of(context);
    final today = ref.watch(todayProvider);
    final rowHeight = _rowHeight(context);
    final monthHeight = DayListLayout.monthHeight(MediaQuery.textScalerOf(context));
    final line = BorderSide(color: c.separator, width: 0.5);

    final shownOf = _shownDays(today);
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
    // A month's name (its first day) or a day.
    final rows = <Object>[
      for (final m in months) ...[m.month, ...m.days],
    ];
    laid.pinnedTop = 0;
    final dateRuler = TextRuler(
      base: DefaultTextStyle.of(context).style,
      scaler: MediaQuery.textScalerOf(context),
      direction: Directionality.of(context),
    );
    final dateWidth = laid.pinnedStart = DayListLayout.widthFor(dateRuler, days);
    dateRuler.dispose();
    laid.liftAxis = Axis.vertical;
    final columnWidth = _columnWidth(context, heads: duties, duties: duties.toSet(), days: everyArranged);

    Widget cellAt(TableVicinity at) {
      final role = at.column == 0 ? null : duties[at.column - 1];
      switch (rows[at.row]) {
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
              shown: shownOf(day),
              today: today,
              border: line,
              onTap: () => _openDay(day),
            ),
          );
        case final Roster day when shownOf(day).noService:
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
                          noServiceLine(L10n.of(context), offReasonOf(L10n.of(context), shownOf(day))),
                          softWrap: false,
                          overflow: TextOverflow.visible,
                          style: AppText.subheadline.copyWith(color: c.secondaryLabel),
                        ),
                      ),
                    ),
            ),
          );
        case final Roster day:
          return _dutyCell(
            context,
            page: null,
            day: day,
            role: role!,
            shown: shownOf(day),
            people: PeopleLayout.inLine(shownOf(day).duty(role)?.people ?? const []),
            swapDays: shown,
            today: today,
            border: line,
            alone: duties.length == 1,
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
              pinnedColumnCount: 1,
              rowCount: rows.length,
              columnCount: duties.length + 1,
              rowBuilder: (row) => TableSpan(
                extent: FixedTableSpanExtent(rows[row] is Day ? monthHeight : rowHeight),
                padding: row == rows.length - 1 ? const TableSpanPadding(trailing: Space.xl) : null,
              ),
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

  /// ‹ 2026年12月 ›, as 分享成圖片 has it: the months with days of
  /// [window], its month shown; before the first, the month gone by before
  /// them with a roster; nothing after the last. 空格 are under each date
  /// of the table ([_DayHead]), not here: they turn with the month.
  Widget _monthBar(L10n l10n, PlanMonthsView window) => ValueListenableBuilder(
    valueListenable: _turningTo,
    builder: (context, turningTo, _) {
      final at = turningTo ?? window.month;
      final prev = at == null ? null : window.turn(at, -1);
      final next = at == null ? null : window.turn(at, 1);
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
          onPressed: prev == null || _window.going != null ? null : () => unawaited(_showMonth(prev)),
        ),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 160),
            child: Text(
              switch (_window.going ?? at) {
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
          onPressed: next == null || _window.going != null ? null : () => unawaited(_showMonth(next)),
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
    final shown = await _window.show(
      month,
      readFrom: ref.read(past).from,
      readEarlier: ref.read(past.notifier).showEarlier,
      changed: () {
        if (mounted) setState(() {});
      },
    );
    if (!mounted) return;
    if (!shown) {
      showToast(context, L10n.of(context).loadFailed);
      return;
    }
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
    final shownOf = _shownDays(today);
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

    // 空格 under each date: only where I arrange, from today on; 表格 has
    // none. This month's, built with its page: it turns with it.
    final l10n = L10n.of(context);
    final gaps = widget.readOnly
        ? const <Day, int>{}
        : emptyCellsByDay(days, duties, ref.watch(arrangesProvider(_type)), today: today);
    String? emptyOf(ShownRoster day) => switch (gaps[day.roster.day]) {
      final n? => l10n.planEmptyCells(n),
      null => null,
    };
    final ruler = TextRuler.of(context);
    final dateWidth = DayHeadLayout.widthFor(ruler, days);
    final startWidth = laid.pinnedStart = byDuty ? MonthLayout.startWidthFor(ruler, duties) : dateWidth;
    ruler.dispose();
    final wanted = _columnWidth(
      context,
      heads: byDuty ? const [] : duties,
      duties: duties.toSet(),
      days: everyArranged,
      lines: 2,
      least: byDuty ? dateWidth : ColumnWidths.narrowest,
    );
    final across = byDuty ? days.length : duties.length;
    final down = byDuty ? duties.length : days.length;
    // Laid out once, the heights measured at the columns' width.
    return LayoutBuilder(
      builder: (context, box) {
        final cols = planColumns(room: box.maxWidth - startWidth, wanted: wanted, count: across, peek: _peek);
        final least = Space.minTap(platform) + Space.s;
        final ruler = TextRuler.of(context);
        final layout = MonthLayout(
          ruler: ruler,
          days: [for (final day in days) shownOf(day)],
          duties: duties,
          byDuty: byDuty,
          startWidth: startWidth,
          dateWidth: dateWidth,
          cellWidth: cols.width,
          least: least,
          border: line.width,
          empty: emptyOf,
        );
        ruler.dispose();
        laid.pinnedTop = layout.headHeight;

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
              child: _DayHead(
                shown: shownOf(day),
                today: today,
                border: line,
                empty: emptyOf(shownOf(day)),
                onTap: () => _openDay(day),
              ),
            );
          }
          if (at.row == 0) {
            return Container(
              padding: MonthLayout.headPadding,
              alignment: AlignmentDirectional.topStart,
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(bottom: line),
              ),
              child: Text(
                layout.dutyName(duties[at.column - 1]),
                style: MonthLayout.headStyle.copyWith(color: c.secondaryLabel),
              ),
            );
          }
          if (at.column == 0) {
            return Container(
              padding: MonthLayout.dutyNamePadding,
              alignment: AlignmentDirectional.centerStart,
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(bottom: line),
              ),
              child: Text(
                layout.dutyName(duties[at.row - 1]),
                style: MonthLayout.dutyNameStyle.copyWith(color: c.secondaryLabel),
              ),
            );
          }
          final (day, role) = byDuty
              ? (days[at.column - 1], duties[at.row - 1])
              : (days[at.row - 1], duties[at.column - 1]);
          final shown = shownOf(day);
          final people = layout.cell(shown, role);
          if (shown.noService) {
            // A day a row: 沒有聚會 and why in the day's first cell, at its
            // top, running on over the rest of its row. (A day a column is
            // one block, merged in [cellBuilder].) Nothing to pick or drop
            // on; tapping opens the day, where it is undone.
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openDay(day),
              child: Container(
                padding: people.padding,
                alignment: AlignmentDirectional.topStart,
                decoration: BoxDecoration(border: Border(bottom: line)),
                child: role != duties.first
                    ? null
                    : Text(
                        noServiceLine(L10n.of(context), offReasonOf(L10n.of(context), shown)),
                        softWrap: false,
                        overflow: TextOverflow.visible,
                        style: _noServiceStyle.copyWith(color: c.secondaryLabel),
                      ),
              ),
            );
          }
          return _dutyCell(
            context,
            page: month,
            day: day,
            role: role,
            shown: shown,
            people: people,
            swapDays: swapDays,
            today: today,
            border: line,
            top: !byDuty,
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
              extent: FixedTableSpanExtent(i == 0 ? layout.headHeight : layout.rowHeights[i - 1]),
              padding: i == down ? const TableSpanPadding(trailing: Space.xl) : null,
            ),
            columnBuilder: (i) => TableSpan(extent: FixedTableSpanExtent(i == 0 ? startWidth : cols.width)),
            cellBuilder: (context, at) => switch (byDuty && at.row > 0 && at.column > 0 ? days[at.column - 1] : null) {
              // A day a column with no meeting: one block from its first
              // duty's row to its last, its rows no taller for it.
              final day? when shownOf(day).noService => TableViewCell(
                rowMergeStart: 1,
                rowMergeSpan: down,
                child: NoServiceBlock(
                  reason: offReasonOf(L10n.of(context), shownOf(day)) ?? '',
                  onTap: () => _openDay(day),
                ),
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
    if (metrics == null || metrics.axis != Axis.vertical) return false;
    if (metrics.extentAfter < metrics.viewportDimension && _window.join()) setState(() {});
    return false;
  }
}

/// One [DateLine] under a date, as [DayListLayout] or [DayHeadLayout] laid
/// it out: a 特別活動 in its colour, the rest grey.
Widget _dateLine(BuildContext context, DateLine line) {
  final c = AppColors.of(context);
  Text text(TextStyle style) => Text(line.text, maxLines: line.maxLines, overflow: TextOverflow.ellipsis, style: style);
  return switch (line) {
    ThemeLine() => DayTheme(line.text, style: line.style, maxLines: line.maxLines),
    TagLine(:final tag, more: 0) => text(line.style.copyWith(color: EventColors.of(context, tag.color ?? 0).fg)),
    TagLine(:final tag, :final more) => Row(
      children: [
        Flexible(child: text(line.style.copyWith(color: EventColors.of(context, tag.color ?? 0).fg))),
        Text(' +$more', maxLines: 1, style: line.style.copyWith(color: c.secondaryLabel)),
      ],
    ),
    MoreLine() || WeekdayLine() => Text(line.text, maxLines: 1, style: line.style.copyWith(color: c.secondaryLabel)),
    // Orange, as a 特別活動 of that colour is, but not bold: something to
    // do, not a 紅點 (a badge is for notifications).
    EmptyLine() => text(line.style.copyWith(color: EventColors.of(context, 1).fg)),
  };
}

/// A day at the start of its row down the one duty's list, as
/// [DayListLayout] lays it out: the day's number, then what is under it,
/// each a line. Tapping it opens the day, where they are in full.
class _DateCell extends StatelessWidget {
  const _DateCell({
    required this.shown,
    required this.today,
    required this.border,
    required this.onTap,
  });

  final ShownRoster shown;
  final Day today;
  final BorderSide border;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final day = shown.roster.day;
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
                style: DayListLayout.dayStyle.copyWith(
                  color: shown.noService || day.isBefore(today)
                      ? c.secondaryLabel
                      : day == today
                      ? c.accent
                      : c.label,
                  height: DayListLayout.dayHeight,
                ),
              ),
              for (final line in DayListLayout.lines(shown)) _dateLine(context, line),
            ],
          ),
        ),
      ),
    );
  }
}

/// How many duties someone has at the day's 聚會, two or more
/// ([ShownName.atOnce]): a small grey number raised after their name, as
/// [AtOnceCount] measures it. Only on 安排服事.
class _Count extends StatelessWidget {
  const _Count(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Text(
    '$count',
    maxLines: 1,
    softWrap: false,
    textHeightBehavior: const TextHeightBehavior(applyHeightToFirstAscent: false, applyHeightToLastDescent: false),
    style: AtOnceCount.style.copyWith(color: AppColors.of(context).secondaryLabel),
  );
}

/// 沒有聚會 in a month's table.
const _noServiceStyle = AppText.footnote;

/// A day at the top of its column, or the start of its row, along a month,
/// as [DayHeadLayout] lays it out: the day's number and its weekday on one
/// line at the top, what is under them after. Every day's as tall as the
/// tallest, so the dates stay on one line across. Tapping it opens the
/// day, where they are in full.
class _DayHead extends StatelessWidget {
  const _DayHead({required this.shown, required this.today, required this.border, this.empty, required this.onTap});

  final ShownRoster shown;

  /// 空格, as said under the date ([EmptyLine]); null for none.
  final String? empty;
  final Day today;
  final BorderSide border;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final day = shown.roster.day;
    return Semantics(
      button: true,
      label: l10n.planOpenDay(dayLabel(l10n, day, today)),
      value: empty,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: DayHeadLayout.padding,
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
                    style: DayHeadLayout.dayStyle.copyWith(
                      color: shown.noService || day.isBefore(today)
                          ? c.secondaryLabel
                          : day == today
                          ? c.accent
                          : c.label,
                    ),
                  ),
                  const SizedBox(width: DayHeadLayout.gap),
                  Flexible(
                    child: Text(
                      DateFormat.E().format(day.midnight),
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      softWrap: false,
                      style: DayHeadLayout.weekdayStyle.copyWith(color: c.secondaryLabel),
                    ),
                  ),
                ],
              ),
              for (final line in DayHeadLayout.lines(shown, empty: empty)) _dateLine(context, line),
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
    required this.canUnlist,
    required this.onUnlist,
    required this.shown,
    required this.people,
    this.top = false,
    this.nameKey,
  });

  final Roster roster;

  /// [role] on the day as it shows ([RosterSurface.arranging]): who is on
  /// it, how many duties at the day's 聚會 those on two or more have, who
  /// marked the day as one they cannot serve (#91, greyed). Null: the day
  /// has no such duty.
  final ShownDuty? shown;

  /// Who is on it as laid out, and the cell's padding.
  final PeopleLayout people;

  /// At the top of the cell, level with the date starting a day's row;
  /// else down its middle.
  final bool top;

  /// Each of several names' key, to find the one held or dropped on.
  final GlobalKey Function(String name)? nameKey;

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

  /// Whether a name on [duty] can be taken off its list, and doing so:
  /// the held name's 移出名單, for screen readers in place of holding.
  final bool Function(Duty duty, String name) canUnlist;
  final void Function(Duty duty, String name) onUnlist;

  /// The only duty shown: a list of days, not a table, with no duty's
  /// name above to line up under.
  final bool alone;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final duty = shown?.duty;
    final people = shown?.people ?? const <ShownName>[];
    // Read out whole, though only two show.
    final text = duty == null
        ? '—'
        : (people.isEmpty
              ? l10n.nobodyYet
              : [
                  for (final n in people)
                    [
                      n.name,
                      if (n.unavailable) l10n.pickerUnavailable,
                      if (n.atOnce case final count?) l10n.planDutiesThatDay(count),
                    ].join(', '),
                ].join(l10n.listSeparator));
    return Semantics(
      button: true,
      label: '$role, ${dayLabel(l10n, roster.day, today)}',
      value: text,
      customSemanticsActions: {
        if (onSwap case final swap? when duty != null)
          CustomSemanticsAction(label: l10n.pickerSwapDay): () => swap(duty),
        // What holding a name opens, said to a screen reader: 換人 is the
        // tap; 移出名單 names whom, a cell having several. Asked only when
        // one is on, each name's check builds a list.
        if (duty != null && MediaQuery.accessibleNavigationOf(context)) ...{
          CustomSemanticsAction(label: l10n.holdReplacePerson): () => onTap(duty),
          for (final n in people)
            if (canUnlist(duty, n.name))
              CustomSemanticsAction(label: l10n.pickerTakeOff(n.name, duty.role)): () => onUnlist(duty, n.name),
        },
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
                padding: this.people.padding,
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
              ? EmptySlot(wide: alone)
              : _People(this.people, keyOf: people.length > 1 ? nameKey : null),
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
    required this.shown,
    required this.people,
    required this.today,
    required this.border,
    this.top = false,
  });

  final Roster roster;
  final String role;

  /// [role] on the day as it shows ([RosterSurface.table], my own marked;
  /// [RosterSurface.gone]); null, the day has no such duty.
  final ShownDuty? shown;

  /// As [_DutyCell.people].
  final PeopleLayout people;
  final Day today;
  final BorderSide border;

  /// As [_DutyCell.top].
  final bool top;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final duty = shown?.duty;
    final people = shown?.people ?? const <ShownName>[];
    final gone = roster.day.isBefore(today);
    final mine = shown?.mine ?? false;
    return Semantics(
      label: '$role, ${dayLabel(l10n, roster.day, today)}',
      value: duty == null
          ? '—'
          : (people.isEmpty ? l10n.nobodyYet : [for (final n in people) n.name].join(l10n.listSeparator)),
      selected: mine,
      excludeSemantics: true,
      child: Container(
        padding: this.people.padding,
        alignment: top ? AlignmentDirectional.topStart : AlignmentDirectional.centerStart,
        decoration: BoxDecoration(
          color: mine ? c.accentSoft : null,
          border: Border(bottom: border),
        ),
        child: switch (duty) {
          null => Text('—', style: AppText.subheadline.copyWith(color: c.tertiaryLabel)),
          _ when people.isEmpty && gone => null,
          _ when people.isEmpty => Text(l10n.nobodyYet, style: AppText.subheadline.copyWith(color: c.secondaryLabel)),
          _ => _People(this.people, grey: gone),
        },
      ),
    );
  }
}

/// Who is in a cell, as [PeopleLayout] lays them out: a person a line (or
/// two along a month), the count of more after the second or under it.
/// Mine in bold, in the accent (表格); greyed, who marked the day as one
/// they cannot serve (#91), or all of them when [grey] (a day gone by); on
/// two duties or more at the day's 聚會, a [_Count] raised after the name, kept
/// when it is cut short.
class _People extends StatelessWidget {
  const _People(this.layout, {this.keyOf, this.grey = false});

  final PeopleLayout layout;

  /// All of them greyed: a day gone by.
  final bool grey;

  /// Each name's key, to find it on screen.
  final GlobalKey Function(String name)? keyOf;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final style = PeopleLayout.nameStyle.copyWith(color: grey ? c.secondaryLabel : c.label);
    Widget text(NameLayout n) => Text(
      n.text,
      key: keyOf?.call(n.name.name),
      maxLines: n.maxLines,
      softWrap: n.softWrap,
      overflow: n.cut ? TextOverflow.ellipsis : null,
      style: switch (n.name) {
        ShownName(mine: true) => n.style.copyWith(color: c.accent),
        ShownName(unavailable: true) => style.copyWith(color: c.secondaryLabel),
        _ => style,
      },
    );

    // Raised: its top at the top of the name's first line's letters.
    final countTop = MediaQuery.textScalerOf(context).scale(2);
    Widget line(NameLayout n) => switch (n.name.atOnce) {
      final count? => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(child: text(n)),
          const SizedBox(width: AtOnceCount.gap),
          Padding(
            padding: EdgeInsets.only(top: countTop),
            child: _Count(count),
          ),
        ],
      ),
      // Kept off the end padding a [_Count] beside it may take.
      null when layout.spare > 0 => Padding(
        padding: EdgeInsetsDirectional.only(end: layout.spare),
        child: text(n),
      ),
      null => text(n),
    };
    final more = Text('+${layout.more}', maxLines: 1, style: style.copyWith(color: c.secondaryLabel));
    final names = layout.names;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, n) in names.indexed)
          if (layout.more > 0 && i == names.length - 1 && layout.moreInLine)
            // The count after the second, the row's two lines kept.
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: line(n)),
                const SizedBox(width: Space.xs),
                more,
              ],
            )
          else ...[
            if (i > 0 && layout.gap > 0) SizedBox(height: layout.gap),
            line(n),
            if (layout.more > 0 && i == names.length - 1) more,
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
    required this.swapDays,
    required this.bounds,
  }) : start = at;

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

  /// Where it was picked up, and whether the finger has moved from there.
  final Offset start;
  bool moved = false;

  /// The days its duty can be traded with, as for a tap on the cell.
  final List<Roster> swapDays;
  Offset at;
  Roster? to;
  String? toPerson;

  /// Who letting go here would put on a day they cannot serve (#169).
  List<SwapAway> away = const [];

  /// Let go where it cannot go: where it goes back to, and what then.
  Offset? home;
  VoidCallback? onHome;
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
    final card = Material(
      color: c.surfaceRaised,
      elevation: 8,
      borderRadius: BorderRadius.circular(Radii.s),
      child: Container(
        width: lift.size.width,
        height: lift.size.height,
        padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: Space.xs),
        alignment: AlignmentDirectional.centerStart,
        child: _People(PeopleLayout.inLine([ShownName(lift.person)])),
      ),
    );
    Widget at(Offset finger) {
      final topLeft = overlay.globalToLocal(finger - lift.grab);
      final width = overlay.size.width;
      final away = lift.away;
      return Stack(
        children: [
          Positioned(left: topLeft.dx, top: topLeft.dy, child: card),
          // Who cannot serve which day, over it: there, letting go
          // changes nothing (#169).
          if (away.isNotEmpty)
            Positioned(
              left: Space.m,
              right: Space.m,
              bottom: overlay.size.height - topLeft.dy + Space.s,
              child: Align(
                alignment: Alignment(
                  width <= 2 * Space.m
                      ? 0
                      : ((topLeft.dx + lift.size.width / 2 - Space.m) / (width - 2 * Space.m) * 2 - 1).clamp(-1, 1),
                  0,
                ),
                child: _AwaySaid(swapAwayText(L10n.of(context), away)),
              ),
            ),
        ],
      );
    }

    final home = lift.home;
    return Positioned.fill(
      child: IgnorePointer(
        child: home == null
            ? at(lift.at)
            : TweenAnimationBuilder<Offset>(
                tween: Tween(begin: lift.at, end: home),
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                onEnd: lift.onHome,
                builder: (context, finger, _) => at(finger),
              ),
      ),
    );
  }
}

/// Over the one held, where letting go would put someone on a day they
/// cannot serve: who, and which day.
class _AwaySaid extends StatelessWidget {
  const _AwaySaid(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: Space.xs),
      decoration: BoxDecoration(color: c.label, borderRadius: BorderRadius.circular(Radii.s)),
      child: Text(text, style: AppText.footnote.copyWith(color: c.background)),
    );
  }
}

Rect _globalRect(BuildContext context) {
  final box = context.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Asks before telling [people] (通知 N 位同工): their names, and once [off]
/// says who has notifications off (#341), those apart under a line of their
/// own. Shown at once, not waiting for it.
Future<bool?> _askNotify(BuildContext context, List<PlannedPerson> people, Future<Set<String>> off) {
  final l10n = L10n.of(context);
  final everyone = people.map((p) => p.name).join(l10n.listSeparator);
  final shown = ProviderScope.containerOf(context, listen: false).read(showNotificationsOffProvider);
  return askChoice(
    context,
    title: l10n.planNotifyAsk(people.length),
    message: shown ? null : everyone,
    content: !shown
        ? null
        : (align) => FutureBuilder(
            future: off,
            builder: (context, asked) {
              final off = asked.data ?? const <String>{};
              String names(bool Function(PlannedPerson p) which) =>
                  people.where(which).map((p) => p.name).join(l10n.listSeparator);
              final missing = people.where((p) => off.contains(p.id)).length;
              if (missing == 0) return BalancedText(everyone, textAlign: align);
              final parts = Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (missing < people.length) BalancedText(names((p) => !off.contains(p.id)), textAlign: align),
                  if (missing < people.length) const SizedBox(height: Space.m),
                  BalancedText(
                    l10n.planNotifyOff(missing),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                    textAlign: align,
                  ),
                  const SizedBox(height: 2),
                  BalancedText(names((p) => off.contains(p.id)), textAlign: align),
                ],
              );
              // An iPhone alert scrolls what is in it already.
              return Theme.of(context).platform == TargetPlatform.iOS ? parts : SingleChildScrollView(child: parts);
            },
          ),
    yes: l10n.planNotifyNow,
    no: l10n.cancel,
  );
}

/// Sends [tell] (PlanFinish.tell) and says how many it told in a toast
/// from [toasts]; a failure is said with 重試 ([onRetry]), in [scope] only.
Future<void> _toastTold(
  WriteScope scope,
  BuildContext toasts,
  Future<PlannedNotice> Function() tell, {
  required VoidCallback onRetry,
}) async {
  final l10n = L10n.of(toasts);
  // Another account signed in as it was saved: not told in its name.
  if (!scope.sameAccount) return;
  try {
    final told = await tell();
    if (toasts.mounted && told.people > 0) {
      showToast(toasts, told.later ? l10n.planNotifiedLater(told.people) : l10n.planNotified(told.people));
    }
  } catch (e) {
    if (toasts.mounted) showChurchToast(scope, toasts, errorText(l10n, e), onRetry: onRetry);
  }
}
