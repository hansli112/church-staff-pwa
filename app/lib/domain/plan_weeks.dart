import 'day.dart';
import 'models.dart';
import 'schedule.dart';

/// 安排服事 (#90): one service's days, a month at a time, as a table of
/// the duties I arrange.

/// The columns: the duties of [service]'s template I arrange, then any
/// other I arrange that [days] have, in the order first seen.
List<String> planDuties(Service service, Iterable<Roster> days, Arranges arranges) => {
  for (final role in service.duties)
    if (arranges.has(role)) role,
  for (final day in days)
    for (final d in day.duties)
      if (arranges.has(d.role)) d.role,
}.toList();

/// The first day of the month [months] after [month]'s.
Day addMonths(Day month, int months) => Day(month.year, month.month + months, 1);

/// [service]'s days in the [months] months from [month] (its first day),
/// from [today] on: every one it meets on (Service.meetsOn), saved or a draft, and any
/// other saved. Unlike the 服事表 tab (upcomingRosters), a day saved off
/// the weekday does not take its week's place: a table has a row for it.
/// Months with none are left out.
List<({Day month, List<Roster> days})> planMonths({
  required Service service,
  required Iterable<Roster> saved,
  required Day today,
  required Day month,
  required int months,
}) {
  final end = addMonths(month, months);
  final start = today.isAfter(month) ? today : month;
  final days = <Day, Roster>{
    for (final r in saved)
      if (r.type == service.id && !r.isEvent && !r.day.isBefore(start) && r.day.isBefore(end)) r.day: r,
  };
  for (final w in service.weekdays) {
    for (var d = start.nextOnOrAfter(w); d.isBefore(end); d = d.addDays(7)) {
      if (service.meetsOn(d)) days.putIfAbsent(d, () => draftRoster(service, d));
    }
  }
  final byMonth = <Day, List<Roster>>{};
  for (final d in days.keys.toList()..sort()) {
    (byMonth[Day(d.year, d.month, 1)] ??= []).add(days[d]!);
  }
  return [for (final MapEntry(key: m, value: inMonth) in byMonth.entries) (month: m, days: inMonth)];
}

/// The month 安排服事 shows of [months], those with days in order:
/// [picked] while it is one of them, else the first (this month, or the
/// next once this one has no day left).
Day? planMonthShown(List<Day> months, Day? picked) =>
    picked != null && months.contains(picked) ? picked : months.firstOrNull;

/// The month [step] on from [shown] among [months] (‹ ›, or a swipe),
/// passing over months with no day; null past either end.
Day? planMonthStep(List<Day> months, Day shown, int step) {
  final from = months.indexOf(shown);
  final at = from + step;
  return from < 0 || at < 0 || at >= months.length ? null : months[at];
}

/// Whether a month of the table runs a duty a row and a day a column:
/// when the [duties] shown outnumber its [days]. The fewer go across, so
/// more of them fit the screen's width; else a day a row, as a 負責人 with
/// a duty or two sees it.
bool planDutyRows({required int duties, required int days}) => duties > days;

/// How wide each of [count] columns is in [room], [wanted] wide at least:
/// when they all fit, shared out across the room; when not, as many whole
/// as fit and [peek] of the next, cut at the edge so the table says it
/// goes on sideways.
({double width, bool fits}) planColumns({
  required double room,
  required double wanted,
  required int count,
  double peek = 0.4,
}) {
  if (count == 0) return (width: 0, fits: true);
  // No room at all (a narrow window, large text): as wanted, to scroll to.
  if (room < wanted) return (width: wanted, fits: false);
  if (room / count >= wanted) return (width: room / count, fits: true);
  final whole = (room / wanted - peek).floor().clamp(1, count);
  return (width: room / (whole + peek), fits: false);
}

/// Whether [days], a month of a service, is 已排好 for who arranges
/// [arranges]: it has a day, and every duty of each day they arrange has
/// someone. A duty taken off a day (這一天沒有這項服事) is not on it.
bool monthArranged(Iterable<Roster> days, Arranges arranges) {
  var any = false;
  for (final day in days) {
    // 沒有聚會: nobody to arrange.
    if (day.noService) continue;
    for (final d in day.duties) {
      if (!arranges.has(d.role)) continue;
      if (d.people.isEmpty) return false;
      any = true;
    }
  }
  return any;
}
