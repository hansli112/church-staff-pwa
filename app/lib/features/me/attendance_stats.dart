import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/attendance_stats.dart';
import '../../domain/stats_period.dart';
import '../../l10n/app_localizations.dart';
import '../../state/attendance.dart';
import '../../state/providers.dart';
import 'stats_chart.dart';

/// 人數's 統計 (2026-12-25): one group's at a time, as people come to more
/// than one, the last weeks, months or years a bar each, the menus on top
/// picking both. How many came to a meeting on average, never added up;
/// 新朋友 and 決志 are.
class AttendanceStatsScreen extends ConsumerStatefulWidget {
  const AttendanceStatsScreen({super.key});

  @override
  ConsumerState<AttendanceStatsScreen> createState() => _AttendanceStatsScreenState();
}

class _AttendanceStatsScreenState extends ConsumerState<AttendanceStatsScreen> {
  /// The key of the group picked; null for the first.
  String? _group;
  StatsPeriod _period = StatsPeriod.weeks;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final groups = ref.watch(attendanceStatsGroupsProvider) ?? const <AttendanceGroup>[];
    final group = groups.where((g) => g.group.key == _group).firstOrNull ?? groups.firstOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.offeringStats)),
      body: group == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.only(bottom: Space.xl),
              children: [
                StatsMenus(
                  menus: [
                    StatsMenu<AttendanceGroup>(
                      key: const ValueKey('stats-group'),
                      value: group,
                      options: groups,
                      label: (g) => g.name,
                      onChanged: (g) => setState(() => _group = g.group.key),
                    ),
                    StatsPeriodMenu(period: _period, onChanged: (p) => setState(() => _period = p)),
                  ],
                ),
                ..._chart(l10n, group.group.key),
              ],
            ),
    );
  }

  List<Widget> _chart(L10n l10n, String key) {
    final today = ref.watch(todayProvider);
    final record = attendanceStatsRecordProvider(key, _period, today);
    final read = ref.watch(record);
    final days = read.value?.days;
    if (days == null) {
      return [
        if (read.hasError)
          ErrorRetry(message: l10n.loadFailed, onRetry: () => ref.invalidate(record))
        else
          StatsReading(key: ValueKey((key, _period))),
      ];
    }
    final stats = attendanceStats(days, today, _period);
    String count(int? of) => of == null ? l10n.statsNoData : l10n.attendanceCount(of);
    return [
      ListSection(
        children: [
          StatsChart(
            key: ValueKey((key, _period)),
            period: _period,
            // A week's is that meeting's, unless it met more than once in one.
            note: _period != StatsPeriod.weeks || stats.averaged ? l10n.statsAverage : null,
            bars: [for (final b in stats.buckets) (start: b.start, amount: b.average, text: count(b.average))],
          ),
        ],
      ),
      ListSection(
        children: [
          ListRow(title: l10n.statsAverage, value: count(stats.average)),
          ListRow(title: l10n.attendanceNewcomersField, value: l10n.attendanceCount(stats.newcomers)),
          ListRow(title: l10n.attendanceDecisionsField, value: l10n.attendanceCount(stats.decisions)),
        ],
      ),
    ];
  }
}
