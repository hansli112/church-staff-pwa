import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/design/components.dart';
import '../../domain/day.dart';
import '../../domain/swap.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../../state/roster_actions.dart';
import '../rosters/day_block.dart';
import '../rosters/duty_picking.dart';
import '../rosters/format.dart';

/// How many 首頁 lists under 還沒有人接手 before 查看全部.
const homeOpenCoversShown = 3;

/// Whether what the picker reads for a day of service [type] is loaded: it
/// never opens on names not read yet, nor without who cannot serve.
final _pickingReadyProvider = Provider.autoDispose.family<bool, String>((ref, type) {
  // Both watched, so both are read side by side.
  final editing = ref.watch(rosterEditingProvider(type));
  final away = ref.watch(unavailableDaysProvider).hasValue;
  return editing && away;
});

/// The rows of [covers] (#267), on 首頁 and its 查看全部: one opens the
/// picker for that duty. [context] and [ref] are the page's, which stay when
/// the row goes as someone is picked, for 復原 to be offered on.
List<Widget> openCoverRows(BuildContext context, WidgetRef ref, List<OpenCover> covers) {
  final l10n = L10n.of(context);
  final today = ref.watch(todayProvider);
  final services = ref.watch(servicesProvider).value;
  final types = {for (final c in covers) c.serviceId};
  final ready = {for (final type in types) type: ref.watch(_pickingReadyProvider(type))};
  final failed = [
    for (final type in types)
      if (ref.watch(rosterEditingErrorProvider(type)) != null) type,
  ];
  final away = ref.watch(unavailableDaysProvider);
  final awayFailed = away.hasError && !away.hasValue;
  return [
    for (final c in covers)
      ListRow(
        leading: dayBlock(c.day, today),
        chevron: true,
        title: l10n.homeCoverLooking(c.fromName),
        subtitle: [
          dayBesideBlock(l10n, c.day, today),
          '${services?.byId(c.serviceId)?.name ?? ''} ${c.duty}'.trim(),
        ].where((t) => t.isNotEmpty).join(' · '),
        onTap: ready[c.serviceId]! ? () => _pick(context, ref, c) : null,
      ),
    if (failed.isNotEmpty || awayFailed)
      ErrorRetry(
        message: l10n.loadFailed,
        onRetry: () {
          if (awayFailed) ref.invalidate(unavailableDaysProvider);
          for (final type in failed) {
            readEditingAgain(ref, type: type);
          }
        },
      ),
  ];
}

Future<void> _pick(BuildContext context, WidgetRef ref, OpenCover cover) async {
  final roster = ref.read(savedRostersProvider).value?.where((r) => r.id == cover.rosterId).firstOrNull;
  final duty = roster?.duties.where((d) => d.role == cover.duty).firstOrNull;
  if (roster == null || duty == null) return;
  // Kept loaded while picking, should the row go meanwhile (someone else
  // took it) with nothing else watching.
  final keep = ref.listenManual(_pickingReadyProvider(cover.serviceId), (_, _) {});
  try {
    await pickPeople(context, ref, roster, duty);
  } finally {
    // Not once the page is gone, which closed it.
    if (context.mounted) keep.close();
  }
}

/// 首頁's 查看全部 of 還沒有人接手: every one, a section a month, as 全部服事.
class OpenCoversScreen extends ConsumerWidget {
  const OpenCoversScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final months = <(int, int), List<OpenCover>>{};
    for (final c in ref.watch(shownOpenCoversProvider)) {
      (months[(c.day.year, c.day.month)] ??= []).add(c);
    }
    return Scaffold(
      appBar: AppBar(title: Text(L10n.of(context).homeOpenCovers)),
      body: ListView(
        children: [
          for (final MapEntry(key: (year, month), value: covers) in months.entries)
            ListSection(
              header: DateFormat.yMMMM().format(Day(year, month, 1).midnight),
              children: openCoverRows(context, ref, covers),
            ),
        ],
      ),
    );
  }
}
