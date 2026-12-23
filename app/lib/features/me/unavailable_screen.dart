import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/design/swipe_pager.dart';
import '../../core/design/tokens.dart';
import '../../data/backend.dart';
import '../../domain/day.dart';
import '../../domain/limits.dart';
import '../../domain/models.dart';
import '../../domain/swap.dart';
import '../../domain/schedule.dart';
import '../../l10n/app_localizations.dart';
import '../../state/church_writes.dart';
import '../../state/providers.dart';
import '../../state/unavailable_draft.dart';
import '../common/church_toast.dart';
import '../common/errors.dart';
import '../rosters/format.dart';
import '../rosters/rosters_screen.dart' show selectedServiceProvider;
import '../rosters/swap_asking.dart';
import '../../state/session.dart';
import '../common/saving_indicator.dart';

/// 不能服事的日子 (#91): the days I cannot serve, whole days in every
/// service, a month at a time through next December (monthsThroughNextYear). A tap marks a day or
/// clears it; a drag marks the days it crosses, or clears them when it
/// starts on a marked one. Each change shows at once and is kept in turn. Only those who arrange rosters see them,
/// with what I wrote about each stretch. Asked by 通知同工填, it opens on the
/// first month asked, the months asked above it to go to, with 送出 (都可以服事 with none of those days marked)
/// at the bottom until I send; changes after go on being kept. A day I
/// already serve on is not marked: it asks me to 找人代／交換 first
/// (servingBetween), so only one marked before it was served on is listed
/// as 這幾天你已經被排到.
class UnavailableScreen extends ConsumerStatefulWidget {
  const UnavailableScreen({super.key});

  @override
  ConsumerState<UnavailableScreen> createState() => _UnavailableScreenState();
}

class _UnavailableScreenState extends ConsumerState<UnavailableScreen> with _KeepsUnavailable {
  @override
  String? get _owner => null;

  @override
  Future<void> _edit(UnavailableSpan span, List<({String key, String label})> options) async {
    final today = ref.read(todayProvider);
    final edit = await showAppSheet<_Edit>(
      context,
      backgroundColor: AppColors.of(context).background,
      builder: (context) => _SpanEditor(
        title: _spanLabel(span, today),
        span: span,
        options: options,
        onDone: (edit) => Navigator.pop(context, edit),
      ),
    );
    if (edit != null && mounted) await _change(span, edit);
  }

  /// Which month shows: this one, or so many after it.
  var _page = 0;

  /// Whether it has opened on the month asked, once what was asked is
  /// known, and on which ask (when it was made). Another ask known later,
  /// as when the backend's comes after one remembered on the phone, opens on
  /// its month too, unless I have moved to another month myself.
  var _opened = false;
  DateTime? _openedOn;
  var _moved = false;

  var _sending = false;

  /// The day served on being asked about, shown held till it is answered.
  Day? _held;

