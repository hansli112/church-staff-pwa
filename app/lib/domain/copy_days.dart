/// 複製文字: the days of a service's roster there are to copy as text.
library;

import 'day.dart';
import 'models.dart';
import 'plan_weeks.dart';

/// [service]'s days from [today] on that [arranges] has something on: the
/// ones saved and the ones it meets on for [months] months (planMonths, as
/// 分享成圖片), today's the first, then only the ones saved. A day with no meeting is kept, to
/// say so.
List<Roster> copyDays({
  required Service service,
  required Iterable<Roster> saved,
  required Day today,
  required Arranges arranges,
  int months = 4,
}) {
  final month = Day(today.year, today.month, 1);
  final end = addMonths(month, months);
  final later = [
    for (final r in saved)
      if (r.type == service.id && !r.isEvent && !r.day.isBefore(end)) r,
  ]..sort((a, b) => a.day.compareTo(b.day));
  return [
    for (final r in [
      for (final m in planMonths(service: service, saved: saved, today: today, month: month, months: months)) ...m.days,
      ...later,
    ])
      if (!r.day.isBefore(today) && (r.noService || r.duties.any((d) => arranges.has(d.role)))) r,
  ];
}

/// 下次: the first of [days] (copyDays); null for none. A day whose meeting
/// was moved (改到別天) is passed over: the meeting is on another day.
Roster? nextCopyDay(List<Roster> days) => days.where((d) => d.movedTo == null).firstOrNull;

/// 這個月: those of [days] (copyDays, from today on) in [today]'s month.
List<Roster> thisMonthDays(List<Roster> days, Day today) => [
  for (final d in days)
    if (d.day.year == today.year && d.day.month == today.month) d,
];
