/// The 範圍 row of 分享服事表: what is picked, and a menu to change it; and,
/// for 圖片 and 文字 (#320), the months to turn and the days to pick.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/design/tokens.dart';
import '../../domain/copy_days.dart';
import '../../domain/day.dart';
import '../../domain/models.dart';
import '../../domain/plan_weeks.dart';
import '../../domain/share_pages.dart';
import '../../l10n/app_localizations.dart';
import '../../state/providers.dart';
import 'share_format.dart';

class ShareRange<T> extends StatelessWidget {
  const ShareRange({
    super.key,
    required this.value,
    required this.options,
    required this.label,
    required this.onChanged,
  });

  final T value;
  final List<T> options;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, 0),
      child: LayoutBuilder(
        builder: (context, box) => PopupMenuButton<T>(
          tooltip: '',
          initialValue: value,
          onSelected: onChanged,
          position: PopupMenuPosition.under,
          // Under the value, at the row's end.
          offset: Offset(box.maxWidth, 0),
          itemBuilder: (_) => [
            for (final o in options)
              PopupMenuItem(
                value: o,
                child: Semantics(
                  selected: o == value,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: Text(label(o))),
                      const SizedBox(width: Space.m),
                      SizedBox(
                        width: 22,
                        child: o == value ? Icon(Symbols.check_rounded, size: 22, color: c.accent) : null,
                      ),
                    ],
                  ),
                ),
              ),
          ],
          child: Container(
            constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
            padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
            decoration: BoxDecoration(
              border: Border.all(color: c.separator, width: 0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Text(L10n.of(context).shareRosterRange, style: AppText.body),
                const SizedBox(width: Space.m),
                Expanded(
                  child: Text(
                    label(value),
                    textAlign: TextAlign.end,
                    style: AppText.body.copyWith(color: c.secondaryLabel),
                  ),
                ),
                Icon(Symbols.expand_more_rounded, color: c.secondaryLabel),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What 圖片 and 文字 share of the 範圍, so that one goes on from the other:
/// the month it runs [from] (its first day) and the days [picked] (自訂).
/// Which 範圍 each is on is its own.
class ShareDates extends ChangeNotifier {
  ShareDates(this._from);

  Day get from => _from;
  Day _from;
  set from(Day month) {
    if (month == _from) return;
    _from = month;
    notifyListeners();
  }

  /// Whether 圖片 is on its way out: until then nothing of what is shared
  /// changes ([HeldWhileSharing]).
  bool get sharing => _sharing;
  bool _sharing = false;
  set sharing(bool on) {
    if (on == _sharing) return;
    _sharing = on;
    notifyListeners();
  }

  Set<Day> get picked => _picked;
  final _picked = <Day>{};

  void toggle(Day day) {
    if (!_picked.remove(day)) _picked.add(day);
    notifyListeners();
  }
}

/// [child], what is shared or how: neither tapped, swiped nor reached by
/// keyboard while [dates] is being shared. It looks the same: 分享 says it
/// is busy.
class HeldWhileSharing extends StatelessWidget {
  const HeldWhileSharing({super.key, required this.dates, required this.child});

  final ShareDates dates;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: dates,
    builder: (_, child) => AbsorbPointer(
      absorbing: dates.sharing,
      child: ExcludeFocus(excluding: dates.sharing, child: child!),
    ),
    child: child,
  );
}

/// [copyDays] far enough on for [range] from [month], for [daysInRange].
List<Roster> copyDaysFor(
  RosterRange range, {
  required Service service,
  required Iterable<Roster> saved,
  required Day today,
  required Day month,
  required Arranges arranges,
}) => copyDays(
  service: service,
  saved: saved,
  today: today,
  arranges: arranges,
  // 自訂 lists as many as it has: four months.
  months: math.max(
    4,
    range.months == 0 ? 0 : (month.year - today.year) * 12 + month.month - today.month + range.months,
  ),
);

/// The 範圍 [format] opens on ([openingRange]), for [serviceType] from
/// [month].
RosterRange openingRangeOf(
  WidgetRef ref,
  ShareFormat format, {
  required RosterRange first,
  required String serviceType,
  required Day month,
  required bool everyDuty,
}) {
  final today = ref.read(todayProvider);
  final service = ref.read(servicesProvider).value?.byId(serviceType);
  final saved = ref.read(savedRostersProvider).value;
  return openingRange(
    lastShareRange(ref.read(prefsProvider), format),
    first: first,
    month: month,
    today: today,
    next: service == null || saved == null
        ? null
        : nextCopyDay(
            copyDays(
              service: service,
              saved: saved,
              today: today,
              arranges: everyDuty ? const Arranges.all() : ref.read(arrangesProvider(serviceType)),
            ),
          )?.day,
  );
}

/// Whether the language in use puts the year before the month: then it is
/// said on the first of two dates, else on the last.
bool get _yearFirst => DateFormat.yMMMM().pattern!.startsWith('y');

/// 2027年1月到3月: the [months] months from [first], its year said once,
/// or on both when they are in two.
String monthsName(L10n l10n, Day first, int months) => _span(
  first,
  addMonths(first, months - 1),
  DateFormat.yMMMM(),
  DateFormat.MMMM(),
  l10n.shareRosterFileRange,
);

/// 2027年1月3日－1月17日: the days [first] to [last].
String datesName(L10n l10n, Day first, Day last) =>
    _span(first, last, DateFormat.yMMMd(), DateFormat.MMMd(), l10n.rosterImageDates);

String _span(Day first, Day last, DateFormat withYear, DateFormat without, String Function(String, String) join) {
  final sameYear = first.year == last.year;
  String of(Day day, {required bool year}) => (year ? withYear : without).format(day.midnight);
  if (first == last) return of(first, year: true);
  return join(of(first, year: !sameYear || _yearFirst), of(last, year: !sameYear || !_yearFirst));
}

/// [range] as the menu says it: with 下次's date, or how many months. Which
/// months, [ShareMonths] says.
String rangeName(L10n l10n, RosterRange range, {required Day? next}) => switch (range) {
  RosterRange.next => next == null ? l10n.copyTextNext : l10n.shareRosterNext(DateFormat.MMMd().format(next.midnight)),
  RosterRange.week => l10n.shareRosterNext7Days,
  RosterRange.month || RosterRange.threeMonths || RosterRange.sixMonths => l10n.shareRosterMonths(range.months),
  RosterRange.picked => l10n.copyTextPickDates,
};

/// ‹ the months shown ›: a month, three or six at a time. The only place
/// that says which they are.
class ShareMonths extends StatelessWidget {
  const ShareMonths({super.key, required this.from, required this.range, required this.onChanged});

  final Day from;
  final RosterRange range;
  final ValueChanged<Day> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final months = range.months;
    return Padding(
      padding: const EdgeInsets.only(top: Space.s),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: months == 1 ? l10n.calPrevMonth : l10n.shareRosterPrevMonths(months),
            icon: const Icon(Symbols.chevron_left_rounded),
            onPressed: () => onChanged(addMonths(from, -months)),
          ),
          Flexible(
            child: SizedBox(
              // As wide for each, so that ‹ › stay put as they are tapped.
              width: months == 1 ? 160 : 260,
              child: Text(monthsName(l10n, from, months), textAlign: TextAlign.center, style: AppText.headline),
            ),
          ),
          IconButton(
            tooltip: months == 1 ? l10n.calNextMonth : l10n.shareRosterNextMonths(months),
            icon: const Icon(Symbols.chevron_right_rounded),
            onPressed: () => onChanged(addMonths(from, months)),
          ),
        ],
      ),
    );
  }
}

/// 自訂's days, each ticked or not. No taller than them.
class ShareDayList extends StatelessWidget {
  const ShareDayList({super.key, required this.days, required this.today, required this.dates});

  final List<Roster> days;
  final Day today;
  final ShareDates dates;

  @override
  Widget build(BuildContext context) {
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
            final on = dates.picked.contains(d.day);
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
                onTap: () => dates.toggle(d.day),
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