  /// 送出 or 都可以服事: once the days on their way are kept. Not when
  /// they were refused: what was asked for is not what was kept, and the
  /// toast has said why.
  Future<void> _send({required bool free, required Day month}) async {
    final l10n = L10n.of(context);
    final data = ref.churchData;
    final telemetry = ref.read(telemetryProvider);
    setState(() => _sending = true);
    try {
      if (!await ref.read(unavailableDraftProvider(_owner).notifier).written) return;
      await data.sendUnavailable(month: month);
      telemetry.logEvent('unavailable_send', {'free': free});
    } catch (e) {
      if (mounted) showToast(context, errorText(l10n, e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// What is at the bottom, by month (#128h): 送出 for the month showing
  /// (都可以服事 with none of its days marked) while it is not sent; once it
  /// is, that said, and the months still to send. Nothing when nothing was
  /// asked, or all of it is gone by.
  Widget? _bottom(L10n l10n, AppColors c, UnavailableAsked? asked, UnavailableDays days, Day today) {
    if (asked == null || !asked.currentOn(today)) return null;
    final shown = Day(today.year, today.month + _page, 1);
    String name(Day m) => DateFormat.MMM().format(m.midnight);
    final left = asked.unsentOn(today);
    if (left.contains(shown)) {
      final free = days.during(shown, shown.lastOfMonth) == null;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.m),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Many do not know yet what comes later (2026-11-24).
              Text(
                l10n.unavailableSendNote,
                textAlign: TextAlign.center,
                style: AppText.footnote.copyWith(color: c.secondaryLabel),
              ),
              const SizedBox(height: Space.s),
              PrimaryButton(
                label: free ? l10n.unavailableMonthAllFree(name(shown)) : l10n.unavailableSendMonth(name(shown)),
                busy: _sending,
                // Held till what I serve on is known: the days tapped meanwhile are kept first.
                onPressed: _pending.isEmpty ? () => _send(free: free, month: shown) : null,
              ),
            ],
          ),
        ),
      );
    }
    final said = left.isEmpty
        ? l10n.unavailableSent
        : asked.asks(shown)
        ? l10n.unavailableMonthSent(name(shown))
        : null;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (said != null)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Symbols.check_circle_rounded, fill: 1, size: 20, color: c.success),
                  const SizedBox(width: Space.xs + 2),
                  Text(said, style: AppText.subheadline.copyWith(color: c.secondaryLabel)),
                ],
              ),
            if (left.isNotEmpty) ...[
              if (said != null) const SizedBox(height: Space.xs),
              Text(
                l10n.unavailableMonthsLeft(left.map(name).join(l10n.listSeparator)),
                textAlign: TextAlign.center,
                style: AppText.footnote.copyWith(color: c.secondaryLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// What I serve on [from] to [to] that marking them waits on.
  List<MyService> _serving(Day from, Day to) {
    final uid = ref.read(uidProvider);
    if (uid == null) return const [];
    final mine = ref.read(myServicesProvider).value ?? const <MyService>[];
    return servingBetween([for (final s in mine) s.roster], uid, from, to);
  }

  /// Whether what I serve on is known, or cannot be: till then a day is
  /// not marked, as it might be one I serve on.
  bool get _servingKnown {
    final mine = ref.read(myServicesProvider);
    return mine.hasValue || mine.hasError;
  }

  /// Days tapped or dragged over before what I serve on is known: shown
  /// marked, kept or asked about once it is (see [_settlePending]).
  final _pending = <Day>{};

  /// [days] with the pending ones marked.
  UnavailableDays _withPending(UnavailableDays days) {
    var out = days;
    for (final d in _pending) {
      out = out.add(d, d);
    }
    return out;
  }

  /// What I serve on is known, or cannot be: the pending days are marked as
  /// a tap on each would have, the first one I serve on asking.
  void _settlePending() {
    if (_pending.isEmpty || !_servingKnown || !mounted) return;
    final days = [..._pending]..sort((a, b) => a.isBefore(b) ? -1 : (b.isBefore(a) ? 1 : 0));
    setState(_pending.clear);
    final serving = [
      for (final d in days)
        for (final s in _serving(d, d)) s,
    ];
    final served = {for (final s in serving) s.roster.day};
    var next = _days;
    for (final d in days) {
      if (!served.contains(d)) next = next.add(d, d);
    }
    if (next != _days) _save(next);
    if (serving.isNotEmpty) {
      final first = serving.first.roster.day;
      unawaited(
        _askServing(first, [
          for (final s in serving)
            if (s.roster.day == first) s,
        ]),
      );
    }
  }

  void _toggle(Day day) {
    final days = _days;
    if (_pending.contains(day)) {
      setState(() => _pending.remove(day));
      return;
    }
    if (days.on(day) != null) {
      _save(days.without(day));
      return;
    }
    if (!_servingKnown) {
      setState(() => _pending.add(day));
      return;
    }
    final serving = _serving(day, day);
    if (serving.isNotEmpty) {
      unawaited(_askServing(day, serving));
      return;
    }
    _save(days.add(day, day));
  }

  /// Dragged over: cleared, or marked but for the days I serve on not
  /// marked yet, the first of which then asks as a tap on it would.
  void _drag(Day from, Day to, {required bool clear}) {
    final (a, b) = to.isBefore(from) ? (to, from) : (from, to);
    if (clear) {
      if (_pending.isNotEmpty) setState(() => _pending.removeWhere((d) => !d.isBefore(a) && !d.isAfter(b)));
      _save(_days.without(from, to));
      return;
    }
    if (!_servingKnown) {
      setState(() {
        for (var d = a; !b.isBefore(d); d = d.addDays(1)) {
          if (_days.on(d) == null) _pending.add(d);
        }
      });
      return;
    }
    final serving = [
      for (final s in _serving(from, to))
        if (_days.on(s.roster.day) == null) s,
    ];
    final served = {for (final s in serving) s.roster.day};
    var next = _days;
    for (var d = a; !b.isBefore(d); d = d.addDays(1)) {
      if (!served.contains(d)) next = next.add(d, d);
    }
    if (next != _days) {
      _save(next);
    }
    if (serving.isNotEmpty) {
      final first = serving.first.roster.day;
      unawaited(
        _askServing(first, [
          for (final s in serving)
            if (s.roster.day == first) s,
        ]),
      );
    }
  }

  /// [day], which I serve on as [serving] says: not marked. 「12月20日你排了
  /// 主日崇拜 司會」, to 找人代／交換 as on the roster (#92); with several,
  /// which one first.
  Future<void> _askServing(Day day, List<MyService> serving) async {
    final l10n = L10n.of(context);
    setState(() => _held = day);
    final bool? swap;
    try {
      swap = await askChoice(
        context,
        title: l10n.unavailableServedTitle(_dayName(day), _servingLines(l10n, serving).join('\n')),
        message: l10n.unavailableServedMessage,
        yes: l10n.swapMenu,
        no: l10n.cancel,
      );
    } finally {
      if (mounted) setState(() => _held = null);
    }
    if (swap != true || !mounted) return;
    final duties = [
      for (final s in serving)
        for (final duty in s.duties) (s.roster, duty),
    ];
    var picked = duties.length == 1 ? duties.single : null;
    if (picked == null) {
      final today = ref.read(todayProvider);
      picked = await showAppSheet<(Roster, String)>(
        context,
        builder: (context) => SafeArea(
          child: ListSection(
            header: dayLabel(l10n, day, today),
            children: [
              for (final d in duties)
                ListRow(title: '${_serviceName(d.$1)} ${d.$2}', onTap: () => Navigator.pop(context, d)),
            ],
          ),
        ),
      );
    }
    if (picked == null || !mounted) return;
    await showMyDutyMenu(context, ref, picked.$1, picked.$2);
  }

  String _serviceName(Roster roster) => ref.read(servicesProvider).value?.byId(roster.type)?.name ?? '';

  /// 「主日崇拜 司會、讀經」, a line for each service.
  List<String> _servingLines(L10n l10n, List<MyService> serving) => [
    for (final s in serving) '${_serviceName(s.roster)} ${s.duties.join(l10n.listSeparator)}',
  ];

  /// 「12月20日」, with the year when it is not this one.
  String _dayName(Day day) =>
      (day.year == ref.read(todayProvider).year ? DateFormat.MMMd() : DateFormat.yMMMd()).format(day.midnight);

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final today = ref.watch(todayProvider);
    final months = monthsThroughNextYear(today.firstOfMonth, today: today);
    final saved = ref.watch(myUnavailableDaysProvider);
    ref.listen(myServicesProvider, (_, _) => _settlePending());
    final days = _withPending(ref.watch(unavailableDraftProvider(_owner)).since(today));
    final serving = [
      for (final s in ref.watch(myServicesProvider).value ?? const <MyService>[])
        if (days.during(s.roster.day, s.roster.lastDay) != null && !s.roster.lastDay.isBefore(today)) s,
    ];
    final services = ref.watch(servicesProvider).value;
    final uid = ref.watch(uidProvider);
    // A duty ticked as still possible on the day is no clash.
    final clashes = [
      for (final s in serving)
        for (final duty
            in s.roster.isEvent
                ? [s.duties.join(l10n.listSeparator)]
                : s.duties.where((d) => !(days.on(s.roster.day)?.allows(s.roster, d) ?? false)))
          (s: s, duty: duty),
    ];
    // Read out on the days I serve on, which a tap asks about.
    final servedOn = <Day, List<MyService>>{};
    for (final s in _serving(today, Day(today.year, today.month + months, 0))) {
      (servedOn[s.roster.day] ??= []).add(s);
    }
    final me = ref.watch(meProvider).value;
    final options = unavailableCanOptions(me, services?.services ?? const []);
    final dimmed = me == null || services == null ? const <int>{} : dimmedWeekdays(me, services.services);
    final askedState = ref.watch(unavailableAskedProvider);
    final asked = askedState.value;
    if (askedState.hasValue && (!_opened || (!_moved && asked != null && asked.at != _openedOn))) {
      _opened = true;
      _openedOn = asked?.at;
      if (asked != null && asked.waitingOn(today)) {
        final first = asked.unsentOn(today).first;
        _page = ((first.year - today.year) * 12 + first.month - today.month).clamp(0, months - 1).toInt();
      }
    }
    final c = AppColors.of(context);
    // What 找人代 says of a day already asked about (#92).
    ref.watch(myOpenSwapRequestsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.unavailableTitle), actions: const [SavingIndicator()]),
      bottomNavigationBar: _bottom(l10n, c, asked, days, today),
      body: saved.hasError && saved.value == null
          ? EmptyState(
              message: errorText(l10n, saved.error!),
              actionLabel: l10n.retry,
              onAction: () => ref.invalidate(myUnavailableDaysProvider),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: Space.xl),
              children: [
                if (asked != null && asked.waitingOn(today))
                  _AskedMonths(
                    months: asked.monthsOn(today),
                    sent: {
                      for (final m in asked.monthsOn(today))
                        if (asked.sentMonths.has(m)) m,
                    },
                    shown: Day(today.year, today.month + _page, 1),
                    onPick: (month) => setState(() {
                      _moved = true;
                      _page = ((month.year - today.year) * 12 + month.month - today.month).clamp(0, months - 1).toInt();
                    }),
                  ),
                _Month(
                  month: Day(today.year, today.month + _page, 1),
                  today: today,
                  days: days,
                  dimmed: dimmed,
                  serving: {
                    for (final MapEntry(key: day, value: on) in servedOn.entries)
                      day: _servingLines(l10n, on).join(l10n.listSeparator),
                  },
                  held: _held,
                  onTap: _toggle,
                  onDrag: _drag,
                  onShift: (by) => setState(() {
                    _moved = true;
                    _page = (_page + by).clamp(0, months - 1).toInt();
                  }),
                  first: Day(today.year, today.month, 1),
                  last: Day(today.year, today.month + months - 1, 1),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.m),
                  // A line each: how to mark, and who sees (2026-11-19).
                  child: BalancedText(
                    l10n.unavailableHint,
                    textAlign: TextAlign.start,
                    style: AppText.footnote.copyWith(color: AppColors.of(context).secondaryLabel),
                  ),
                ),
                if (clashes.isNotEmpty)
                  ListSection(
                    header: l10n.unavailableServing,
                    footer: l10n.unavailableServingFooter,
                    children: [
                      for (final (:s, :duty) in clashes)
                        ListRow(
                          title: '${s.roster.forEvent?.title ?? services?.byId(s.roster.type)?.name ?? ''} $duty',
                          subtitle: dayLabel(l10n, s.roster.day, today),
                          // 找人代 for it, as on the roster (#92): where asksForMyDuty says so.
                          trailing: !asksForMyDuty(s.roster, duty, uid, today)
                              ? null
                              : RowButton(
                                  label: l10n.swapMenu,
                                  onPressed: () => showMyDutyMenu(context, ref, s.roster, duty),
                                ),
                          onTap: () {
                            if (s.roster.forEvent case final e?) {
                              context.push('/rosters/event/${e.eventId}');
                              return;
                            }
                            ref.read(selectedServiceProvider.notifier).select(s.roster.type);
                            context.push('/rosters/${s.roster.type}/${s.roster.day.key}');
                          },
                        ),
                    ],
                  ),
                if (!days.isEmpty)
                  ListSection(
                    header: l10n.unavailableMarked,
                    footer: l10n.unavailableNoteFooter,
                    children: [
                      for (final span in days.spans)
                        _spanRow(
                          span,
                          today,
                          options,
                          onTap: () => _note(span, options),
                          onRemove: () => _remove(span),
                        ),
                    ],
                  ),
              ],
            ),
    );
  }
}

