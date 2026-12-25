import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/languages.dart';
import '../../domain/offering.dart';
import '../../domain/stats_period.dart';
import '../../l10n/app_localizations.dart';
import '../../state/offering.dart';
import '../../state/providers.dart';
import 'stats_chart.dart';

/// 奉獻's 統計 (#135): the last weeks, months or years a bar each (the menu
/// on top picks), the total, and each type's amount and share. For who see
/// the amounts.
class OfferingStatsScreen extends ConsumerStatefulWidget {
  const OfferingStatsScreen({super.key});

  @override
  ConsumerState<OfferingStatsScreen> createState() => _OfferingStatsScreenState();
}

class _OfferingStatsScreenState extends ConsumerState<OfferingStatsScreen> {
  StatsPeriod _period = StatsPeriod.weeks;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final on = ref.watch(churchProvider.select((c) => c.value?.offeringSince != null));
    final shown = on && ref.watch(seesOfferingProvider);
    final read = ref.watch(offeringStatsProvider(_period));
    final settings = ref.watch(offeringSettingsProvider).value;
    final currency = settings?.currency ?? OfferingCurrency.forLanguage(AppLanguage.shownIn(context));
    String money(int minor) => currency.format(minor, symbol: true);
    final percent = NumberFormat.percentPattern(Localizations.localeOf(context).toString());
    return Scaffold(
      appBar: AppBar(title: Text(l10n.offeringStats)),
      body: !shown
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.only(bottom: Space.xl),
              children: [
                StatsMenus(
                  menus: [StatsPeriodMenu(period: _period, onChanged: (p) => setState(() => _period = p))],
                ),
                ...switch (read) {
                  AsyncValue(:final value?) => [
                    ListSection(
                      children: [
                        StatsChart(
                          key: ValueKey(_period),
                          period: _period,
                          bars: [
                            for (final b in value.buckets)
                              (start: b.start, amount: b.total == 0 ? null : b.total, text: money(b.total)),
                          ],
                        ),
                      ],
                    ),
                    ListSection(
                      children: [ListRow(title: l10n.offeringTotal, value: money(value.total))],
                    ),
                    if ([
                          for (final t in settings?.categories ?? const <OfferingCategory>[])
                            // A type taken away shows while it has something counted.
                            if (!t.removed || (value.byType[t.id] ?? 0) > 0) t,
                        ]
                        case final types when types.isNotEmpty)
                      ListSection(
                        header: l10n.offeringTypes,
                        children: [
                          for (final t in types)
                            ListRow(
                              title: t.name,
                              value: [
                                money(value.byType[t.id] ?? 0),
                                percent.format(value.share(t.id)),
                              ].join(l10n.dotSeparator),
                            ),
                        ],
                      ),
                  ],
                  AsyncValue(hasError: true) => [
                    ErrorRetry(
                      message: l10n.loadFailed,
                      onRetry: () {
                        ref.invalidate(servicesProvider);
                        ref.invalidate(offeringDaysProvider);
                      },
                    ),
                  ],
                  // Keyed: a spinner of its own each time.
                  _ => [StatsReading(key: ValueKey(_period))],
                },
              ],
            ),
    );
  }
}
