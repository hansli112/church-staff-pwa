import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/day.dart';
import '../../domain/family.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../rosters/day_block.dart';
import '../rosters/event_roster_screen.dart';
import '../rosters/format.dart';
import '../rosters/rosters_screen.dart';

/// How many of my days 首頁 lists before 查看全部.
const homeServicesShown = 5;

/// How many upcoming events 首頁 lists, with no 查看全部.
const homeActivitiesShown = 4;

/// One of my days (or my family's) on 首頁 and 全部服事: opens its roster.
class MyServiceRow extends ConsumerWidget {
  const MyServiceRow(this.serving, {super.key});

  final FamilyServing serving;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final today = ref.watch(todayProvider);
    final services = ref.watch(servicesProvider).value;
    final (:service, :who) = serving;
    return ListRow(
      leading: dayBlock(service.roster.day, today),
      trailing: who == null ? null : FamilyName(who.name),
      chevron: true,
      title: service.roster.forEvent?.title ?? services?.byId(service.roster.type)?.name ?? '',
      subtitle: [
        // An event over several days says both; the block shows the first.
        service.roster.isEvent && service.roster.lastDay != service.roster.day
            ? eventDaysLabel(l10n, service.roster, today)
            : dayBesideBlock(l10n, service.roster.day, today),
        service.duties.join(l10n.listSeparator),
      ].where((t) => t.isNotEmpty).join(' · '),
      onTap: () {
        if (service.roster.forEvent case final e?) {
          context.push('/rosters/event/${e.eventId}');
          return;
        }
        ref.read(selectedServiceProvider.notifier).select(service.roster.type);
        context.push('/rosters/${service.roster.type}/${service.roster.day.key}');
      },
    );
  }
}

/// 全部服事, from 首頁's 查看全部 (2026-12-06): every day of mine and my
/// family's from today on, as many weeks as there are, a section a month.
class AllServicesScreen extends ConsumerWidget {
  const AllServicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final mine = ref.watch(servingWithFamilyProvider);
    final today = ref.watch(todayProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.allServicesTitle)),
      body: mine.when(
        skipLoadingOnReload: true,
        loading: () => const DelayedSpinner(),
        error: (_, _) => ErrorRetry(
          message: l10n.loadFailed,
          onRetry: () => ref.invalidate(savedRostersProvider),
        ),
        data: (list) {
          // The list is by day: a month's days are together.
          final months = <(int, int), List<FamilyServing>>{};
          for (final s in list) {
            // One under way (it began before today) is on today, as on 首頁.
            if (s.service.roster.lastDay.isBefore(today)) continue;
            final day = s.service.roster.day.isBefore(today) ? today : s.service.roster.day;
            (months[(day.year, day.month)] ??= []).add(s);
          }
          return ListView(
            children: [
              for (final MapEntry(key: (year, month), value: days) in months.entries)
                ListSection(
                  header: DateFormat.yMMMM().format(Day(year, month, 1).midnight),
                  children: [for (final s in days) MyServiceRow(s)],
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Whose a day of my family's is, on 首頁 and 全部服事: their name in a tinted pill.
class FamilyName extends StatelessWidget {
  const FamilyName(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: 2),
      decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(Radii.m)),
      child: Text(
        name,
        style: AppText.subheadline.copyWith(color: c.accent, fontWeight: FontWeight.w500),
      ),
    );
  }
}
