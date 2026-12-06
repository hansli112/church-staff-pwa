import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/serve_counts.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';

/// 每人排了幾次, from 安排服事's ⋯: the month [shown] and the two after it
/// (serveCountMonths), one at a time or the three together, as they open;
/// under them who serves, most days first, across every service and event
/// from today on, with what is not yet saved. A line under a name only for
/// weeks in a row (連續 N 週) or two duties a day (N 項，有 N 天排兩項).
Future<void> showServeCounts(BuildContext context, {required Day shown}) => showAppSheet<void>(
  context,
  expand: true,
  backgroundColor: AppColors.of(context).background,
  builder: (context) => _ServeCounts(shown: shown),
);

class _ServeCounts extends ConsumerStatefulWidget {
  const _ServeCounts({required this.shown});

  final Day shown;

  @override
  ConsumerState<_ServeCounts> createState() => _ServeCountsState();
}

class _ServeCountsState extends ConsumerState<_ServeCounts> {
  /// The month picked, or null for the three together.
  Day? _month;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final months = serveCountMonths(widget.shown, today: ref.watch(todayProvider));
    final rosters = ref.watch(savedRostersProvider).value ?? const <Roster>[];
    final services = ref.watch(servicesProvider).value ?? const ServiceSettings(services: []);
    final counts = serveCounts(rosters, services: services, from: _month ?? months.first, to: _month ?? months.last);
    String name(Day month) => DateFormat.MMM().format(month.midnight);

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetBar(
            title: l10n.serveCountsTitle,
            cancel: false,
            actions: [SecondaryButton(label: l10n.done, onPressed: () => Navigator.pop(context))],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.m),
            child: SegmentedButton<Day?>(
              showSelectedIcon: false,
              segments: [
                for (final m in months) ButtonSegment(value: m, label: Text(name(m), maxLines: 1)),
                ButtonSegment(
                  value: null,
                  label: Text(
                    // 1–3月 where a month's name is its number, Jan–Mar
                    // where it is a word.
                    l10n.serveCountsMonths(
                      RegExp(r'^\d+').stringMatch(name(months.first)) ?? name(months.first),
                      name(months.last),
                    ),
                    maxLines: 1,
                  ),
                ),
              ],
              selected: {_month},
              onSelectionChanged: (v) => setState(() => _month = v.first),
            ),
          ),
          Expanded(
            child: counts.isEmpty
                ? EmptyState(message: l10n.serveCountsNone)
                : SingleChildScrollView(
                    child: ListSection(
                      header: l10n.serveCountsAll,
                      children: [
                        for (final c in counts)
                          ListRow(
                            title: c.name,
                            subtitle: _note(l10n, c),
                            value: l10n.serveCountsDays(c.days),
                            chevron: false,
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  /// Under a name, only what stands out: weeks in a row, two duties a day.
  static String? _note(L10n l10n, ServeCount c) {
    final weeks = c.longRun ? l10n.serveCountsWeeks(c.weeks) : null;
    final twice = c.twiceDays > 0 ? l10n.serveCountsTwice(c.duties, c.twiceDays, '${c.mostADay > 2}') : null;
    return switch ((weeks, twice)) {
      (final w?, final t?) => l10n.serveCountsBoth(w, t),
      (final w, final t) => w ?? t,
    };
  }
}