/// Keeping 不能服事的日子 from a page: mine ([_owner] null) or someone's
/// I keep them for ([UnavailableDraft]), saying when they are refused.
mixin _KeepsUnavailable<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  /// Whose: null, mine.
  String? get _owner;

  UnavailableDays get _days => ref.read(unavailableDraftProvider(_owner));

  /// Keeps [next] (what is past dropped), showing it at once; put back as
  /// the backend has it when it is refused.
  Future<bool> _save(UnavailableDays next) async {
    final l10n = L10n.of(context);
    try {
      await ref.read(unavailableDraftProvider(_owner).notifier).save(next);
      return true;
    } catch (e) {
      _refused(l10n, e);
      return false;
    }
  }

  void _refused(L10n l10n, Object e) {
    if (!mounted) return;
    // Someone kept them meanwhile: theirs show, to change again.
    final changed = e is CloudException && e.code == CloudErrorCode.conflict;
    showToast(context, changed ? l10n.unavailableChanged : errorText(l10n, e));
  }

  /// A stretch in 不行的日子: what was written and ticked, a tap to change
  /// it ([_note]). [options]: what may be ticked ([unavailableCanOptions]).
  Widget _spanRow(
    UnavailableSpan span,
    Day today,
    List<({String key, String label})> options, {
    required VoidCallback onTap,
    required VoidCallback onRemove,
  }) {
    final l10n = L10n.of(context);
    final can = [
      for (final o in options)
        if (span.can.contains(o.key)) o.label,
    ].join(l10n.listSeparator);
    final empty = span.note.isEmpty && can.isEmpty;
    return ListRow(
      title: _spanLabel(span, today),
      // Not written yet: said on the row, not only under the list. Who
      // marked it is not: one someone else marked for me reads as any.
      subtitle: empty
          ? (options.isEmpty ? l10n.unavailableAddNote : l10n.unavailableAddNoteAndCan)
          : can.isEmpty
          ? span.note
          : span.note.isEmpty
          ? l10n.unavailableCanDo(can)
          : l10n.unavailableNoteCanDo(span.note, can),
      subtitleAction: empty,
      chevron: false,
      trailing: RowButton(
        label: l10n.delete,
        semanticsLabel: '${l10n.delete} ${_spanLabel(span, today)}',
        onPressed: onRemove,
      ),
      onTap: onTap,
    );
  }

  /// Writes on [span]: with nothing to tick ([options] empty), the reason
  /// alone, asked in a dialog; else [_edit].
  Future<void> _note(UnavailableSpan span, List<({String key, String label})> options) async {
    if (options.isNotEmpty) return _edit(span, options);
    final l10n = L10n.of(context);
    final note = await promptText(
      context,
      title: _spanLabel(span, ref.read(todayProvider)),
      label: l10n.unavailableNote,
      hint: l10n.unavailableNoteHint,
      initial: span.note,
      maxLength: TextLimits.unavailableNote,
      optional: true,
    );
    if (note == null || !mounted) return;
    await _change(span, (note: note.trim(), can: null));
  }

  /// The reason and the ticks of [span], together ([_SpanEditor]).
  Future<void> _edit(UnavailableSpan span, List<({String key, String label})> options);

  Future<void> _change(UnavailableSpan span, _Edit edit) async {
    if (edit.note == span.note && edit.can == null) return;
    await _save(_days.edited(span, note: edit.note, can: edit.can));
  }

  Future<void> _remove(UnavailableSpan span) async {
    final l10n = L10n.of(context);
    final scope = ref.read(churchWritesProvider).scope();
    final Future<void> Function() undo;
    try {
      undo = await ref.read(unavailableDraftProvider(_owner).notifier).remove(span);
    } catch (e) {
      _refused(l10n, e);
      return;
    }
    if (!mounted) return;
    showChurchToast(
      scope,
      context,
      l10n.deletedName(_spanLabel(span, ref.read(todayProvider))),
      onUndo: undo,
    );
  }
}

