import 'package:intl/intl.dart';

import '../../domain/day.dart';
import '../../l10n/app_localizations.dart';

/// 「10月4日 週日」 (Sun, Oct 4); with the year when it is not this year;
/// with 「今天」 or 「明天」 in front when it applies.
String dayLabel(L10n l10n, Day day, Day today) => _withToday(
  l10n,
  day,
  today,
  (day.year == today.year ? DateFormat.MMMEd() : DateFormat.yMMMEd()).format(day.midnight),
);

/// [dayLabel] in two, where the language writes the weekday after the
/// date: the date, 「今天 · 10月4日」, and the weekday as written there,
/// 「週日」 or 「(日)」. Null where it comes first (Sun, Oct 4): rows of
/// one weekday line it up as they are.
({String date, String weekday})? dayLabelParts(L10n l10n, Day day, Day today) {
  final whole = dayLabel(l10n, day, today);
  final date = _withToday(
    l10n,
    day,
    today,
    (day.year == today.year ? DateFormat.MMMd() : DateFormat.yMMMd()).format(day.midnight),
  );
  final after = whole.startsWith(date) ? whole.substring(date.length).trim() : '';
  return after.isEmpty ? null : (date: date, weekday: after);
}

String _withToday(L10n l10n, Day day, Day today, String base) {
  final diff = today.daysUntil(day);
  if (diff == 0) return '${l10n.today} · $base';
  if (diff == 1) return '${l10n.tomorrow} · $base';
  return base;
}

/// 「12月到1月」, or 「12月」 alone: the months [from] to [to], each the
/// first of its month.
String monthsLabel(L10n l10n, Day from, Day to) {
  String name(Day month) => DateFormat.MMM().format(month.midnight);
  return to == from ? name(from) : l10n.planAskMonths(name(from), name(to));
}

/// What [dayLabel] says beside a [dayBlock], which shows the month and
/// date: 「週日」, 「今天 · 週日」, 「2027年 · 週日」.
String dayBesideBlock(L10n l10n, Day day, Day today) {
  final diff = today.daysUntil(day);
  return [
    if (diff == 0) l10n.today else if (diff == 1) l10n.tomorrow,
    if (day.year != today.year) DateFormat.y().format(day.midnight),
    DateFormat.E().format(day.midnight),
  ].join(' · ');
}
