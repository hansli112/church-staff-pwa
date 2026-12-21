import 'day.dart';
import 'holidays.dart';
import 'models.dart';

/// One event's bar within a week of the month: from column [from] to [to]
/// (0–6, both included) on lane [lane], the first lane being 0.
class MonthBar {
  const MonthBar({
    required this.event,
    required this.from,
    required this.to,
    required this.lane,
    required this.continuesBefore,
    required this.continuesAfter,
  });

  final CalendarEvent event;
  final int from;
  final int to;
  final int lane;

  /// Whether the event began before this bar (an earlier week or month).
  final bool continuesBefore;

  /// Whether the event goes on after this bar (a later week or month).
  final bool continuesAfter;
}

/// A holiday's bar within a week, as [MonthBar] is an event's.
class HolidayBar {
  const HolidayBar({
    required this.holiday,
    required this.from,
    required this.to,
    required this.lane,
    required this.continuesBefore,
    required this.continuesAfter,
  });

  final Holiday holiday;
  final int from;
  final int to;
  final int lane;
  final bool continuesBefore;
  final bool continuesAfter;
}

/// A week of the month on screen: its bars on the first [lanes] lanes, and
/// per column how many events did not fit; above them, its holidays.
class MonthWeek {
  const MonthWeek({
    required this.start,
    required this.bars,
    required this.hidden,
    this.holidayBars = const [],
  });

  /// The day in column 0, which may fall in the month before.
  final Day start;
  final List<MonthBar> bars;

  /// Column → events on that day not drawn; 「+N」 takes the day's last lane.
  final Map<int, int> hidden;

  bool get hasHidden => hidden.isNotEmpty;

  /// Its holidays, laid out as all-day events: on the same lanes as [bars],
  /// each on its own days, ahead of the events there.
  final List<HolidayBar> holidayBars;
}

/// The weeks of [month]'s calendar page, each starting on [firstWeekday]
/// (0 = Sunday … 6 = Saturday), with [events] laid out as bars on at most
/// [lanes] lanes. Bars stay inside the month: days of the months either
/// side are left empty.
///
/// A day with more events than lanes keeps its last lane for 「+N」, as
/// Google Calendar and Apple's Calendar do, so a week is always the same
/// height. Within a week, earlier and longer events go first, each on the
/// top lane free for all its days. An event with no such lane is split: it
/// is drawn on the days that have a lane free and counted as hidden only on
/// the days that have none, so a 「+N」 always stands for something not
/// drawn.
///
/// [holidays] are laid out as all-day events that come first: they take
/// the top lanes on their own days, the events go under them, and a day
/// has that many fewer lanes for events (what does not fit counts in
/// 「+N」). Days without a holiday are laid out as if there were none.
List<MonthWeek> monthWeeks(
  Iterable<CalendarEvent> events, {
  Iterable<Holiday> holidays = const [],
  required Day month,
  required int firstWeekday,
  required int lanes,
}) {
  final first = month.firstOfMonth;
  final last = month.lastOfMonth;
  final weeks = <MonthWeek>[];
  for (
    var start = first.addDays(-((first.weekday % 7 - firstWeekday + 7) % 7));
    !start.isAfter(last);
    start = start.addDays(7)
  ) {
    final from = start.isBefore(first) ? first : start;
    final end = start.addDays(6);
    final lastShown = end.isAfter(last) ? last : end;
    final holidayPieces =
        [
          for (final h in holidays)
            if (h.daysWithin(from, lastShown) case final days?)
              (holiday: h, from: start.daysUntil(days.first), to: start.daysUntil(days.last)),
        ]..sort((a, b) {
          final byStart = a.from.compareTo(b.from);
          if (byStart != 0) return byStart;
          return (b.to - b.from).compareTo(a.to - a.from);
        });
    final pieces =
        [
          for (final e in events)
            if (e.daysWithin(from, lastShown) case final days?)
              (event: e, from: start.daysUntil(days.first), to: start.daysUntil(days.last)),
        ]..sort((a, b) {
          final byStart = a.from.compareTo(b.from);
          if (byStart != 0) return byStart;
          final byLength = (b.to - b.from).compareTo(a.to - a.from);
          if (byLength != 0) return byLength;
          return a.event.start.compareTo(b.event.start);
        });

    final taken = [for (var l = 0; l < lanes; l++) List.filled(7, false)];
    if (lanes > 0) {
      for (var c = 0; c < 7; c++) {
        final onDay =
            holidayPieces.where((p) => p.from <= c && c <= p.to).length +
            pieces.where((p) => p.from <= c && c <= p.to).length;
        if (onDay > lanes) taken[lanes - 1][c] = true;
      }
    }
    bool free(int lane, int from, int to) => !taken[lane].sublist(from, to + 1).contains(true);
    final bars = <MonthBar>[];
    final holidayBars = <HolidayBar>[];
    final hidden = <int, int>{};

    // Lays a piece out: on the top lane free for all its days, else day by
    // day, where runs of days on the same free lane become bars.
    void layOut(int from, int to, void Function(int lane, int from, int to) place) {
      void take(int lane, int from, int to) {
        for (var c = from; c <= to; c++) {
          taken[lane][c] = true;
        }
        place(lane, from, to);
      }

      final whole = [for (var l = 0; l < lanes; l++) l].where((l) => free(l, from, to)).firstOrNull;
      if (whole != null) {
        take(whole, from, to);
        return;
      }
      int? runLane;
      var runFrom = from;
      for (var c = from; c <= to + 1; c++) {
        final lane = c > to ? null : [for (var l = 0; l < lanes; l++) l].where((l) => !taken[l][c]).firstOrNull;
        if (lane != runLane || c > to) {
          if (runLane != null) take(runLane, runFrom, c - 1);
          runLane = lane;
          runFrom = c;
        }
        if (c <= to && lane == null) hidden[c] = (hidden[c] ?? 0) + 1;
      }
    }

    for (final p in holidayPieces) {
      layOut(
        p.from,
        p.to,
        (lane, from, to) => holidayBars.add(
          HolidayBar(
            holiday: p.holiday,
            from: from,
            to: to,
            lane: lane,
            continuesBefore: p.holiday.day.isBefore(start.addDays(from)),
            continuesAfter: p.holiday.lastDay.isAfter(start.addDays(to)),
          ),
        ),
      );
    }
    for (final p in pieces) {
      layOut(
        p.from,
        p.to,
        (lane, from, to) => bars.add(
          MonthBar(
            event: p.event,
            from: from,
            to: to,
            lane: lane,
            continuesBefore: p.event.day.isBefore(start.addDays(from)),
            continuesAfter: p.event.lastDay.isAfter(start.addDays(to)),
          ),
        ),
      );
    }
    weeks.add(MonthWeek(start: start, bars: bars, hidden: hidden, holidayBars: holidayBars));
  }
  return weeks;
}
