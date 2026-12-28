/// 分享服事表's 文字 (複製文字, #278): a service's roster as text, the next
/// meeting's, some months' or the days picked, shown as it will be pasted.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/components.dart';
import '../../core/design/swipe_pager.dart';
import '../../core/design/tokens.dart';
import '../../domain/copy_days.dart';
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/plan_weeks.dart';
import '../../domain/share_pages.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import '../church/links.dart';
import 'roster_text.dart';
import 'share_format.dart';
import 'share_range.dart';

/// Puts a roster's [text] on the clipboard and says so; false when it was
/// refused, the text then shown to copy by hand.
Future<bool> copyRosterText(BuildContext context, String text) =>
    copyText(context, text, copied: L10n.of(context).copyTextDone);

class RosterTextPane extends ConsumerStatefulWidget {
  const RosterTextPane({super.key, required this.serviceType, required this.dates, required this.everyDuty});

  final String serviceType;
  final ShareDates dates;
  final bool everyDuty;

  @override
  ConsumerState<RosterTextPane> createState() => _RosterTextPaneState();
}

class _RosterTextPaneState extends ConsumerState<RosterTextPane> {
  /// The one copied last on this phone; 下次 at first.
  late var _range = openingRangeOf(
    ref,
    ShareFormat.text,
    first: RosterRange.next,
    serviceType: widget.serviceType,
    month: widget.dates.from,
    everyDuty: widget.everyDuty,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = AppColors.of(context);
    final today = ref.watch(todayProvider);
    final services = ref.watch(servicesProvider);
    final service = services.value?.byId(widget.serviceType);
    final saved = ref.watch(savedRostersProvider);
    final arranges = widget.everyDuty ? const Arranges.all() : ref.watch(arrangesProvider(widget.serviceType));
    // 接下來 7 天 kept from a service that meets more often: 下次 here.
    final ranges = rosterRanges(service);
    final range = service == null || ranges.contains(_range) ? _range : RosterRange.next;
    // Null until both are read.
    List<Roster>? daysFrom(Day month) => service == null || saved.value == null
        ? null
        : copyDaysFor(range, service: service, saved: saved.value!, today: today, month: month, arranges: arranges);
    final dates = widget.dates;
    final days = daysFrom(dates.from);
    String? textFrom(Day month) {
      final chosen = daysInRange(range, daysFrom(month) ?? const [], today: today, month: month, picked: dates.picked);
      if (chosen.isEmpty) return null;
      return rosterText(
        l10n,
        name: service!.name,
        days: chosen,
        arranges: arranges,
        today: today,
        template: service.duties,
      );
    }

    final empty = switch (days) {
      null when saved.hasError || services.hasError => l10n.loadFailed,
      null => '',
      _ when range == RosterRange.month => l10n.copyTextNoneThisMonth,
      _ when range.months > 0 => l10n.shareRosterNone,
      _ when range == RosterRange.picked && days.isNotEmpty => l10n.copyTextNothingPicked,
      _ => l10n.copyTextNone,
    };
    Widget preview(Day month) => switch (textFrom(month)) {
      null => Center(
        child: Padding(
          padding: const EdgeInsets.all(Space.m),
          child: BalancedText(empty, style: AppText.body.copyWith(color: c.secondaryLabel)),
        ),
      ),
      final text => SingleChildScrollView(
        padding: const EdgeInsets.all(Space.m),
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: Text(text, style: AppText.subheadline),
        ),
      ),
    };
    final text = textFrom(dates.from);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShareRange<RosterRange>(
          value: range,
          options: ranges,
          label: (r) => rangeName(
            l10n,
            r,
            from: dates.from,
            today: today,
            next: days == null ? null : nextCopyDay(days)?.day,
          ),
          onChanged: (r) => setState(() => _range = r),
        ),
        if (range.months > 0) ShareMonths(from: dates.from, range: range, onChanged: (month) => dates.from = month),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // No taller than its days, and half the room at most.
              if (range == RosterRange.picked && days != null && days.isNotEmpty)
                Flexible(
                  child: ShareDayList(days: days, today: today, dates: dates),
                ),
              Expanded(
                child: Container(
                  key: const ValueKey('copy-preview'),
                  margin: EdgeInsets.fromLTRB(Space.m, range.months > 0 ? Space.s : Space.m, Space.m, 0),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(color: c.background, borderRadius: BorderRadius.circular(12)),
                  child: range.months == 0
                      ? preview(dates.from)
                      : SwipePager<Day>(
                          key: ValueKey(range),
                          page: dates.from,
                          step: (month, by) => addMonths(month, by * range.months),
                          onChanged: (month) => dates.from = month,
                          builder: (_, month) => preview(month),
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
            onPressed: text == null
                ? null
                : () => Navigator.pop<CopiedRoster>(context, (format: ShareFormat.text, range: range, text: text)),
          ),
        ),
      ],
    );
  }
}
