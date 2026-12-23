/// 不能服事的日子 from 安排服事 (#91): the overview of who cannot serve,
/// 通知同工填 and its months, and 誰填了 with 再通知. Moved out of
/// plan_weeks_screen.dart as it was; 安排服事's ⋯ and the picker's last
/// line open it ([UnavailableOverview.show]).
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/plan_weeks.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../../state/roster_actions.dart';
import '../common/errors.dart';
import '../me/unavailable_screen.dart' show UnavailableFillSheet;
import 'format.dart';

/// 不能服事的日子 for 安排服事 at [context] (its page), read with [ref].
/// One per page: it keeps whether a 通知同工填 or 再通知 is on its way.
class UnavailableOverview {
  UnavailableOverview(this.context, this.ref);

  /// 安排服事's.
  final BuildContext context;
  final WidgetRef ref;

  /// Where toasts go, still there once the page is gone.
  BuildContext get _toasts => Navigator.of(context, rootNavigator: true).context;

  /// 不能服事的日子 (#91), from ⋯: everyone [type] is picked from
  /// (pickableFor), whether asked or not, by who cannot serve from today on,
  /// every stretch however far ahead with its reason, those this service
  /// meets on in bold red; who has not sent theirs through this month; and
  /// who is free. Under them 請同工填不能服事日, greyed with nobody to ask or
  /// while asking, gives way to [_askUnavailable] from [from].
  Future<void> show(String type, Day from) async {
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
          final everyone = ref.watch(unavailableDaysProvider).value ?? const <String, UnavailableDays>{};
          final overview = unavailableOverview(
            fill.pickable,
            everyone,
            fill.through,
            days,
            today: today,
            noAccount: fill.noAccount,
          );
          final me = ref.watch(meProvider).value;
          // Theirs to keep: anyone's for admins and 行政, those without an account for whoever arranges.
          VoidCallback? fillFor(Member m, {required bool pending}) =>
              me == null || !me.writesUnavailableFor(pending: pending, current: ref.watch(currentServiceIdsProvider))
              ? null
              : () async {
                  final closed = await showAppSheet<bool>(
                    context,
                    backgroundColor: AppColors.of(context).background,
                    builder: (_) => UnavailableFillSheet(uid: m.uid, name: m.name, month: from),
                  );
                  if (closed == true && context.mounted) Navigator.pop(context);
                };
          Widget offRow(Member m, List<({Day from, Day to, String note, bool clash})> off, {bool pending = false}) {
            final notes = {
              for (final s in off)
                if (s.note.isNotEmpty) s.note,
            };
            final said = _daysOffParts(
              l10n,
              off,
              whole: true,
              then: _canSaid(l10n, everyone[m.uid], off, ref.watch(servicesProvider).value?.byId(type)),
              notes.isEmpty
                  ? l10n.planAskDaysOff
                  : (days) => l10n.planAskDaysOffBecause(days, notes.join(l10n.listSeparator)),
            );
            final onTap = fillFor(m, pending: pending);
            return ListRow(
              title: m.name,
              subtitle: said.text,
              subtitleParts: said.parts,
              chevron: onTap != null,
              onTap: onTap,
            );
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
                              // Days someone else marked for them, under their name: still theirs to fill.
                              for (final (:member, :off) in overview.unsent)
                                off.isEmpty
                                    ? ListRow(
                                        title: member.name,
                                        chevron: fillFor(member, pending: false) != null,
                                        onTap: fillFor(member, pending: false),
                                      )
                                    : offRow(member, off),
                            ],
                          ),
                        if (overview.noAccount.isNotEmpty)
                          ListSection(
                            header: l10n.unavailableOverviewNoAccount(overview.noAccount.length),
                            children: [
                              for (final (:member, :off) in overview.noAccount)
                                off.isEmpty
                                    ? ListRow(
                                        title: member.name,
                                        chevron: fillFor(member, pending: true) != null,
                                        onTap: fillFor(member, pending: true),
                                      )
                                    : offRow(member, off, pending: true),
                            ],
                          ),
                        if (overview.free.isNotEmpty)
                          ListSection(
                            header: l10n.unavailableOverviewFree(overview.free.length),
                            children: [
                              for (final m in overview.free)
                                ListRow(
                                  title: m.name,
                                  subtitle: l10n.planAskAllFree,
                                  chevron: fillFor(m, pending: false) != null,
                                  onTap: fillFor(m, pending: false),
                                ),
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
    if (ask == true && context.mounted) await _askUnavailable(type, from);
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
    if (picked == null || !context.mounted) return;
    final (start, to) = picked;
    final count = ref.read(fillAskProvider(type)).between(start, to).waiting.length;
    final ok = await confirmAction(
      context,
      title: l10n.planAskConfirm(count, monthsLabel(l10n, start, to)),
      action: l10n.planAskSend,
      cancel: l10n.cancel,
    );
    if (!ok || !context.mounted) return;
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
    _telling = true;
    try {
      final told = await tell();
      if (toasts.mounted) showToast(toasts, l10n.planNotified(told));
    } catch (e) {
      if (toasts.mounted) showToast(toasts, errorText(l10n, e));
    } finally {
      _telling = false;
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
                _daysOffParts(l10n, off, template, then: _canSaid(l10n, everyone[m.uid], off, service));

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
    if (remind != true || !context.mounted) return;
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
    String then = '',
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
      if (then.isNotEmpty) (text: then, strong: false),
    ];
    return (text: parts.map((p) => p.text).join(), parts: parts);
  }

  /// What of [off] has duties of [service] ticked as still possible
  /// (這天還可以做), to say after the days: 「（還可以做司琴）」, each with its
  /// date, kept on one line, when [off] is several stretches; empty for none.
  static String _canSaid(
    L10n l10n,
    UnavailableDays? theirs,
    List<({Day from, Day to, String note, bool clash})> off,
    Service? service,
  ) {
    if (service == null) return '';
    String date(Day d) => DateFormat.Md().format(d.midnight);
    final said = <String>[];
    for (final s in off) {
      final ticked = theirs?.on(s.from)?.dutiesOf(service.id) ?? const <String>[];
      final duties = [
        for (final d in service.duties)
          if (ticked.contains(d)) d,
      ].join(l10n.listSeparator);
      if (duties.isEmpty) continue;
      said.add(
        off.length == 1
            ? l10n.unavailableOverviewCan(duties)
            : l10n.unavailableOverviewCanOn(
                _keepWhole(s.from == s.to ? date(s.from) : '${date(s.from)}–${date(s.to)}'),
                duties,
              ),
      );
    }
    return said.isEmpty ? '' : l10n.unavailableOverviewCanWrap(said.join(l10n.listStretchSeparator));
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
