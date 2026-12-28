import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/attendance_week.dart' show earliestWeekShown, weekOf;
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/offering.dart' show offeringFillerDays;
import '../../l10n/app_localizations.dart';
import '../../state/attendance_actions.dart';
import '../common/errors.dart';
import '../rosters/format.dart';

/// 12月13日 – 12月19日: the week from [sunday], its year too once it is not
/// [today]'s.
String weekLabel(Day sunday, Day today) {
  final saturday = sunday.addDays(6);
  final f = saturday.year == today.year ? DateFormat.MMMd() : DateFormat.yMMMd();
  return '${f.format(sunday.midnight)} – ${f.format(saturday.midnight)}';
}

/// 「‹ 12月13日 – 12月19日 ›」 on 人數統計 and 奉獻統計: the week shown, and
/// the ones beside it.
class WeekBar extends StatelessWidget {
  const WeekBar({
    super.key,
    required this.sunday,
    required this.today,
    required this.onShift,
    required this.earlier,
    required this.later,
  });

  final Day sunday;
  final Day today;
  final void Function(int by) onShift;
  final bool earlier;
  final bool later;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.s),
      child: Row(
        children: [
          IconButton(
            tooltip: l10n.attendancePrevWeek,
            icon: const Icon(Symbols.chevron_left_rounded),
            onPressed: earlier ? () => onShift(-1) : null,
          ),
          Expanded(
            child: Semantics(
              header: true,
              liveRegion: true,
              child: Text(weekLabel(sunday, today), textAlign: TextAlign.center, style: AppText.headline),
            ),
          ),
          IconButton(
            tooltip: l10n.attendanceNextWeek,
            icon: const Icon(Symbols.chevron_right_rounded),
            onPressed: later ? () => onShift(1) : null,
          ),
        ],
      ),
    );
  }
}

/// Under [WeekBar]: 「還有 2 個未填」 with 提醒 beside it, or 都填好了 once
/// the week has [reported] nothing more to fill in; nothing with only
/// today's [waiting], which is not 未填 yet.
class WeekMissing extends StatefulWidget {
  const WeekMissing({
    super.key,
    required this.missing,
    required this.waiting,
    required this.remind,
    required this.setupPage,
    this.setUp,
  });

  final int missing;
  final bool waiting;

  /// Asks for them all; null when nobody could be, and there is no 提醒.
  final Future<RemindOutcome> Function()? remind;

  /// Where a group's 負責回報 is set, for the toast's 設定 when nobody can be
  /// asked in it; null for who may not.
  final String? Function(ChurchGroup group) setupPage;

  /// With nobody to report any of the 未填: sets who does, 設定負責回報 in
  /// place of 提醒.
  final VoidCallback? setUp;

  @override
  State<WeekMissing> createState() => _WeekMissingState();
}

class _WeekMissingState extends State<WeekMissing> {
  /// While 提醒 asks: once is enough.
  bool _reminding = false;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    if (widget.missing == 0 && widget.waiting) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.s),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: Space.s,
        children: [
          Text(
            widget.missing > 0 ? l10n.attendanceOverviewMissing(widget.missing) : l10n.attendanceOverviewDone,
            textAlign: TextAlign.center,
            style: AppText.footnote.copyWith(color: AppColors.of(context).secondaryLabel),
          ),
          if ((widget.missing, widget.setUp) case (> 0, final setUp?))
            RowButton(label: l10n.attendanceSetFillers, onPressed: setUp)
          else if ((widget.missing, widget.remind) case (> 0, final remind?))
            _reminding
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                  )
                : RowButton(label: l10n.attendanceRemind, onPressed: () => _remind(context, remind)),
        ],
      ),
    );
  }

  /// Asks, then says what came of it, the groups with nobody to ask and those
  /// asked too late by name.
  Future<void> _remind(BuildContext context, Future<RemindOutcome> Function() remind) async {
    final l10n = L10n.of(context);
    setState(() => _reminding = true);
    final RemindOutcome outcome;
    try {
      outcome = await remind();
    } finally {
      if (mounted) setState(() => _reminding = false);
    }
    if (!context.mounted) return;
    final RemindOutcome(:nobody, :late, :failed, :sent, :setup) = outcome;
    String names(List<RemindNobody> of) => of.map((n) => n.name).join(l10n.listSeparator);
    final message = !sent && failed.isNotEmpty
        ? saveErrorText(l10n, failed.first)
        // None asked: the unfilled are not theirs to ask for.
        : !sent && nobody.isEmpty && late.isEmpty
        ? l10n.attendanceRemindNoOne
        : [
            if (sent && nobody.isEmpty) l10n.attendanceRemindSent,
            if (nobody.isNotEmpty)
              (sent ? l10n.attendanceRemindSomeNobody : l10n.attendanceRemindNobody)(names(nobody)),
            if (late.isNotEmpty) l10n.offeringRemindLate(names(late), offeringFillerDays),
          ].join('\n');
    final page = setup == null ? null : widget.setupPage(setup.group);
    // The toast outlives this page, which may be left by then.
    final router = GoRouter.of(context);
    showToast(
      context,
      message,
      action: page == null ? null : (label: l10n.attendanceRemindSetup, onPressed: () => router.push(page)),
    );
  }
}