/// 「11月16日 週日」, or 「12月20日 – 12月27日」, with the year when it is
/// not this one: said once when both days are in it (「2027年1月12日 –
/// 1月14日」, 「13. Jan. – 15. Jan. 2027」), or the sheet's title is cut.
String _spanLabel(UnavailableSpan span, Day today) {
  String day(Day d, DateFormat Function() f) => f().format(d.midnight);
  final thisYear = span.to.year == today.year;
  if (span.from == span.to) return day(span.from, thisYear ? DateFormat.MMMEd : DateFormat.yMMMEd);
  if (thisYear) return '${day(span.from, DateFormat.MMMd)} – ${day(span.to, DateFormat.MMMd)}';
  final from = day(span.from, DateFormat.yMMMd);
  final to = day(span.to, DateFormat.yMMMd);
  if (span.from.year != span.to.year) return '$from – $to';
  // Chinese, Japanese and Korean write the year first, the others last.
  return from.startsWith('${span.from.year}')
      ? '$from – ${day(span.to, DateFormat.MMMd)}'
      : '${day(span.from, DateFormat.MMMd)} – $to';
}

/// The days in [days] from [today] on, one stretch after another, for a row
/// to say what is kept: 「12月13日、12月24日 – 12月26日」 (empty: none).
String unavailableDaysSummary(L10n l10n, UnavailableDays days, Day today) =>
    days.since(today).spans.map((s) => _spanLabel(s, today)).join(l10n.listSeparator);

