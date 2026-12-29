/// 分享服事表's 表格 (#283): the days from today to the month picked, a day a
/// row, to copy into a spreadsheet or save as CSV.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/plan_weeks.dart';
import '../../domain/roster_table.dart';
import '../../domain/shown_roster.dart';
import '../../l10n/app_localizations.dart';
import '../../state/export.dart';
import '../../state/providers.dart';
import '../../state/session.dart';
import '../common/errors.dart';
import 'no_service.dart';
import 'share_format.dart';
import 'share_range.dart';

class RosterTablePane extends ConsumerStatefulWidget {
  const RosterTablePane({super.key, required this.serviceType, required this.everyDuty});

  final String serviceType;
  final bool everyDuty;

  @override
  ConsumerState<RosterTablePane> createState() => _RosterTablePaneState();
}

class _RosterTablePaneState extends ConsumerState<RosterTablePane> {
  var _months = tableMonthsUsual;
  var _saving = false;

  /// The file's name: the roster's, and the months in it.
  String _fileName(L10n l10n, String service, Day first) {
    final last = addMonths(first, _months - 1);
    final from = DateFormat.yMMMM().format(first.midnight);
    final months = _months == 1
        ? from
        : l10n.shareRosterFileRange(
            from,
            (last.year == first.year ? DateFormat.MMMM() : DateFormat.yMMMM()).format(last.midnight),
          );
    return '${'${l10n.copyTextTitle(service)} $months'.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}.csv';
  }

  Future<void> _save(String name, List<List<String>> rows) async {
    if (_saving) return;
    setState(() => _saving = true);
    final prefs = ref.read(prefsProvider);
    final telemetry = ref.read(telemetryProvider);
    try {
      final saved = await ref.read(fileSaverProvider).save(name, utf8.encode(rosterCsv(rows)), 'text/csv');
      if (saved) {
        telemetry.logEvent('share', {'content_type': 'roster_table', 'method': sentBy('text/csv')});
        await keepShareFormat(prefs, ShareFormat.table);
      }
    } catch (e) {
      if (mounted) showToast(context, errorText(L10n.of(context), e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final today = ref.watch(todayProvider);
    final first = Day(today.year, today.month, 1);
    final services = ref.watch(servicesProvider);
    final service = services.value?.byId(widget.serviceType);
    final saved = ref.watch(savedRostersProvider);
    final arranges = widget.everyDuty ? const Arranges.all() : ref.watch(arrangesProvider(widget.serviceType));
    // Null until both are read.
    final days = service == null || saved.value == null
        ? null
        : tableDays(
            service: service,
            saved: saved.value!,
            today: today,
            arranges: arranges,
            months: _months,
          );
    final rows = days == null || days.isEmpty
        ? null
        : rosterRows(days, planDuties(service!, days, arranges), (
            date: l10n.rosterTableDate,
            weekday: l10n.rosterTableWeekday,
            topic: l10n.rosterTableTopic,
            separator: l10n.listSeparator,
            weekdayOf: (day) => DateFormat.E().format(day.midnight),
            offOf: (day) {
              final why = offReasonOf(l10n, shownRoster(day, on: RosterSurface.text)) ?? '';
              return why.isEmpty ? l10n.noService : l10n.copyTextLine(l10n.noService, why);
            },
          ));
    final empty = switch (days) {
      null when saved.hasError || services.hasError => l10n.loadFailed,
      null => '',
      _ => l10n.copyTextNone,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShareRange<int>(
          value: _months,
          options: [for (var n = 1; n <= tableMonthsMax; n++) n],
          label: (n) => l10n.shareRosterUntil(DateFormat.yMMMM().format(addMonths(first, n - 1).midnight)),
          onChanged: (n) => setState(() => _months = n),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, 0),
            child: Container(
              key: const ValueKey('table-preview'),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: rows == null ? c.background : null,
                borderRadius: BorderRadius.circular(12),
              ),
              foregroundDecoration: rows == null
                  ? null
                  : BoxDecoration(
                      border: Border.all(color: c.separator, width: 0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
              child: rows == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(Space.m),
                        child: BalancedText(empty, style: AppText.body.copyWith(color: c.secondaryLabel)),
                      ),
                    )
                  : _table(c, rows),
            ),
          ),
        ),
        if (rows != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, 0),
            child: BalancedText(l10n.shareRosterPasteHint, style: AppText.footnote.copyWith(color: c.secondaryLabel)),
          ),
        Padding(
          padding: const EdgeInsets.all(Space.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrimaryButton(
                label: l10n.copyTextButton,
                onPressed: rows == null
                    ? null
                    : () => Navigator.pop<CopiedRoster>(context, (
                        format: ShareFormat.table,
                        range: null,
                        text: rosterTsv(rows),
                      )),
              ),
              SecondaryButton(
                label: l10n.shareRosterSaveCsv,
                expand: true,
                busy: _saving,
                onPressed: rows == null ? null : () => _save(_fileName(l10n, service!.name, first), rows),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// The rows as they will be in the spreadsheet, scrolled both ways.
  Widget _table(AppColors c, List<List<String>> rows) => Align(
    alignment: AlignmentDirectional.topStart,
    child: SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.all(color: c.separator, width: 0.5),
          children: [
            for (final (i, row) in rows.indexed)
              TableRow(
                children: [
                  for (final cell in row)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: 6),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 220),
                        child: Text(
                          cell,
                          style: i == 0 ? AppText.footnote.copyWith(fontWeight: FontWeight.w600) : AppText.footnote,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    ),
  );
}
