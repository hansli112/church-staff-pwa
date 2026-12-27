/// 複製文字 (#278): a service's roster as text, the next meeting's, this
/// month's or the days picked, shown as it will be pasted.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../domain/copy_days.dart';
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../church/links.dart';
import 'roster_text.dart';

/// Opens 複製文字 for [serviceType]: the duties I arrange, or with
/// [everyDuty] (表格) all of them. 複製 closes it, then copies.
Future<void> showCopyText(BuildContext context, {required String serviceType, bool everyDuty = false}) async {
  final text = await showAppSheet<String>(
    context,
    expand: true,
    builder: (_) => _CopyTextSheet(serviceType: serviceType, everyDuty: everyDuty),
  );
  if (text == null || !context.mounted) return;
  await copyRosterText(context, text);
}

/// Puts a roster's [text] on the clipboard and says so.
Future<void> copyRosterText(BuildContext context, String text) =>
    copyText(context, text, copied: L10n.of(context).copyTextDone);

enum _Range { next, thisMonth, picked }

class _CopyTextSheet extends ConsumerStatefulWidget {
  const _CopyTextSheet({required this.serviceType, required this.everyDuty});

  final String serviceType;
  final bool everyDuty;

  @override
  ConsumerState<_CopyTextSheet> createState() => _CopyTextSheetState();
}

class _CopyTextSheetState extends ConsumerState<_CopyTextSheet> {
  var _range = _Range.next;

  /// The days ticked under 選日期.
  final _picked = <Day>{};

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final today = ref.watch(todayProvider);
    final services = ref.watch(servicesProvider);
    final service = services.value?.byId(widget.serviceType);
    final saved = ref.watch(savedRostersProvider);
    final arranges = widget.everyDuty ? const Arranges.all() : ref.watch(arrangesProvider(widget.serviceType));
    // Null until both are read.
    final days = service == null || saved.value == null
        ? null
        : copyDays(service: service, saved: saved.value!, today: today, arranges: arranges);
    final chosen = days == null
        ? const <Roster>[]
        : switch (_range) {
            _Range.next => [?nextCopyDay(days)],
            _Range.thisMonth => thisMonthDays(days, today),
            _Range.picked => [
              for (final d in days)
                if (_picked.contains(d.day)) d,
            ],
          };
    final text = chosen.isEmpty
        ? null
        : rosterText(
            l10n,
            name: service!.name,
            days: chosen,
            arranges: arranges,
            today: today,
            template: service.duties,
          );
    final empty = switch (days) {
      null when saved.hasError || services.hasError => l10n.loadFailed,
      null => '',
      _ when _range == _Range.thisMonth => l10n.copyTextNoneThisMonth,
      _ when _range == _Range.picked && days.isNotEmpty => l10n.copyTextNothingPicked,
      _ => l10n.copyTextNone,
    };
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetBar(
            title: l10n.rosterCopyText,
            cancel: false,
            actions: [SecondaryButton(label: l10n.done, onPressed: () => Navigator.pop(context))],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.m),
            child: SegmentedButton<_Range>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: _Range.next, label: Text(l10n.copyTextNext)),
                ButtonSegment(value: _Range.thisMonth, label: Text(l10n.calThisMonth)),
                ButtonSegment(value: _Range.picked, label: Text(l10n.copyTextPickDates)),
              ],
              selected: {_range},
              onSelectionChanged: (v) => setState(() => _range = v.first),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // No taller than its days, and half the room at most.
                if (_range == _Range.picked && days != null && days.isNotEmpty) Flexible(child: _dayList(days, today)),
                Expanded(
                  child: Container(
                    key: const ValueKey('copy-preview'),
                    margin: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, 0),
                    decoration: BoxDecoration(color: c.background, borderRadius: BorderRadius.circular(12)),
                    child: text == null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(Space.m),
                              child: BalancedText(empty, style: AppText.body.copyWith(color: c.secondaryLabel)),
                            ),
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.all(Space.m),
                            child: Align(
                              alignment: AlignmentDirectional.topStart,
                              child: Text(text, style: AppText.subheadline),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Space.m),
            child: PrimaryButton(
              label: l10n.copyTextButton,
              onPressed: text == null ? null : () => Navigator.pop(context, text),
            ),
          ),
        ],
      ),
    );
  }

  /// 選日期's days, each ticked or not.
  Widget _dayList(List<Roster> days, Day today) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(Space.m, Space.m, Space.m, 0),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        border: Border.all(color: c.separator, width: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListView.separated(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          itemCount: days.length,
          separatorBuilder: (_, _) => Divider(height: 0.5, thickness: 0.5, indent: Space.m, color: c.separator),
          itemBuilder: (context, i) {
            final d = days[i];
            final on = _picked.contains(d.day);
            final date = (d.day.year == today.year ? DateFormat.MMMd() : DateFormat.yMMMd()).format(d.day.midnight);
            final about = d.noService
                ? l10n.noService
                : [
                    for (final e in d.events)
                      if (!e.isTheme) e.name,
                  ].join(l10n.listSeparator);
            return Semantics(
              selected: on,
              button: true,
              child: InkWell(
                onTap: () => setState(() => on ? _picked.remove(d.day) : _picked.add(d.day)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
                    child: Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: Space.s,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(date, style: AppText.body),
                              if (about.isNotEmpty)
                                Text(about, style: AppText.subheadline.copyWith(color: c.secondaryLabel)),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 24,
                          child: on ? Icon(Symbols.check_rounded, size: 22, color: c.accent) : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