/// [name]'s 不能服事的日子 ([uid]), kept for them from 安排服事's ⋯ by an
/// admin or 行政 (anyone's), or by whoever arranges (one without an
/// account, Member.writesUnavailableFor): over the overview, a month at a
/// time from [month] (its first day), marked and listed as on their own
/// page, without what only they see there (the months asked, 送出, the
/// days they serve). What is marked here says who marked it. ‹ goes back
/// to the overview; 完成 closes both (true).
class UnavailableFillSheet extends ConsumerStatefulWidget {
  const UnavailableFillSheet({super.key, required this.uid, required this.name, required this.month});

  final String uid;
  final String name;
  final Day month;

  @override
  ConsumerState<UnavailableFillSheet> createState() => _UnavailableFillSheetState();
}

class _UnavailableFillSheetState extends ConsumerState<UnavailableFillSheet> with _KeepsUnavailable {
  late var _page = () {
    final today = ref.read(todayProvider);
    final months = monthsThroughNextYear(today.firstOfMonth, today: today);
    return ((widget.month.year - today.year) * 12 + widget.month.month - today.month).clamp(0, months - 1).toInt();
  }();

  @override
  String? get _owner => widget.uid;

  /// The stretch being written on, in the sheet's own place: no sheet on a
  /// sheet.
  /// [height]: the sheet's on the month, kept while writing.
  ({UnavailableSpan span, List<({String key, String label})> options, double height})? _editing;

  @override
  Future<void> _edit(UnavailableSpan span, List<({String key, String label})> options) async =>
      setState(() => _editing = (span: span, options: options, height: context.size!.height));

  void _toggle(Day day) => _save(_days.on(day) != null ? _days.without(day) : _days.add(day, day));