/// The ⓘ at the end of a meeting's row, to its group's own page: a tap
/// target of its own, [label] for screen readers.
class RowInfoButton extends StatelessWidget {
  const RowInfoButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;
    return IconButton(
      tooltip: label,
      onPressed: onPressed,
      icon: Icon(Symbols.info_rounded, size: 22, color: AppColors.of(context).secondaryLabel),
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        minimumSize: Size.square(Space.minTap(platform)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

/// 填寫 at the end of an 未填 row of [name].
class FillButton extends StatelessWidget {
  const FillButton({super.key, required this.name, required this.onPressed});

  final String name;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return RowButton(
      compact: true,
      label: l10n.fill,
      semanticsLabel: [l10n.fill, name].join(l10n.dotSeparator),
      onPressed: onPressed,
    );
  }
}

/// 填寫其他日期, under the week.
class OtherDayRow extends StatelessWidget {
  const OtherDayRow({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListSection(
    children: [
      ListRow(
        title: L10n.of(context).attendanceOtherDay,
        leading: const Icon(Symbols.edit_calendar_rounded),
        onTap: onTap,
      ),
    ],
  );
}

/// In place of the week just turned on, with nothing to list yet.
class NothingYet extends StatelessWidget {
  const NothingYet({super.key, required this.onFill});

  final VoidCallback onFill;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Padding(
      padding: const EdgeInsets.all(Space.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.s,
        children: [
          BalancedText(
            l10n.attendanceListedOnDay,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: AppColors.of(context).secondaryLabel),
          ),
          RowButton(label: l10n.attendanceOtherDay, onPressed: onFill),
        ],
      ),
    );
  }
}

/// The one of [options], asked for under [title] only when there are more.
Future<T?> pickIfMany<T extends Object>(
  BuildContext context, {
  required String title,
  required List<T> options,
  required String Function(T option) label,
}) async => options.length == 1
    ? options.single
    : await pickOne(context, title: title, options: options, label: label, opens: true);

/// A day under [title], today's or back to a year ago; null when closed.
Future<Day?> pickPastDay(BuildContext context, {required String title, required Day today}) async {
  final picked = await pickDay(
    context,
    title: title,
    initial: today.midnight,
    first: today.addDays(-366).midnight,
    last: today.midnight,
  );
  return picked == null ? null : Day(picked.year, picked.month, picked.day);
}

/// What turns the page as a [day] picked in 填寫其他日期 is saved, from the
/// week [shown]: to its week as the save goes out, and back should it fail,
/// unless the pages were turned meanwhile ([turned]). Further back than they
/// turn to, the page stays, and which day was saved is to be said ([sayDay]).
({bool sayDay, VoidCallback onSaving, VoidCallback onFailed}) turningTo(
  Day day, {
  required Day shown,
  required Day today,
  required Day? Function() turned,
  required ValueChanged<Day> turn,
}) {
  final sunday = weekOf(day);
  final sayDay = sunday.isBefore(earliestWeekShown(today));
  final to = sayDay ? shown : sunday;
  return (
    sayDay: sayDay,
    onSaving: () => turn(to),
    onFailed: () {
      if (turned() == to) turn(shown);
    },
  );
}

/// 設定負責回報: the [page] of one of [options], where that is set.
Future<void> setFillers<T extends Object>(
  BuildContext context, {
  required List<T> options,
  required String Function(T option) label,
  required String Function(T option) page,
}) async {
  final picked = await pickIfMany(
    context,
    title: L10n.of(context).attendanceSetFillers,
    options: options,
    label: label,
  );
  if (picked != null && context.mounted) await context.push(page(picked));
}

/// Just turned on: the pages have one week, [first] the [last], and nothing
/// is listed in it.
bool justTurnedOn(Day first, Day last, {required bool? nothingListed}) => first == last && (nothingListed ?? false);

/// 已儲存, and with [sayDay] which day.
String savedText(L10n l10n, Day day, Day today, {required bool sayDay}) =>
    sayDay ? [l10n.saved, dayLabel(l10n, day, today)].join(l10n.dotSeparator) : l10n.saved;