  void _drag(Day from, Day to, {required bool clear}) => _save(clear ? _days.without(from, to) : _days.add(from, to));

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final today = ref.watch(todayProvider);
    final months = monthsThroughNextYear(today.firstOfMonth, today: today);
    final days = ref.watch(unavailableDraftProvider(_owner)).since(today);
    final member = ref.watch(staffProvider).value?.all.where((m) => m.uid == widget.uid).firstOrNull;
    final options = unavailableCanOptions(member, ref.watch(servicesProvider).value?.services ?? const []);
    if (_editing case (:final span, options: final ticks, :final height)) {
      return _SpanEditor(
        title: _spanLabel(span, today),
        name: widget.name,
        span: span,
        options: ticks,
        height: height,
        onBack: () => setState(() => _editing = null),
        onDone: (edit) {
          setState(() => _editing = null);
          _change(span, edit);
        },
      );
    }
    // Nothing of the month to lose: what [_SpanEditor] asked about is gone.
    return UnsavedChanges(
      changed: () => false,
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetBar(
              title: widget.name,
              leading: IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                icon: const Icon(Symbols.chevron_left_rounded),
                onPressed: () => Navigator.pop(context),
              ),
              actions: [SecondaryButton(label: l10n.done, onPressed: () => Navigator.pop(context, true))],
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: Space.l),
                children: [
                  Text(
                    l10n.unavailableTitle,
                    textAlign: TextAlign.center,
                    style: AppText.footnote.copyWith(color: c.secondaryLabel),
                  ),
                  _Month(
                    month: Day(today.year, today.month + _page, 1),
                    today: today,
                    days: days,
                    dimmed: const {},
                    serving: const {},
                    held: null,
                    onTap: _toggle,
                    onDrag: _drag,
                    onShift: (by) => setState(() => _page = (_page + by).clamp(0, months - 1).toInt()),
                    first: Day(today.year, today.month, 1),
                    last: Day(today.year, today.month + months - 1, 1),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.m),
                    child: Text(l10n.unavailableHintFor, style: AppText.footnote.copyWith(color: c.secondaryLabel)),
                  ),
                  if (!days.isEmpty)
                    ListSection(
                      header: l10n.unavailableMarked,
                      children: [
                        for (final span in days.spans)
                          _spanRow(
                            span,
                            today,
                            options,
                            onTap: () => _note(span, options),
                            onRemove: () => _remove(span),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What [_SpanEditor] answers: the reason, and the ticks when they were
/// changed (null: as they were).
typedef _Edit = ({String note, List<String>? can});

/// A stretch of days one cannot serve, in a sheet: its reason, and the
/// duties they can still serve then (這天還可以做), ticked in circles as
/// 選多位 has them. 取消 and every other way out ask first once changed.
class _SpanEditor extends StatefulWidget {
  const _SpanEditor({
    required this.title,
    this.name,
    required this.span,
    required this.options,
    this.height,
    this.onBack,
    required this.onDone,
  });

  final String title;

  /// Whose, under [title], when filled for someone.
  final String? name;
  final UnavailableSpan span;
  final List<({String key, String label})> options;

  /// As tall as this, above the keyboard when the sheet has room; null, as
  /// tall as its content.
  final double? height;

  /// 取消 goes back in the sheet with this; without, it closes the sheet.
  final VoidCallback? onBack;
  final ValueChanged<_Edit> onDone;

  @override
  State<_SpanEditor> createState() => _SpanEditorState();
}

class _SpanEditorState extends State<_SpanEditor> {
  late final _note = TextEditingController(text: widget.span.note);
  late final _before = {
    for (final o in widget.options)
      if (widget.span.can.contains(o.key)) o.key,
  };
  late final _ticked = {..._before};

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _changed => _note.text.trim() != widget.span.note || !setEquals(_ticked, _before);

  void _done() => widget.onDone((
    note: _note.text.trim(),
    can: setEquals(_ticked, _before)
        ? null
        : [
            for (final o in widget.options)
              if (_ticked.contains(o.key)) o.key,
          ],
  ));

  Future<void> _back(VoidCallback back) async {
    if (_changed && !await confirmDiscard(context)) return;
    if (mounted) back();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final several = widget.span.from != widget.span.to;
    // The most the backend keeps: no more ticks past it.
    final full = _ticked.length >= Limits.unavailableCan;
    return UnsavedChanges(
      changed: () => _changed,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SizedBox(
          height: widget.height,
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetBar(
                  title: widget.title,
                  subtitle: widget.name,
                  leading: switch (widget.onBack) {
                    null => null,
                    final back => SecondaryButton(label: l10n.cancel, onPressed: () => _back(back)),
                  },
                  actions: [SecondaryButton(label: l10n.done, onPressed: _done)],
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: Space.l),
                    children: [
                      ListSection(
                        header: l10n.unavailableNote,
                        children: [
                          TextField(
                            controller: _note,
                            maxLength: TextLimits.unavailableNote,
                            textInputAction: TextInputAction.done,
                            decoration: InputDecoration(
                              hintText: l10n.unavailableNoteHint,
                              counterText: '',
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                            ),
                          ),
                        ],
                      ),
                      ListSection(
                        header: several ? l10n.unavailableCanDays : l10n.unavailableCanDay,
                        children: [
                          for (final o in widget.options)
                            Semantics(
                              selected: _ticked.contains(o.key),
                              child: ListRow(
                                title: o.label,
                                leading: Icon(
                                  _ticked.contains(o.key)
                                      ? Symbols.check_circle_rounded
                                      : Symbols.radio_button_unchecked_rounded,
                                  fill: _ticked.contains(o.key) ? 1 : 0,
                                  color: _ticked.contains(o.key) ? c.accent : c.tertiaryLabel,
                                  size: 24,
                                ),
                                chevron: false,
                                onTap: !_ticked.contains(o.key) && full
                                    ? null
                                    : () => setState(() {
                                        if (!_ticked.remove(o.key)) _ticked.add(o.key);
                                      }),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The months asked, above the month while not sent: home says them, and
/// the page opens only on the first. A tap goes to one; the arrows still go
/// to the others, whose days matter as much.
class _AskedMonths extends StatefulWidget {
  const _AskedMonths({required this.months, required this.sent, required this.shown, required this.onPick});

  /// The first of each, those not gone by.
  final List<Day> months;

  /// Those of them sent: ticked.
  final Set<Day> sent;

  /// The month showing, perhaps not one asked.
  final Day shown;
  final ValueChanged<Day> onPick;

  @override
  State<_AskedMonths> createState() => _AskedMonthsState();
}

class _AskedMonthsState extends State<_AskedMonths> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _revealShown();
  }

  @override
  void didUpdateWidget(_AskedMonths old) {
    super.didUpdateWidget(old);
    // A tick newly there may widen the parts, the one showing moved by it.
    if (old.shown != widget.shown || !setEquals(old.sent, widget.sent)) _revealShown();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Scrolls the month showing into sight, once laid out; nowhere for one
  /// not asked, or seen already.
  void _revealShown() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final at = widget.months.indexOf(widget.shown);
    if (!mounted || at < 0) return;
    final position = _scroll.position;
    // The parts are all as wide as one another.
    final part = (position.maxScrollExtent + position.viewportDimension) / widget.months.length;
    // A part wider than what is seen is shown from its start.
    final to = position.pixels.clamp(math.min((at + 1) * part - position.viewportDimension, at * part), at * part);
    _scroll.jumpTo(to.clamp(0, position.maxScrollExtent).toDouble());
  });

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final months = widget.months;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, 0),
      child: Column(
        children: [
          Text(
            l10n.unavailableAskedMonths(months.length),
            textAlign: TextAlign.center,
            style: AppText.footnote.copyWith(color: c.secondaryLabel),
          ),
          const SizedBox(height: Space.s),
          LayoutBuilder(
            // The width of the page, as tabs elsewhere; each part 88 at the
            // least, or its name's width, and scrolled when they do not fit.
            builder: (context, constraints) => SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: math.max(constraints.maxWidth, months.length * 88.0)),
                child: SegmentedButton<Day>(
                  showSelectedIcon: false,
                  emptySelectionAllowed: true,
                  segments: [
                    for (final m in months)
                      ButtonSegment(
                        value: m,
                        label: Text(DateFormat.MMM().format(m.midnight), maxLines: 1),
                        icon: widget.sent.contains(m) ? const Icon(Symbols.check_rounded, size: 18) : null,
                      ),
                  ],
                  selected: {if (months.contains(widget.shown)) widget.shown},
                  onSelectionChanged: (v) {
                    if (v.isEmpty) return;
                    widget.onPick(v.first);
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One month of days to mark, with arrows to the others: a tap marks or
/// clears a day; a finger dragged marks the days it passes over in this
/// month, or clears them when it starts on a marked day. The days take the
/// finger at once, so the page does not scroll from them; a tap is one day
/// dragged over. Days gone by are only shown. One month at a time, above what it
/// lists: a list growing above the days would move them under the finger.
class _Month extends StatefulWidget {
  const _Month({
    required this.month,
    required this.today,
    required this.days,
    required this.dimmed,
    required this.serving,
    required this.held,
    required this.onTap,
    required this.onDrag,
    required this.onShift,
    required this.first,
    required this.last,
  });

  /// Its first day.
  final Day month;
  final Day today;
  final UnavailableDays days;

  /// The weekdays (1 = Monday … 7 = Sunday) none of my services meet on:
  /// dimmed, still to be marked.
  final Set<int> dimmed;

  /// The days I serve on, each with what I serve (主日崇拜 司會): read out.
  final Map<Day, String> serving;

  /// The day being asked about, if any: shown held.
  final Day? held;

  final ValueChanged<Day> onTap;

  /// [from] to [to] dragged over: to clear when it started on a marked day.
  final void Function(Day from, Day to, {required bool clear}) onDrag;

  /// To the month before (-1) or after (1); none before [first] or after
  /// [last] (their first days).
  final ValueChanged<int> onShift;
  final Day first;
  final Day last;

  /// The month [by] on from [month], within [first] and [last].
  Day? step(Day month, int by) {
    final to = Day(month.year, month.month + by, 1);
    return to.isBefore(first) || to.isAfter(last) ? null : to;
  }

  @override
  State<_Month> createState() => _MonthState();
}

class _MonthState extends State<_Month> {
  /// Where the finger started and where it is now, and whether it clears.
  Day? _from;
  Day? _to;
  var _clearing = false;

  bool _marking(Day day) {
    final (from, to) = (_from, _to);
    if (from == null || to == null) return false;
    final (a, b) = from.isAfter(to) ? (to, from) : (from, to);
    return !day.isBefore(a) && !b.isBefore(day);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final material = MaterialLocalizations.of(context);
    final c = AppColors.of(context);
    final firstWeekday = material.firstDayOfWeekIndex; // 0 = Sunday
    final month = widget.month;
    // The day in the first column of the first week.
    final start = month.addDays(-((month.weekday % 7 - firstWeekday + 7) % 7));

    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: l10n.calPrevMonth,
                icon: const Icon(Symbols.chevron_left_rounded),
                onPressed: widget.step(month, -1) == null ? null : () => widget.onShift(-1),
              ),
              Expanded(
                child: Semantics(
                  header: true,
                  liveRegion: true,
                  child: Text(
                    DateFormat.yMMMM().format(month.midnight),
                    textAlign: TextAlign.center,
                    style: AppText.headline,
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.calNextMonth,
                icon: const Icon(Symbols.chevron_right_rounded),
                onPressed: widget.step(month, 1) == null ? null : () => widget.onShift(1),
              ),
            ],
          ),
          const SizedBox(height: Space.s),
          ExcludeSemantics(
            child: Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Text(
                      material.narrowWeekdays[(firstWeekday + i) % 7],
                      textAlign: TextAlign.center,
                      style: AppText.caption.copyWith(
                        // Those I serve on stand out, when the others are dimmed.
                        color: widget.dimmed.isNotEmpty && !widget.dimmed.contains(start.addDays(i).weekday)
                            ? c.label
                            : c.secondaryLabel,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Space.xs),
          // ‹ › slide the month; a drag across the days marks them, so
          // there is no swiping here.
          SwipePager<Day>(
            page: month,
            step: widget.step,
            swipe: false,
            onChanged: (to) => widget.onShift((to.year - month.year) * 12 + to.month - month.month),
            builder: _days,
          ),
        ],
      ),
    );
  }

  /// [month]'s days, to mark.
  Widget _days(BuildContext context, Day month) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final firstWeekday = MaterialLocalizations.of(context).firstDayOfWeekIndex; // 0 = Sunday
    // The day in the first column of the first week.
    final start = month.addDays(-((month.weekday % 7 - firstWeekday + 7) % 7));
    final weeks = ((start.daysUntil(month.lastOfMonth) + 1) / 7).ceil();
    final rowHeight = Space.minTap(Theme.of(context).platform);

    Day? dayAt(Offset at, double width) {
      if (at.dx < 0 || at.dy < 0 || at.dx >= width || at.dy >= weeks * rowHeight) return null;
      final day = start.addDays((at.dy ~/ rowHeight) * 7 + (at.dx ~/ (width / 7)));
      return day.month == month.month && !day.isBefore(widget.today) ? day : null;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return RawGestureDetector(
          gestures: {
            _EagerPan: GestureRecognizerFactoryWithHandlers<_EagerPan>(_EagerPan.new, (pan) {
              pan
                ..onStart = (d) {
                  final day = dayAt(d.localPosition, width);
                  if (day == null) return;
                  setState(() {
                    _from = _to = day;
                    _clearing = widget.days.on(day) != null;
                  });
                }
                ..onUpdate = (d) {
                  final day = dayAt(d.localPosition, width);
                  if (_from == null || day == null || day == _to) return;
                  setState(() => _to = day);
                }
                ..onEnd = (_) {
                  final (from, to, clear) = (_from, _to, _clearing);
                  setState(() => _from = _to = null);
                  if (from == null || to == null) return;
                  from == to ? widget.onTap(from) : widget.onDrag(from, to, clear: clear);
                }
                ..onCancel = () => setState(() => _from = _to = null);
            }),
          },
          child: Column(
            children: [
              for (var w = 0; w < weeks; w++)
                SizedBox(
                  height: rowHeight,
                  child: Row(
                    children: [
                      for (var d = 0; d < 7; d++)
                        Expanded(child: _cell(context, l10n, c, month, start.addDays(w * 7 + d), column: d)),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _cell(BuildContext context, L10n l10n, AppColors c, Day month, Day day, {required int column}) {
    if (day.month != month.month) return const SizedBox.shrink();
    final past = day.isBefore(widget.today);
    // A day I serve on is not marked by a drag over it.
    bool on(Day d) =>
        d.month == day.month &&
        (_marking(d) && (_clearing || !widget.serving.containsKey(d)) ? !_clearing : widget.days.on(d) != null);
    final marked = !past && on(day);
    // A stretch reads as one band: round only where it starts and ends.
    final joinsBefore = marked && column > 0 && on(day.addDays(-1));
    final joinsAfter = marked && column < 6 && on(day.addDays(1));
    const r = Radius.circular(Radii.m);
    return Semantics(
      button: !past,
      selected: marked,
      label: switch (widget.serving[day]) {
        final duties? when !past => l10n.unavailableDayServing(DateFormat.yMMMMEEEEd().format(day.midnight), duties),
        _ => DateFormat.yMMMMEEEEd().format(day.midnight),
      },
      onTap: past ? null : () => widget.onTap(day),
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        decoration: marked
            ? BoxDecoration(
                color: _marking(day) ? c.accentSoft.withValues(alpha: 0.6) : c.accentSoft,
                borderRadius: BorderRadius.horizontal(
                  left: joinsBefore ? Radius.zero : r,
                  right: joinsAfter ? Radius.zero : r,
                ),
              )
            : day == widget.held
            ? BoxDecoration(color: c.fill, borderRadius: const BorderRadius.all(r))
            : null,
        alignment: Alignment.center,
        child: Text(
          '${day.day}',
          style: AppText.subheadline.copyWith(
            color: past
                ? c.tertiaryLabel
                : marked
                ? c.accent
                : widget.dimmed.contains(day.weekday)
                ? c.secondaryLabel
                : c.label,
            fontWeight: day == widget.today || marked ? FontWeight.w600 : null,
          ),
        ),
      ),
    );
  }
}

/// A drag that takes the pointer as soon as it is down: the page around
/// would otherwise take a drag down the month as a scroll.
class _EagerPan extends PanGestureRecognizer {
  _EagerPan() {
    dragStartBehavior = DragStartBehavior.down;
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}
